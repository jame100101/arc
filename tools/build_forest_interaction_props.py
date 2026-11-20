import bpy, math, json, pathlib, hashlib
from mathutils import Vector
OUT=pathlib.Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(n,c,metal=0,rough=.6,emit=0):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True;b=m.node_tree.nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*c,1);b.inputs['Metallic'].default_value=metal;b.inputs['Roughness'].default_value=rough
 if emit:b.inputs['Emission Color'].default_value=(*c,1);b.inputs['Emission Strength'].default_value=emit
 return m
olive=mat('ceramic_olive',(.19,.24,.19),.25,.58);dark=mat('black_rubber',(.028,.034,.037),0,.86);steel=mat('brushed_steel',(.37,.42,.43),.8,.3);orange=mat('safety_ochre',(.87,.48,.09),.2,.55);light=mat('identification_bone',(.71,.75,.69),.15,.65);screen=mat('unpowered_glass',(.018,.04,.045),.45,.2);green=mat('indicator_green',(.12,.72,.4),.1,.4,.5);red=mat('indicator_amber',(.93,.35,.07),.1,.4,.5);cloth=mat('packed_canvas',(.32,.36,.29),0,.95)
def v(p):return Vector((p[0],-p[2],p[1]))
def parent(o,par):
 if par:m=o.matrix_world.copy();o.parent=par;o.matrix_world=m
 return o
def empty(n,pos=(0,0,0),par=None):
 o=bpy.data.objects.new(n,None);bpy.context.collection.objects.link(o);o.location=v(pos);bpy.context.view_layer.update();return parent(o,par)
def finish(o,n,m,par,bevel=0):
 o.name=n;o.data.materials.append(m)
 if bevel:
  mo=o.modifiers.new('manufactured_edge_radius','BEVEL');mo.width=bevel;mo.segments=3
  bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=mo.name)
  no=o.modifiers.new('weighted_corner_normals','WEIGHTED_NORMAL');no.keep_sharp=True
  bpy.ops.object.modifier_apply(modifier=no.name)
 return parent(o,par)
def box(n,p,s,m,par=None,b=.012):
 bpy.ops.mesh.primitive_cube_add(size=1,location=v(p));o=bpy.context.object;o.scale=(s[0],s[2],s[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);return finish(o,n,m,par,min(b,min(s)*.25))
def rod(n,a,b,r,m,par=None,verts=12):
 a=v(a);b=v(b);d=b-a;bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=d.length,location=(a+b)/2);o=bpy.context.object;o.rotation_euler=d.to_track_quat('Z','Y').to_euler();return finish(o,n,m,par,.0015)
def screw(n,p,par):
 rod(n,(p[0],p[1],p[2]-.002),(p[0],p[1],p[2]+.006),.009,steel,par,8)
 box(n+'_slot',(p[0],p[1],p[2]+.007),(.011,.002,.001),dark,par,0)
def handle(n,p,width,par):
 x,y,z=p
 rod(n+'_left',(x-width/2,y,z),(x-width/2,y+.09,z),.015,steel,par)
 rod(n+'_right',(x+width/2,y,z),(x+width/2,y+.09,z),.015,steel,par)
 rod(n+'_grip',(x-width/2,y+.09,z),(x+width/2,y+.09,z),.023,dark,par)
def tube(n,pts,r,m,par):
 cu=bpy.data.curves.new(n,'CURVE');cu.dimensions='3D';cu.resolution_u=8;cu.bevel_depth=r;cu.bevel_resolution=2;sp=cu.splines.new('BEZIER');sp.bezier_points.add(len(pts)-1)
 for b,p in zip(sp.bezier_points,pts):b.co=v(p);b.handle_left_type='AUTO';b.handle_right_type='AUTO'
 o=bpy.data.objects.new(n,cu);bpy.context.collection.objects.link(o);o.data.materials.append(m);parent(o,par);bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False);return o
