extends MeshInstance3D
## Actual world-space tip ribbon. No full-screen post-processing or fake glow.
var samples: Array[Dictionary] = []
var _mesh := ImmediateMesh.new()
var color := Color(0.20,0.86,1.0,0.7)
var emitting := false
var lifetime := 0.18
var width_fraction := 0.22
func _ready() -> void:
	top_level = true
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
func add_sample(tip: Vector3, base: Vector3) -> void:
	if not samples.is_empty() and tip.distance_to(samples[-1].tip)>1.8: samples.clear()
	samples.append({"tip":tip,"inner":tip.lerp(base,width_fraction),"age":0.0})
	if samples.size()>32: samples.pop_front()
func clear() -> void:
	samples.clear()
	_mesh.clear_surfaces()
func _process(delta: float) -> void:
	for sample in samples: sample.age += delta
	while not samples.is_empty() and samples[0].age>lifetime: samples.pop_front()
	_mesh.clear_surfaces()
	if samples.size()<2: return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,samples.size()):
		var a: Dictionary=samples[i-1];var b: Dictionary=samples[i]
		for v in [a.tip,a.inner,b.tip,b.tip,a.inner,b.inner]:
			var c:=color;c.a*=maxf(0.0,1.0-float(a.age)/lifetime)
			_mesh.surface_set_color(c)
			_mesh.surface_add_vertex(v)
	_mesh.surface_end()
