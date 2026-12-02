extends Node
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20: push_error(message)
func read_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
func _ready() -> void:
	var agents: Dictionary = read_json("res://data/clean_view_agents.json")
	var finishes: Dictionary = read_json("res://data/clean_glove_finishes.json")
	var materials: Dictionary = read_json("res://data/clean_glove_materials.json")
	var options: Dictionary = read_json("res://data/sport_gloves.json")
	expect(agents.source_revision == finishes.revision and finishes.revision == materials.revision, "source revisions differ")
	var expected_ids := {}
	for option in options.options: expected_ids[String(option.id)] = true
	for role in agents.agents:
		for option in finishes.finishes:
			var selection := CleanViewSelection.resolve(role, option.id, agents, finishes)
			expect(not selection.has("error"), "selection failed")
			expect(selection.get("agent_model", "") == agents.agents[role], "wrong agent")
			expect(expected_ids.has(option.id), "option missing from live selection")
			expect(materials.finishes.has(option.id), "missing baked materials")
			var prefix := "glove_motorcycle" if String(option.source_paint).begins_with("5033_") else "glove_sporty"
			expect(selection.get("glove_model", "") == String(option.source_paint).get_slice("_", 0), "wrong glove model")
			for side in ["left", "right"]:
				expect(materials.finishes[option.id].has(prefix + "_" + side), "missing original material side")
		var classic := CleanViewSelection.resolve(role, "classic", agents, finishes)
		expect(classic.get("agent_model", "") == agents.agents[role] and classic.get("glove_model", "invalid") == "", "classic must use original agent hands")
	expect(expected_ids.size() == finishes.finishes.size(), "finish catalog count mismatch")
	expect(CleanViewSelection.resolve("unknown", "vice_ft", agents, finishes).get("error", "") == "unknown_agent", "unknown agent should fail")
	expect(CleanViewSelection.resolve("sas", "missing", agents, finishes).get("error", "") == "unknown_finish", "unknown finish should fail")
	print("CLEAN SELECTION TEST: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
