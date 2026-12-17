extends RefCounted
## Story, side quests and bounty templates. See quest_log.gd for the rules that run them.
##
## Objective: {id, type, target, count, place, text} plus optional
##  after:[objective ids]  hidden until those are done      choice: "x"  alternatives; finishing one closes the rest
##  source:{type:"kill", target, chance}  on collect objectives: which kills can drop it. Without it the world places the items.
## Types and what the world reports through QuestLog.event(character, type, target):
##  visit target=place role | interact target=object key placed at `place` | collect target=item key (a counter, never in the bag)
##  defend target=object key, hold it at `place` | escort target=unit id, or object key if it is carried, to `place` | boss, kill through QuestLog.kill | dungeon target=cleared dungeon
## Place roles, resolved by world/ for each seed: settlement:<biome> waybell:<biome> ruin:<biome> shrine:<biome> camp:<biome>
##  barrow:<biome> landmark:<biome> warden:<biome> dungeon:<biome>:<n> are sites of world/world_plan.gd. Without an index any site of that kind and biome will do;
##  with one it is that site only. warden:glasswild is the Unrung Court. road:<biome> and wilds:<biome> are areas: anywhere beside a road, anywhere off it.
##  Vaults and caches may be out of reach, so no objective points at one (lore may). All of these work
##  with "nearest" in place of the biome meaning the closest to the player.
const Freeze := preload("res://data/freeze.gd")
const Curves := preload("res://data/curves.gd")
const TYPES := ["kill", "collect", "visit", "interact", "defend", "escort", "boss", "dungeon"]
const PLACES := ["settlement", "waybell", "ruin", "shrine", "camp", "barrow", "landmark", "warden", "dungeon", "road", "wilds"]
const HIDDEN_PLACES := ["cache", "vault"] ## lore only
const FAMILY_NAMES := {&"wolf": "wolves", &"rootbound": "rootbound", &"brigand": "brigands", &"drowned": "drowned", &"spitter": "bog spitters", &"wisp": "wisps", &"scarab": "scarabs", &"reaver": "reavers", &"sentinel": "sentinels",
	&"rime_wolf": "rime wolves", &"revenant": "revenants", &"ice_golem": "ice golems", &"cinder_hound": "cinder hounds", &"ashen": "ashen soldiers", &"brute": "magma brutes", &"shardling": "shardlings", &"mirror_knight": "mirror knights", &"wyrmlet": "wyrmlets"}
static var ALL: Dictionary = Freeze.deep(_build())


const XP_SCALE := 0.62 ## one knob for all quest experience, set by tests/balance_sim.gd


## share: experience as a fraction of what the level needs, before XP_SCALE. toll_mult: Tolls against the usual purse.
static func rewards(level: int, share: float, toll_mult: float, extra := {}) -> Dictionary:
	var r := {"xp": roundi(Curves.xp_to_next(mini(level, Curves.MAX_LEVEL - 1)) * share * XP_SCALE), "tolls": roundi((20.0 + 11.0 * level) * toll_mult), "items": [], "mount": &"", "talent_point": 0, "share": share, "toll_mult": toll_mult}
	r.merge(extra, true)
	return r


static func _o(id: StringName, type: String, target: String, count: int, place: String, text: String, extra := {}) -> Dictionary:
	var o := {"id": id, "type": type, "target": target, "count": count, "place": place, "text": text}
	o.merge(extra)
	return o


