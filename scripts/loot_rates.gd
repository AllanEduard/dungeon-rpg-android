extends RefCounted

const REGULAR_MATERIAL := 0.1
const MINION_MATERIAL := 0.05
const BOSS_MATERIAL := 1.0
const REGULAR_GEAR := 0.03
const MINION_GEAR := 0.01
const BOSS_GEAR := 0.4
const GUARANTEED_WEIGHTS := [48.99, 30.0, 15.0, 5.0, 1.0, 0.01]
const REGULAR_WEIGHTS := [1.28, 1.0, 0.5, 0.2, 0.018, 0.002]

static func rolls(chance: float, rng: RandomNumberGenerator) -> bool:
	return chance >= 1.0 or (chance > 0.0 and rng.randf() < chance)

static func rarity(weights: Array, boost: float, rng: RandomNumberGenerator) -> int:
	var adjusted := PackedFloat32Array(weights)
	for index in range(1, adjusted.size()):
		adjusted[index] *= boost
	return rng.rand_weighted(adjusted)
