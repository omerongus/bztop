#!/usr/bin/env bash
# Exports every preset and zips each build into dist/. Used by the release
# workflow. It EDITS the checkout it runs in (drops the editor tooling), so
# run it only on a throwaway copy:  CI=true tools/export.sh [godot-binary]
set -euo pipefail

if [[ "${CI:-}" != "true" ]]; then
	echo "export.sh changes project files: run it in CI, or with CI=true in a throwaway clone." >&2
	exit 1
fi
godot="${1:-godot}"
cd "$(dirname "$0")/.."

# The Godot AI editor plugin and the tests (which need it) are not part of the game.
rm -rf addons/godot_ai tests playtests
sed -i -e '/^_mcp_game_helper=/d' -e '/res:\/\/addons\/godot_ai\/plugin.cfg/d' project.godot

mkdir -p build/linux build/windows build/web build/macos dist
touch build/.gdignore

"$godot" --headless --import

export_preset() {
	local preset="$1" output="$2" log
	log="$(mktemp)"
	"$godot" --headless --export-release "$preset" "$output" 2>&1 | tee "$log"
	# Godot can exit 0 after a broken export, so check the log and the file.
	if grep -qE '^(SCRIPT )?ERROR:' "$log" || [[ ! -s "$output" ]]; then
		echo "Export of '$preset' failed." >&2
		exit 1
	fi
}

export_preset "Linux" build/linux/BZTOP.x86_64
export_preset "Windows Desktop" build/windows/BZTOP.exe
export_preset "macOS" build/macos/BZTOP-macos.zip

# The WebRTC library (online play) ships with its third-party licences.
for target in linux windows macos; do
	mkdir -p "build/$target/licenses"
	cp addons/webrtc_native/LICENSE.* "build/$target/licenses/"
done
# Browsers have WebRTC built in. The native extension has no web library and
# would only log errors there, so it goes before the web export (which is last).
rm -rf addons/webrtc_native
rm -f .godot/extension_list.cfg
"$godot" --headless --import
export_preset "Web" build/web/index.html

for target in linux windows web; do
	cp LICENSE "build/$target/LICENSE.txt"
	cp assets/fonts/OFL.txt "build/$target/FONT-LICENSE.txt"
	(cd "build/$target" && zip -qr "../../dist/BZTOP-$target.zip" .)
done
# The macOS export is already a zip: add the licences next to the app.
cp build/macos/BZTOP-macos.zip dist/
cp LICENSE build/macos/LICENSE.txt
cp assets/fonts/OFL.txt build/macos/FONT-LICENSE.txt
(cd build/macos && zip -qr ../../dist/BZTOP-macos.zip licenses *LICENSE.txt)
ls -l dist
