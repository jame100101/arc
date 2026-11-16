extends RefCounted
## Original procedural detail layer for the licensed low-poly training rifle.
## Keeps base asset and all gameplay grip/muzzle coordinates unchanged.
static func mat(color:String,metallic:float,roughness:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(color);m.metallic=metallic;m.roughness=roughness;return m
static func block(parent:Node3D,name:String,pos:Vector3,size:Vector3,m:Material,bevel:=0.0)->MeshInstance3D:
	var node:=MeshInstance3D.new();node.name=name;node.position=pos
	if bevel<=0:
		var box:=BoxMesh.new();box.size=size;node.mesh=box
	else:
		# Eight-sided chamfered cross-section with separately shaded facets.
		var x:=size.x*0.5;var y:=size.y*0.5;var z:=size.z*0.5;var b:=minf(bevel,minf(x,y)*0.6)
		var ring:Array[Vector2]=[Vector2(-x+b,-y),Vector2(x-b,-y),Vector2(x,-y+b),Vector2(x,y-b),Vector2(x-b,y),Vector2(-x+b,y),Vector2(-x,y-b),Vector2(-x,-y+b)]
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 8:
			var a:=ring[i];var c:=ring[(i+1)%8]
			for v in [Vector3(a.x,a.y,-z),Vector3(c.x,c.y,-z),Vector3(c.x,c.y,z),Vector3(a.x,a.y,-z),Vector3(c.x,c.y,z),Vector3(a.x,a.y,z)]:st.add_vertex(v)
			for end in [-1.0,1.0]:
				var tri:=[Vector3(0,0,z*end),Vector3(a.x,a.y,z*end),Vector3(c.x,c.y,z*end)]
				if end<0:tri.reverse()
				for v in tri:st.add_vertex(v)
		st.generate_normals();node.mesh=st.commit()
	node.material_override=m;parent.add_child(node);return node
static func cylinder(parent:Node3D,name:String,pos:Vector3,radius:float,length:float,m:Material,axis:=Vector3.FORWARD)->MeshInstance3D:
	var node:=MeshInstance3D.new();node.name=name;node.position=pos
	var mesh:=CylinderMesh.new();mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.height=length;mesh.radial_segments=16;mesh.rings=1
	node.mesh=mesh;node.basis=Basis(Quaternion(Vector3.UP,axis));node.material_override=m;parent.add_child(node);return node
static func build(rifle:Node3D)->void:
	var root:=Node3D.new();root.name="WeaponDetail";rifle.add_child(root)
	var receiver:=mat("363e42",0.72,0.42);var steel:=mat("687174",0.86,0.29);var dark:=mat("171e21",0.2,0.6);var rubber:=mat("252c29",0.05,0.87)
	# Bevelled shells replace the visual flatness without changing grips or silhouette scale.
	block(root,"UpperReceiver",Vector3(0,0.105,0.065),Vector3(0.065,0.067,0.225),receiver,0.008)
	for side in [-1.0,1.0]:
		block(root,"LowerSide",Vector3(side*0.032,0.049,0.090),Vector3(0.006,0.045,0.167),receiver,0.002)
		for z in [-0.023,0.015,0.164]:
			cylinder(root,"ReceiverPin",Vector3(side*0.037,0.065,z),0.006,0.004,steel,Vector3.RIGHT)
		# Real separated vent recesses and chamfered reinforcing bands.
		for i in 7:
			var z:=0.225+float(i)*0.030
			block(root,"HandguardVent",Vector3(side*0.031,0.099,z),Vector3(0.003,0.017,0.020),dark,0.001)
			block(root,"VentLip",Vector3(side*0.033,0.112,z),Vector3(0.004,0.003,0.021),receiver)
	for i in 20:
		block(root,"TopRailTooth",Vector3(0,0.145,-0.028+float(i)*0.024),Vector3(0.038,0.006,0.013),steel,0.002)
	# Ejection opening, lower hinged cover and a separately animated bolt carrier.
	block(root,"EjectionOpening",Vector3(-0.0338,0.105,0.105),Vector3(0.0015,0.028,0.084),dark)
	block(root,"BoltCarrier",Vector3(-0.035,0.105,0.105),Vector3(0.002,0.019,0.030),steel,0.001)
	var cover:=block(root,"PortCover",Vector3(-0.044,0.083,0.105),Vector3(0.025,0.004,0.082),receiver,0.001);cover.rotation.z=-0.35
	cylinder(root,"PortHinge",Vector3(-0.035,0.085,0.105),0.0035,0.085,steel)
	block(root,"BoltReleasePad",Vector3(0.038,0.063,0.038),Vector3(0.007,0.020,0.015),dark,0.002)
	cylinder(root,"Selector",Vector3(0.038,0.036,0.008),0.008,0.004,steel,Vector3.RIGHT)
	var selector:=block(root,"SelectorLever",Vector3(0.041,0.028,0.012),Vector3(0.004,0.021,0.007),dark,0.001);selector.rotation.x=-0.45
	for i in 5:
		block(root,"StockPadRib",Vector3(0,0.050,-0.274-float(i%2)*0.001),Vector3(0.060,0.004,0.006),rubber).position.y=0.018+float(i)*0.016
	for i in 6:
		block(root,"GripTexture",Vector3(-0.019,-0.020+float(i)*0.010,-0.008),Vector3(0.002,0.003,0.032),rubber)
	cylinder(root,"BarrelCollar",Vector3(0,0.103,0.49),0.019,0.026,receiver)
	cylinder(root,"MuzzleCollar",Vector3(0,0.103,0.620),0.014,0.028,dark)
	# The barrel exit is an inset dark disc, not a solid bright end cap.
	cylinder(root,"BoreShadow",Vector3(-0.0003,0.1032,0.6555),0.006,0.001,dark)
	var mag:=rifle.get_node("Magazine") as Node3D
	for side in [-1.0,1.0]:
		for i in 3:
			block(mag,"MagazineFlute",Vector3(side*0.0125,-0.025,0.014-float(i)*0.016),Vector3(0.0025,0.075,0.004),dark,0.001)
	block(mag,"MagazineFloorplate",Vector3(0,-0.082,0.009),Vector3(0.029,0.006,0.078),rubber,0.002)
	for entry in [["EjectionPort",Vector3(-0.045,0.11,0.103)],["BoltRelease",Vector3(0.039,0.063,0.038)]]:
		var marker:=Marker3D.new();marker.name=entry[0];marker.position=entry[1];rifle.add_child(marker)
