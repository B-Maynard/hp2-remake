extends "director.gd"

const MODELS := [
	"PrivetDr",
	"Harry",
	"Dobby",
	"owlbarn",
	"Ford",
	"Fred",
	"George",
	"Ron",
	"Draco",
	"Lucius",
	"Lockhart",
	"Ginny",
	"Handoff",
	"Extra0",
	"Extra1",
	"Extra2",
	"Extra3",
	"Extra4",
	"Extra5",
	"BooksFourStacked"
]
var street: Node3D
var hero: Node3D
var elf: Node3D
var owl: Node3D
var sister: Node3D
var celebrity: Node3D
var father: Node3D
var rival: Node3D
var friend: Node3D
var handoff: Node3D
var audience: Array[Node3D] = []
var scene_index: int
var flash: OmniLight3D
var accent_played := false


func setup(world: Node3D, lens: Camera3D) -> bool:
	if not install(world, lens, MODELS):
		return false
	street = art.place(self, "PrivetDr", Vector3.ZERO)
	preload("res://presentation/storm/scenery.gd").new().street(street)
	hero = art.place(self, "Harry", pc(-892, 701, 192))
	elf = art.place(self, "Dobby", pc(-959, 625, 222), 0, .87)
	owl = art.place(self, "owlbarn", Vector3.ZERO)
	car = saloon(self, true)
	sister = art.place(self, "Ginny", pc(6044, 547, 16))
	celebrity = art.place(self, "Lockhart", pc(6082, 699, 16), 180)
	rival = art.place(self, "Draco", pc(5857, 584, 16))
	father = art.place(self, "Lucius", pc(5859, 683, 16))
	handoff = art.place(self, "Handoff", pc(5840, 648, 16))
	friend = art.place(self, "Ron", pc(6070, 158, 0), 180)
	for mark in [
		[5984, 768, 16],
		[6173, 552, 16],
		[5936, 751, 16],
		[6014, 741, 16],
		[6048, 752, 16],
		[6165, 613, 16],
		[6330, 575, 208],
		[5738, 728, 208],
		[6129, 938, 208],
		[6049, 938, 208],
		[6324, 682, 208],
		[5740, 622, 208],
		[5952, 146, 0],
		[6324, 202, 0],
		[5958, 182, 0],
		[6272, 205, 0]
	]:
		var kid := art.place(
			self, "Extra" + str(audience.size() % 6), pc(mark[0], mark[1], mark[2]), 0, .95
		)
		face(kid, pc(6080, 675 if mark[2] else 160, 16))
		audience.append(kid)
	art.place(self, "BooksFourStacked", pc(6086, 795, 74), 0, .67)
	light(self, pc(-926, 746, 282), Color("ffbf79"), 3., 4.4)
	light(self, pc(-934, 613, 292), Color("ffddb0"), 2., 4.)
	light(self, pc(-1064, 697, 328), Color("abcaff"), 4., 6.)
	light(self, pc(6017, 667, 152), Color("ffe0b0"), 3.3, 8.)
	light(self, pc(5890, 582, 146), Color("ffc187"), 4., 5.)
	light(self, pc(6049, 120, 147), Color("ffce87"), 6., 7.)
	for pos in [pc(5812, 185, 150), pc(6268, 184, 141), pc(-1220, 732, 312), pc(-1260, 1025, 204)]:
		light(self, pos, Color("fdb268"), 14., 9.)
	for y in [572, 1466, 2340]:
		light(self, pc(117, y, 258), Color("fcb979"), 55., 16.)
	light(self, pc(-922, 674, 334), Color("ffe6bf"), 1.8, 3.7).shadow_enabled = true
	for spot in [pc(5816, 728, 156), pc(5816, 633, 156), pc(6231, 755, 147), pc(5920, 773, 144)]:
		light(self, spot, Color("ffa657"), 4., 5.)
	flash = light(self, pc(5984, 673, 118), Color.WHITE, 0., 7.)
	camera.far = 245.
	return true


