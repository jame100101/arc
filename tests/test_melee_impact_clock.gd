extends SceneTree
## Numerical local-clock fixtures. Real acceptance/whiff/obstacle authority is
## tested separately by test_melee_no_audio.gd using live animated sweeps.
const Combat = preload("res://scripts/game/melee_system.gd")
var passed := 0
var failed := 0

func check(ok:bool,label:String,detail:="") -> void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS|" if ok else "FAIL|")+label+"|"+detail)

func _initialize() -> void:
	var combat:=Combat.new()
	combat.player=PlayerController.new()
	for config in [["sword",false,0.050,0.070],["sword",true,0.070,0.085],["axe",false,0.060,0.085],["axe",true,0.085,0.105],["spear",false,0.035,0.055]]:
		combat.main_hand=config[0];combat.two_handed=config[1]
		var label:="%s/%dh"%[config[0],2 if config[1] else 1]
		for hz in [30,60,120]:
			combat.cancel_combat()
			combat._contact_feedback(Vector3.ONE)
			var advanced:=0.0
			var bounded:=true
			for tick in hz:
				var delta:float=combat._contact_animation_delta(1.0/float(hz))
				advanced+=delta
				bounded=bounded and delta>=0.0 and delta<=1.0/float(hz)+0.000001
			var expected:float=1.0-float(config[2])-float(config[3])*0.325
			check(absf(advanced-expected)<0.000001,"Frame-independent contact clock "+label+" @ "+str(hz),"advance=%.7f expected=%.7f"%[advanced,expected])
			check(bounded and is_zero_approx(combat._hitstop_remaining) and is_zero_approx(combat._contact_release_duration),"Contact never reverses, speeds up or sticks "+label+" @ "+str(hz))
		combat.cancel_combat();combat._contact_feedback(Vector3.ONE)
		var hold:float=combat._contact_animation_delta(float(config[2]))
		check(is_zero_approx(hold) and is_zero_approx(combat._contact_release_elapsed),"Hold consumes no release time "+label)
		var speeds:Array[float]=[]
		var release_step:float=float(config[3])/20.0
		for step in 20:speeds.append(combat._contact_animation_delta(release_step)/release_step)
		var increasing:=true
		for index in range(1,speeds.size()):increasing=increasing and speeds[index]>=speeds[index-1]-0.00001
		check(increasing and speeds[0]>0.35 and speeds[0]<0.36 and speeds[-1]>0.99 and speeds[-1]<=1.0,"Smooth resisted release accelerates to normal "+label)
		combat.cancel_combat();combat._contact_feedback(Vector3.ONE)
		var large_step:float=combat._contact_animation_delta(0.5)
		check(absf(large_step-(0.5-float(config[2])-float(config[3])*0.325))<0.000001,"Large tick preserves remainder after contact "+label)
		combat.cancel_combat();combat._contact_feedback(Vector3.ONE);combat.cancel_combat()
		check(is_equal_approx(combat._contact_animation_delta(0.1),0.1) and combat.phase=="idle","Cancellation removes all contact timing "+label)
	combat.cancel_combat()
	check(is_equal_approx(combat._contact_animation_delta(0.1),0.1),"No contact leaves animation clock unchanged")
	check(is_zero_approx(combat._contact_animation_delta(-0.1)),"Negative delta cannot rewind animation")
	check(is_equal_approx(Engine.time_scale,1.0),"Contact clock never changes global time scale")
	combat.player.free();combat.free()
	print("RESULT|MELEE_IMPACT_CLOCK|passed=%d|failed=%d"%[passed,failed])
	quit(1 if failed else 0)