models=[]
# Supply case: actual hollow shell, independent rear-hinged lid and visible packaged contents.
r=empty('FieldSupplyCase');models.append(r)
box('rubber_base',(0,.045,0),(1.1,.09,.75),dark,r,.035)
box('inner_floor',(0,.1,0),(1.03,.08,.68),olive,r)
for x in [-.51,.51]:box('side_shell',(x,.32,0),(.08,.46,.68),olive,r,.025)
for z in [-.335,.335]:box('end_shell',(0,.32,z),(.96,.46,.08),olive,r,.025)
for x in [-.48,.48]:
 for z in [-.32,.32]:box('corner_bumper',(x,.32,z),(.13,.49,.13),dark,r,.035)
for x in [-.34,0,.34]:
 box('packed_supplies',(x,.22,0),(.28,.19,.5),cloth,r,.035)
 box('parcel_band',(x,.32,0),(.035,.016,.5),light,r,.003)
for x in [-.32,.32]:
 box('recessed_latch_plate',(x,.41,.378),(.15,.22,.025),dark,r)
 box('overcentre_latch',(x,.43,.399),(.085,.145,.025),steel,r,.009)
 box('latch_release',(x,.39,.418),(.055,.055,.016),orange,r,.005)
 for y in [.34,.50]:screw('latch_fastener',(x,y,.419),r)
for x in [-.25,.25]:rod('rear_hinge',(x-.065,.56,-.366),(x+.065,.56,-.366),.025,steel,r)
lid=empty('LidHinge',(0,.565,-.366),r)
box('compression_seal',(0,.57,0),(1.05,.025,.70),dark,lid,.018)
box('LidShell',(0,.613,0),(1.09,.075,.74),olive,lid,.03)
for x in [-.36,.36]:box('lid_rib',(x,.665,0),(.055,.035,.54),dark,lid,.009)
handle('folding_carry_handle',(0,.665,0),.30,lid)
box('lid_identification',(0,.655,.22),(.28,.012,.13),light,lid,.005)
for x in [-.47,.47]:
 for z in [-.27,.27]:box('lid_corner_cap',(x,.66,z),(.12,.03,.13),dark,lid,.012)
# Removable industrial power module, differentiated cylindrical cells and protected terminals.
r=empty('FieldPowerCell');models.append(r)
box('battery_foot',(0,.035,0),(.43,.07,.40),dark,r,.025)
box('battery_chassis',(0,.27,0),(.38,.44,.34),olive,r,.03)
for x in [-.105,.105]:
 rod('cell_column',(x,.10,.185),(x,.43,.185),.067,steel,r,20)
 for y in [.16,.36]:rod('protective_cell_band',(x,y-.015,.185),(x,y+.015,.185),.073,dark,r,20)
box('battery_top_cap',(0,.51,0),(.43,.09,.40),dark,r,.02)
handle('battery_handle',(0,.555,-.02),.21,r)
for x in [-.12,.12]:
 rod('recessed_terminal',(x,.55,.12),(x,.585,.12),.026,steel,r,16)
 box('terminal_guard',(x,.59,.18),(.08,.08,.025),orange,r,.006)
box('charge_strip',(0,.31,-.179),(.17,.18,.012),dark,r,.003)
for y in [.26,.30,.34,.38]:box('charge_segment',(0,y,-.188),(.11,.018,.01),green,r,.002)
# Deployable field relay: split feet, service frame, raised control face and real battery bay.
r=empty('FieldRelayConsole');models.append(r)
for x in [-.24,.24]:box('stabilizer_foot',(x,.04,0),(.11,.08,.65),dark,r,.018)
for x in [-.20,.20]:
 rod('frame_post',(x,.08,-.16),(x,1.05,-.16),.027,steel,r)
 rod('frame_brace',(x,.10,.25),(x,.85,-.16),.018,steel,r)
