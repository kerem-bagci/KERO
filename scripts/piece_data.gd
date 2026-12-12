class_name PieceData
extends RefCounted

## Defines the 7 classic Tetris tetromino families, their rotations,
## vibrant colors, and helper constructors.

var cells: Array[Vector2i] = []
var color: Color = Color.WHITE
var size: Vector2i = Vector2i.ONE
var family_name: String = ""


const BLOCK_COLORS: Array[Color] = [
	Color("#22D3EE"), # Cyan
	Color("#FACC15"), # Gold
	Color("#C084FC"), # Purple
	Color("#4ADE80"), # Emerald
	Color("#FB7185"), # Rose
	Color("#60A5FA"), # Blue
	Color("#FB923C"), # Orange
	Color("#F472B6"), # Pink
	Color("#2DD4BF"), # Teal
	Color("#A3E635"), # Lime
]

static var _last_color_by_family: Dictionary = {}


const TETROMINO_FAMILIES: Array[Dictionary] = [
	{
		"name": "I",
		"weight": 10,
		"rotations": [
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)],
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)],
		],
	},
	{
		"name": "O",
		"weight": 10,
		"rotations": [
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
		],
	},
	{
		"name": "T",
		"weight": 10,
		"rotations": [
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)],
			[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)],
			[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)],
		],
	},
	{
		"name": "S",
		"weight": 10,
		"rotations": [
			[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)],
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)],
		],
	},
	{
		"name": "Z",
		"weight": 10,
		"rotations": [
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
			[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)],
		],
	},
	{
		"name": "J",
		"weight": 10,
		"rotations": [
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 2)],
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)],
			[Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2)],
		],
	},
	{
		"name": "L",
		"weight": 10,
		"rotations": [
			[Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)],
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1)],
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2)],
		],
	},
	{
		"name": "1x1",
		"weight": 2,
		"rotations": [
			[Vector2i(0, 0)],
		],
	},
	{
		"name": "2x1",
		"weight": 9,
		"rotations": [
			[Vector2i(0, 0), Vector2i(1, 0)],
			[Vector2i(0, 0), Vector2i(0, 1)],
		],
	},
	{
		"name": "3x1",
		"weight": 9,
		"rotations": [
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)],
		],
	},
	{
		"name": "5x1",
		"weight": 6,
		"rotations": [
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)],
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)],
		],
	},
	{
		"name": "3x2",
		"weight": 4,
		"rotations": [
			[
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
				Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
			],
			[
				Vector2i(0, 0), Vector2i(1, 0),
				Vector2i(0, 1), Vector2i(1, 1),
				Vector2i(0, 2), Vector2i(1, 2),
			],
		],
	},
	{
		"name": "3x3",
		"weight": 3,
		"rotations": [
			[
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
				Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
				Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2),
			],
		],
	},
]


static func _pick_weighted_family(rng: RandomNumberGenerator) -> Dictionary:
	var total_weight := 0
	for fam: Dictionary in TETROMINO_FAMILIES:
		total_weight += int(fam["weight"])

	var roll := rng.randi_range(0, total_weight - 1)
	var acc := 0
	for fam: Dictionary in TETROMINO_FAMILIES:
		acc += int(fam["weight"])
		if roll < acc:
			return fam
	return TETROMINO_FAMILIES[0]


static func create_random(
	rng: RandomNumberGenerator,
	excluded_colors: Array[Color] = []
) -> PieceData:
	# Weighted sampling across tetrominoes and extra block shapes, then random rotation.
	var family := _pick_weighted_family(rng)
	var rotations: Array = family["rotations"]
	var raw_cells: Array = rotations[rng.randi_range(0, rotations.size() - 1)]

	var piece := PieceData.new()
	piece.family_name = family["name"]
	piece.color = _pick_distinct_color(rng, piece.family_name, excluded_colors)

	var max_x := 0
	var max_y := 0
	for c: Vector2i in raw_cells:
		piece.cells.append(c)
		max_x = maxi(max_x, c.x)
		max_y = maxi(max_y, c.y)

	piece.size = Vector2i(max_x + 1, max_y + 1)
	return piece


static func _pick_distinct_color(
	rng: RandomNumberGenerator,
	family: String,
	excluded_colors: Array[Color]
) -> Color:
	var last_col: Color = _last_color_by_family.get(family, Color.TRANSPARENT)
	var candidates: Array[Color] = []
	for col: Color in BLOCK_COLORS:
		if col == last_col or excluded_colors.has(col):
			continue
		candidates.append(col)

	if candidates.is_empty():
		for col: Color in BLOCK_COLORS:
			if not excluded_colors.has(col):
				candidates.append(col)
	if candidates.is_empty():
		candidates = BLOCK_COLORS.duplicate()

	var picked: Color = candidates[rng.randi_range(0, candidates.size() - 1)]
	_last_color_by_family[family] = picked
	return picked
