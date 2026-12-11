extends Node
const AP = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/autoloads/archipelago.gd")
const BlindTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/BlindTrap.gd")
const ConfusionTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/ConfusionTrap.gd")
const ConnectionInfo = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/ap_files/connection_info.gd")
const DeathTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/DeathTrap.gd")
const FlipTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/FlipTrap.gd")
const IceTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/IceTrap.gd")
const NetworkItem = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/ap_files/network_item.gd")
const RelightTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/RelightTrap.gd")


const MOD_DIR := "JLannoo-DesveladoAP"
const LOG_NAME := "JLannoo-DesveladoAP:Main"

var mod_dir_path: String = ""
var extensions_dir_path: String = ""

var player: Player

var ap_console: Window

const LEVEL_DISPLAY_NAME: Dictionary = {
	"ZONE1_1": "Castle 1",
	"ZONE1_2": "Castle 2",
	"RUN_1":   "Castle Boss",

	"ZONE2_1": "Sewers 1",
	"ZONE2_2": "Sewers 2",
	"ZONE2_3": "Sewers 3",
	"RUN_2":   "Sewers Boss",

	"ZONE3_1": "Caves 1",
	"ZONE3_2": "Caves 2",
	"ZONE3_3": "Caves 3",
	"RUN_3":   "Caves Boss",

	"BONNIE_ROOM": "Bonnie's Room",
}

enum GAME_GOAL {finish = 1, bonnie = 2}

const AP_NOTIFICATION_MANAGER = preload("res://mods-unpacked/JLannoo-DesveladoAP/ui/ap_notification_manager.gd")
var nm: AP_NOTIFICATION_MANAGER

const BONUS_COLLECTABLE_EXT = preload("res://mods-unpacked/JLannoo-DesveladoAP/extensions/Levels/Components/bonus_collectable.gd")
const MAP_PART_EXT = preload("res://mods-unpacked/JLannoo-DesveladoAP/extensions/Levels/Components/map_part.gd")
const PLAYER_EXT = preload("res://mods-unpacked/JLannoo-DesveladoAP/extensions/Player/player.gd")

var first_map_found: bool = false
var deathlink_enabled: bool
var deathlink_amnesty: int
var deathlink_counter: int = 0

const AP_SCENE = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/autoloads/archipelago.tscn")
var ap_node: AP

func _init() -> void:
	mod_dir_path = ModLoaderMod.get_unpacked_dir().path_join(MOD_DIR)
	install_script_extensions()

	# Stand-in for the `Archipelago` autoload. Instantiated here so AP.instance
	# is set before any extended game script runs; added to the tree in _ready.
	ap_node = AP_SCENE.instantiate()
	ap_node.name = "Archipelago"

func install_script_extensions() -> void:
	extensions_dir_path = mod_dir_path.path_join("extensions")
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Menus/main_menu_v2.gd"))
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Menus/pause_menu.gd"))

	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/bonus_collectable.gd"))
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/collectable_notification.gd"))
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/map_part.gd"))

	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Engine/game_manager.gd"))

	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Engine/level_manager.gd"))
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Engine/stage_manager.gd"))
	
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/switch.gd")) # Cover both the key_switch and ghost_switch
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/falling_platform.gd"))
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/lamp_chandelier.gd"))
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/ghost_wall.gd"))
	
	ModLoaderMod.install_script_extension(extensions_dir_path.path_join("/Levels/Components/bonnie.gd"))

func _ready() -> void:
	var tree = get_tree()
	tree.node_added.connect(_on_node_added)
	
	nm = AP_NOTIFICATION_MANAGER.new()
	add_child(nm)
	
	Console.add_command("notification", _trigger_notification, 2)
	Console.add_command("level_room", _move_to_level_room, 2)
	Console.add_command("trap", _execute_trap, 1)

	ModLoaderLog.info("Ready!", LOG_NAME)

	# Root is still adding autoloads at this point, so defer.
	tree.root.add_child.call_deferred(ap_node)
	await ap_node.ready

	if OS.has_feature("editor") or OS.is_debug_build():
		AP.instance.creds.update("localhost", AP.instance.creds.port, AP.instance.creds.slot, "")
	else:
		AP.instance.creds.update("archipelago.gg", "", "", "")

	AP.instance.on_attach_console.connect(_on_attach_console)
	AP.instance.connected.connect(_on_ap_connected)
	AP.instance.printjson.connect(_on_ap_printjson)

func _on_node_added(node: Node) -> void:
	# Hook into room adding for catching all room IDs
	if node is Room:
		node.room_cleared.connect(_on_room_cleared.bind(node))

	# bonus_collectable are preloaded by StageManager and preload.tscn
	# so they are loaded before the extension is applied. 
	# We replace them manually.
	if node.scene_file_path.contains("bonus_collectable") and node.get_script() != BONUS_COLLECTABLE_EXT:
		# Replacing the script discards exported vars
		if "id" in node:
			var id = node.id
			node.set_script(BONUS_COLLECTABLE_EXT)
			node.id = id

	# map_part is preloaded by preload.tscn
	# It has no exported vars, so the script can be swapped directly.
	if node.scene_file_path.contains("map_part") and node.get_script() != MAP_PART_EXT:
		node.set_script(MAP_PART_EXT)

	# Player has `class_name Player`; install_script_extension breaks it on Godot 4.2
	# ("hides a global script class").
	# We replace it manually.

	# Player has no exports and isn't _ready yet, so swapping the script here is safe.
	if node is Player and node.get_script() != PLAYER_EXT:
		node.set_script(PLAYER_EXT)

	if node is Player and not player:
		player = node
		if not player.died.is_connected(_on_player_died):
			player.died.connect(_on_player_died)

