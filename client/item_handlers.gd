extends Node2D

const NetworkItem = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/ap_files/network_item.gd")
const Traps = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/Traps.gd")

var mod_main
var AP

var first_map_found: bool = false

func _init(mod, ap_client):
	mod_main = mod
	AP = ap_client
	AP.instance.connected.connect(_on_ap_connected)

func _on_ap_connected(conn, _json: Dictionary):
	print("[ITEM HANDLER] Item handlers connected.")
	conn.obtained_item.connect(_on_item_receive)

func _on_item_receive(item: NetworkItem):
	_handle_item_received(item)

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
	mod_main.nm.notify_ap_item(item, "%s / %s" % [GameManager.count_collectables(), GameManager.TOTAL_COLLECTABLES])

func _handle_map_received(item: NetworkItem):
	var zone_display_name = item.get_name().split(" Map Part")[0]
	var zone_name = mod_main.LEVEL_DISPLAY_NAME.find_key(zone_display_name)
	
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
	
	mod_main.nm.notify_ap_item(item)
	
	if not first_map_found:
		first_map_found = true
		StageManager.get_saved_stage(0).won = true
		MapMenu.toggle_map(true)

# Functional side of mechanic unlocks are handled by UnlockableComponent
# Notification is done here because items are not initialized until a level
# with them in it loads
func _handle_unlock_received(item: NetworkItem):
	mod_main.nm.notify_ap_item(item)

func _handle_trap_received(item: NetworkItem):
	var item_name = item.get_name().to_lower()
	var trap_name = item_name.split(" ")[0]
	if not trap_name:
		print("Tried to receive %s (%d) trap" % [item_name, item.id])
		return
	
	_execute_trap(trap_name)

func _execute_trap(trap: String):
	var t = Traps.new().TrapsDict[trap].new()
	mod_main.add_child(t)
	t.trigger_trap()
