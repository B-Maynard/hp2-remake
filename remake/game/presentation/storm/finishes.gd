extends RefCounted

const MAPS := {
	"wall": preload("wall.png"), "slate": preload("slate.png"),
	"brick": preload("brick.png"), "tile": preload("tile.png"),
	"grain": preload("grain.png"), "turf": preload("turf.png"),
	"oak": preload("oak.png"), "bark": preload("bark.png"),
}

# Map, repeat distance in metres, contrast, relief in metres, moss coverage.
const RECIPES := {
	"wall": ["wall", 3.7, .94, .028, .57],
	"slate": ["slate", 2.7, .91, .022, .36],
	"brick": ["brick", 1.86, 1.0, .016, .22],
	"tile": ["tile", 1.95, .86, .023, .18],
	"stone": ["grain", 1.8, .63, .009, .31],
	"dirt": ["grain", 2.6, .76, .014, .32],
	"turf": ["turf", 2.45, .74, .012, .39],
	"oak": ["oak", 1.1, .86, .008, 0.0],
	"bark": ["bark", 3.9, 1.12, .057, .69],
	"fabric": ["turf", .65, .44, .003, 0.0],
	"metal": ["grain", 1.12, .36, .003, 0.0],
	"water": ["grain", 2.9, .44, .038, 0.0],
	"fields": ["turf", 24., .56, .2, .56],
}


static func apply(mat: ShaderMaterial, kind: String, overlay := false) -> void:
	var recipe: Array = RECIPES[kind]
	mat.set_shader_parameter("surface_map", MAPS[recipe[0]])
	mat.set_shader_parameter("courses", 1.0 / recipe[1])
	mat.set_shader_parameter("contrast", recipe[2] * (.51 if overlay else 1.0))
	mat.set_shader_parameter("weather", recipe[4] * (.55 if overlay else 1.0))
	mat.set_shader_parameter("relief" if overlay else "depth", recipe[3] * (.58 if overlay else 1.0))


static func surface(kind: String, colour: Color, rough := .87, metal := 0., anchored := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("surface.gdshader")
	apply(mat, kind)
	mat.set_shader_parameter("colour", colour)
	mat.set_shader_parameter("rough", rough)
	mat.set_shader_parameter("metal", metal)
	mat.set_shader_parameter("anchored", anchored)
	mat.set_shader_parameter("water", kind == "water")
	return mat


# Restrict overlays to sets and props. Cast, comparison and portrait materials
# all share the archive shader and keep their original shading.
static func set_finish(key: String, label: String) -> String:
	match key:
		"Ford", "Wreck", "Boeing747", "LampWall", "LampEntrance", "HogFrontTorch", "tablelamp", "CandlesWallSingleCandle":
			return "metal"
		"Willow":
			return "bark"
		"FlyingFordCutScene":
			return "fields"
		"harrybed", "BooksLargeGroup1", "BooksFourStacked", "BooksBookRow1":
			return "fabric"
		"BooksFlourishStand", "ChairsTeacher", "TableTrestle", "Dresser", "TrunkHogwarts1":
			return "oak"
		"Adv1Willow", "PrivetDr":
			for token in ["grass", "vine", "ivy", "tree"]:
				if token in label:
					return "turf"
			for token in ["wood", "door", "shutter", "clapboard", "shelf", "wdwall", "banister", "railing", "casing"]:
				if token in label:
					return "oak"
			if "window" in label or "iron" in label:
				return "metal"
			if "dirt" in label or "street" in label:
				return "dirt"
			if "bedroom" in label or "harrymovie" in label:
				return "fabric"
			# Existing brick and shingle bonds already define joint spacing.
			return "stone"
	return ""
