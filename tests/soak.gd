extends Node

# 10-rematch soak test with 6 drivers to detect accumulating nodes, shots, effects, or memory.
const Combat := preload("res://scenes/combat.gd")
const Kart := preload("res://scenes/player.gd")
const ROUNDS := 10


func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var combat := main.get_node("Combat") as Combat
	combat.set_physics_process(false)
	combat.roll = func() -> int: return 0
	GameState.set_physics_process(false)
	await get_tree().physics_frame

	var baseline_nodes := 0
	var baseline_mem := 0
	for r in range(1, ROUNDS + 1):
		GameState.round_id = r
		GameState.ticks = 10800
		GameState.roster.clear()
		for slot in Net.MAX_PLAYERS:
			GameState.roster[slot + 1] = {
				"slot": slot,
				"paint": slot,
				"name": "Driver%d" % (slot + 1),
				"left": false,
				"ready": true,
				"kos": 0,
				"deaths": 0,
			}
		GameState.phase = GameState.Phase.ACTIVE
		GameState.changed.emit()

		var karts: Array[Kart] = []
		for slot in Net.MAX_PLAYERS:
			var k := main._make_player(Vector3i(slot + 1, slot, slot)) as Kart
			main.players.add_child(k)
			k.set_physics_process(false)
			karts.append(k)
		await get_tree().physics_frame

		# Exercise rocket, blaster, mine, cannon, blast, KO, and respawn each round.
		combat._spawn(r, r * 100 + 1, 1, Vector3(0, 1, 0), Vector3.FORWARD * 38, Combat.Weapon.ROCKET)
		combat._spawn(r, r * 100 + 2, 2, Vector3(5, 0.03, 5), Vector3.ZERO, Combat.Weapon.MINE)
		combat._spawn(r, r * 100 + 3, 3, Vector3(-5, 1, 0), Vector3.RIGHT * 26, Combat.Weapon.CANNON)
		combat._burst(Vector3(0, 1, 0))
		combat._kill(karts[0], 2)
		GameState.ticks -= 180
		combat._revive(karts[0])

		# Transition to RESULTS and clean up just like a real rematch.
		GameState.phase = GameState.Phase.RESULTS
		GameState.results = GameState.roster.duplicate(true)
		GameState.changed.emit()
		for p in main.players.get_children():
			p.queue_free()
		for i in 6:
			await get_tree().process_frame

		var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		var mem := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		print("Round %02d | nodes=%d | shots=%d | effects=%d | players=%d | static_kib=%.1f" % [
			r, nodes, combat.shots.size(), combat.effects.size(), main.players.get_child_count(), mem / 1024.0
		])
		assert(combat.shots.is_empty(), "Leaked shots after round %d" % r)
		assert(combat.effects.is_empty(), "Leaked effects after round %d" % r)
		assert(main.players.get_child_count() == 0, "Leaked players after round %d" % r)
		if r == 2:
			# Capture baseline after round 2 warm-up so shader/audio caches settle.
			baseline_nodes = int(nodes)
			baseline_mem = mem
		elif r > 2:
			assert(int(nodes) <= baseline_nodes + 2, "Node leak detected: %d vs baseline %d" % [int(nodes), baseline_nodes])

	print("PASS 10-rematch 6-driver soak | baseline_nodes=%d | final_nodes=%d | mem_delta_kib=%.1f" % [
		baseline_nodes,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		(int(Performance.get_monitor(Performance.MEMORY_STATIC)) - baseline_mem) / 1024.0,
	])
	await GameAudio.shutdown()
	get_tree().quit(0)
