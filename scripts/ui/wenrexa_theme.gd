extends RefCounted
## Native theme derived from the supplied Wenrexa component reference.
const PAPER := Color("f4f4f4")
const MUTED := Color("bebebf")
const INK := Color("141318")
const BORDER := Color("676568")
const NORMAL := Color("707070")
const HOVER := Color("282426")
const ACTIVE := Color("50613b")
const FOCUS := Color("96af7c")
const ACCENT := Color("547971")
const TRACK := Color("252527")
const PROGRESS := Color("60d849")
const BLOCKED := Color("b9b5b5")
const FONT := preload("res://assets/ui/wenrexa/Play-Regular.ttf")
const FONT_BOLD := preload("res://assets/ui/wenrexa/Play-Bold.ttf")

static func style(fill: Color, border := BORDER, width := 1, radius := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.shadow_size = 0
	return s

static func apply_button(button: Button, normal := NORMAL, font_size := 16) -> void:
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state, PAPER)
	button.add_theme_stylebox_override("normal", style(normal))
	button.add_theme_stylebox_override("hover", style(HOVER))
	button.add_theme_stylebox_override("pressed", style(ACTIVE, Color("84966d")))
	button.add_theme_stylebox_override("focus", style(Color(ACTIVE,0.22), FOCUS,2))
	button.add_theme_stylebox_override("disabled", style(Color("313033"), Color("4a484d")))
	button.add_theme_color_override("font_disabled_color", Color("929092"))
	button.focus_mode = Control.FOCUS_ALL

static func backdrop() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){vec2 p=UV;vec3 c=vec3(.022,.023,.027);c+=vec3(.17,.071,.073)*exp(-dot((p-vec2(.32,.19))*vec2(2.6,2.0),(p-vec2(.32,.19))*vec2(2.6,2.0))*2.2);c+=vec3(.068,.030,.112)*exp(-dot((p-vec2(.80,.95))*vec2(2.1,2.2),(p-vec2(.80,.95))*vec2(2.1,2.2))*2.0);COLOR=vec4(c,1.0);}"
	var m := ShaderMaterial.new()
	m.shader = shader
	return m

static func icon(svg: String) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)

static func checkbox(checked: bool) -> Texture2D:
	var mark := '<path d="M6 13 L10 17 L19 7" fill="none" stroke="#f4f4f4" stroke-width="2.2"/>' if checked else ""
	return icon('<svg xmlns="http://www.w3.org/2000/svg" width="26" height="26"><circle cx="13" cy="13" r="11.5" fill="#282426" stroke="#777477" stroke-width="1"/>' + mark + '</svg>')

static func slider_thumb(active := false) -> Texture2D:
	return icon('<svg xmlns="http://www.w3.org/2000/svg" width="28" height="18"><rect x="0" y="2" width="28" height="14" fill="' + ("#60d849" if active else "#e8e8e8") + '"/></svg>')
