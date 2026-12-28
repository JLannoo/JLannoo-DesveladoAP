extends Node2D

var mod_main
var ap_console: Window

func _init(mod, AP):
	mod_main = mod
	AP.instance.on_attach_console.connect(_on_attach_console)

# Emitted on first open and on every reopen: closing only hides the window
func _on_attach_console():
	ap_console = mod_main.get_node("/root/Archipelago/Console")

	# Don't disable input to the console while game is paused.
	ap_console.process_mode = Node.PROCESS_MODE_ALWAYS
	if not ap_console.visibility_changed.is_connected(_on_console_visibility_changed):
		ap_console.visibility_changed.connect(_on_console_visibility_changed)
	if not ap_console.tree_exited.is_connected(_on_close_console):
		ap_console.tree_exited.connect(_on_close_console)

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_console_visibility_changed():
	if not ap_console.visible:
		_on_close_console()

func _on_close_console():
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)