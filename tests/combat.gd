extends Node

const Kart := preload("res://scenes/player.gd")
const Combat := preload("res://scenes/combat.gd")


func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var combat := main.get_node("Combat") as Combat
	combat.set_physics_process(false)
	GameState.phase = GameState.Phase.ACTIVE
	GameState.round_id = 1
	GameState.ticks = 9000
	GameState.roster = {
		1: {"slot":0,"name":"Nova","left":false,"kos":0,"deaths":0},
		2: {"slot":1,"name":"Bolt","left":false,"kos":0,"deaths":0}}
	GameState.changed.emit()
	var a := main._make_player(Vector3i(1,0,0)) as Kart
	var b := main._make_player(Vector3i(2,1,3)) as Kart
	main.players.add_child(a)
	main.players.add_child(b)
	a.set_physics_process(false)
	b.set_physics_process(false)
	a.position = Vector3(14,0,24)
	b.position = Vector3(16,0,24)
	await get_tree().physics_frame
	assert(combat.crates.size() == 9)
	combat._collect()
	assert(a.ammo != 0 and b.ammo == 0)
	var token := a.ammo
	combat._request(1,0,token)
	combat._request(1,0,token)
	assert(combat.requests.size() == 1)
	combat.requests.clear()
	GameState.ticks -= 479
	combat._collect()
	assert(b.ammo == 0)
	GameState.ticks -= 1
	combat._collect()
	assert(b.ammo > token)
	combat._request(2,0,token)
	assert(combat.requests.is_empty())

	# The near corner of the stack at (13,13) lies between blast and kart.
	b.position = Vector3(16.1,0,14.8)
	var hits := {}
	combat._blast(Vector3(13,1,15.1),1,hits)
	assert(not hits.has(2))
	b.shield_until = GameState.ticks - 120
	combat._blast(b.position + Vector3.UP,1,hits)
	assert(not hits.has(2))
	b.shield_until = -1
	combat._blast(b.position + Vector3.UP,2,hits)
	assert(hits[2] == [2])
	combat._kill(b,2)
	assert(GameState.roster[2].deaths == 1 and GameState.roster[2].kos == 0)
	assert(not b.model.visible and b.collision_layer == 0)
	GameState.ticks -= 180
	combat._revive(b)
	assert(b.hp == 100 and b.ammo == 0 and b.life == 1 and b.collision_layer == 2)
	assert(b.shield_until == GameState.ticks - 120)
	assert(b.position.x < 0 and b.position.z < 0)
	print("PASS crate contest, refill, duplicate fire, cover, shield, self-KO and far spawn")
	if OS.get_cmdline_user_args().has("preview"):
		a.position = Vector3(0,0,21)
		a.rotation.y = 0
		a.chase.rotation.y = 0
		b.position = Vector3(3,1.8,5)
		b.rotation.y = PI
		a._visuals(0.016)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/battle.png")
	get_tree().quit()
