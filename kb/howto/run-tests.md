---
title: Run the test suites headless
date: 2026-12-27
status: active
tags: [tests, godot-4.8, headless, godot-ai]
related: [tests/, addons/godot_ai/testing/test_runner.gd, addons/godot_ai/handlers/test_handler.gd:355, tests/test_team_palette.gd, 1b67c35]
---

# Procedure
1. Work on a throwaway clone, with `addons/godot_ai/plugin.cfg` taken out of
   `project.godot` so the MCP plugin does not start.
2. `godot --headless --path . --import` (about 25 s; needed once per clone).
3. Save this as `run_tests.gd` in the clone:

```gdscript
extends SceneTree
# Env: SUITE, TEST (substring filters), EXCLUDE (comma-separated test names)
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var suites := []
	for f in DirAccess.get_files_at("res://tests"):
		if not f.ends_with(".gd"):
			continue
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			print("LOADFAIL ", f)
			continue
		suites.append(script.new())
	var res: Dictionary = McpTestRunner.new().run_suites(
		suites, OS.get_environment("SUITE"), OS.get_environment("TEST"), {},
		false, OS.get_environment("EXCLUDE"))
	print(JSON.stringify(res, "  "))
	quit(1 if res.failed > 0 else 0)
```

4. `SUITE=endless TEST=<name> godot --headless --path . --script res://run_tests.gd`
   for each `endless` test, and one run with `EXCLUDE=<all endless tests>`.
   Up to 7 processes at once on 12 threads took 37 s. Give each process its
   own `HOME` and `XDG_*` directories so `user://` is not shared.

# Results (Godot 4.8-1 Arch, 2026-12-27)
- After the 4.8 move, the first-person removal and the web grab: 248 of 248
  in `--script` mode. The lines below are for commit 1b67c35.
- `--script` mode: 259 of 259 pass, 42 suites.
- Headless editor (temporary EditorPlugin): 250 of 250, 41 suites, plus the 9
  `team_palette` tests once they had `@tool`.
- `endless` takes about 120 s of the 129 s total when run serially: most of
  its tests take 10-19 s each.

# Watch for
- Every suite needs `@tool`. Without it the editor cannot instantiate the
  script, and the godot-ai runner skips it without a failure. Compare the
  total with `grep -hE '^func test_' tests/*.gd | wc -l`.
- Expected output, not failures: `unknown state 'zzz'` and the two
  `WorldView: mode ... not implemented` warnings.
- CI (`release.yml`) only builds; it does not run the tests.

# Open
- On 2026-12-13 a `--script` run gave 221 passed, 38 failed on clean main.
  Not reproduced on 4.8, also not when starting before the autoloads are ready
  (249 of 249 without `endless`). That runner was not kept, and 4.7.2 was not
  retested, so the cause is unknown.
