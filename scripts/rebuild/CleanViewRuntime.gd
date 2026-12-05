class_name CleanViewRuntime
extends RefCounted
## Sport finishes use the Archi-backed clean assembly; other finishes retain their rig.
const ENVIRONMENT_FLAG := "CS15_CLEAN_VIEW_EXPERIMENTAL"
static var _catalogs: Dictionary = {}

static func enabled() -> bool:
	var flag := OS.get_environment(ENVIRONMENT_FLAG)
	if flag == "1": return true
	if flag == "0": return false
	return not (GameData.get_selected_glove().get("textures", {}) as Dictionary).is_empty() and OS.get_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL") != "0"

static func _read_dictionary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}

static func install(root: Node3D, role: String, finish_id: String, presentation_mirrored: bool = false) -> bool:
	if not enabled() or root == null: return false
	if _catalogs.is_empty():
		_catalogs = {
			"agents": _read_dictionary("res://data/clean_view_agents.json"),
			"finishes": _read_dictionary("res://data/clean_glove_finishes.json"),
			"materials": _read_dictionary("res://data/clean_glove_materials.json")
		}
	var agents: Dictionary = _catalogs.agents
	var finishes: Dictionary = _catalogs.finishes
	var materials: Dictionary = _catalogs.materials
	if agents.is_empty() or finishes.is_empty() or materials.is_empty(): return false
	if agents.get("source_revision", "") != finishes.get("revision", "") or finishes.get("revision", "") != materials.get("revision", ""): return false
	return CleanViewAssembly.install_selection(root, role, finish_id, agents, finishes, materials, presentation_mirrored) != null