func _on_room_cleared(s: Room) -> void:
	if AP.instance.is_ap_connected():
		var current_stage = StageManager.current_stages_data.stages[StageManager.current_stage]
		var data = AP.instance.conn.get_gamedata_for_player()

		# Room index does not exist in-game. Work around with location name.
		var location_name = "%s - %s - Room Cleared" % [LEVEL_DISPLAY_NAME[current_stage.name.to_upper()], s.name]

		AP.instance.collect_location(data.get_loc_id(location_name))

func _trigger_notification(text: String, count: String) -> void:
	nm.notify(text, count)

func _move_to_level_room(level_id: String, room_id: String) -> void:
	Console.print_line("Moving to level %s" % [level_id])
	StageManager.go_to_stage(int(level_id))

	await get_tree().create_timer(1).timeout

	var level = get_node("/root/Level")
	level.console_move_to(room_id)
	Console.print_line("Moving to room %s" % [room_id])
	

func _on_player_died():
	if AP.instance.is_ap_connected() and AP.instance.is_deathlink():
		deathlink_counter += 1

		if deathlink_counter >= deathlink_amnesty:
			AP.instance.conn.send_deathlink()
			deathlink_counter = 0
			nm.notify("You have sent a %s" % [nm.wrap_text_with_color("Death Link", Color("#e84d4d"))])
		

func _on_attach_console():
	ap_console = get_node("/root/Archipelago/Console")
	
	# Don't disable input to the console while game is paused.
	ap_console.process_mode = Node.PROCESS_MODE_ALWAYS
	ap_console.tree_exited.connect(_on_close_console)
	
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	
func _on_close_console():
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

func _on_ap_connected(_conn: ConnectionInfo, json: Dictionary):
	# The server resends every received item on connect, so recount from zero
	GameManager.ap_bones_received = 0

	AP.instance.conn.obtained_item.connect(_on_item_receive)
	AP.instance.conn.force_scout_all()
	
	var deathlink = json.slot_data.get("deathlink")
	
	if deathlink:
		AP.instance.set_deathlink(deathlink)
		deathlink_amnesty = json.slot_data.deathlink_amnesty
		deathlink_enabled = bool(json.slot_data.deathlink)

func _on_item_receive(item: NetworkItem):
	_handle_item_received(item)

# Items sent to other worlds only arrive as `ItemSend` PrintJSON messages.
# Local items are skipped, `_on_item_receive` already notifies those.
func _on_ap_printjson(json: Dictionary, _plaintext: String):
	if json.get("type") != "ItemSend": return

	var my_id = AP.instance.conn.player_id
	var receiving = int(json["receiving"])
	var item = NetworkItem.from(json["item"], true)

	if not item or item.src_player_id != my_id or receiving == my_id: return

	# `from` assumes we are the receiver, fix the destination
	item.dest_player_id = receiving
	nm.notify_ap_item_sent(item)
	
func _handle_item_received(item: NetworkItem):
	# Mechanics are already handled by UnlockableComponent
	var item_name = item.get_name()
	
	if item_name.contains("Bonnie Bone"):
		_handle_bone_received(item)
		return

	elif item_name.contains("Map Part"):
		_handle_map_received(item)
		return

	elif item_name.contains("Unlock"):
		_handle_unlock_received(item)
		return

	elif item_name.contains("Trap"):
		_handle_trap_received(item)
		return

func _handle_bone_received(item: NetworkItem):
	GameManager.ap_add_bone()
	nm.notify_ap_item(item, "%s / %s" % [GameManager.count_collectables(), GameManager.TOTAL_COLLECTABLES])

func _handle_map_received(item: NetworkItem):
	var zone_display_name = item.get_name().split(" Map Part")[0]
	var zone_name = LEVEL_DISPLAY_NAME.find_key(zone_display_name)
	
	var zone_id = -1
	var stages = StageManager.current_stages_data.stages
	for i in stages.size():
		if stages[i].name.to_upper() == zone_name:
			zone_id = i
			break

	if zone_id == -1:
		push_error("Received invalid map part")
		return

	StageManager.ap_add_map_part(zone_id)
	
	nm.notify_ap_item(item)
	
	if not first_map_found:
		first_map_found = true
		StageManager.get_saved_stage(0).won = true
		MapMenu.toggle_map(true)

# Functional side of mechanic unlocks are handled by UnlockableComponent
# Notification is done here because items are not initialized until a level
# with them in it loads
func _handle_unlock_received(item: NetworkItem):
	nm.notify_ap_item(item)

func _handle_trap_received(item: NetworkItem):
	var item_name = item.get_name().to_lower()
	var trap_name = item_name.split(" ")[0]
	if not trap_name:
		print("Tried to receive %s (%d) trap" % [item_name, item.id])
		return
	
	_execute_trap(trap_name)

func _execute_trap(trap: String):
	if trap == "death":
		var t = DeathTrap.new()
		add_child(t)
		t.trigger_trap()
	elif trap == "flip":
		var t = FlipTrap.new()
		add_child(t)
		t.trigger_trap(5.0)
	elif trap == "ice":
		var t = IceTrap.new()
		add_child(t)
		t.trigger_trap(5.0)
	elif trap == "relight":
		var t = RelightTrap.new()
		add_child(t)
		t.trigger_trap()
	elif trap == "blind":
		var t = BlindTrap.new()
		add_child(t)
		t.trigger_trap(5.0)
	elif trap == "confusion":
		var t = ConfusionTrap.new()
		add_child(t)
		t.trigger_trap(30.0)

func ap_send_goal():
	AP.instance.set_client_status(AP.ClientStatus.CLIENT_GOAL)
	nm.notify("Contratulations! You have reached your goal")
