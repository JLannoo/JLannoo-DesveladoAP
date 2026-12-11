extends "res://Engine/game_manager.gd"

# Received bones are counted apart from current_collectables, which only holds
# the ids of bones picked up in-game (their locations), like ap_map_parts in stage_manager
var ap_bones_received: int = 0

func ap_add_bone() -> void:
    ap_bones_received += 1

# Hijack the bone count with received bones
func count_collectables():
    return ap_bones_received
