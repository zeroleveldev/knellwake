class_name BiomePalette
extends RefCounted
## Colours and air of each biome. Index order follows WorldPlan.BIOMES.

const GROUND: Array[Color] = [Color("2f3a20"), Color("2a3328"), Color("7d6846"), Color("8d99a8"), Color("2a2322"), Color("493c66")]
const GROUND_ALT: Array[Color] = [Color("4a4424"), Color("3b3d28"), Color("94805a"), Color("6f8095"), Color("43312b"), Color("675689")]
const ROCK: Array[Color] = [Color("6d6a5e"), Color("4c4f48"), Color("a5835b"), Color("6f7b89"), Color("241f21"), Color("4b3f66")]
const ROAD: Array[Color] = [Color("57492f"), Color("463e2e"), Color("665136"), Color("56565c"), Color("5a4a41"), Color("85789a")]
const FOG: Array[Color] = [Color("64705a"), Color("5d6e66"), Color("b59a72"), Color("93a6ba"), Color("6b3a30"), Color("655291")]
const SKY: Array[Color] = [Color("5e7a86"), Color("4c5d60"), Color("7fa0b0"), Color("6f92b8"), Color("40282b"), Color("3b2f66")]
const SUN: Array[Color] = [Color("ffdfa6"), Color("cfdcc4"), Color("fff0cf"), Color("e8f1ff"), Color("ff9d66"), Color("d6b5ff")]
const FOG_DENSITY: Array[float] = [0.0085, 0.013, 0.005, 0.006, 0.008, 0.0065]


static func blend(table: Array[Color], mix: PackedFloat32Array) -> Color:
	var c := Color(0, 0, 0)
	for b in 6:
		c += table[b] * mix[b]
	c.a = 1.0
	return c
