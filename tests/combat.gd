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
	combat.roll = func() -> int: return 0
	GameState.phase = GameState.Phase.ACTIVE
	GameState.round_id = 1
	GameState.ticks = 9000
	GameState.roster = {
		1: {"slot":0,"paint":0,"name":"Nova","left":false,"kos":0,"deaths":0},
		2: {"slot":1,"paint":3,"name":"Bolt","left":false,"kos":0,"deaths":0}}
	GameState.changed.emit()
	var a := main._make_player(Vector3i(1,0,0)) as Kart
	var b := main._make_player(Vector3i(2,1,3)) as Kart
	main.players.add_child(a)
	main.players.add_child(b)
	a.set_physics_process(false)
	b.set_physics_process(false)
	await get_tree().physics_frame
	# Two boosted drivers must stop at the bumpers even while holding throttle.
	a.position = Vector3(0,0.01,31)
	b.position = Vector3(0,0.01,23)
	b.rotation.y = PI
	a.rotation.y = 0
	for kart in [a,b]:
		kart.boost = 72
		kart.speed = Kart.BOOST_SPEED
		kart.velocity = -kart.basis.z * Kart.BOOST_SPEED
	for tick in 30:
		await get_tree().physics_frame
		a._step(Vector3(0,1,0))
		b._step(Vector3(0,1,0))
		assert(a.position.z - b.position.z >= 1.98, "Karts passed through each other")
	assert(a.position.distance_to(b.position) < 2.12)
	assert(absf(a.speed) < 1 and absf(b.speed) < 1)
	for tick in 45:
		await get_tree().physics_frame
		a._step(Vector3(0,-1,0))
	assert(a.position.distance_to(b.position) > 4.0, "Cannot reverse away from contact")
	print("PASS boosted head-on contact and reverse escape")
	for kart in [a,b]:
		kart.boost = 0
		kart.speed = 0
		kart.velocity = Vector3.ZERO
		kart.rotation.y = 0
	a.position = Vector3(19,0,24)
	b.position = Vector3(21,0,24)
	await get_tree().physics_frame
	assert(combat.crates.size() == 15)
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

	# The freight stack at (34, 13) lies between blast and kart.
	b.position = Vector3(37.2,0,13.0)
	var hits := {}
	combat._blast(Vector3(30.8,1,13.0),1,hits,60,8.0)
	assert(not hits.has(2))
	b.shield_until = GameState.ticks - 120
	combat._blast(b.position + Vector3.UP,1,hits)
	assert(not hits.has(2))
	b.shield_until = -1
	combat._blast(b.position + Vector3.UP,2,hits)
	assert(hits[2] == {2:60})
	combat._kill(b,2)
	assert(GameState.roster[2].deaths == 1 and GameState.roster[2].kos == 0)
	assert(not b.model.visible and b.collision_layer == 0)
	GameState.ticks -= 180
	var b_pad := combat._revive(b)
	assert(b_pad >= 0 and b.hp == 100 and b.ammo == 0 and b.life == 1 and b.collision_layer == 2)
	assert(b.shield_until == GameState.ticks - 120)
	assert(b.position.distance_to(a.position) > 10.0)
	print("PASS crate contest, refill, duplicate fire, cover, shield, self-KO and far spawn")
	if OS.get_cmdline_user_args().has("preview"):
		if OS.get_cmdline_user_args().has("low"):
			Preferences.low = true
			Preferences.reduced = true
			Preferences.apply()
		a.position = Vector3(0,0,21)
		a.rotation.y = 0
		a.chase.rotation.y = 0
		b.position = Vector3(3,1.8,5)
		b.rotation.y = PI
		combat._spawn(1,200,1,Vector3(-2.6,0.03,20),Vector3.ZERO,Combat.Weapon.MINE)
		combat._spawn(1,201,1,Vector3(2.8,1.6,17),Vector3.FORWARD,Combat.Weapon.CANNON)
		combat._spawn(1,202,1,Vector3(-3.5,1,15),Vector3.FORWARD*38,Combat.Weapon.ROCKET)
		combat._burst(Vector3(5.8,1.4,12))
		combat.shots[200].age = 48
		combat._mine_tick(200,combat.shots[200],{})
		a._visuals(0.016)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/battle-low.png" if Preferences.low else "res://.godot/battle.png")
		for preview_id in [200,201,202]:
			combat._end(1,preview_id,Vector3.ZERO,false)
	await _weapons(combat,a,b)
	await GameAudio.shutdown()
	get_tree().quit()


