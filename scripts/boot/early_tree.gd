extends SceneTree
class_name JobsroTree

## Isolated OpenSRO SceneTree (preserved class name for v13 compatibility).
## External JOBSRO PCK auto-mount is intentionally disabled.

const SHELL: = 6
const LITE_SHELL: = 6

func _init() -> void :
	Engine.set_meta(&"jobsro_shell", LITE_SHELL)
	Engine.set_meta(&"jobsro_baked5", [])
	Engine.set_meta(&"jobsro_early_tree", true)
	Engine.set_meta(&"jobsro_early_packs", PackedStringArray())
	print("OPENSRO tree init: isolated v1.150 Protocol 35 mode (JOBSRO PCK mount disabled)")
