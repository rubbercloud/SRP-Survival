extends Node
## Run with godot --headless res://tests/dev01_combat.tscn after import.

const S = CombatStats.Stat
const E = CombatElements.Element
const PLAYER = preload("res://scenes/player/player.tscn")
const ENEMY = preload("res://scenes/enemies/enemy.tscn")

var failures := 0
var events := {"hit": 0, "damage": 0, "dodge": 0, "crit": 0, "kill": 0}
var player: Player
var enemy: CharacterBody2D

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	DamageSystem.hit.connect(func(_a, _t): events.hit += 1)
	DamageSystem.health_damaged.connect(func(_a, _t, _loss): events.damage += 1)
	DamageSystem.dodged.connect(func(_a, _t): events.dodge += 1)
	DamageSystem.critical_hit.connect(func(_a, _t): events.crit += 1)
	DamageSystem.killed.connect(func(_a, _t): events.kill += 1)
	player = PLAYER.instantiate()
	add_child(player)
	player.setup(ContentRegistry.get_character(&"sysadmin"))
	player.set_physics_process(false)
	player.weapon_system.set_physics_process(false)
	_check_stats_and_elements()
	_check_motion_and_fire()
	_check_damage()
	if failures == 0:
		print("DEV 01 PASS: stats, 49 matchups, input, motion, targeting, projectile, pursuit and damage")
	get_tree().quit.call_deferred(1 if failures else 0)

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("DEV 01 FAIL: " + label)