func begin():
	scene_index = cue if voiced else [0, 1, 5, 6][cue]
	var i := scene_index
	accent_played = false
	match i:
		0:
			LocalAudio.effect("owl_hoot01")
		5:
			LocalAudio.effect("anglia_incoming")
		7:
			LocalAudio.set_ambience("amb_crowd_loop1")
		9:
			LocalAudio.effect("bookstore_crowd_ahh")
		12:
			LocalAudio.effect("bookstore_crowd_applause")
		18:
			LocalAudio.set_ambience("amb_outside_nightwind1")
	hero.visible = i != 0 and i != 6
	owl.visible = i == 0
	elf.visible = i in [2, 3, 4]
	car.visible = i in [5, 6]
	car.get_node("Harry").visible = i == 6
	lighting.sky.sky_material.set_shader_parameter("airborne", i == 6)
	celebrity.visible = i >= 7 and i <= 12
	sister.visible = i >= 7 and i <= 15
	rival.visible = i >= 13 and i <= 17
	father.visible = i == 15
	handoff.visible = i in [16, 17]
	friend.visible = i >= 18
	for k in audience.size():
		audience[k].visible = i >= 7 and (k >= 12 or i <= 12 or k >= 6)
	var indoors := i in [1, 2, 3, 4] or (i >= 8 and i <= 17)
	lighting.ambient_light_color = Color("fff3e3") if indoors else Color("c3cfff")
	lighting.ambient_light_energy = .43 if indoors else .51
	lighting.tonemap_exposure = .72 if i == 1 else (.86 if indoors else 1.03)
	lighting.fog_density = .005 if indoors else .016
	flash.light_energy = 0.


