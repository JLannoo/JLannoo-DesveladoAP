extends Node
const AP = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/autoloads/archipelago.gd")

const ConnectionInfo = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/ap_files/connection_info.gd")
const NetworkItem = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/ap_files/network_item.gd")

const MOD_DIR := "JLannoo-DesveladoAP"
const LOG_NAME := "JLannoo-DesveladoAP:Main"

var mod_dir_path: String = ""
var extensions_dir_path: String = ""

var player: Player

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

	ModLoaderLog.info("Ready!", LOG_NAME)

	# Root is still adding autoloads at this point, so defer.
	tree.root.add_child.call_deferred(ap_node)
	await ap_node.ready

	if OS.has_feature("editor") or OS.is_debug_build():
		AP.instance.creds.update("localhost", AP.instance.creds.port, AP.instance.creds.slot, "")
	else:
		AP.instance.creds.update("archipelago.gg", "", "", "")

	AP.instance.connected.connect(_on_ap_connected)
	AP.instance.printjson.connect(_on_ap_printjson)

	preload("res://mods-unpacked/JLannoo-DesveladoAP/ap_console.gd").new(self, AP)

	var item_handlers = preload("res://mods-unpacked/JLannoo-DesveladoAP/item_handlers.gd").new(self, AP)
	preload("res://mods-unpacked/JLannoo-DesveladoAP/debug_console.gd").new(self, item_handlers)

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

func _on_player_died():
	if AP.instance.is_ap_connected() and AP.instance.is_deathlink():
		deathlink_counter += 1

		if deathlink_counter >= deathlink_amnesty:
			AP.instance.conn.send_deathlink()
			deathlink_counter = 0
			nm.notify("You have sent a %s" % [nm.wrap_text_with_color("Death Link", Color("#e84d4d"))])

func _on_deathlink_received(source: String, _cause: String, _json: Dictionary):
	player.die(true)
	nm.notify("%s died. You have been deathlinked." % [nm.wrap_text_with_color(source, Color("#e84d4d"))])
	pass

func _on_ap_connected(_conn: ConnectionInfo, json: Dictionary):
	# The server resends every received item on connect, so recount from zero
	GameManager.ap_bones_received = 0

	AP.instance.conn.force_scout_all()
	
	var deathlink = json.slot_data.get("deathlink")
	
	if deathlink:
		AP.instance.set_deathlink(true)
		deathlink_amnesty = json.slot_data.deathlink_amnesty

		AP.instance.conn.deathlink.connect(_on_deathlink_received)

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

func ap_send_goal():
	AP.instance.set_client_status(AP.ClientStatus.CLIENT_GOAL)
	nm.notify("Congratulations! You have reached your goal")
