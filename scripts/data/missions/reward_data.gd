class_name RewardData
extends Resource
## Paid at the giver on completion (dock required). Bounties are paid as normal on top.

@export var credits: float = 0.0
## {faction id: exact change}, e.g. {"concord_authority": 0.5, "red_tithe": -0.1}
@export var standing: Dictionary = {}
## {resource path: count} delivered to the hangar.
@export var items: Dictionary = {}
@export var flags: PackedStringArray = PackedStringArray()
## One-time perks, e.g. "free_wingman".
@export var vouchers: PackedStringArray = PackedStringArray()
