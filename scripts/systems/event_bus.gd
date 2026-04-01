extends Node

@warning_ignore("unused_signal")
signal zone_entered(zone_name: String)
@warning_ignore("unused_signal")
signal zone_exited(zone_name: String)
@warning_ignore("unused_signal")
signal action_performed(action: String, tile: Vector2i)
@warning_ignore("unused_signal")
signal market_requested
@warning_ignore("unused_signal")
signal alchemy_requested
@warning_ignore("unused_signal")
signal meditate_requested
@warning_ignore("unused_signal")
signal show_floating_text(text: String, world_pos: Vector2, color: Color)
@warning_ignore("unused_signal")
signal game_saved
@warning_ignore("unused_signal")
signal herb_collected(herb_id: String, quality: String)
@warning_ignore("unused_signal")
signal recipe_shop_requested
@warning_ignore("unused_signal")
signal quest_board_requested
@warning_ignore("unused_signal")
signal elder_requested
@warning_ignore("unused_signal")
signal material_shop_requested
@warning_ignore("unused_signal")
signal quest_accepted(quest_id: String)
@warning_ignore("unused_signal")
signal quest_completed(quest_id: String)
@warning_ignore("unused_signal")
signal recipe_unlocked(recipe_id: String)
@warning_ignore("unused_signal")
signal inventory_requested
@warning_ignore("unused_signal")
signal battle_requested(beast_id: String)
@warning_ignore("unused_signal")
signal battle_ended(victory: bool)
@warning_ignore("unused_signal")
signal beast_defeated(beast_id: String)
@warning_ignore("unused_signal")
signal realm_entered(realm_id: String)
@warning_ignore("unused_signal")
signal realm_exited_signal(reason: String)
@warning_ignore("unused_signal")
signal shop_manage_requested
