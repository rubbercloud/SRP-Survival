class_name WaveShop
extends RefCounted

const RATES := [[90,10,0,0],[75,23,2,0],[60,32,8,0],[45,35,18,2],[35,35,25,5],[25,35,30,10],[20,30,35,15]]
const PRICES := [[12,24,48,96],[8,16,32,64]]
var actor: Player
var offers: Array[Dictionary] = [{}, {}, {}, {}]
var items: Dictionary = {}
var owned: Dictionary = {}
var weapons: Array[WeaponData] = []
var banished: Dictionary = {}
var sealed: Dictionary = {}
var banish_left := 0
var eligible_weapons := {}
var eligible_items := {}
var wave := 1
var refreshes := 0
var rng := RandomNumberGenerator.new()

func setup(player: Player, seed_value: int) -> void:
	actor = player
	rng.seed = seed_value
	for base: WeaponData in ContentRegistry.weapons.values():
		for tier in range(1, 5):
			var data := base.duplicate() as WeaponData
			data.tier = tier
			weapons.append(data)
	items[&"trial_vitality"] = {"name": "임시 생명력", "tier": 1, "limit": 3,
		"stats": {CombatStats.Stat.MAX_HP: 2}}
	items[&"trial_luck"] = {"name": "임시 행운", "tier": 2, "limit": 2,
		"stats": {CombatStats.Stat.LUCK: 5}}
	for goal: AccountGoal in ContentRegistry.account_goals.values():
		if goal.kind == AccountGoal.Kind.ITEM:
			var definition := goal.item_definition.duplicate(true)
			definition.requires_unlock = true
			items[goal.id] = definition

static func price(category: int, tier: int, number: int) -> int:
	# Integer arithmetic, with positive half ties rounded up.
	return maxi(1, (PRICES[category][tier - 1] * (20 + number - 1) + 10) / 20)

func open(number: int) -> void:
	wave = number
	refreshes = 0
	_roll_unlocked()

func refresh_cost() -> int:
	return 4 + 2 * refreshes + 2 * ((wave - 1) / 5)

func refresh() -> bool:
	var cost := refresh_cost()
	if RunState.currency < cost or offers.all(func(offer): return offer.get("locked", false)):
		return false
	RunState.currency -= cost
	refreshes += 1
	_roll_unlocked()
	return true

func toggle_lock(index: int) -> void:
	if not offers[index].is_empty():
		offers[index].locked = not offers[index].locked

func _roll_unlocked() -> void:
	for i in 4:
		if not offers[i].get("locked", false):
			offers[i] = _roll(0 if i < 2 else 1)

func _roll(category: int) -> Dictionary:
	var buckets: Array = [[], [], [], []]
	if category == 0:
		for data in weapons:
			if not weapon_allowed(data):
				continue
			buckets[data.tier - 1].append(data)
	else:
		for id: StringName in items:
			if _item_allowed(id):
				buckets[items[id].tier - 1].append(id)
	var rates: Array = RATES[mini((wave - 1) / 3, 6)]
	var weights: Array[float] = []
	for i in 4:
		weights.append(0.0 if buckets[i].is_empty() else actor.combat.stats.rarity_weight(rates[i], i))
	var rank := _weighted(weights)
	if rank < 0:
		return {}
	var candidates: Array = buckets[rank]
	var candidate_weights: Array[float] = []
	for candidate in candidates:
		var equipped: bool = category == 0 and actor.weapon_system.slots.any(func(slot): return slot.data.id == candidate.id)
		candidate_weights.append(2.0 if equipped else 1.0)
	var candidate = candidates[_weighted(candidate_weights)]
	return {"category": category, "data": candidate, "price": price(category, rank + 1, wave), "locked": false}

func _weighted(weights: Array[float]) -> int:
	var total := 0.0
	for weight in weights:
		total += weight
	if total <= 0:
		return -1
	var roll := rng.randf() * total
	for i in weights.size():
		roll -= weights[i]
		if weights[i] > 0 and roll <= 0:
			return i
	return -1

func _item_allowed(id: StringName) -> bool:
	if not items.has(id):
		return false
	var definition: Dictionary = items[id]
	return (not definition.get("requires_unlock", false) or eligible_items.has(str(id))) \
		and (str(definition.get("character", "")) in ["", str(RunState.character_id)]) \
		and not banished.has(id) and not sealed.has(id) and owned.get(id, 0) < definition.limit

func can_buy(offer: Dictionary) -> bool:
	if offer.is_empty() or RunState.currency < offer.price:
		return false
	if offer.category == 1:
		return _item_allowed(offer.data)
	var system = actor.weapon_system
	return weapon_allowed(offer.data) and (system.slots.size() < 6 or _instant_merge_slot(offer.data) >= 0)

func _instant_merge_slot(data: WeaponData) -> int:
	if not _mergeable(data):
		return -1
	return actor.weapon_system.slots.find_custom(func(slot):
		return _compatible(slot.data, data))

