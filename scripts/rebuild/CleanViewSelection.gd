class_name CleanViewSelection
extends RefCounted
## Experimental selection resolver: no fallback to previous rigs or materials.
## Classic uses original agent hands rather than a painted glove model.
static func resolve(role: String, finish_id: String, agents: Dictionary, finishes: Dictionary) -> Dictionary:
	var roles: Dictionary = agents.get("agents", {})
	var model := String(roles.get(role, ""))
	if model.is_empty(): return {"error": "unknown_agent"}
	if finish_id == "classic": return {"agent_model": model, "glove_model": "", "finish": "classic"}
	var options: Array = finishes.get("finishes", [])
	for raw in options:
		if not raw is Dictionary: continue
		var option: Dictionary = raw
		if String(option.get("id", "")) != finish_id: continue
		var source := String(option.get("source_paint", ""))
		var model_id := source.get_slice("_", 0)
		if model_id not in ["5030", "5033"]: return {"error": "unsupported_glove_model"}
		return {"agent_model": model, "glove_model": model_id, "finish": finish_id}
	return {"error": "unknown_finish"}