box('relay_enclosure',(0,.84,-.015),(.53,.64,.30),olive,r,.025)
box('recessed_control_face',(0,.9,.147),(.47,.41,.026),dark,r,.01)
box('status_display_bezel',(-.035,.97,.17),(.32,.18,.025),steel,r,.008)
box('status_display',(-.035,.97,.186),(.29,.15,.008),screen,r,.004)
box('display_hood',(0,1.11,.20),(.49,.025,.16),olive,r,.009)
for x in [-.17,-.08,.01]:
 rod('sealed_control_knob',(x,.78,.17),(x,.78,.198),.024,dark,r,16)
 box('switch_index',(x,.78,.201),(.004,.018,.003),light,r,.001)
box('guarded_power_switch',(.16,.79,.18),(.08,.11,.038),orange,r,.01)
box('power_switch',(.16,.79,.205),(.035,.06,.018),dark,r,.005)
indicator=empty('PoweredIndicator',(.18,1.02,.19),r)
rod('indicator_lens',(.18,1.02,.185),(.18,1.02,.2),.014,green,indicator,16)
for x in [-.21,.21]:
 for y in [.72,1.075]:screw('panel_screw',(x,y,.169),r)
box('battery_dock_floor',(0,.29,.06),(.43,.05,.35),dark,r,.012)
for x in [-.22,.22]:box('battery_dock_rail',(x,.42,.06),(.025,.25,.35),steel,r,.006)
box('battery_connector',(0,.39,-.12),(.14,.10,.045),orange,r,.008)
empty('BatteryDock',(0,.31,.06),r)
for y in [.70,.76,.82,.88]:box('side_vent',(.271,y,-.04),(.009,.018,.16),dark,r,.002)
rod('antenna_mount',(.20,1.16,-.12),(.20,1.26,-.12),.035,dark,r,16)
rod('antenna',(.20,1.26,-.12),(.20,1.72,-.12),.009,steel,r)
tube('service_cable',[(.23,.70,-.17),(.31,.57,-.18),(.25,.35,-.17),(0,.38,-.16)],.012,dark,r)
# Extraction beacon: physical portable marker, not a fabricated floor plate.
r=empty('ExtractionBeacon');models.append(r)
for i in range(3):
 a=i*math.tau/3;foot=(math.cos(a)*.30,.025,math.sin(a)*.30)
 rod('tripod_leg',foot,(0,.43,0),.025,steel,r)
 box('non_slip_foot',foot,(.10,.045,.12),dark,r,.012)
rod('beacon_mast',(0,.32,0),(0,1.05,0),.045,dark,r,16)
for y in [.50,.76]:rod('mast_collar',(0,y-.025,0),(0,y+.025,0),.062,steel,r,16)
rod('beacon_head_base',(0,1.0,0),(0,1.07,0),.14,olive,r,24)
active=empty('PoweredIndicator',(0,1.15,0),r)
rod('signal_lens',(0,1.07,0),(0,1.23,0),.105,green,active,24)
for i in range(4):
 a=i*math.tau/4;x=math.cos(a)*.12;z=math.sin(a)*.12
 rod('lens_guard',(x,1.04,z),(x,1.26,z),.009,steel,r)
rod('weather_cap',(0,1.24,0),(0,1.28,0),.145,dark,r,24)
box('reflective_marker_plate',(0,.83,.07),(.19,.21,.018),orange,r,.008)
# Export each independently; geometry is original authored in this script.
receipt=[]
for root in models:
 bpy.ops.object.select_all(action='DESELECT');root.select_set(True)
 for o in root.children_recursive:o.select_set(True)
 bpy.context.view_layer.objects.active=root
 path=OUT/'assets/props/forest_interactions'/(root.name+'.glb')
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_cameras=False,export_lights=False)
 meshes=[o for o in root.children_recursive if o.type=='MESH'];tri=0
 for o in meshes:o.data.calc_loop_triangles();tri+=len(o.data.loop_triangles)
 receipt.append({'name':root.name,'file':str(path.relative_to(OUT)),'bytes':path.stat().st_size,'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'mesh_nodes':len(meshes),'triangles':tri,'origin':'ground center','front':'+Z Godot','license':'CC0-1.0; original generated geometry; no external textures'})
(OUT/'ASSET_RECEIPT.json').write_text(json.dumps(receipt,indent=2))
print(json.dumps(receipt))