func _weapons(combat: Combat, a: Kart, b: Kart) -> void:
	GameState.set_physics_process(false)
	var totals := [0,0,0,0,0]
	for roll in 100:
		combat._grant(a,roll)
		totals[a.weapon] += 1
	assert(totals == [30,25,15,20,10])
	a.position = Vector3(0,0,22)
	a.rotation.y = PI/2
	b.position = Vector3(-8,0,22)
	b.shield_until = -1
	await get_tree().physics_frame
	await get_tree().physics_frame
	combat._grant(a,30)
	var token := a.ammo
	combat._launch(a)
	combat._launch(a)
	assert(a.charges == 5 and combat.shots.size() == 1)
	for i in 9:
		combat._advance()
	assert(b.hp == 80)
	GameState.ticks -= 9
	combat._request(1,a.life,token,1)
	assert(combat.requests.is_empty())
	combat._request(1,a.life,token,2)
	assert(combat.requests.size() == 1)
	combat.requests.clear()
	print("PASS weighted rolls, blaster damage, cooldown and stale sequence")

	b.position = Vector3(-4,0,22)
	await get_tree().physics_frame
	combat._grant(a,70)
	combat._launch(a)
	combat._launch(a)
	assert(a.charges == 1)
	for i in 12:
		combat._advance()
	assert(b.hp == 25)
	GameState.ticks -= 30
	a.rotation.y = -PI/2
	combat._launch(a)
	var bounced := false
	for i in 300:
		combat._advance()
		for shot: Dictionary in combat.shots.values():
			bounced = bounced or shot.bounces > 0
			assert(shot.bounces <= 3)
	assert(bounced and combat.shots.is_empty())
	print("PASS cannon impact, charge interval, bounce and expiry")

	a.position = Vector3(preload("res://scenes/switchyard.gd").HALF_X-1.6,0,22)
	a.rotation.y = PI/2
	combat._grant(a,55)
	combat._launch(a)
	assert(a.charges == 1 and combat.shots.is_empty())
	a.position = Vector3(0,0,22)
	b.position = Vector3(6,0,22)
	await get_tree().physics_frame
	combat._launch(a)
	assert(combat.shots.size() == 1)
	a.position = Vector3(-5,0,22)
	b.position = Vector3(2.25,0,22)
	for i in 47:
		combat._advance()
	assert(b.hp == 25)
	combat._advance()
	assert(b.hp == 0 and combat.shots.is_empty())
	print("PASS blocked mine placement, arming delay and detonation")
	combat._revive(b)
	b.shield_until = -1
	b.position = a.position + Vector3.RIGHT*2
	combat._grant(a,90)
	combat._launch(a)
	assert(combat._turbo(a))
	combat._advance()
	combat._advance()
	assert(b.hp == 50)
	assert(not combat._damage(a,2,100,{}))
	b.position.x += 3
	combat._advance()
	b.position.x -= 3
	combat._advance()
	assert(b.hp == 50)
	GameState.ticks -= 60
	b.position.x += 3
	combat._advance()
	b.position.x -= 3
	combat._advance()
	assert(b.hp == 0)
	a.position = Vector3(0,0,18)
	combat._collect()
	assert(a.ammo == 0)
	GameState.ticks -= 180
	combat._collect()
	assert(not combat._turbo(a) and a.ammo > 0)
	print("PASS turbo shielding, ram contact, pickup lockout and expiry")
