extends Node

signal zone_entered(zone_name: String)
signal zone_exited(zone_name: String)
signal action_performed(action: String, tile: Vector2i)
signal market_requested
signal alchemy_requested
signal herb_shop_requested