static func _build() -> Dictionary:
	var out := {}
	var q := func(id: StringName, kind: String, name: String, giver: StringName, biome: StringName, level: int, requires: Array, summary: String, offer: String, active: String, complete: String, objectives: Array, share: float, tolls: float, extra := {}, by_choice := {}) -> void:
		var d := {"offer": offer, "active": active, "complete": complete}
		if not by_choice.is_empty():
			d.by_choice = by_choice
		out[id] = {"id": id, "name": name, "kind": kind, "giver": giver, "biome": biome, "level": level, "requires": requires, "summary": summary, "dialogue": d, "objectives": objectives, "rewards": rewards(level, share, tolls, extra)}
	var gear := func(rarity: StringName, slot := &"") -> Dictionary:
		return {"rarity": rarity} if slot == &"" else {"rarity": rarity, "slot": slot}

	# --- Main story ---
	q.call(&"main_01", "main", "Returned to Sender", &"gw_elder", &"gloamwood", 1, [], "You woke on a shore with no sea. The bell wants you for something.",
		"You're wet. Nobody is wet here, there's been no water in forty years. So. It did it again.\n\nThere's a bell-post up the road. A small one, cast from the big one. Ring it. If you're what I think you are, it'll ring back.",
		"The post. Up the road. You won't miss it, it's the only thing standing straight.",
		"I heard it from here. I've heard that bell answer twice in my life. The first one came back to us in pieces. Sit down. Eat something.",
		[_o(&"ring", "interact", "waybell", 1, "waybell:gloamwood", "Ring the Waybell outside Underbough"), _o(&"wolves", "kill", "biome:gloamwood", 4, "wilds:gloamwood", "Deal with what comes to the sound", {"after": [&"ring"]})],
		0.55, 1.0, {"items": [gear.call(&"fine"), {"base": &"waxed_bandage", "qty": 3}]})
	q.call(&"main_02", "main", "What the Wood Was Promised", &"gw_elder", &"gloamwood", 3, [&"main_01"], "The Warden of the Gloamwood tied three cords around the forest. Someone should untie them.",
		"Five Wardens, five Clappers. The King handed them out like harvest cake and told each one: keep this, and nobody need ever hear the bell again.\n\nOurs was Hroda. She tied the wood shut with her own hair. Three cords. Cut them and she'll have to come and see who did it.",
		"Her cords are at the old shrines. They'll look like roots. They'll be warm.",
		"She knows now. The trees all turned round at once; did you see? Take the elk. It followed you back, and I'm not going to be the one who tells it no.",
		[_o(&"cords", "interact", "hroda_cord", 3, "shrine:gloamwood", "Cut the cords at the old shrines"), _o(&"rootbound", "kill", "family:rootbound", 5, "wilds:gloamwood", "Put down the rootbound that guard them")],
		0.65, 1.0, {"mount": &"bramble_elk"})
	q.call(&"main_03", "main", "The Antlered Warden", &"gw_elder", &"gloamwood", 6, [&"main_02"], "Hroda is waiting in the ring of fallen trees. She has waited a long time to be interrupted.",
		"She was kind, you know. She used to leave a light on for us.\n\nI'm not telling you so you'll spare her. I'm telling you so somebody other than me remembers it.",
		"The ring of fallen trees. She won't come any nearer to a house. She never would.",
		"So that's it. It's smaller than I pictured. Four more like it, and every one of them held by somebody who used to leave a light on.",
		[_o(&"hroda", "boss", "hroda", 1, "warden:gloamwood", "Defeat Hroda, the Antlered Warden"), _o(&"clapper", "interact", "clapper_oak", 1, "warden:gloamwood", "Take the Oaken Clapper", {"after": [&"hroda"]})],
		0.9, 2.5, {"items": [gear.call(&"rare", &"main_hand")], "talent_point": 1})
	q.call(&"main_04", "main", "A House on Legs", &"mf_elder", &"mirefen", 8, [&"main_03"], "Beyond the wood the ground gives up. The people of Stilt Row have not.",
		"Another wet one. Mind the gap, the third board lies.\n\nYou'll be wanting Mother Sallow. Everyone does, in the end. She doesn't come out. You have to carry one of her lanterns in, so she takes you for one of hers. The drowned have them. They won't lend you one.",
		"Five lanterns. She counts, so it must be five.",
		"Still lit, all of them. That's the horrible thing about those lanterns, dear. You never do find out what they run on.",
		[_o(&"arrive", "visit", "settlement:mirefen", 1, "settlement:mirefen", "Find Stilt Row"), _o(&"lanterns", "collect", "fog_lantern", 5, "wilds:mirefen", "Take lanterns from the drowned", {"after": [&"arrive"], "source": {"type": "kill", "target": "family:drowned", "chance": 0.6}})],
		0.6, 1.0, {"items": [gear.call(&"fine", &"chest")]})
	q.call(&"main_05", "main", "She Only Wanted Them Kept", &"mf_elder", &"mirefen", 12, [&"main_04"], "Mother Sallow took in every child the flood left. She never let one of them leave.",
		"There's a drowned school under the fen. Go through it first. You should know who you're killing.\n\nShe was our midwife. When the water came she held on to as many as she could. Then the King gave her that Clapper, and the bell stopped, and nothing she was holding ever had to let go.",
		"Through the school, then out to the still water. Try not to read the names on the pegs.",
		"The lanterns went out all at once, about an hour ago. It's very dark. It's lovely, isn't it? I'd forgotten the stars were up there.",
		[_o(&"school", "dungeon", "dungeon:mirefen:0", 1, "dungeon:mirefen:0", "Go through the drowned school"), _o(&"sallow", "boss", "sallow", 1, "warden:mirefen", "Defeat Mother Sallow", {"after": [&"school"]}), _o(&"clapper", "interact", "clapper_reed", 1, "warden:mirefen", "Take the Reed Clapper", {"after": [&"sallow"]})],
		1.1, 2.5, {"items": [gear.call(&"rare")]})
	q.call(&"main_06", "main", "Where the Sea Went", &"sb_scholar", &"saltbone", 14, [&"main_05"], "Orsolo Venn has a theory about the King. He would like it proved by somebody else.",
		"Two Clappers! Put them down. Not next to each other. Not next to each other!\n\nListen. The old records say the Knell *calls the land back*. Back from what? I have three inscriptions that might say, in three ruins full of people who'd rather I didn't read them. I have bad knees. You see where this is going.",
		"Rub charcoal over the paper, not the paper over the charcoal. I shouldn't have to say it, but the last one did.",
		"Here. 'At each toll the sea goes out.' Yes. 'At each toll it must come in.' Must come in. Oh.\n\nIt isn't a rescue. It's a tide. Every time it rings, all of this drowns, and is remembered, and drowns. He stopped it *with us on the dry side*.\n\nI need to sit down.",
		[_o(&"rubbings", "interact", "knell_inscription", 3, "ruin:saltbone", "Take rubbings from the three inscriptions"), _o(&"sentinels", "kill", "family:sentinel", 3, "ruin:saltbone", "Break the sentinels that watch them")],
		0.6, 1.2, {"items": [gear.call(&"rare", &"off_hand")]})
	q.call(&"main_07", "main", "The Buried Sun", &"sb_elder", &"saltbone", 18, [&"main_06"], "Azhkarat hid the Clapper inside the only thing he trusted: himself.",
		"Venn told me. He told everybody; he can't hold a thing in his mouth. So if you finish this, the bell rings, and one day the water comes back.\n\nMy grandmother was born in the dark after the King's silence. Nothing has aged right since. Nothing has *ended*. I've got men who died in the spring still reporting for duty.\n\nI'd take the water. Go and wake the old sun.",
		"He's under the temple. Dig him out or make him come up. He was vain, before. Try noise.",
		"It set. Did you see it? An actual sunset. Half the watch was crying and the other half wanted to know what it was.",
		[_o(&"temple", "dungeon", "dungeon:saltbone:0", 1, "dungeon:saltbone:0", "Open the sunk temple"), _o(&"azhkarat", "boss", "azhkarat", 1, "warden:saltbone", "Defeat Azhkarat, the Buried Sun", {"after": [&"temple"]}), _o(&"clapper", "interact", "clapper_bone", 1, "warden:saltbone", "Take the Bone Clapper", {"after": [&"azhkarat"]})],
		1.1, 2.5, {"items": [gear.call(&"rare", &"chest")], "talent_point": 1})
	q.call(&"main_08", "main", "Nine Chimneys, Eight Fires", &"hp_elder", &"hoarpeaks", 20, [&"main_07"], "The last fort in the Hoarpeaks is still garrisoned. Nobody has told the garrison it lost.",
		"Nine chimneys, stranger, and we only ever light eight. The ninth's for Jorund. He walked off his wall the night the bell stopped and took forty with him.\n\nThey still hold the pass, dead as nails. They'll let you by if you carry the watchword. It's split between the sergeants. They won't give it up standing.",
		"Three sergeants. You'll know them. They're the ones still dressing the line.",
		"'The wall is where we stand.' That's it? That's all it was? Forty men, and it would've fit on a spoon.",
		[_o(&"fort", "visit", "ruin:hoarpeaks", 1, "ruin:hoarpeaks", "Find the dead garrison"), _o(&"sergeants", "collect", "watchword_piece", 3, "ruin:hoarpeaks", "Take the watchword from the revenant sergeants", {"after": [&"fort"], "source": {"type": "kill", "target": "family:revenant", "chance": 0.4}}), _o(&"speak", "interact", "pass_gate", 1, "road:hoarpeaks", "Speak the watchword at the pass", {"after": [&"sergeants"]})],
		0.6, 1.2, {"items": [gear.call(&"rare", &"legs")]})
	q.call(&"main_09", "main", "Pale-Iron", &"hp_elder", &"hoarpeaks", 24, [&"main_08"], "Jorund has been practising for this fight since before you drowned.",
		"He'll salute you. Salute back. It costs nothing, and he's had nobody to do it with.\n\nAfter that, watch his shoulder and not his sword. He taught half this village. He always leaves the last cut late. He says it's manners.",
		"He's up on the long field. He sweeps the snow off it every morning. Every morning.",
		"We lit the ninth. It smokes something terrible. Nobody's going to fix it.",
		[_o(&"jorund", "boss", "jorund", 1, "warden:hoarpeaks", "Defeat Jorund Pale-Iron"), _o(&"clapper", "interact", "clapper_iron", 1, "warden:hoarpeaks", "Take the Iron Clapper", {"after": [&"jorund"]})],
		1.0, 2.5, {"items": [gear.call(&"storied", &"main_hand")]})
	q.call(&"main_10", "main", "The Furnace Saint", &"cr_elder", &"cinderreach", 27, [&"main_09"], "Vharn kept his people warm. They are still warm.",
		"We call the village Cooling. It's a hope, not a name.\n\nHe was a good priest. When the dark came he opened his church to everyone and lit the fire himself. Then the fire needed feeding. Nobody was made to. That's what I want you to understand when you see it. Nobody was ever made to. They queued.",
		"Through the undercroft. Don't join any queue.",
		"There's frost on my window. First in my life. I stood there like a fool, with my hand on the glass.",
		[_o(&"undercroft", "dungeon", "dungeon:cinderreach:0", 1, "dungeon:cinderreach:0", "Cross the undercroft"), _o(&"vharn", "boss", "vharn", 1, "warden:cinderreach", "Defeat Vharn, the Furnace Saint", {"after": [&"undercroft"]}), _o(&"clapper", "interact", "clapper_slag", 1, "warden:cinderreach", "Take the Slag Clapper", {"after": [&"vharn"]})],
		1.0, 2.5, {"items": [gear.call(&"storied")], "talent_point": 1})
	q.call(&"main_11", "main", "The Interpreter", &"gg_elder", &"glasswild", 28, [&"main_10"], "The crystal has been singing the same note since the bell stopped. One person in Hush can tell you what it says.",
		"Five. You have all five. Don't let them touch, not yet.\n\nThe glass isn't glass. It's the last toll. He stopped the bell in the middle of a note and the rest of it had to go somewhere. Strike the three tall ones and it will remember how to finish. Then the Court will have a door.",
		"Strike, and step back. Things live in there that have grown fond of the pitch.",
		"There. That gap at the end, do you hear it? That's where the door is.\n\nHe'll tell you he did it for us. He did. I've had a long time to think about it, and it's the worst part.",
		[_o(&"tall_glass", "interact", "tall_glass", 3, "wilds:glasswild", "Strike the three tall crystals"), _o(&"hold", "defend", "tall_glass", 1, "ruin:glasswild", "Hold the last one while it sings", {"after": [&"tall_glass"]}), _o(&"door", "visit", "warden:glasswild", 1, "warden:glasswild", "Find the door to the Unrung Court", {"after": [&"hold"]})],
		0.6, 1.5, {"items": [gear.call(&"storied", &"amulet")]})
	q.call(&"main_12", "main", "The Unrung King", &"gg_elder", &"glasswild", 30, [&"main_11"], "Osmerath stopped the bell so that nobody would drown again. Nobody has. Nobody has done anything else, either.",
		"Hang the Clappers where they belong. After that it's only a matter of what you want to hear.\n\nI won't tell you which. I've been translating other people's words for so long that I've mislaid mine.",
		"He's not a monster. I'd find it easier if he were. Take care on the stairs.",
		"You've come back out. People don't, as a rule.",
		[_o(&"osmerath", "boss", "osmerath", 1, "warden:glasswild", "Defeat Osmerath, the Unrung King"),
		_o(&"ring", "interact", "great_knell_ring", 1, "warden:glasswild", "Ring the Great Knell", {"after": [&"osmerath"], "choice": "knell"}),
		_o(&"still", "interact", "great_knell_still", 1, "warden:glasswild", "Lay a hand on it, and let it be still a while longer", {"after": [&"osmerath"], "choice": "knell"})],
		0.8, 5.0, {"items": [{"rarity": &"relic"}], "by_choice": {&"ring": {"items": [{"base": &"knell_splinter", "qty": 5}]}, &"still": {"items": [{"base": &"wardens_tear", "qty": 2}]}}},
		{&"ring": "I heard it in my teeth. The glass has gone quiet for the first time in my life.\n\nThe sea will come, then. Not today. Bells are slow. There's time to bring the washing in, and have the children, and see about that roof. It turns out that's all anyone was asking for: an *until*.",
		&"still": "You didn't ring it.\n\nNo, I'm not angry. He stopped it because he was afraid. You stopped because you wanted to look at it all first. That isn't the same silence. It'll still be there tomorrow. So, I think, will you."})

	# --- The Gloamwood ---
	q.call(&"side_bells_boy", "side", "The Boy Who Rings", &"gw_boy", &"gloamwood", 2, [], "Tobb Linnet keeps the bell-post polished. Somebody has stolen the rope.",
		"It's just a rope. It's just, it's *my* rope. I do the knot. Brigands had it for tying up a goat.\n\nIf you find the goat, the goat's nobody's. I just want the rope.",
		"It's got a blue thread in. I put that in so I'd know it.", "That's it! That's the knot and everything. They've chewed it. Or the goat has. I don't mind.",
		[_o(&"rope", "collect", "bell_rope", 1, "camp:gloamwood", "Recover the bell rope from the brigand camp"), _o(&"brigands", "kill", "family:brigand", 4, "camp:gloamwood", "Discourage the brigands")], 0.3, 1.0, {"items": [gear.call(&"fine", &"hands")]})
	q.call(&"side_lights", "side", "A Light Left On", &"gw_healer", &"gloamwood", 3, [], "Every night a lamp is lit in a ruin where nobody lives.",
		"I've watched it from my window for a year. Dusk, and it's lit. Dawn, and it's out. I've never had the courage. You've already died once. Would you mind?",
		"It's past the tree that looks like a hand. They all look like hands. Sorry.",
		"Moths? A lamp full of moths. Glowing ones.\n\nNo, I'm glad. I'm glad it's nobody. I'd got it into my head that someone was waiting for me to come.",
		[_o(&"find", "visit", "ruin:gloamwood", 1, "ruin:gloamwood", "Find the lit window"), _o(&"lamp", "interact", "moth_lamp", 1, "ruin:gloamwood", "Look inside the lamp", {"after": [&"find"]})], 0.22, 0.6, {"items": [{"base": &"candle_of_quiet", "qty": 1}]})
	q.call(&"side_two_axes", "side", "Two Axes", &"gw_smith", &"gloamwood", 4, [], "The smith's brother went to fell one tree, and the tree objected.",
		"Corin took the good axe. I told him take the bad one, if it goes wrong I'm only out a bad axe. He laughed.\n\nBring me the axe. If he's with it, bring him too.",
		"He'd have gone for the biggest one. He always did.",
		"That's his grip. See, he wrapped it left-handed. ...He's in the bark, is he? Right. Right. Then I'll put it back on the wall, next to the bad one.",
		[_o(&"hollin", "kill", "elite:gloamwood", 1, "wilds:gloamwood", "Find the tree that objected"), _o(&"axe", "interact", "corins_axe", 1, "wilds:gloamwood", "Pull out the axe", {"after": [&"hollin"]})], 0.3, 1.0, {"items": [gear.call(&"rare", &"main_hand")]})
	q.call(&"side_toll", "side", "The Toll Queen", &"gw_vendor", &"gloamwood", 5, [&"side_bells_boy"], "Peg Marrow charges a fee on a road she does not own. She makes a fair case for it.",
		"She takes one coin in five. *One in five.* Kill her, talk to her, I don't care, I want it to stop.\n\nMind you, the road's been very safe since she started.",
		"She sits on a pile of it. You can hear her turn over in bed.", "The road's clear. I suppose I'll have to hire guards now. One in five, they're asking.",
		[_o(&"camp", "visit", "camp:gloamwood", 1, "camp:gloamwood", "Find Peg Marrow's toll"), _o(&"kill_peg", "kill", "rare_peg_marrow", 1, "camp:gloamwood", "Put an end to Peg Marrow", {"after": [&"camp"], "choice": "peg"}), _o(&"pay_peg", "interact", "pegs_ledger", 1, "camp:gloamwood", "Sign her ledger, and make the toll official", {"after": [&"camp"], "choice": "peg"})],
		0.3, 1.0, {"by_choice": {&"kill_peg": {"tolls": 160}, &"pay_peg": {"items": [gear.call(&"rare", &"ring")]}}},
		{&"pay_peg": "You *licensed* her? She's sent me a receipt. It's the best-kept ledger I've ever seen. I hate this. One in eight, she says, for friends."})
	q.call(&"side_wolfsong", "side", "Nobody's Dog", &"gw_stable", &"gloamwood", 6, [], "Greywhistle used to herd sheep. There are no more sheep.",
		"He answered to my father's whistle. Then Father died, and the sheep, and he went up in the hills and made himself a pack.\n\nHe still comes when you whistle. That's what worries me.",
		"Two notes, low then high. Then stand somewhere with your back covered.",
		"He looked *pleased*? ...Aye. Well. He'd have thought it was work.",
		[_o(&"whistle", "interact", "shepherds_post", 1, "wilds:gloamwood", "Whistle at the old shepherd's post"), _o(&"dog", "kill", "rare_greywhistle", 1, "wilds:gloamwood", "Lay Greywhistle to rest", {"after": [&"whistle"]})], 0.32, 1.0, {"items": [gear.call(&"rare", &"feet")]})
	q.call(&"side_names_gw", "side", "Names for the Stones", &"gw_elder", &"gloamwood", 5, [&"main_02"], "The barrow-stones have worn smooth. Someone should learn who is under them before nobody can.",
		"I know eleven of the names. There are fourteen stones. It bothers me at night.\n\nThere'll be something in there with them. A ring, a comb. People always leave a clue, if you knew them.",
		"Fourteen stones. Take your time, they have.",
		"A thimble, a whistle and a child's shoe. Then that's Hanne, old Dorrick, and... and the Linnets' first girl. Tobb doesn't know he had a sister. I'll think about that.",
		[_o(&"tokens", "interact", "barrow_token", 3, "barrow:gloamwood", "Find a token at each nameless grave")], 0.25, 0.8, {"items": [gear.call(&"rare", &"amulet")]})

	# --- Mirefen ---
	q.call(&"side_mire_lizard", "side", "An Egg With Opinions", &"mf_stable", &"mirefen", 8, [], "Skerry has an egg. The egg has started to walk.",
		"It was a regular egg Tuesday. Wednesday it had legs. It won't eat, it just faces the water and leans.\n\nTake it where it wants to go, would you? I think it knows. Keep things off it.",
		"It's leaning that way. Follow the lean.",
		"It ran on the *water*? And it came back for you. Well, it's not mine, then, is it. They choose. My auntie was chosen by a goose.",
		[_o(&"egg", "escort", "strider_egg", 1, "wilds:mirefen", "Carry the egg where it leans"), _o(&"nest", "defend", "strider_nest", 1, "wilds:mirefen", "Guard it while it hatches", {"after": [&"egg"]})], 0.4, 0.8, {"mount": &"mire_strider"})
	q.call(&"side_ferry", "side", "The Last Ferry", &"mf_fisher", &"mirefen", 9, [], "The ferry still runs. The ferryman has not been alive for some time.",
		"He'll take anybody across. Trouble is, he'll take 'em the whole way across. If you follow me.\n\nHe used to stop if you paid him right. Old coin, drowned coin. Not for himself. He gives it to them that can't pay.",
		"Six coins. Any of the drowned'll have one. It's what they were saving it for.",
		"He tipped his hat to me. Forty years I've fished this bend and he never so much as looked up.",
		[_o(&"coins", "collect", "drowned_fare", 6, "wilds:mirefen", "Gather fares from the drowned", {"source": {"type": "kill", "target": "family:drowned", "chance": 0.7}}), _o(&"pay", "interact", "ferry_post", 1, "road:mirefen", "Pay the ferryman", {"after": [&"coins"]})], 0.28, 1.4, {})
	q.call(&"side_gulp", "side", "What Ate the Ferry", &"mf_fisher", &"mirefen", 11, [&"side_ferry"], "There used to be two ferries.",
		"Ate it. Whole thing, rope and all, and a man playing a fiddle.\n\nYou can still hear the fiddle, if it's had a big meal.",
		"Listen for the fiddle.", "The fiddle was all right? Not a scratch on it? Then *who* was playing... no. No, don't tell me. I have to work here.",
		[_o(&"gulp", "kill", "rare_gulp", 1, "wilds:mirefen", "Kill the thing that ate the ferry"), _o(&"fiddle", "interact", "swallowed_fiddle", 1, "wilds:mirefen", "Look through what it left", {"after": [&"gulp"]})], 0.32, 1.2, {"items": [gear.call(&"rare", &"ring")]})
	q.call(&"side_school_pegs", "side", "Attendance", &"mf_healer", &"mirefen", 12, [&"main_04"], "Brother Eddow has the school register. He would like to finish it.",
		"Thirty-one names. I was the thirty-second; I had a cough, and my mother kept me home.\n\nTheir coats are still on the pegs down there. If you bring me the name-tags, I can read them out somewhere dry.",
		"The little ones are on the lower pegs.", "...Pell, Reed, Reed, Sorrel, Tarn. Thirty-one. All present.\n\nThank you. That's the bell, then. Off you go.",
		[_o(&"tags", "collect", "name_tag", 8, "dungeon:mirefen:0", "Gather name-tags in the drowned school")], 0.3, 0.8, {"items": [gear.call(&"rare", &"head")]})
	q.call(&"side_wisp_choice", "side", "The Wrong Lantern", &"mf_elder", &"mirefen", 10, [&"main_04"], "One of the wisps has been leading people *out* of the marsh. The others do not like it.",
		"Three times this month somebody's stumbled in half-dead, saying a light showed them the way. The fishers want it caught and put in a jar for the pier. It'd save lives, I won't lie to you.\n\nI'm only telling you where it is. What you do with the jar is between you and the jar.",
		"It's the one that keeps stopping to check you're still there.", "Either way they'll stop drowning at my door. Thank you, dear.",
		[_o(&"defend_wisp", "defend", "kind_wisp", 1, "wilds:mirefen", "Drive the other wisps off it"), _o(&"jar", "interact", "wisp_jar", 1, "wilds:mirefen", "Put it in the jar", {"after": [&"defend_wisp"], "choice": "wisp"}), _o(&"free", "interact", "wisp_free", 1, "wilds:mirefen", "Break the jar", {"after": [&"defend_wisp"], "choice": "wisp"})],
		0.3, 1.0, {"by_choice": {&"jar": {"items": [gear.call(&"rare", &"off_hand")]}, &"free": {"items": [{"base": &"bell_bronze", "qty": 3}]}}},
		{&"jar": "It's a good bright light. Nobody will miss the pier now.\n\nIt keeps going to the side of the jar that faces the marsh.", &"free": "Broke the jar, did you. Good. They'll shout at me about it. I'll be a bit deaf that day."})
	q.call(&"side_lockmaster", "side", "Still on Shift", &"mf_smith", &"mirefen", 13, [&"side_ferry"], "The lock gates could drain half the fen, if the Lockmaster would let anyone touch them.",
		"He's got the key and he's got the rulebook and he's been dead since my gran's day. 'No passage without a stamped chit.' He drowned in that chair.\n\nI did try with a chit. He said it was the wrong colour.",
		"Don't argue procedure. You'll lose.", "It's draining! Look at it go. There's a whole *road* down there.\n\n...There's people on it. Well, that's tomorrow's problem.",
		[_o(&"lockmaster", "kill", "rare_lockmaster", 1, "ruin:mirefen", "Relieve the Lockmaster"), _o(&"gate", "interact", "lock_gate", 1, "ruin:mirefen", "Open the gate", {"after": [&"lockmaster"]})], 0.34, 1.3, {"items": [gear.call(&"rare", &"chest")]})

	# --- The Saltbone Reach ---
	q.call(&"side_water_debt", "side", "A Debt in Water", &"sb_vendor", &"saltbone", 13, [], "Two families share one well, and one grudge.",
		"The Amaris say the Otts poisoned the well. The Otts say the Amaris did. I say something died in it, but nobody's asking me.\n\nGo down and look. I'll owe you a favour, and here that's better than coin.",
		"Take a lamp. And a stick.", "A scarab? One big dead scarab? Nine years they've not spoken. There's a *wedding* been called off.\n\nI'm going to let them apologise to each other for a bit before I tell them.",
		[_o(&"well", "visit", "ruin:saltbone", 1, "ruin:saltbone", "Climb down the well"), _o(&"scarabs", "kill", "family:scarab", 6, "ruin:saltbone", "Clear what nests there", {"after": [&"well"]}), _o(&"carcass", "interact", "well_carcass", 1, "ruin:saltbone", "Haul out the culprit", {"after": [&"scarabs"]})], 0.28, 1.4, {})
	q.call(&"side_sabbeth", "side", "Two Rivers", &"sb_elder", &"saltbone", 15, [], "A reaver has been challenging the watch, one at a time, and sending them back with their swords polished.",
		"Eleven of my people. She beats them, she cleans their blades, she sends them home with notes. *Notes.* 'Drops left shoulder.' The worst of it is, she's right.\n\nShe wants someone good. I haven't got anyone good.",
		"Any notes yet?", "She left one for you.\n\nIt says, 'At last.'",
		[_o(&"duel", "kill", "rare_sabbeth", 1, "road:saltbone", "Give Sabbeth Two-Rivers her duel")], 0.32, 1.0, {"items": [gear.call(&"rare", &"main_hand")]})
	q.call(&"side_caravan", "side", "Nine Days of Salt", &"sb_stable", &"saltbone", 14, [], "The salt caravan is late, proud, and surrounded.",
		"They'll not send for help. Drovers don't. I'm only mentioning it. Nine wagons, my cousin's on the third, and there's reaver smoke on the road.\n\nI'm only mentioning it.",
		"I'd not want you to think I was asking.", "Eight wagons, and all the people. He says they had it in hand. He's sent you a wheel of cheese.",
		[_o(&"hold", "defend", "salt_caravan", 1, "road:saltbone", "Defend the caravan"), _o(&"walk", "escort", "caravan_guard", 1, "settlement:saltbone", "See the drovers home", {"after": [&"hold"]})], 0.34, 1.8, {"items": [{"base": &"salt_bread", "qty": 8}]})
	q.call(&"side_venn_lie", "side", "Peer Review", &"sb_scholar", &"saltbone", 17, [&"main_06"], "Venn wants a rival's notes destroyed, for the good of scholarship.",
		"Doctor Ambry was a *fraud*. Her camp's out by the great ribs. She died of being wrong. I simply think it would be kinder to her memory if her last notebook were never read.\n\nBurn it. You needn't look inside.",
		"You haven't looked inside, have you?", "It's done? Good. Good. A mercy, really.",
		[_o(&"camp", "visit", "camp:saltbone", 1, "camp:saltbone", "Find Doctor Ambry's camp"), _o(&"burn", "interact", "ambry_burn", 1, "camp:saltbone", "Burn the notebook", {"after": [&"camp"], "choice": "notes"}), _o(&"read", "interact", "ambry_read", 1, "camp:saltbone", "Read it aloud in Ribhold", {"after": [&"camp"], "choice": "notes"})],
		0.28, 1.0, {"by_choice": {&"burn": {"tolls": 350}, &"read": {"items": [gear.call(&"storied", &"ring")]}}},
		{&"read": "Ah. You read it out. In the square.\n\n'The bell does not save; it repeats.' Eleven years before me. Word for word, nearly.\n\n...I did love her, you know. That's not in the notebook either. Take this. It was going to be hers."})
	q.call(&"side_tessarid", "side", "The Patient Lid", &"sb_smith", &"saltbone", 18, [], "There is a tomb that closes behind people. It has started following them.",
		"I sold a man a crowbar Monday. I sold his brother a crowbar Wednesday. I'm a smith, not a fool. I'm not selling the third one a crowbar.\n\nWhat kind of tomb has *legs*?",
		"If it's open, it's not a door.", "So it was a beetle *wearing* a tomb. I've two crowbars here, says somebody found them inside. Do you want them? I don't want them.",
		[_o(&"tessarid", "kill", "rare_tessarid", 1, "barrow:saltbone", "Open the Patient Lid")], 0.32, 1.4, {"items": [gear.call(&"rare", &"hands")]})
	q.call(&"side_oasis", "side", "Green", &"sb_healer", &"saltbone", 16, [&"side_water_debt"], "Yeva has three seeds and a theory.",
		"My mother's mother carried them out in her cheek when the water came. Nobody's had a place worth planting them.\n\nThree shrines with a little shade. You plant, you water, you don't stand there talking to it. I'll do that part.",
		"Not too deep. Up to the first knuckle.", "One took. *One took!* It's this big. It's *green*.\n\nI haven't told the others. I want it to myself for one day.",
		[_o(&"plant", "interact", "seed_bed", 3, "shrine:saltbone", "Plant a seed at three shrines"), _o(&"guard", "defend", "seedling", 1, "shrine:saltbone", "Keep the one that sprouts alive", {"after": [&"plant"]})], 0.3, 1.0, {"items": [gear.call(&"rare", &"amulet")]})

	# --- The Hoarpeaks ---
	q.call(&"side_ninth", "side", "Letters Up the Mountain", &"hp_widow", &"hoarpeaks", 19, [], "Sigga Holt has written to her husband every week since he marched with Jorund.",
		"I know he's dead. I'm not simple. But the post goes up and it doesn't come back, so somebody's *taking* it.\n\nI'd just like to know who's been reading my letters.",
		"He'd be about your height. Less so now, I'd think.",
		"All of them? In order? ...He's written on the backs.\n\nGive me a minute. No, go on out. Shut the door, you're letting the warm go.",
		[_o(&"box", "visit", "ruin:hoarpeaks", 1, "ruin:hoarpeaks", "Follow the letters to the old fort"), _o(&"letters", "interact", "letter_bundle", 1, "ruin:hoarpeaks", "Find where they are kept", {"after": [&"box"]})], 0.28, 0.8, {"items": [gear.call(&"rare", &"ring")]})
	q.call(&"side_half", "side", "The Better Half", &"hp_healer", &"hoarpeaks", 21, [], "Edrik was caught in the ice up to the collarbone. Half of him got out.",
		"He used to sing at the winter table. One side of him still does.\n\nI'd leave him be if it was only the singing. But the other side's got his axe.",
		"Follow the singing. Beware the axe.", "He finished the verse? The last thing he did? Oh, that's like him. He could never leave one hanging.",
		[_o(&"edrik", "kill", "rare_edrik", 1, "wilds:hoarpeaks", "Quiet Edrik Half-Frozen")], 0.3, 1.2, {"items": [gear.call(&"rare", &"head")]})
	q.call(&"side_avalanche", "side", "Please Do Not Shout", &"hp_stable", &"hoarpeaks", 20, [], "Three hikers, one ledge, and a great deal of snow that is listening.",
		"Pilgrims. *Pilgrims*, in this. They've got themselves up on a shelf, and if anyone raises their voice the whole face comes down.\n\nFetch one down. The rest'll follow if one goes first. They're like sheep, only with opinions.",
		"Quietly, mind.", "They're in the taproom, *singing*. Can you credit it. I've had the shutters closed.",
		[_o(&"find", "visit", "camp:hoarpeaks", 1, "camp:hoarpeaks", "Find the stranded pilgrims"), _o(&"down", "escort", "traveller", 1, "settlement:hoarpeaks", "Bring them down to Nine Chimneys", {"after": [&"find"]})], 0.34, 1.2, {"items": [{"base": &"wardens_ration", "qty": 2}]})
	q.call(&"side_whitemaw", "side", "First Pack, Last Wolf", &"hp_smith", &"hoarpeaks", 23, [&"side_avalanche"], "Whitemaw has killed every hunter in three valleys, except the one who feeds her.",
		"I've put a goat out every full moon since I was a girl. She takes it and she leaves us be. That's the arrangement.\n\nThis month she brought the goat back. Laid it at the door. It's on its last legs, the arrangement. So is she. She's not *asking* me to, but she's asking somebody.",
		"She'll be somewhere with a view.", "Big old girl. You put her facing the valley? Good. That was right.",
		[_o(&"tracks", "interact", "returned_goat", 1, "road:hoarpeaks", "Look at what she left"), _o(&"whitemaw", "kill", "rare_whitemaw", 1, "wilds:hoarpeaks", "Give Whitemaw the end she came for", {"after": [&"tracks"]})], 0.32, 1.2, {"items": [gear.call(&"storied", &"feet")]})
	q.call(&"side_deserters", "side", "The Other Forty", &"hp_elder", &"hoarpeaks", 22, [&"main_08"], "Jorund marched with forty. Eighty were ordered to. Somebody has found the rest.",
		"There's a barrow up the east side, with forty packs in it, neatly stacked. No bones. They took off their colours and walked away home, and told their wives the war was over.\n\nI've the roll here. Half this village is on it. Do I read it out, or do I put it on the fire?",
		"I keep reading it. My own grandfather's name is spelled wrong. He'd have liked that.", "It's settled, then.",
		[_o(&"packs", "interact", "stacked_packs", 1, "barrow:hoarpeaks", "See the packs for yourself"), _o(&"tell", "interact", "roll_tell", 1, "settlement:hoarpeaks", "Read the roll at the ninth chimney", {"after": [&"packs"], "choice": "roll"}), _o(&"burn", "interact", "roll_burn", 1, "settlement:hoarpeaks", "Put the roll in the eighth fire", {"after": [&"packs"], "choice": "roll"})],
		0.28, 1.0, {"by_choice": {&"tell": {"items": [gear.call(&"storied", &"hands")]}, &"burn": {"items": [gear.call(&"rare", &"hands"), {"base": &"knell_splinter", "qty": 1}]}}},
		{&"tell": "Nobody shouted. I thought they'd shout. Old Marl just said, 'Well, I'm here, aren't I,' and after a bit everybody laughed. I think we've been wrong about what we were ashamed of.", &"burn": "Good. Let them be lost in the snow with the others. It's a better story, and I'm the only one who has to know that it is one."})
	q.call(&"side_golem_heart", "side", "Cold Storage", &"hp_vendor", &"hoarpeaks", 22, [], "Otho Marl wants an ice golem's heart to keep his fish fresh.",
		"Laugh. Go on. But it never melts, does it? One of those in the cellar and I'm selling summer trout in spring.\n\nThree, in case two are bad.",
		"Keep them away from your chest. I had a lad who didn't.", "Beautiful. Look at the frost on that. You'll never pay for a trout in this town again.",
		[_o(&"hearts", "collect", "golem_heart", 3, "wilds:hoarpeaks", "Cut the hearts from ice golems", {"source": {"type": "kill", "target": "family:ice_golem", "chance": 0.75}})], 0.26, 2.0, {})

	# --- Cinderreach ---
	q.call(&"side_queue", "side", "The Queue", &"cr_deserter", &"cinderreach", 24, [], "There is still a queue outside the Furnace Saint's door. Some of the people in it are alive.",
		"I used to keep it straight. The queue. That was my whole job, keeping it straight.\n\nThere's some at the back that haven't been taken by the heat. You can tell, they blink. Get one to step out and I'll walk them home myself. I owe it that.",
		"Don't pull them. You have to *ask*.", "She keeps trying to stand behind people. At the well, at the door. I've started walking behind her. It seems to help.",
		[_o(&"ask", "interact", "queue_living", 3, "road:cinderreach", "Ask the living to step out of line"), _o(&"home", "escort", "traveller", 1, "settlement:cinderreach", "Walk one of them home", {"after": [&"ask"]})], 0.34, 1.0, {"items": [gear.call(&"rare", &"legs")]})
	q.call(&"side_kettle", "side", "Never Quite Off the Boil", &"cr_vendor", &"cinderreach", 25, [], "A magma brute has been sitting in the old bath-house. It seems to be enjoying itself.",
		"I'll be straight with you, it's the best the water's ever been. But it *hums*. And it's grown. And last night it ate the towels.",
		"If you can do it without cracking the tiles, there's extra in it.", "You cracked the tiles.\n\nNo, no. It's fine. They were old tiles. I'll miss the humming, if I'm honest.",
		[_o(&"kettle", "kill", "rare_kettle", 1, "ruin:cinderreach", "Evict Kettle")], 0.3, 1.8, {"items": [gear.call(&"storied", &"chest")]})
	q.call(&"side_orn", "side", "Commander of Nobody", &"cr_deserter", &"cinderreach", 28, [&"side_queue"], "Marshal Orn is still giving orders. Corporal Wend still has to stop himself from obeying.",
		"He gave me this stripe. Then he gave me an order, and I put my shield down and walked. Every night I hear him call the roll. He gets to my name and he *waits*.\n\nTell him I'm not coming. Tell him loud.",
		"He leaves a gap after 'Wend'. About that long.", "I slept. I slept clean through, and nobody said my name.",
		[_o(&"orn", "kill", "rare_marshal_orn", 1, "camp:cinderreach", "Answer the roll for Corporal Wend"), _o(&"standard", "interact", "legion_standard", 1, "camp:cinderreach", "Break the standard", {"after": [&"orn"]})], 0.34, 1.2, {"items": [gear.call(&"storied", &"head")]})
	q.call(&"side_recipe", "side", "Soup for Forty", &"cr_healer", &"cinderreach", 24, [], "Cindra Moll is making soup out of a volcano.",
		"People here haven't had hot food that wasn't *burnt* food in their lives. There's a moss that grows by the vents. It's the only thing in this land that tastes of anything.\n\nTwelve handfuls. Don't eat it raw. You'll be lovely and warm, and then you won't.",
		"The greener the better. Brown means it's already cooked.", "Try it. Go on.\n\n...More salt? Everyone says more salt. There's a whole *desert* of it, and nobody thought to bring any.",
		[_o(&"moss", "collect", "vent_moss", 12, "wilds:cinderreach", "Gather vent moss")], 0.24, 0.8, {"items": [{"base": &"ember_spirits", "qty": 3}, gear.call(&"rare", &"hands")]})
	q.call(&"side_smith_chain", "side", "The Unbroken Chain", &"cr_smith", &"cinderreach", 26, [], "Barrow-Jack forged the chain on the undercroft door. He would like to check the workmanship.",
		"Best thing I ever made, and I made it to keep people *in*. He told me it was to keep the dark out. I didn't ask which side the lock went on. I knew. A smith knows.\n\nBreak it. And when it breaks, tell me where. I want to know where I went wrong.",
		"Start with the seventh link. I was tired at the seventh link.", "It didn't break? You had to cut the *door*?\n\n...Damn me. It's good work. It's such good work.",
		[_o(&"chain", "interact", "undercroft_chain", 1, "dungeon:cinderreach:0", "Break the chain from inside"), _o(&"hold", "kill", "tier:elite", 2, "dungeon:cinderreach:0", "Deal with what it was holding back", {"after": [&"chain"]})], 0.32, 1.2, {"items": [gear.call(&"storied", &"main_hand")]})
	q.call(&"side_cat", "side", "Not My Cat", &"cr_stable", &"cinderreach", 27, [], "Old Fenwick denies having a cat. Something the size of a bull sleeps on his roof.",
		"It's not my cat. I don't feed it. If I did feed it, it'd be hound meat, and it'd be fussy about it, and I'd be *out*.\n\nEight'd do it. If it was my cat.",
		"It's not asking for you. It asks for everyone.", "Look at that. Ate the lot, and didn't say thank you.\n\nIt's not my cat.",
		[_o(&"meat", "collect", "hound_meat", 8, "wilds:cinderreach", "Bring hound meat for nobody's cat", {"source": {"type": "kill", "target": "family:cinder_hound", "chance": 0.8}}), _o(&"feed", "interact", "fenwicks_roof", 1, "settlement:cinderreach", "Leave it on the roof", {"after": [&"meat"]})], 0.28, 1.0, {"items": [gear.call(&"rare", &"feet")]})

	# --- The Glasswild ---
	q.call(&"side_glass_stag", "side", "Something You Can See Through", &"gg_child", &"glasswild", 28, [], "Wren is seven and has found a stag made of glass. No one believes her. It is standing behind her.",
		"It's shy. It only comes when it's quiet, and you're *loud*. You clank.\n\nIt wants its song back. The shardlings broke it up and each took a bit. If you get the bits I can hum it.",
		"Shh.", "Hmm hmm, *hmm*, hm. There. Did you see? It bowed. It bowed at you and not at me, and I found it.\n\n...You can ride it. But it's still mine.",
		[_o(&"song", "collect", "song_shard", 9, "wilds:glasswild", "Take back the pieces of the song", {"source": {"type": "kill", "target": "family:shardling", "chance": 0.7}}), _o(&"quiet", "defend", "wren", 1, "wilds:glasswild", "Keep the quiet while she hums", {"after": [&"song"]})], 0.36, 1.0, {"mount": &"glass_stag"})
	q.call(&"side_ilvane", "side", "Who Cast No One", &"gg_vendor", &"glasswild", 29, [], "Every mirror knight is somebody's reflection. Ilvane is looking for whose.",
		"He comes to my window. He looks in the glass, and there's nobody in it, and he goes away. Very polite.\n\nYesterday he looked at *me*. I've had all the mirrors turned to the wall, and I'd like someone to stand in front of him who isn't me.",
		"Don't let him see your back. He'd give anything for one.", "He smiled? At the end? ...I think I'll leave one mirror out. Just by the door.",
		[_o(&"ilvane", "kill", "rare_ilvane", 1, "ruin:glasswild", "Stand in front of Ilvane Unmirrored")], 0.3, 1.5, {"items": [gear.call(&"storied", &"ring")]})
	q.call(&"side_chorister", "side", "One Note, Held", &"gg_smith", &"glasswild", 30, [&"side_glass_stag"], "Silence Carrow has not heard herself think in eleven years.",
		"It's a wyrm. It's got the one note. It's *flat*. Eleven years, and I'm the only one in this village with an ear.\n\nI've made hammers out of every metal there is and hit them as hard as I can, and I can't cover it. Please.",
		"Can you hear that? *That.* No? Lucky.", "...\n\nOh.\n\nOh, that's so much *worse*. I can hear my neighbours.",
		[_o(&"chorister", "kill", "rare_chorister", 1, "landmark:glasswild", "End the Chorister's note")], 0.3, 1.5, {"items": [gear.call(&"storied", &"off_hand")]})
	q.call(&"side_before", "side", "The Shore You Woke On", &"gg_healer", &"glasswild", 29, [&"main_11"], "Anneth thinks she has seen your face before. She thinks she has buried it.",
		"I lay out the dead here. The bell's been sending Wakebound for longer than Hush has had a name, and they don't all get as far as you.\n\nThere's a barrow I don't show people. I think you ought to see it before you go up to the Court. You needn't. But I'd want to know.",
		"Third row. I put flowers. I didn't know who to put them *from*.",
		"Yes. Every one of them. The same scar, the same hands.\n\nAnd not one of them got this far. Whatever it's been looking for all this time, I think it finally remembered you right.",
		[_o(&"vault", "visit", "barrow:glasswild", 1, "barrow:glasswild", "Open Anneth's barrow"), _o(&"look", "interact", "own_grave", 1, "barrow:glasswild", "Lift the cloth", {"after": [&"vault"]})], 0.3, 0.5, {"items": [{"rarity": &"relic"}]})
	q.call(&"side_wardens", "side", "Five Empty Chairs", &"gg_elder", &"glasswild", 29, [&"main_10"], "The Court kept a chair for each Warden. Someone should tell the chairs.",
		"They sat with him, the night he decided. I was there. I poured.\n\nHroda asked how long. Sallow asked who would look after the children. Azhkarat didn't ask. Jorund said he'd want it in writing. Vharn wept, and said yes first.\n\nTake something of theirs back to the table. I can't climb the stairs, and it isn't right, them having nowhere to sit.",
		"Mind the second chair. Sallow always complained it rocked.", "Thank you. That was the last thing I had to do, I think. I've been saying that for years, but this time I went and checked.",
		[_o(&"chairs", "interact", "warden_chair", 5, "ruin:glasswild", "Set a keepsake at each Warden's chair"), _o(&"knights", "kill", "family:mirror_knight", 6, "ruin:glasswild", "Clear the hall of its reflections")], 0.34, 1.0, {"items": [gear.call(&"storied", &"chest")]})

	# --- Bounties: {family}, {biome}, {rare} and the rest are filled in by QuestLog.make_bounty ---
	var bounty := func(id: StringName, name: String, level: int, summary: String, offer: String, complete: String, objectives: Array, share: float, tolls: float, items := []) -> void:
		q.call(id, "bounty", name, &"board", &"", level, [], summary, offer, "The notice is still up.", complete, objectives, share, tolls, {"items": items})
	bounty.call(&"bounty_cull", "Cull: {family_name}", 1, "Too many {family_name} in {land}.", "PAID ON PROOF. {family_name}, any number above a few. No need to bring the heads. We have enough heads.", "Counted and paid.",
		[_o(&"cull", "kill", "family:{family}", 12, "wilds:{biome}", "Kill {family_name}")], 0.11, 1.0)
	bounty.call(&"bounty_road", "Keep the Road", 2, "The road through {land} needs an hour's peace.", "One pair of steady hands wanted, to stand on the road and be unpleasant.", "Three carts through, and nobody eaten.",
		[_o(&"road", "kill", "biome:{biome}", 16, "road:{biome}", "Clear the road")], 0.11, 1.1)
	bounty.call(&"bounty_big_one", "The Big One", 3, "There is always a big one.", "It's the big one that's the trouble. The little ones only do what the big one does.", "That was a big one, right enough.",
		[_o(&"elite", "kill", "elite:{biome}", 2, "wilds:{biome}", "Kill the biggest things in {land}")], 0.12, 1.3)
	bounty.call(&"bounty_wanted", "Wanted: {rare_name}", 4, "{rare_name} has been seen again.", "WANTED. {rare_name}. Dead, for preference. Reward is firm, do not ask.", "We'll take the poster down. We'll keep the poster.",
		[_o(&"rare", "kill", "{rare}", 1, "wilds:{biome}", "Hunt down {rare_name}")], 0.14, 2.0, [{"rarity": &"rare"}])
	bounty.call(&"bounty_camp", "Put Out Their Fires", 2, "Somebody has camped where somebody should not.", "There's smoke. It isn't ours.", "No smoke tonight. Good.",
		[_o(&"camp", "visit", "camp:{biome}", 1, "camp:{biome}", "Find the camp"), _o(&"clear", "kill", "biome:{biome}", 7, "camp:{biome}", "Clear it", {"after": [&"camp"]}), _o(&"fire", "interact", "camp_fire", 1, "camp:{biome}", "Put out the fire", {"after": [&"clear"]})], 0.13, 1.2)
	bounty.call(&"bounty_survey", "Surveyor's Errand", 3, "The map of {land} is wrong again.", "The Guild of Surveyors regrets that {land} has moved. Kindly visit the listed features and confirm they are still there.", "Two were where we left them. One was not. We'll send a letter.",
		[_o(&"ruin", "visit", "ruin:{biome}", 1, "ruin:{biome}", "Confirm a ruin"), _o(&"shrine", "visit", "shrine:{biome}", 1, "shrine:{biome}", "Confirm a shrine"), _o(&"barrow", "visit", "barrow:{biome}", 1, "barrow:{biome}", "Confirm a barrow")], 0.12, 1.0)
	bounty.call(&"bounty_supplies", "Things Dropped in a Hurry", 2, "A cart went over, and nobody went back.", "Lost: six crates. Contents: private. Will know if opened.", "Six. And you didn't open them. Or you closed them well.",
		[_o(&"crates", "collect", "lost_crate", 6, "road:{biome}", "Recover the crates")], 0.1, 1.2)
	bounty.call(&"bounty_hides", "Trophies", 2, "A buyer wants trophies, and does not say why.", "Will pay for trophies of {family_name}. Clean ones. Don't ask, and I'll not tell you.", "Lovely. Lovely. Please leave by the other door.",
		[_o(&"trophies", "collect", "trophy", 8, "wilds:{biome}", "Take trophies from {family_name}", {"source": {"type": "kill", "target": "family:{family}", "chance": 0.75}})], 0.12, 1.4)
	bounty.call(&"bounty_escort", "Someone Slow", 4, "Someone needs to be somewhere, and walks like it's a Sunday.", "Seeking company on the road. I am slow, and I talk.", "He talked the whole way, didn't he. He tipped, though.",
		[_o(&"walk", "escort", "traveller", 1, "settlement:{biome}", "See the traveller safely in")], 0.13, 1.2)
	bounty.call(&"bounty_bell", "Polish the Post", 2, "The Waybell in {land} has gone dull.", "Somebody has to keep the small bells clean, or they forget what they are. Bring a cloth.", "You can hear the difference. Well, I can.",
		[_o(&"hold", "defend", "waybell", 1, "waybell:{biome}", "Keep watch while the bell is cleaned")], 0.12, 1.0, [{"base": &"bell_bronze", "qty": 1}])
	bounty.call(&"bounty_dungeon", "Go and See", 6, "Nobody has come out of the place below {land} this week.", "Go in. Look round. Come out. That last part is the job.", "Out again! You'd be surprised how rare that is.",
		[_o(&"dungeon", "dungeon", "dungeon:{biome}:any", 1, "dungeon:{biome}:0", "Clear a dungeon in {land}")], 0.14, 1.5, [{"rarity": &"rare"}])
	bounty.call(&"bounty_duel", "A Matter of Honour", 8, "Someone has been insulted. They would rather somebody else did something about it.", "I have been called a coward. I require a champion, since I'd rather not go.", "Splendid! My courage is beyond question.",
		[_o(&"duel", "kill", "tier:elite", 3, "wilds:{biome}", "Win three honourable fights")], 0.13, 1.6)
	return out
