@warning_ignore("unused_signal")
extends Node

signal zone_entered(zone_name: String)
signal zone_exited(zone_name: String)
signal action_performed(action: String, tile: Vector2i)
signal market_requested
signal alchemy_requested
signal herb_shop_requested
signal meditate_requested
signal show_floating_text(text: String, world_pos: Vector2, color: Color)
signal game_saved
signal herb_collected(herb_id: String, quality: String)
signal recipe_shop_requested
signal quest_board_requested
signal elder_requested
signal material_shop_requested
signal quest_accepted(quest_id: String)
signal quest_completed(quest_id: String)
