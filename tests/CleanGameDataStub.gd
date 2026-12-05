extends Node
## Minimal autoload for isolated clean-runtime tests; not used by the game.
var selected: Dictionary = {}
func get_selected_glove() -> Dictionary:
	return selected
