extends RefCounted
## speed: metres per second at a run; sprint adds `sprint` for `stamina` seconds. turn: degrees per second. jump: metres.
## source kinds: vendor{price, place, level} | quest{quest} | drop{chance, from:[enemy ids]}
const ALL := {
	&"bramble_elk": {"id": &"bramble_elk", "name": "Bramble Elk", "model": "elk", "desc": "Surefooted and faintly disapproving. Thorns grow through its coat and it has never mentioned them.", "speed": 10.5, "sprint": 3.0, "stamina": 6.0, "turn": 150.0, "jump": 2.2, "swim": false, "perk": "Not slowed by undergrowth.",
		"source": {"kind": "quest", "quest": &"main_02"}},
	&"toll_road_mare": {"id": &"toll_road_mare", "name": "Toll Road Mare", "model": "horse", "desc": "Knows every inn on roads that no longer have inns.", "speed": 11.5, "sprint": 4.5, "stamina": 8.0, "turn": 110.0, "jump": 1.6, "swim": false, "perk": "15% faster on roads.",
		"source": {"kind": "vendor", "price": 900, "place": "settlement:gloamwood", "level": 8}},
	&"mire_strider": {"id": &"mire_strider", "name": "Mire Strider", "model": "strider_lizard", "desc": "Runs on water, so long as nobody tells it.", "speed": 11.0, "sprint": 3.5, "stamina": 7.0, "turn": 190.0, "jump": 1.4, "swim": true, "perk": "Crosses deep water.",
		"source": {"kind": "quest", "quest": &"side_mire_lizard"}},
	&"cliff_ram": {"id": &"cliff_ram", "name": "Cliff Ram", "model": "ram", "desc": "Regards every slope as a personal matter.", "speed": 10.8, "sprint": 2.5, "stamina": 10.0, "turn": 170.0, "jump": 3.2, "swim": false, "perk": "Climbs steep slopes; no damage from falls.",
		"source": {"kind": "vendor", "price": 4200, "place": "settlement:hoarpeaks", "level": 19}},
	&"ember_cat": {"id": &"ember_cat", "name": "Ember Cat", "model": "ember_cat", "desc": "It has agreed to this. That may change.", "speed": 12.5, "sprint": 6.0, "stamina": 4.0, "turn": 220.0, "jump": 2.8, "swim": false, "perk": "Unharmed by burning ground.",
		"source": {"kind": "drop", "chance": 0.06, "from": [&"pyre_hound", &"furnace_brute", &"rare_kettle", &"rare_marshal_orn"]}},
	&"glass_stag": {"id": &"glass_stag", "name": "Glass Stag", "model": "glass_stag", "desc": "You can see the road through it. It can see rather more through you.", "speed": 13.0, "sprint": 4.5, "stamina": 9.0, "turn": 160.0, "jump": 2.6, "swim": false, "perk": "Sings near hidden caches.",
		"source": {"kind": "quest", "quest": &"side_glass_stag"}},
}
