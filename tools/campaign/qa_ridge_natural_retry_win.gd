extends "res://tests/test_ridge_input.gd"
## Illustrates where to extend a future uninterrupted visual acceptance run.
func run() -> void:
	root.size=VIEW
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	if mode=="failure-save-read":
		_settlement()
		finish()
		return
	mode="failure"
	var initial:=snapshot()
	if not await _deploy() or not await _enemy_failure():finish();return
	var current:=snapshot()
	retry_failure_receipt=current.get("receipts",{}).get("sortie-6",{}).duplicate(true)
	if not check(current.get("active",{}).get("id")=="sortie-7" and retry_failure_receipt.get("outcome")=="failed"
		and retry_failure_receipt.get("rewards",{}).is_empty(), "ordinary retry active in the same process, no fault injection"):
		finish();return
	# Select the existing post-failure expectations only after the ordinary retry.
	mode="failure-save-clear"
	if await _defend() and _settlement():
		var final:=snapshot()
		for id in initial.get("receipts",{}):
			check(final.get("receipts",{}).get(id)==initial.receipts[id], "original receipt unchanged: "+str(id))
		await return_after_settlement()
	finish()
