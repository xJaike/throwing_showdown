class_name Look
## Cosmetic choices. A look is an array of indices: [hat, face, back, skin].

const HATS := ["Cap", "Top hat", "Crown", "Party cone", "Horns", "Mohawk", "Propeller", "Bunny ears",
	"Halo", "Pirate", "Chef", "Headphones", "None"]
const FACES := ["Classic", "Angry", "Happy", "Sleepy", "Shades", "Cyclops", "Wide-eyed"]
const BACKS := ["None", "Cape", "Backpack", "Wings", "Jetpack", "Shell"]
const SKINS := ["Peach", "Sand", "Tan", "Brown", "Deep", "Mint", "Lilac", "Robot"]
const SKIN_COLORS := ["#ffdcb8", "#eec08e", "#cc8f5c", "#96603a", "#5c3a26", "#9fe0b4", "#c9b2f2", "#aeb9c8"]
const PARTS := [["Hat", HATS], ["Face", FACES], ["Back", BACKS], ["Skin", SKINS]]

static func clean(v) -> Array:
	var out := []
	for i in PARTS.size():
		var n = v[i] if v is Array and i < v.size() else 0
		out.append(clampi(int(n), 0, PARTS[i][1].size() - 1) if typeof(n) in [TYPE_INT, TYPE_FLOAT] else 0)
	return out

static func random() -> Array:
	return PARTS.map(func(p): return randi() % p[1].size())
