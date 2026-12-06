@tool
extends McpTestSuite
## ScrapField defaults: scrap is a finite resource.


func suite_name() -> String:
	return "scrap_field"


func test_does_not_regrow_by_default() -> void:
	var field := track(ScrapField.new()) as ScrapField
	assert_eq(field.regrow_interval, 0.0, "finite scrap: no regrowth unless a map opts in")
