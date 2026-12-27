extends SceneTree
## Runs the test suites without the editor. Called by tools/run_tests.sh.
##
## User arguments (after --): --shard=K/N runs every Nth suite from the Kth,
## --suite=TEXT and --test=TEXT run what contains TEXT. The last line printed
## is "RESULT passed failed"; the exit code is 1 when anything failed.
##
## A suite with `const SPLIT_TESTS := true` is long: its tests, not the whole
## suite, are shared out between the shards.

const TESTS_DIR := "res://tests"


func _initialize() -> void:
	_run.call_deferred()  # after the autoloads


func _run() -> void:
	var options := {"shard": "0/1", "suite": "", "test": ""}
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2 and options.has(pair[0]):
			options[pair[0]] = pair[1]
	var shard: PackedStringArray = options.shard.split("/")
	var k := int(shard[0])
	var shards := int(shard[1])
	var failures := PackedStringArray()
	var runner := McpTestRunner.new()
	var results := []
	var index := -1
	for file in DirAccess.get_files_at(TESTS_DIR):
		if not file.ends_with(".gd"):
			continue
		var script: GDScript = load(TESTS_DIR.path_join(file))
		var split: bool = script != null and script.get_script_constant_map().get("SPLIT_TESTS", false)
		index += 1
		if not split and index % shards != k:
			continue
		if script == null or not script.can_instantiate():
			failures.append("%s does not load" % file)
			continue
		if not script.is_tool():
			failures.append("%s has no @tool: the editor's runner skips it" % file)
		var others := _tests_of_other_shards(script, k, shards) if split else ""
		results.append_array(runner.run_suites([script.new()], options.suite, options.test, {}, true, others).results)
	var passed := 0
	for test: Dictionary in results:
		if test.get("skipped", false):
			continue  # another shard's
		if not test.passed:
			failures.append("%s.%s: %s" % [test.suite, test.test, test.message])
		elif test.duration_ms > 2000:
			print("slow: %s.%s %.1f s" % [test.suite, test.test, test.duration_ms / 1000.0])
		passed += int(test.passed)
	for failure in failures:
		print("FAILED ", failure)
	print("RESULT %d %d" % [passed, failures.size()])
	quit(1 if failures.size() > 0 else 0)


## Names of the tests of `script` that shard `k` of `shards` leaves to the
## others, separated by commas.
func _tests_of_other_shards(script: GDScript, k: int, shards: int) -> String:
	var others := PackedStringArray()
	var index := -1
	for method in script.get_script_method_list():
		if method.name.begins_with("test_"):
			index += 1
			if index % shards != k:
				others.append(method.name)
	return ",".join(others)
