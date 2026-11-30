extends SceneTree
var failures := 0
var checks := 0
func ck(ok: bool, title: String) -> void:
 checks += 1
 print(("PASS " if ok else "FAIL ") + title)
 if not ok: failures += 1
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 var web := OS.get_environment("ARC_EXPECT_WEB") == "1"
 ck(OS.has_feature("arc_web_preview") == web, "feature matches build")
 var cat = load("res://scripts/menu/map_catalog.gd")
 var store = load("res://scripts/campaign/profile_store.gd")
 var unlocked: Array = store.new_profile().unlocked_missions
 ck(unlocked == (["depot_dispatch"] if web else ["pine_recovery"]), "fresh namespace starts intended mission")
 var entries: Array = cat.maps(unlocked)
 ck(entries.size() == 2 and entries[0].id == "training" and entries[1].id == ("depot_yard" if web else "pine_forest"), "menu initial maps")
 if web:
  ck(cat.maps(["depot_dispatch","floodway_transit","ridge_relay_defense"]).map(func(x): return x.id) == ["training","depot_yard","floodway"], "preview scope excludes later level")
 var campaign = root.get_node_or_null("ArcCampaign")
 ck(is_instance_valid(campaign), "campaign autoload available")
 if is_instance_valid(campaign):
  ck(campaign.open_profile() == OK and campaign.choose_character("endoskeleton") == OK, "ordinary profile write")
  var active_path = store.WEB_PREVIEW_PATH if web else store.DEFAULT_PATH
  var other_path = store.DEFAULT_PATH if web else store.WEB_PREVIEW_PATH
  ck(FileAccess.file_exists(active_path) and not FileAccess.file_exists(other_path), "profile path isolated")
  var reopen = store.new(active_path)
  var received = reopen.load_profile()
  ck(received.error == OK and received.profile.character_id == "endoskeleton" and received.profile.receipts.is_empty(), "profile readback, no fabricated receipts")
 print("ARC WEB PARTIAL QA %d/%d" % [checks - failures, checks])
 quit(0 if failures == 0 else 1)
