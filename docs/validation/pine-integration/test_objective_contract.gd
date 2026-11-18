extends SceneTree
func _initialize():run.call_deferred()
func run():
 var script=load("res://scripts/ui/field_hud.gd")
 var hud=script.new()
 var failed=[]
 var defaults=["搜集物资与动力电池","接入电池，开启通道","前往撤离区","回收完成"]
 for i in 4:
  hud._state={"step":i}
  if hud._objective()!=defaults[i]:failed.append("whitebox default "+str(i))
 hud._state={"step":1,"objective_zh":"接入电池，启动撤离信标"}
 if hud._objective()!="接入电池，启动撤离信标":failed.append("pine override")
 hud._state={"step":1,"objective_zh":""}
 if hud._objective()!=defaults[1]:failed.append("empty override fallback")
 hud._bind() # Detached deferred callback must safely do nothing.
 hud.free()
 print("OBJECTIVE_CONTRACT|",JSON.stringify({"checks":7,"failures":failed}));quit(1 if failed.size() else 0)
