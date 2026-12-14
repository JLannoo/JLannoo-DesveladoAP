extends Node2D

var mod_main
var ap_console: Window

func _init(mod, AP):
	mod_main = mod
	AP.instance.on_attach_console.connect(_on_attach_console)

func _on_attach_console():
	ap_console = mod_main.get_node("/root/Archipelago/Console")
	
	# Don't disable input to the console while game is paused.
	ap_console.process_mode = Node.PROCESS_MODE_ALWAYS
	ap_console.tree_exited.connect(_on_close_console)
	
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	
func _on_close_console():
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)