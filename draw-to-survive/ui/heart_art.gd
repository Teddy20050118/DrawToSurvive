extends RefCounted

const PIXELS := [
	".ooo...ooo.",
	"ohhro.orrro",
	"ohhrrorrrro",
	"ohrrrrrrrso",
	"orrrrrrrsso",
	".orrrrrsso.",
	"..orrrsso..",
	"...orsso...",
	"....oso....",
	".....o.....",
]

const FULL_COLORS := {
	"o": Color("#381b30"),
	"h": Color("#ff9b96"),
	"r": Color("#ed5062"),
	"s": Color("#b83055"),
}

const EMPTY_COLORS := {
	"o": Color("#837481"),
	"h": Color("#4b414c"),
	"r": Color("#403642"),
	"s": Color("#362d39"),
}


static func make_texture(filled: bool) -> ImageTexture:
	var colors := FULL_COLORS if filled else EMPTY_COLORS
	var image := Image.create_empty(PIXELS[0].length(), PIXELS.size(), false, Image.FORMAT_RGBA8)
	for y in range(PIXELS.size()):
		var row: String = PIXELS[y]
		for x in range(row.length()):
			var pixel: String = row[x]
			if colors.has(pixel):
				image.set_pixel(x, y, colors[pixel])
	return ImageTexture.create_from_image(image)
