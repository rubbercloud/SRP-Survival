class_name WaveGrowth
extends RefCounted

const RATES := [[100,0,0,0],[75,25,0,0],[60,30,10,0],[50,30,18,2],[40,35,20,5],[30,35,25,10],[20,35,30,15]]
const VALUES := [[3,5,8,12],[1,2,3,4],[1,2,3,4],[5,8,12,20],[2,3,5,8],[2,3,5,8],[2,3,5,8],[5,8,12,20],
	[3,6,9,12],[10,20,30,50],[1,2,3,4],[3,5,8,12],[3,6,9,12],[5,10,15,20],[5,8,12,20],[1,2,4,6]]
const NAMES := ["최대 HP","재생","흡수","피해","근접","원거리","속성","공격속도",
	"치명타","사거리","방어","회피","이동속도","행운","수확","공학"]
var rng := RandomNumberGenerator.new()
var options: Array[Dictionary] = []
var refreshes := 0

func draw_options(level: int) -> void:
	var pool := range(16)
	options.clear()
	var rates: Array = RATES[mini(level / 5, 6)]
	for i in 4:
		var stat: int = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var roll := rng.randi_range(1, 100)
		var rank := 0
		while roll > rates[rank]:
			roll -= rates[rank]
			rank += 1
		options.append({"stat": stat, "tier": rank, "value": VALUES[stat][rank]})

func cost() -> int:
	return 5 + 2 * refreshes

func refresh() -> bool:
	if RunState.choices.is_empty() or RunState.currency < cost():
		return false
	RunState.currency -= cost()
	refreshes += 1
	draw_options(RunState.choices.front())
	return true

func choose(actor: Player, index: int) -> bool:
	if RunState.choices.is_empty() or index < 0 or index >= options.size():
		return false
	var choice := options[index]
	var before := actor.max_health
	actor.combat.stats.add_modifier(&"level_up", choice.stat, choice.value)
	actor.health = minf(actor.max_health, actor.health + maxf(0, actor.max_health - before))
	actor.health_changed.emit(actor.health, actor.max_health)
	RunState.choices.pop_front()
	refreshes = 0
	options.clear()
	return true
