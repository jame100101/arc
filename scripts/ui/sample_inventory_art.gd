extends RefCounted
## Original vector illustrations for the sandbox inventory. No live equipment uses these.
const PALETTE := {
	"amber":"#d18c3c", "gold":"#dfc15d", "azure":"#51b7da", "blue":"#526fd3",
	"emerald":"#60a876", "venom":"#a5b75d", "draught":"#527dae", "potion":"#77c6dc",
	"spirit":"#a3cece", "arcane":"#9a76c4", "ruby":"#c05970", "crimson":"#a5314c",
}
var _textures: Dictionary = {}

func make(kind: String, rect: Rect2) -> TextureRect:
	if not _textures.has(kind):
		var img := Image.new()
		if img.load_svg_from_string(_svg(kind), 1.25) == OK:
			_textures[kind] = ImageTexture.create_from_image(img)
	var art := TextureRect.new()
	art.name = "OriginalSampleArt_" + kind
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = rect.position
	art.size = rect.size
	art.texture = _textures.get(kind)
	return art

func _svg(kind: String) -> String:
	var box := Vector2i(100,100)
	var body := ""
	if PALETTE.has(kind):
		var shade: String = PALETTE[kind]
		var flask := "M40 23H60V36Q78 46 74 72Q72 84 62 87H38Q28 84 26 72Q22 46 40 36Z"
		var liquid := "M31 55Q42 48 50 55T69 55L69 72Q67 80 61 81H39Q32 80 30 72Z"
		if kind in ["azure","ruby","crimson","blue"]:
			flask = "M40 23H60V40L66 48V76Q66 87 58 87H42Q34 87 34 76V48L40 40Z"
			liquid = "M39 55Q48 50 61 55V75Q61 81 56 81H44Q39 81 39 75Z"
		if kind in ["venom","arcane","spirit"]:
			flask = "M40 23H60V35L76 63Q84 82 67 87H33Q16 82 24 63L40 35Z"
			liquid = "M29 63Q45 55 68 61L73 71Q77 81 65 82H35Q23 81 27 70Z"
		body = '<path d="%s" fill="#27313c" stroke="#98a9b3" stroke-width="3"/><path d="%s" fill="%s"/><path d="M45 30V40L40 49" fill="none" stroke="#edf5f6" stroke-opacity=".8" stroke-width="3" stroke-linecap="round"/><path d="M46 69l5-6 5 6-5 6Z" fill="#ffefd7" fill-opacity=".65"/><path d="M39 15H61V26H39Z" fill="#aa8154" stroke="#e0ba82" stroke-width="2"/>' % [flask,liquid,shade]
	elif kind.begins_with("moon_"):
		var bloom: String = {"moon_ivory":"#f1e5cc","moon_iris":"#b6a1e0","moon_frost":"#98d7df"}.get(kind,"#f1e5cc")
		body = '<path d="M45 84Q45 63 51 49M46 74Q33 69 30 60M47 70Q60 65 68 59" fill="none" stroke="#7ea17f" stroke-width="4" stroke-linecap="round"/><path d="M52 51Q34 49 30 40T37 27Q43 28 46 35Q39 18 50 16Q61 15 57 35Q69 22 76 31Q84 43 62 49L53 53Z" fill="%s" stroke="#ebe7ef" stroke-width="2"/><circle cx="53" cy="42" r="5" fill="#ead090"/>' % bloom
	else:
		match kind:
			"ember":
				body = '<path d="M18 63L29 33 56 22 81 44 77 72 48 85 25 76Z" fill="#9c4e43" stroke="#d48a65" stroke-width="3"/><path d="M29 33L48 47 56 22M48 47L66 55 81 44M48 47L39 64 48 85M39 64L25 76" fill="none" stroke="#f2a262" stroke-width="3"/><path d="M48 47L66 55 53 66 39 64Z" fill="#e5894f"/>'
			"citrine", "gold_ring":
				var gem := "#efd280" if kind == "citrine" else "#f4e2ac"
				body = '<ellipse cx="49" cy="57" rx="25" ry="17" transform="rotate(-29 49 57)" fill="none" stroke="#73502d" stroke-width="10"/><ellipse cx="49" cy="55" rx="25" ry="17" transform="rotate(-29 49 55)" fill="none" stroke="#d5ae63" stroke-width="6"/><path d="M52 35L61 25 75 29 79 37 67 47 56 43Z" fill="%s" stroke="#f9e6ab" stroke-width="2"/><path d="M61 25L65 36 79 37" fill="none" stroke="#b88b44" stroke-width="2"/>' % gem
			"pumpkin":
				body = '<path d="M50 37Q45 26 57 17L62 22Q55 30 56 37Z" fill="#8da06c"/><ellipse cx="50" cy="60" rx="37" ry="24" fill="#ac542e"/><ellipse cx="38" cy="59" rx="20" ry="23" fill="#d37d3a"/><ellipse cx="64" cy="60" rx="20" ry="23" fill="#c56833"/><ellipse cx="51" cy="59" rx="13" ry="24" fill="#e48a40"/><path d="M38 42Q28 53 33 64M51 42Q46 53 48 61" fill="none" stroke="#ffc27c" stroke-width="2" stroke-linecap="round"/>'
			"axe":
				box = Vector2i(100,150)
				body = '<path d="M28 133L22 126 65 31 73 35 35 132Q31 137 28 133Z" fill="#9a6340" stroke="#d09b65" stroke-width="2"/><path d="M27 120L38 123M30 112L42 115M33 104L45 107" stroke="#463c32" stroke-width="4"/><path d="M27 47Q54 50 58 26L78 32 82 48 65 53Q53 79 27 76Q20 63 27 47Z" fill="#718490" stroke="#bed0d6" stroke-width="2.5"/><path d="M27 49Q23 65 28 75Q46 75 57 62Q44 69 31 69Z" fill="#d5e1e4"/><path d="M58 28L67 31 60 53 51 50Z" fill="#b69165"/>'
			"leather":
				box = Vector2i(100,200)
				body = '<path d="M37 31Q50 41 63 31L77 43 86 76 73 84 73 135 83 158 63 170 50 162 37 170 17 158 27 135 27 84 14 76 23 43Z" fill="#825e46" stroke="#c5a27c" stroke-width="3"/><path d="M33 49Q50 61 67 49L71 95 63 122H37L29 95Z" fill="#a57a56"/><path d="M50 56V126M29 86L41 105M71 86L59 105" fill="none" stroke="#d3ad84" stroke-width="2"/><path d="M27 123H73V135H27Z" fill="#49382f"/><rect x="44" y="122" width="12" height="15" rx="2" fill="#a7997f"/><path d="M34 146L28 157M66 146L72 157" stroke="#c99d76" stroke-width="2"/>'
			"wood":
				body = '<path d="M16 61L55 22 80 27 89 48 50 87 27 84Z" fill="#825a3e" stroke="#c69868" stroke-width="2.5"/><path d="M17 62L59 27M27 70L78 29M45 78L82 43" fill="none" stroke="#b18254" stroke-width="3"/><path d="M16 61L39 59 52 72 50 87 27 84Z" fill="#c6a170"/><path d="M25 67L36 66 43 73 42 81 30 77Z" fill="none" stroke="#8f6848" stroke-width="2"/>'
			"ingots":
				body = '<path d="M10 70L27 50 60 52 70 71 54 85 19 83Z" fill="#b48a48" stroke="#e4c781" stroke-width="2"/><path d="M11 70L31 58 58 59 69 71 54 76 20 76Z" fill="#dec074"/><path d="M32 48L49 28 80 29 91 49 75 63 42 60Z" fill="#bd8d48" stroke="#f0d18b" stroke-width="2"/><path d="M33 47L53 35 78 36 89 49 73 53 42 53Z" fill="#ebc979"/><path d="M51 37L75 38" stroke="#ffe6a8" stroke-width="2"/>'
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [box.x,box.y,box.x,box.y,body]
