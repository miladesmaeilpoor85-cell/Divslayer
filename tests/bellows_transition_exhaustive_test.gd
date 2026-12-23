extends Node
## Independent finite-state oracle: invokes the actual Game transition for every
## capacity-bounded configuration, including all blocked and reversal paths.
var fails: Array[String] = []
var count := 0

func check(label: String, ok: bool, detail: Variant = "") -> void:
	count += 1
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))
	if not ok:
		fails.append(label)

func key(a: Array) -> String:
	return "%d%d%d" % [a[0],a[1],a[2]]

func reference_step(a: Array, source: int) -> Array:
	var dest := (source + 1) % 3
	var expected := a.duplicate()
	if a[source] > 0 and a[dest] < 4:
		expected[source] -= 1
		expected[dest] += 1
	return expected

func shortest(from: Array, goal: Array) -> int:
	var queue := [from]
	var distances := {key(from): 0}
	while not queue.is_empty():
		var a: Array = queue.pop_front()
		if a == goal:
			return int(distances[key(a)])
		for src in 3:
			var b: Array = Game.bellows_step(a,src)
			if not distances.has(key(b)):
				distances[key(b)] = int(distances[key(a)]) + 1
				queue.append(b)
	return -1

func run(_main: Node) -> void:
	var all_states: Array = []
	for a in 5:
		for b in 5:
			var c := 6 - a - b
			if c in range(5):
				all_states.append([a,b,c])
	check("nineteen_legal_distributions",all_states.size()==19)
	var blocked := 0
	var max_recover := 0
	for a in all_states:
		check("accepted_"+key(a),Game.bellows_valid_heat(a))
		for s in 3:
			var original: Array = a.duplicate()
			var expected := reference_step(a,s)
			var actual: Array = Game.bellows_step(a,s)
			if actual == original:
				blocked += 1
			check("real_transition_"+key(a)+"_"+str(s),actual==expected and a==original and not is_same(a,actual) and Game.bellows_valid_heat(actual),actual)
		var distance := shortest(a,[2,2,2])
		max_recover = maxi(max_recover,distance)
		check("recoverable_"+key(a),distance>=0 and distance<=4,distance)
		check("reachable_"+key(a),shortest([4,2,0],a)>=0)
	check("blocked_paths_exercised",blocked>0,blocked)
	check("minimum_solution_four",shortest([4,2,0],[2,2,2])==4)
	check("max_recovery_four",max_recover==4,max_recover)
	for malformed in [null,{},[],[6,0,0],[1.5,2.5,2],[4,2,-1],[0,0,0],["4",2,0],[true,3,2],[4,2,0,0]]:
		check("malformed_rejected_"+str(malformed),not Game.bellows_valid_heat(malformed))
	check("whole_json_floats_accepted",Game.bellows_valid_heat([4.0,2.0,0.0]))
	check("out_of_bounds_source_no_op",Game.bellows_step([4,2,0],-1)==[4,2,0] and Game.bellows_step([4,2,0],3)==[4,2,0])
	print("BELLOWS_EXHAUSTIVE_RESULT ",count," checks, failures=",fails)
	get_tree().quit(0 if fails.is_empty() else 1)
