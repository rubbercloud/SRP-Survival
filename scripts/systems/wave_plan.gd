class_name WavePlan
extends RefCounted

const ROWS := [
	[20,12,0,0,0],[25,18,0,0,0],[30,19,4,0,0],[30,22,8,0,0],[35,29,13,0,1],
	[35,29,8,0,0],[40,32,10,0,0],[40,32,12,3,0],[45,31,14,5,0],[45,36,16,7,1],
	[45,39,16,5,0],[50,40,19,6,0],[50,42,21,7,0],[50,45,25,10,0],[55,54,29,12,1],
	[55,45,22,5,0],[60,48,24,6,0],[60,49,25,8,0],[60,52,28,9,0],[90,56,31,12,1],
]
const DIFFICULTIES := [
	[1,1,1,1,1,1],[1.15,1.1,1.05,1.03,1.1,1.1],[1.3,1.2,1.1,1.06,1.2,1.25],
	[1.5,1.35,1.15,1.09,1.35,1.5],[1.8,1.5,1.2,1.12,1.5,1.75],
]
const BOSSES := {5: 20.0, 10: 30.0, 15: 35.0, 20: 0.0}

static func counts(wave: int, difficulty: int) -> Array[int]:
	var row: Array = ROWS[wave - 1]
	var d: Array = DIFFICULTIES[difficulty]
	var total := roundi((row[1] + row[2] + row[3]) * d[2])
	var weights := [float(row[1]), row[2] * d[4], row[3] * d[5]]
	var sum: float = weights[0] + weights[1] + weights[2]
	var result: Array[int] = []
	var remainders: Array[float] = []
	var left := total
	for weight: float in weights:
		var quota := total * weight / sum
		result.append(floori(quota))
		remainders.append(quota - floorf(quota))
		left -= result.back()
	for i in left:
		var best := remainders.find(remainders.max())
		result[best] += 1
		remainders[best] = -1
	return result

static func reward(wave: int) -> int:
	return 10 + 5 * (wave - 1)