func _eq(actual: float, expected: float, label: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s (%s, expected %s)" % [label, actual, expected])

func _check_stats_and_elements() -> void:
	var stats := CombatStats.new()
	for index in 16:
		_eq(stats.value(index), 20 if index == 0 else 0, "default stat %d" % index)
	stats.set_source(&"test", {S.MAX_HP: -25, S.MOVE: -90, S.ATTACK_SPEED: -90,
		S.LIFESTEAL: 120, S.DODGE: 80, S.LUCK: 50, S.RANGE: -80, S.HARVEST: 3.9})
	_eq(stats.value(S.MAX_HP), 1, "HP floor")
	_eq(stats.move_speed(), 40, "movement floor")
	_eq(stats.attack_interval(1.0), 5.0, "attack speed floor")
	_eq(stats.attack_interval(0.001), 0.1, "minimum interval")
	_eq(stats.value(S.DODGE), 60, "dodge cap")
	_eq(stats.value(S.LIFESTEAL), 100, "lifesteal cap")
	_eq(stats.attack_range(10, 1, 1), 1, "range floor")
	_eq(stats.drop_chance(0.8), 1, "drop cap")
	_eq(stats.rarity_weight(10, 2), 22.5, "rarity luck")
	_eq(stats.harvest_reward(), 3, "harvest floor")
	_expect(not CombatElements.is_valid(CharacterData.new().element), "missing element is invalid")
	for attack in range(1, 8):
		for defense in range(1, 8):
			var expected := 1.0
			if attack == E.DIVINE:
				expected = 1.0 if defense == E.DIVINE else 1.5
			elif attack == defense:
				expected = 0.75
			elif attack <= E.WIND and defense <= E.WIND:
				var difference := posmod(defense - attack, 4)
				expected = 1.5 if difference == 1 else (0.75 if difference == 3 else 1.0)
			elif (attack == E.LIGHT and defense == E.DARK) or (attack == E.DARK and defense == E.LIGHT):
				expected = 1.5
			_eq(CombatElements.multiplier(attack, defense), expected, "matchup %d/%d" % [attack, defense])

func _check_motion_and_fire() -> void:
	player.position = Vector2(900, -200)
	player.input_direction = Vector2(0.3, 0.4)
	player._physics_process(1.0 / 60.0)
	_expect(player.position == Vector2(704, 16), "arena bounds include collision radius")
	_eq(player.velocity.length(), 100, "half strength diagonal movement")
	player.input_direction = Vector2.ZERO
	player._physics_process(1.0 / 60.0)
	_expect(player.velocity == Vector2.ZERO, "stop on zero input")
	var joystick := preload("res://scripts/ui/virtual_joystick.gd").new()
	add_child(joystick)
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.pressed = true
	joystick._gui_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(49.5, 0)
	joystick._gui_input(drag)
	_eq(joystick.get_direction().length(), 0.5, "joystick analog deflection")
	touch.pressed = false
	joystick._gui_input(touch)
	_expect(joystick.get_direction() == Vector2.ZERO, "joystick release")
	joystick.queue_free()

	var weapon = player.weapon_system
	weapon._physics_process(0.2)
	_eq(weapon._cooldown, 0, "no target keeps weapon ready")
	player.position = Vector2(360, 360)
	enemy = ENEMY.instantiate()
	enemy.position = Vector2(480, 360)
	add_child(enemy)
	var enemy_data: EnemyData = ContentRegistry.get_enemy(&"popup").duplicate()
	enemy_data.max_health = 200
	enemy.setup(enemy_data, player)
	enemy.set_physics_process(false)
	enemy._physics_process(1.0 / 60.0)
	_expect(enemy.velocity.x < 0, "enemy chases player")
	weapon._physics_process(1.0 / 60.0)
	_expect(weapon._cooldown > 0, "weapon fires on target appearance")
	var projectile: Projectile
	for node in get_children():
		if node is Projectile:
			projectile = node
	_expect(projectile != null, "existing projectile scene spawned")
	if projectile:
		var hp: float = enemy.health
		projectile._on_body_entered(enemy)
		_expect(enemy.health < hp, "projectile applies damage")

func _check_damage() -> void:
	player.combat.stats.set_source(&"test", {S.DAMAGE: 25, S.MELEE: 2, S.RANGED: 3,
		S.ELEMENT: 4, S.LIFESTEAL: 100, S.CRIT: 100, S.REGEN: 10})
	player.combat.element_bonus[E.LIGHT] = 30
	var weapon: WeaponData = player.weapon_system.weapon
	var attack := AttackSnapshot.capture(player, player.combat, E.LIGHT, 11,
		Vector3(1, 1, 1), weapon)
	_eq(attack.base_damage, 25, "base, coefficients and overall damage")
	_eq(attack.element_multiplier, 1.5, "matching weapon and bonus add")
	var other := AttackSnapshot.capture(player, player.combat, E.FIRE, 10)
	_eq(other.element_multiplier, 1, "different element neutral")
	player.combat.stats.set_source(&"test", {S.REGEN: 10})
	player.combat.element_bonus.clear()
	player.health = 5
	enemy.health = 200
	enemy.combat.element = E.DARK
	enemy.combat.resistance[E.LIGHT] = 25
	enemy.combat.stats.set_source(&"test", {S.ARMOR: 5})
	_eq(DamageSystem.resolve(attack, enemy), 63.28125, "snapshot crit and current defense")
	_eq(player.health, 6, "lifesteal on HP loss")
	_eq(events.crit, 1, "critical event")
	enemy.combat.immunities[E.LIGHT] = true
	var hit_count: int = events.hit
	var damage_count: int = events.damage
	_eq(DamageSystem.resolve(attack, enemy), 0, "element immunity")
	_eq(events.hit, hit_count + 1, "immune hit event")
	_eq(events.damage, damage_count, "immune has no HP damage event")
	enemy.combat.immunities.clear()
	enemy.combat.status.apply(StatusEffects.Kind.SHIELD, 100)
	_eq(DamageSystem.resolve(attack, enemy), 0, "full shield")
	_eq(player.health, 6, "no healing on full shield")
	enemy.combat.status.entries.clear()
	enemy.combat.status.apply(StatusEffects.Kind.SHIELD, 60)
	_eq(DamageSystem.resolve(attack, enemy), 3.28125, "partial shield")
	_eq(player.health, 6, "lifesteal global cooldown")
	player.combat.advance(0.1)
	enemy.health = 1.25
	_eq(DamageSystem.resolve(attack, enemy), 1.25, "overkill reports actual HP")
	_eq(DamageSystem.resolve(attack, enemy), 0, "dead target excluded")
	_eq(events.kill, 1, "death once")
	_eq(player.health, 7, "lifesteal cooldown expires")
	player.advance_regen(0.49)
	_eq(player.health, 7, "regen waits for full interval")
	player.advance_regen(0.01)
	_eq(player.health, 8, "regen restores one HP")

	var incoming := AttackSnapshot.capture(enemy, enemy.combat, E.DARK, 0.1)
	player.combat.resistance[E.DARK] = 999
	player.combat.stats.set_source(&"test", {S.ARMOR: 1000})
	player.combat.status.apply(StatusEffects.Kind.SHIELD, 2)
	_eq(DamageSystem.resolve(incoming, player), 0, "shield fully absorbs minimum")
	_eq(player.combat.hit_immunity_remaining, 0, "full shield gives no immunity")
	player.combat.status.entries.clear()
	player.combat.status.apply(StatusEffects.Kind.SHIELD, 0.25)
	_eq(DamageSystem.resolve(incoming, player), 0.75, "minimum before shield")
	_eq(player.combat.hit_immunity_remaining, 0.5, "player immunity duration")
	player.combat.advance(0.49)
	_eq(DamageSystem.resolve(incoming, player), 0, "still immune before 0.5 seconds")
	player.combat.advance(0.011)
	_eq(DamageSystem.resolve(incoming, player), 1, "minimum damage after immunity")
	player.combat.advance(0.5)
	player.combat.stats.set_source(&"test", {S.DODGE: 60})
	var old_dodges: int = events.dodge
	CombatRng.rng.seed = 7
	for attempt in 20:
		player.health = 20
		player.combat.hit_immunity_remaining = 0
		DamageSystem.resolve(incoming, player)
		if events.dodge > old_dodges:
			_eq(player.health, 20, "dodge avoids HP loss")
			_eq(player.combat.hit_immunity_remaining, 0, "dodge gives no immunity")
			break
	_expect(events.dodge > old_dodges, "seeded dodge event")
