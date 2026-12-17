extends RefCounted
## People of the six settlements. role: elder | giver | vendor | smith | healer (also respec) | stablemaster. Every settlement has all of them.
## greetings: said when there is nothing to offer. Biome GREETINGS are for unnamed villagers.
const SETTLEMENTS := {
	&"gloamwood": {"name": "Underbough", "text": "Sixty roofs under one tree."}, &"mirefen": {"name": "Stilt Row", "text": "A street that has never touched the ground."},
	&"saltbone": {"name": "Ribhold", "text": "A town inside something that died there."}, &"hoarpeaks": {"name": "Nine Chimneys", "text": "Eight of them smoke."},
	&"cinderreach": {"name": "Cooling", "text": "It is a hope, not a name."}, &"glasswild": {"name": "Hush", "text": "Please."},
}
const GREETINGS := {
	&"gloamwood": ["Mind the roots. They mind you.", "You smell of the sea. There isn't one.", "Shut the gate. Doesn't matter which gate.", "Lovely evening. It's always evening."],
	&"mirefen": ["Don't wave back at the lanterns.", "Third board's loose. They're all the third board.", "Dry feet? Show-off.", "My neighbour's drowned twice. Lovely man."],
	&"saltbone": ["Water first. Then talk.", "We don't dig after dark. It digs back.", "That's a rib you're leaning on.", "Salt's free. Everything else isn't."],
	&"hoarpeaks": ["In or out. Pick one, the door's open.", "You'll be wanting soup.", "If you see soldiers, don't salute. They'll want orders.", "It's not cold. This is just fresh."],
	&"cinderreach": ["Sit in the shade. No, the *other* shade.", "We say 'cool travels' here.", "Don't bless me. It's had bad results.", "Ash again tomorrow. Ash, clearing to ash."],
	&"glasswild": ["Softly.", "You have a nice walk. Very quiet heels.", "We all hum a little. You'll start.", "That's not an echo. Don't answer it."],
}
const ALL := {
	&"gw_elder": {"id": &"gw_elder", "name": "Maren Oake", "role": &"elder", "biome": &"gloamwood", "race": &"human", "greetings": ["Still dry, then?", "I'm counting the chickens. One of them's new."]},
	&"gw_boy": {"id": &"gw_boy", "name": "Tobb Linnet", "role": &"giver", "biome": &"gloamwood", "race": &"human", "greetings": ["I can ring it eleven times before my arms stop.", "Did it hurt? Dying. Is that rude?"]},
	&"gw_vendor": {"id": &"gw_vendor", "name": "Ansa Crumb", "role": &"vendor", "biome": &"gloamwood", "race": &"fenn", "greetings": ["Everything's priced. Don't touch what isn't.", "No refunds. No returns. Present company excepted."]},
	&"gw_smith": {"id": &"gw_smith", "name": "Dorrick Vane", "role": &"smith", "biome": &"gloamwood", "race": &"dwarf", "greetings": ["If it's bent I can fix it. If it's broken I can sell you another.", "Hold that. No, by the cold end."]},
	&"gw_healer": {"id": &"gw_healer", "name": "Sister Pell", "role": &"healer", "biome": &"gloamwood", "race": &"elf", "greetings": ["Where does it hurt? All right, where doesn't it?", "I can help you forget how you fight. Some people pay extra for that."]},
	&"gw_stable": {"id": &"gw_stable", "name": "Hob Farrow", "role": &"stablemaster", "biome": &"gloamwood", "race": &"human", "greetings": ["They're better than people. Cheaper, too.", "Elk bites. Mare kicks. I'd ask the mare."]},
	&"mf_elder": {"id": &"mf_elder", "name": "Grandmother Ninefold", "role": &"elder", "biome": &"mirefen", "race": &"fenn", "greetings": ["Sit, dear. Not there. He's sitting there.", "I was old when this was a hill."]},
	&"mf_fisher": {"id": &"mf_fisher", "name": "Jossel Reed", "role": &"giver", "biome": &"mirefen", "race": &"human", "greetings": ["Caught a boot this morning. Foot's doing well.", "Shh. They're nearly biting. I hope it's the fish."]},
	&"mf_vendor": {"id": &"mf_vendor", "name": "Pike", "role": &"vendor", "biome": &"mirefen", "race": &"fenn", "greetings": ["Found it all myself. Don't ask where, it's still damp.", "Two for the price of two."]},
	&"mf_smith": {"id": &"mf_smith", "name": "Ulla Tarn", "role": &"smith", "biome": &"mirefen", "race": &"dwarf", "greetings": ["Rust. It's all rust. I'm basically a gardener.", "Give it here before it dissolves."]},
	&"mf_healer": {"id": &"mf_healer", "name": "Brother Eddow", "role": &"healer", "biome": &"mirefen", "race": &"human", "greetings": ["Breathe in. Out. You'd be amazed who can't.", "The leeches are optional. They'd like me to say that."]},
	&"mf_stable": {"id": &"mf_stable", "name": "Skerry", "role": &"stablemaster", "biome": &"mirefen", "race": &"fenn", "greetings": ["It'll carry you. Whether it'll bring you back is up to it.", "Don't look it in the side eye. It's *all* side eye."]},
	&"sb_elder": {"id": &"sb_elder", "name": "Captain Izeth", "role": &"elder", "biome": &"saltbone", "race": &"ashkin", "greetings": ["State your business. Or just sit, it's hot.", "Forty on the watch. Thirty-one breathing."]},
	&"sb_scholar": {"id": &"sb_scholar", "name": "Orsolo Venn", "role": &"giver", "biome": &"saltbone", "race": &"elf", "greetings": ["Don't move! You're standing on the fourth dynasty.", "I had a thought. It's gone. Was it you?"]},
	&"sb_vendor": {"id": &"sb_vendor", "name": "Dama Quill", "role": &"vendor", "biome": &"saltbone", "race": &"human", "greetings": ["Everything I sell was buried once. Some of it twice.", "You pay in coin, I pay in silence. Good bargain."]},
	&"sb_smith": {"id": &"sb_smith", "name": "Hask", "role": &"smith", "biome": &"saltbone", "race": &"stoneborn", "greetings": ["Hot metal. Good. Cold metal. Also good.", "You hit it. Then you hit it less."]},
	&"sb_healer": {"id": &"sb_healer", "name": "Yeva Salt", "role": &"healer", "biome": &"saltbone", "race": &"human", "greetings": ["Drink this. Now drink it again.", "The sun did that. I can tell, because the sun did this to me."]},
	&"sb_stable": {"id": &"sb_stable", "name": "Little Oman", "role": &"stablemaster", "biome": &"saltbone", "race": &"stoneborn", "greetings": ["I'm not little. It's a family thing.", "Nothing here likes sand. Not even the sand animals."]},
	&"hp_elder": {"id": &"hp_elder", "name": "Reeve Halvard Stane", "role": &"elder", "biome": &"hoarpeaks", "race": &"dwarf", "greetings": ["Boots off. I'm the law here, and the law says boots.", "Eight fires. I checked. I always check."]},
	&"hp_widow": {"id": &"hp_widow", "name": "Sigga Holt", "role": &"giver", "biome": &"hoarpeaks", "race": &"human", "greetings": ["The post's late. The post is always late.", "There's bread. There's always bread."]},
	&"hp_vendor": {"id": &"hp_vendor", "name": "Otho Marl", "role": &"vendor", "biome": &"hoarpeaks", "race": &"human", "greetings": ["Trout? Trout. Think about trout.", "Furs, blades, trout. I diversified."]},
	&"hp_smith": {"id": &"hp_smith", "name": "Grunna Deep-Door", "role": &"smith", "biome": &"hoarpeaks", "race": &"dwarf", "greetings": ["Close the door. This heat's *mine*.", "My grandmother's anvil. My grandmother's hammer. My elbow, worse luck."]},
	&"hp_healer": {"id": &"hp_healer", "name": "Father Wick", "role": &"healer", "biome": &"hoarpeaks", "race": &"human", "greetings": ["Ten toes? Count again.", "The cold keeps them well. That's the trouble with it."]},
	&"hp_stable": {"id": &"hp_stable", "name": "Tam Lowe", "role": &"stablemaster", "biome": &"hoarpeaks", "race": &"fenn", "greetings": ["The ram looked at you. That's as good as it gets.", "Don't lean back on the slopes. Or forward."]},
	&"cr_elder": {"id": &"cr_elder", "name": "Ioven Sark", "role": &"elder", "biome": &"cinderreach", "race": &"ashkin", "greetings": ["Cool travels. Cooler than these, anyway.", "I was baptised in that fire. We all were. It's why we moved."]},
	&"cr_deserter": {"id": &"cr_deserter", "name": "Corporal Wend", "role": &"giver", "biome": &"cinderreach", "race": &"human", "greetings": ["At ease. I mean, if you want. I'm not your corporal.", "I stand here because nobody told me to."]},
	&"cr_vendor": {"id": &"cr_vendor", "name": "Nettie Slake", "role": &"vendor", "biome": &"cinderreach", "race": &"ashkin", "greetings": ["Slightly singed, slightly cheaper.", "Baths are a coin. Towels are two. There are no towels."]},
	&"cr_smith": {"id": &"cr_smith", "name": "Barrow-Jack", "role": &"smith", "biome": &"cinderreach", "race": &"dwarf", "greetings": ["Never run out of heat here. Run out of everything else.", "Ask me for a sword. Don't ask me for a lock."]},
	&"cr_healer": {"id": &"cr_healer", "name": "Cindra Moll", "role": &"healer", "biome": &"cinderreach", "race": &"stoneborn", "greetings": ["Burns, is it? It's always burns. I'd love a nice sprain.", "Sit. Eat. Then bleed, if you must."]},
	&"cr_stable": {"id": &"cr_stable", "name": "Old Fenwick", "role": &"stablemaster", "biome": &"cinderreach", "race": &"human", "greetings": ["It's not my cat.", "Nothing for sale. The roof's private."]},
	&"gg_elder": {"id": &"gg_elder", "name": "The Interpreter", "role": &"elder", "biome": &"glasswild", "race": &"elf", "greetings": ["It says hello. Roughly.", "I had a name. It doesn't translate."]},
	&"gg_child": {"id": &"gg_child", "name": "Wren", "role": &"giver", "biome": &"glasswild", "race": &"human", "greetings": ["I can be quiet for a whole hour. Watch.", "Your boots are shouting."]},
	&"gg_vendor": {"id": &"gg_vendor", "name": "Mister Evenly", "role": &"vendor", "biome": &"glasswild", "race": &"ashkin", "greetings": ["Browse *gently*.", "Everything is fragile. You, too, I'd imagine."]},
	&"gg_smith": {"id": &"gg_smith", "name": "Silence Carrow", "role": &"smith", "biome": &"glasswild", "race": &"dwarf", "greetings": ["My mother named me. She was an optimist.", "I work at noon. Everyone's given up on quiet by noon."]},
	&"gg_healer": {"id": &"gg_healer", "name": "Anneth", "role": &"healer", "biome": &"glasswild", "race": &"elf", "greetings": ["Have we... no. No, never mind.", "You heal quickly. You always... people like you always do."]},
	&"gg_stable": {"id": &"gg_stable", "name": "Pollard", "role": &"stablemaster", "biome": &"glasswild", "race": &"stoneborn", "greetings": ["Felt on the hooves. It's the rule.", "They go see-through if they stay too long. The horses. Mostly the horses."]},
}


static func in_settlement(biome: StringName, role := &"") -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ALL:
		if ALL[id].biome == biome and (role == &"" or ALL[id].role == role):
			out.append(id)
	return out
