extends SceneTree
var failures:=0
var checks:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1
 print(('PASS|' if ok else 'FAIL|')+label)
func ticks(n:=5):
 for i in n:await physics_frame
func run():
 var mission=load('res://scenes/field_run.tscn').instantiate();root.add_child(mission)
 await ticks(30)
 var rifle=mission.firearm;var melee=mission.melee
 check(not rifle.owns_rifle() and not rifle.equip(),'unowned cannot equip or generate')
 check(rifle.targets.size()==1,'whitebox physical pickup exists')
 var target=rifle.targets[0]
 mission.player.global_position=Vector3(1,0.05,16.3);mission.player.velocity=Vector3.ZERO
 await ticks(15)
 check(mission._nearest_target()==target,'nearest target uses rifle actual body')
 mission.advance_mission(0.5,true);check(not rifle.owns_rifle(),'partial hold cannot grant')
 mission.cancel_interaction();check(not rifle.owns_rifle(),'cancel hold preserves ground item')
 mission.advance_mission(1.3,true)
 check(rifle.owns_rifle() and target.taken and not target.visual.visible,'hold atomically grants unique inventory item')
 check(not rifle.pickup_from(target) and melee.items.size()==1,'repeat pickup rejected')
 check(rifle.equip(true) and melee.get_state().main_hand=='rifle','inventory equips actual rifle')
 rifle.ammo=7;rifle.reserve=12
 check(not melee.stow_weapon('main') and rifle.holstering,'shared main hand starts visible stow')
 await ticks(85)
 check(not rifle.equipped,'shared main hand stows rifle after animation')
 check(melee.equip_weapon('rifle') and rifle.ammo==7 and rifle.reserve==12,'equipment switch preserves finite ammo')
 # Owned melee switching preserves shared item ownership and ammunition.
 check(melee.pickup_from(melee.targets[0]),'melee can be acquired with rifle owned')
 await ticks(85)
 check(melee.main_hand=='sword','queued pickup equips sword after rifle stow')
 if rifle.holstering:await ticks(85)
 check(not rifle.equipped,'sword replaces rifle via shared inventory')
 check(melee.pickup_from(melee.targets[3]) and melee.off_hand=='shield','independent shield acquired alongside sword')
 check(melee.equip_weapon('rifle') and melee.main_hand=='' and melee.off_hand=='','rifle atomically clears actual melee hands')
 check(not melee.move_item('rifle',3,Vector2i(8,2)) and rifle.holstering,'drag waits for visible stow')
 await ticks(85)
 check(not rifle.equipped and melee.items[melee._find('rifle')].cell==Vector2i(8,2),'drag applies original cell after stow')
 check(not melee.move_item('rifle',3,Vector2i(9,5)),'invalid footprint denied')
 var hud=mission.get_node('HUD');hud._refresh_inventory_state()
 var inventory=hud._inventory
 check(inventory.weapon_item_index('rifle')>=0,'Wenrexa displays owned authoritative rifle')
 hud._on_interaction_committed('rifle')
 check(hud._toast.contains('训练步枪'),'rifle pickup feedback names rifle, not battery')
 # Menu equips through existing signal, not a synthetic free loadout.
 inventory.weapon_equip_requested.emit('rifle')
 check(rifle.equipped,'inventory signal reaches rifle authority')
 var before=melee.items.duplicate(true)
 for y in range(6):
  for x in range(10):
   if melee.can_place('',3,Vector2i(x,y),Vector2i.ONE):melee.items.append({'id':'fill_%s_%s'%[x,y],'kind':'fill','name':'test','span':Vector2i.ONE,'grid':3,'cell':Vector2i(x,y),'equipped':false})
 check(not rifle.unequip() and rifle.equipped,'full backpack refuses stow without dropping owned rifle')
 melee.items=before
 # Fill all cells except one column: a spear fits, but held rifle cannot pack.
 for y in range(6):
  for x in range(9):
   if melee.can_place('',3,Vector2i(x,y),Vector2i.ONE):melee.items.append({'id':'narrow_%s_%s'%[x,y],'kind':'fill','name':'test','span':Vector2i.ONE,'grid':3,'cell':Vector2i(x,y),'equipped':false})
 check(melee._free_cell(Vector2i(1,6)).x==9,'legal packed layout still fits spear but not rifle')
 check(not melee.can_pickup(melee.targets[2]),'near-melee pickup denies missing rifle stow footprint')
 melee.preview_pickup(melee.targets[2],0.8)
 check(not melee._pickup_motion().is_busy() and rifle.equipped,'failed rifle stow cannot start competing pickup pose')
 var packed=JSON.stringify(melee.items)
 check(not melee.equip_weapon('sword') and rifle.equipped and JSON.stringify(melee.items)==packed,'failed rifle-to-sword switch rolls back full inventory')
 melee.items=before
 mission.restart_run();await ticks()
 check(not rifle.owns_rifle() and not rifle.equipped and not target.taken and target.visual.visible,'restart resets ownership and physical pickup')
 check(rifle.ammo==24 and rifle.reserve==96,'restart alone restores original ammunition')
 # Other maps must not spawn this pickup at whitebox coordinates.
 rifle.targets[0].body.queue_free();rifle.targets.clear();mission.scene_file_path='res://scenes/maps/pine_forest.tscn';rifle._create_pickup()
 check(rifle.targets.is_empty(),'unregistered forest placement creates no whitebox rifle')
 print('SUMMARY|',checks,'|',failures)
 mission.queue_free();await ticks();quit(1 if failures else 0)