func frame(u: float, t: float):
	var i := scene_index
	var seconds := player.beat_elapsed
	if voiced:
		if i in [6, 17]:
			fade.color.a = smoothstep(.9, 1., u)
		elif i in [7, 18]:
			fade.color.a = 1. - smoothstep(0., .08, u)
	match i:
		0:
			var path := pc(-1305, 2712, 498).bezier_interpolate(
				pc(-1350, 2035, 341), pc(-1221, 1370, 323), pc(-1290, 501, 284), u
			)
			owl.position = path
			face(owl, pc(-1290, -881, 200))
			owl.rotation.z = .23 * sin(u * TAU)
			art.pose(owl, "fly", seconds, true)
			var eye := path + pc(-151, 160, 49)
			if u < .78:
				shot(eye, path + Vector3.UP * .89, 46)
			else:
				shot(
					pc(-1709, 421, 564).lerp(pc(-1306, 570, 378), smoothstep(.78, 1., u)),
					pc(-960, 700, 263),
					48
				)
		1, 2, 3, 4:
			marker(hero, -882, 711, 192)
			face(hero, elf.position)
			face(elf, hero.position)
			if i == 1:
				shot(pc(-921, 638, 271).lerp(pc(-911, 655, 265), t), pc(-881, 709, 255), 47)
			elif i == 2:
				if u >= .12 and not accent_played:
					LocalAudio.effect("dobby_appears")
					accent_played = true
				elf.visible = u >= .12
				if u < .4:
					art.pose(elf, "appear", inverse_lerp(.12, .4, u))
				else:
					art.pose(elf, "introduce", inverse_lerp(.4, 1., u))
				shot(pc(-805, 620, 274).lerp(pc(-815, 616, 264), t), pc(-924, 675, 244), 53)
			else:
				if i == 4 and u > .81:
					if not accent_played:
						LocalAudio.effect("dobby_disappears")
					accent_played = true
					art.pose(elf, "dissapear", inverse_lerp(.81, 1., u))
				else:
					art.pose(elf, "shakeheadnoloop" if i == 3 else "talk3", seconds, true)
				var lift := smoothstep(.81, 1., u) if i == 4 else 0.
				var eye := pc(-890, 651, 273).lerp(pc(-893, 648, 263), t)
				shot(eye, pc(-956, 627, 264 + 25 * lift), 43 + 9 * lift)
		5, 6:
			marker(hero, -986, 703, 192)
			face(hero, pc(-1105, 702, 278))
			car.position = (
				pc(-1357, 147, 486).lerp(pc(-1105, 702, 278), t)
				if i == 5
				else pc(-1105, 702, 278).bezier_interpolate(
					pc(-1408, 211, 602), pc(190, -90, 1862), pc(1163, 664, 2784), u
				)
			)
			car.rotation.y = 1.54 if i == 5 else 1.54 - 1.63 * t
			art.pose(car, "flying", clock, true)
			if i == 5:
				shot(
					pc(-1736, 320, 533).lerp(pc(-1393, 532, 365), t),
					car.position.lerp(hero.position + Vector3.UP * 1.3, .15 + .14 * t),
					51
				)
			else:
				shot(car.position + pc(-240, 258, 65).lerp(pc(271, 291, 12), smoothstep(.19, .8, u)), car.position, 41)
		7:
			marker(hero, 6040, 630, 16)
			marker(sister, 6044, 547, 16)
			face(hero, celebrity.position)
			face(sister, celebrity.position)
			if u < .55:
				shot(
					pc(6665, -241, 278).lerp(pc(6090, -82, 118), smoothstep(0., .55, u)),
					pc(6038, 236, 111),
					54
				)
			else:
				shot(pc(6005, 489, 117).lerp(pc(5967, 549, 99), t), pc(6073, 659, 80), 48)
		8, 9, 10, 11, 12:
			marker(hero, 6064, 660, 16)
			marker(sister, 5840, 648, 16)
			face(sister, hero.position)
			marker(celebrity, 6082, 699, 16)
			face(celebrity, hero.position if i == 8 else pc(5950, 665, 16))
			face(hero, celebrity.position if i == 8 else pc(5950, 656, 16))
			art.pose(
				celebrity,
				"talk_bothhands" if i == 8 else ("wave" if i == 9 else "talk_rhand"),
				seconds,
				true
			)
			if i == 9:
				flash.light_energy = 21. * exp(-abs(u - .39) * 48)
			if i == 8:
				shot(pc(6015, 660, 99), pc(6082, 699, 97), 36)
			elif i == 10:
				shot(pc(5912, 764, 189).lerp(pc(5924, 553, 161), t), pc(6080, 678, 82), 45)
			elif i == 12:
				shot(pc(5897, 620, 91), pc(5840, 648, 81), 36)
			else:
				# Leave headroom for the wave above the letterbox.
				var aim := pc(6066, 668, 94 if i == 9 else 88)
				shot(pc(5968, 673, 104).lerp(pc(5974, 673, 97), t), aim, 50 if i == 9 else 43)
		13, 14, 15, 16, 17:
			marker(hero, 5924, 559, 16)
			hero.visible = i < 16
			marker(sister, 5840, 648, 16)
			face(sister, rival.position)
			face(hero, rival.position if i < 16 else handoff.position)
			face(rival, hero.position if i == 13 else sister.position)
			face(father, hero.position)
			face(handoff, rival.position)
			if i == 14:
				art.pose(sister, "talk_angry", u)
				shot(pc(5877, 595, 88), pc(5844, 647, 82), 39)
			elif i < 16:
				art.pose(rival, "talk_rhand" if i == 13 else "talk_lhand", u)
				shot(pc(5907, 608, 90), pc(5857, 584, 89), 40)
			else:
				if i == 17:
					art.pose(handoff, "givebook", u)
				elif u < .31:
					art.pose(handoff, "bendtotalk", u / .31)
				else:
					art.pose(handoff, "talk_parents", seconds, true)
				shot(pc(5938, 614, 110).lerp(pc(5930, 612, 105), t), pc(5849, 647, 83), 46)
		_:
			marker(hero, 6017, 158, 0)
			face(hero, friend.position)
			face(friend, hero.position)
			if i in [18, 20]:
				art.pose(friend, "talk_flustered" if i == 18 else "talk_remember", u)
			if i == 18 and u < .43:
				shot(pc(6037, -130, 193).lerp(pc(5989, 65, 78), t * 2), pc(6044, 158, 55), 44)
			elif i % 2 == 0:
				shot(pc(6015, 101, 75), pc(6068, 158, 69), 37)
			else:
				art.pose(hero, "talk_question" if i == 19 else "talk_remember", u)
				shot(pc(6072, 104, 72), pc(6017, 158, 69), 38)
