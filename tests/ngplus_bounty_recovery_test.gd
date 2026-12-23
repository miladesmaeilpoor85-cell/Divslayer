extends Node
## Native state and save regression: replay must not strand the bounty board behind reset chapter gates.
var fails: Array[String] = []

func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails.append(label)

func bounty(foe: String, have: int) -> Dictionary:
	return {"type": foe, "need": 5, "have": have, "gold": 75, "xp": 40}

func valid_board() -> bool:
	var seen := {}
	var eligible := Game.contract_pool()
	var list: Array = Game.contracts()["list"]
	for c in list:
		var foe := str(c["type"])
		if seen.has(foe):
			return false
		seen[foe] = true
		if not Game.contract_done(c) and not eligible.has(foe):
			return false
	return list.size() == 3

func run(_main: Node) -> void:
	Game.new_game("warrior")
	Game.state["level"] = 20
	Game.state["gold"] = 1095
	Game.state["weapon"] = 4
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "done")
	Game.state["contracts"] = {"claimed": 7, "list": [bounty("golem", 2), bounty("toad", 1), bounty("frostknight", 3)]}
	check("late_game_contracts_initially_valid", valid_board())
	Game.start_ng()
	check("new_campaign_board_immediately_reachable", valid_board())
	check("claimed_total_and_equipment_unchanged", Game.contracts_done() == 7 and Game.state["gold"] == 1095 and Game.state["weapon"] == 4)
	check("new_game_plus_saved_and_reloaded", Game.load_game() and valid_board() and Game.ng() == 1)
	# Legacy NG+ profile: preserve accessible work and completed (claimable) contracts.
	var ready := bounty("frostknight", 5)
	var local := bounty("slime", 3)
	Game.state["contracts"] = {"claimed": 7, "list": [ready.duplicate(), local.duplicate(), bounty("toad", 1)]}
	Game.contract_fill()
	check("legacy_board_reconciled", valid_board())
	check("completed_late_contract_retained", Game.contracts()["list"][0] == ready)
	check("reachable_partial_progress_retained", Game.contracts()["list"][1] == local)
	var before: Array = Game.contracts()["list"].duplicate(true)
	Game.contract_fill()
	check("reconciliation_idempotent", Game.contracts()["list"] == before)
	var purse := int(Game.state["gold"])
	check("completed_late_contract_claimable", Game.contract_claim(0))
	check("claim_does_not_duplicate_or_strand_board", valid_board() and Game.contracts_done() == 8 and int(Game.state["gold"]) > purse)
	var after: Array = JSON.parse_string(JSON.stringify(Game.contracts()["list"]))
	var earned_purse := int(Game.state["gold"])
	check("claim_persists", Game.load_game() and Game.contracts_done() == 8 and Game.contracts()["list"] == after and int(Game.state["gold"]) == earned_purse)
	Game.new_game("mage")
	Game.start_ng()
	check("never_opened_board_stays_lazy", Game.state.get("contracts", {}).get("list", []).is_empty())
	Game.contract_fill()
	check("fresh_board_contains_three_reachable_contracts", valid_board())
	print("NGPLUS_BOUNTY_RECOVERY_JSON " + JSON.stringify({"fails": fails}))
	get_tree().quit(1 if not fails.is_empty() else 0)