func buy(index: int) -> bool:
	var offer := offers[index]
	if not can_buy(offer):
		return false
	var system = actor.weapon_system
	if offer.category == 1:
		owned[offer.data] = owned.get(offer.data, 0) + 1
		RunState.count("item_buy:" + str(offer.data))
		RunState.peak("item_stack:" + str(offer.data), owned[offer.data])
		_update_item_skills(offer.data)
		_update_items()
	elif system.slots.size() < 6:
		system.add_weapon(offer.data)
		system.slots.back().paid = offer.price
	else:
		var position := _instant_merge_slot(offer.data)
		RunState.count("merge:" + str(offer.data.id))
		var cost: int = system.slots[position].paid + offer.price
		system.replace_weapon(position, _next(offer.data))
		system.slots[position].paid = cost
	RunState.currency -= offer.price
	offers[index] = {}
	return true

func sell(index: int, confirmed: bool) -> bool:
	var system = actor.weapon_system
	if not confirmed or index < 0 or index >= system.slots.size():
		return false
	var revenue: int = system.slots[index].paid / 2
	system.remove_weapon(index)
	RunState.currency += revenue
	return true

func merge(first: int, second: int) -> bool:
	var system = actor.weapon_system
	if first == second or mini(first, second) < 0 or maxi(first, second) >= system.slots.size():
		return false
	var left = system.slots[first]
	var right = system.slots[second]
	if not _compatible(left.data, right.data):
		return false
	var result := _next(left.data)
	var paid: int = left.paid + right.paid
	system.replace_weapon(first, result)
	system.slots[first].paid = paid
	system.remove_weapon(second)
	RunState.count("merge:" + str(result.id))
	return true

func _compatible(first: WeaponData, second: WeaponData) -> bool:
	return first.id == second.id and first.tier == second.tier and _mergeable(first) and _mergeable(second)

func _mergeable(data: WeaponData) -> bool:
	return data.tier < 4 and not data.evolved

func _next(data: WeaponData) -> WeaponData:
	var result := data.duplicate() as WeaponData
	result.tier += 1
	return result

func evolve(index: int, recipe: Dictionary) -> bool:
	var system = actor.weapon_system
	if index < 0 or index >= system.slots.size():
		return false
	var slot = system.slots[index]
	var result := ContentRegistry.get_weapon(recipe.get("result", &""))
	var cost: int = recipe.get("cost", 0)
	if result == null or not weapon_allowed(result) or cost < 0 or RunState.currency < cost:
		return false
	if slot.data.tier < recipe.get("tier", 1) or wave < recipe.get("wave", 1) or RunState.enemies_killed < recipe.get("kills", 0):
		return false
	if recipe.has("character") and recipe.character != RunState.character_id:
		return false
	for stat: int in recipe.get("stats", {}):
		if actor.combat.stats.value(stat) < recipe.stats[stat]:
			return false
	for trait_id: int in recipe.get("traits", {}):
		var total: int = system.slots.filter(func(entry): return trait_id in entry.data.traits).size()
		if total < recipe.traits[trait_id]:
			return false
	for id: StringName in recipe.get("items", {}):
		if owned.get(id, 0) < recipe.items[id]:
			return false
	for id: StringName in recipe.get("consume", {}):
		if recipe.consume[id] < 0 or owned.get(id, 0) < recipe.consume[id]:
			return false
	result = result.duplicate()
	result.evolved = true
	var paid: int = slot.paid + cost
	for id: StringName in recipe.get("consume", {}):
		owned[id] -= recipe.consume[id]
		_update_item_skills(id)
	system.replace_weapon(index, result)
	system.slots[index].paid = paid
	RunState.currency -= cost
	RunState.count("evolve:" + str(result.id))
	_update_items()
	return true

func _update_items() -> void:
	var before := actor.max_health
	var modifiers := {}
	var elements := {}
	for id: StringName in owned:
		var item: Dictionary = items[id]
		for stat: int in item.get("stats", {}):
			modifiers[stat] = modifiers.get(stat, 0) + item.stats[stat] * owned[id]
		for element: int in item.get("elements", {}):
			elements[element] = elements.get(element, 0) + item.elements[element] * owned[id]
	actor.combat.element_bonus = elements
	actor.combat.stats.set_source(&"shop_items", modifiers)
	actor.health = minf(actor.max_health, actor.health + maxf(0, actor.max_health - before))
	actor.health_changed.emit(actor.health, actor.max_health)

func _update_item_skills(id: StringName) -> void:
	var source := StringName("item_%s" % id)
	actor.combat.skills.remove_source(actor, source)
	for stack in owned[id]:
		var skills: Array[CombatSkill] = []
		skills.assign(items[id].get("skills", []))
		actor.combat.skills.install(actor, skills, source)

func banish(index: int) -> bool:
	var offer := offers[index]
	if banish_left <= 0 or offer.is_empty() or offer.category != 1:
		return false
	banished[offer.data] = true
	banish_left -= 1
	RunState.count("banish")
	for i in 4:
		if offers[i].get("category") == 1 and offers[i].data == offer.data:
			offers[i] = {}
	return true

func weapon_allowed(data: WeaponData) -> bool:
	return (data.unlock_goals.is_empty() or eligible_weapons.has(str(data.id))) 		and (data.exclusive_character == &"" or data.exclusive_character == RunState.character_id)
