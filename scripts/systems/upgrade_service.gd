## Applies upgrade effects to the player/weapons, for both layers.
##
## Centralizing effect application here means adding a new stat modifier is a
## matter of adding one `match` branch — the player and weapon scripts never
## need to know about every possible upgrade.
##
## Not an autoload: it's a stateless static helper.
class_name UpgradeService
extends RefCounted

## Layer B: fold every purchased permanent upgrade into the player's base stats.
## `player` is typed as Node (not Player) on purpose: it avoids a cyclic
## class dependency (Player -> UpgradeService -> Player) that can stop every
## script from compiling and leave you with a blank screen.
static func apply_permanent_stats(player: Node) -> void:
	for u in ContentRegistry.get_permanent_upgrades():
		var level := MetaProgress.get_permanent_level(u.id)
		if level <= 0:
			continue
		match u.effect:
			UpgradeData.Effect.MAX_HEALTH:
				player.max_health += u.value * level
			UpgradeData.Effect.MOVE_SPEED:
				_apply_speed(player, u, level)
			UpgradeData.Effect.WEAPON_DAMAGE:
				# Base-damage bonus is read by the weapon system at fire time.
				player.weapon_system.base_damage_mult += u.value * level
			_:
				pass  # Other permanent effects are handled outside the run.

## Layer A: apply a run card the moment the player picks it on level-up.
static func apply_run_card(player: Node, card: UpgradeData) -> void:
	# Untyped on purpose: `player` is a Node here (to avoid a cyclic class
	# dependency), so the type of weapon_system can't be inferred with `:=`.
	var ws = player.weapon_system
	match card.effect:
		UpgradeData.Effect.NEW_WEAPON:
			ws.equip(ContentRegistry.get_weapon(card.value_id))
		UpgradeData.Effect.WEAPON_DAMAGE:
			ws.damage_mult += card.value if card.is_percent else 0.0
			if not card.is_percent:
				ws.damage_flat += card.value
		UpgradeData.Effect.WEAPON_FIRE_RATE:
			ws.fire_rate_mult += card.value
		UpgradeData.Effect.WEAPON_COUNT:
			ws.bonus_count += int(card.value)
		UpgradeData.Effect.WEAPON_RANGE:
			ws.range_mult += card.value
		UpgradeData.Effect.MOVE_SPEED:
			player.move_speed *= (1.0 + card.value) if card.is_percent else 1.0
			if not card.is_percent:
				player.move_speed += card.value
		UpgradeData.Effect.MAX_HEALTH:
			player.add_max_health(card.value)
		UpgradeData.Effect.MAGNET_RANGE:
			player._set_magnet_radius(player.pickup_radius + card.value)
		UpgradeData.Effect.REGEN:
			player.regen_per_second += card.value
		_:
			push_warning("[UpgradeService] Unhandled run card effect: %s" % card.effect)

static func _apply_speed(player: Node, u: UpgradeData, level: int) -> void:
	if u.is_percent:
		player.move_speed *= (1.0 + u.value * level)
	else:
		player.move_speed += u.value * level
