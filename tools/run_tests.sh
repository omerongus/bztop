#!/usr/bin/env bash
# Runs every test headless, in parallel, on a copy of the working tree in
# build/tests (so neither the editor plugin nor the import touch the project).
#
#   tools/run_tests.sh                      all the tests
#   tools/run_tests.sh --suite=endless      one suite
#   tools/run_tests.sh --test=maws          tests whose name contains "maws"
#
# Environment: GODOT (default: godot), JOBS (processes, default: 6 at most).
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
godot="${GODOT:-godot}"
cores="$(nproc)"
jobs="${JOBS:-$((cores < 6 ? cores : 6))}"
copy="$root/build/tests"
logs="$root/build/test_logs"

mkdir -p "$copy" "$logs"
rm -f "$logs"/*.log
touch build/.gdignore
# A fresh copy of the files, keeping the import cache of the last run.
find "$copy" -mindepth 1 -maxdepth 1 ! -name .godot -exec rm -rf {} +
git ls-files -co --exclude-standard -z | while IFS= read -r -d '' file; do
	[[ "$file" == scratch/* || ! -f "$file" ]] || printf '%s\0' "$file"
done | xargs -0 cp --parents -t "$copy"
cd "$copy"
sed -i '/res:\/\/addons\/godot_ai\/plugin.cfg/d' project.godot

# Runs Godot with its own home, so runs in parallel don't share user://.
run() {
	local home="$logs/home_$1"
	shift
	mkdir -p "$home"
	HOME="$home" XDG_DATA_HOME="$home" XDG_CONFIG_HOME="$home" XDG_CACHE_HOME="$home" \
		timeout 300 "$godot" --headless --path . "$@"
}

run import --import > "$logs/import.log" 2>&1 || { tail -20 "$logs/import.log"; exit 1; }

pids=()
for ((k = 0; k < jobs; k++)); do
	run "$k" --script res://tools/run_tests.gd -- "--shard=$k/$jobs" "$@" > "$logs/$k.log" 2>&1 &
	pids+=($!)
done
status=0
for pid in "${pids[@]}"; do
	wait "$pid" || status=1
done
grep -hE "^(FAILED|slow:)|SCRIPT ERROR|Parse Error" "$logs"/[0-9]*.log || true
if grep -qhE "Parse Error|Compile Error" "$logs"/*.log; then
	echo "A script doesn't compile" >&2
	status=1
fi
if [[ "$(cat "$logs"/[0-9]*.log | grep -c "^RESULT")" != "$jobs" ]]; then
	echo "A test process died: see $logs" >&2
	status=1
fi
grep -h "^RESULT" "$logs"/[0-9]*.log | awk '{p += $2; f += $3} END {print p + 0 " passed, " f + 0 " failed"}'
exit "$status"
