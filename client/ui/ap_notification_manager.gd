extends CanvasLayer

const AP = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/autoloads/archipelago.gd")
const NetworkItem = preload("res://mods-unpacked/JLannoo-DesveladoAP/godot_ap/ap_files/network_item.gd")

const NOTIFICATION_SCENE = "res://mods-unpacked/JLannoo-DesveladoAP/ui/collectable_notification.tscn"
const AP_NOTIFICATION_SCRIPT = preload("res://mods-unpacked/JLannoo-DesveladoAP/ui/ap_notification.gd")

var queue: Array[Notification] = []
var queue_waiting: bool = false

signal enqueued
signal released

class Notification:
	var scene: Control
	var text: String
	var counter: String = ""

func _ready() -> void:
	layer = 100
	name = "NotificationManager"

	enqueued.connect(_on_enqueued)
	released.connect(_on_released)

func create_scene() -> AP_NOTIFICATION_SCRIPT:
	var scene: Control = load(NOTIFICATION_SCENE).instantiate()

	scene.set_script(AP_NOTIFICATION_SCRIPT)

	return scene
	
func notify(text: String, counter: String = '') -> void:
	var scene = create_scene()

	var n = Notification.new()
	n.scene = scene
	n.text = text
	n.counter = counter

	queue.append(n)	
	enqueued.emit()

func notify_ap_item(item: NetworkItem, counter = ''):
	var color = Color.MAGENTA if item.is_prog() else Color.YELLOW

	if item.is_local():
		notify("You found your %s" % wrap_text_with_color(item.get_name(), color), counter)
	else:
		notify("Received %s from %s" % [
			wrap_text_with_color(item.get_name(), color),
			AP.instance.conn.get_player_name(item.src_player_id)
		], counter)

func notify_ap_item_sent(item: NetworkItem):
	var color = Color.MAGENTA if item.is_prog() else Color.YELLOW

	notify("Sent %s to %s" % [
		wrap_text_with_color(item.get_name(), color),
		AP.instance.conn.get_player_name(item.dest_player_id)
	])

func wrap_text_with_color(text: String, color: Color) -> String:
	var hex_color = color.to_html()
	return "[color=%s]%s[/color]" % [hex_color, text]

func _show_first():
	var n = queue.pop_front()
	if not n: return

	add_child(n.scene)
	queue_waiting = true

	n.scene.get_node("Timer").timeout.connect(func(): 
		queue_waiting = false
		released.emit()
	)

	n.scene.show_message(n.text, n.counter)

func _on_enqueued():
	if queue_waiting: return
	_show_first()
	
func _on_released():
	enqueued.emit()
