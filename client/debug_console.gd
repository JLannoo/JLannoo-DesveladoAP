extends Node2D

var mod_main

func _init(mod, item_handlers):
	mod_main = mod

	Console.add_command("notification", _trigger_notification, 2)
	Console.add_command("level_room", _move_to_level_room, 2)
	Console.add_command("trap", item_handlers._execute_trap, 1)

func _trigger_notification(text: String, count: String) -> void:
	mod_main.nm.notify(text, count)

func _move_to_level_room(level_id: String, room_id: String) -> void:
	Console.print_line("Moving to level %s" % [level_id])
	StageManager.go_to_stage(int(level_id))

	await get_tree().create_timer(1).timeout

	var level = get_node("/root/Level")
	level.console_move_to(room_id)
	Console.print_line("Moving to room %s" % [room_id])
