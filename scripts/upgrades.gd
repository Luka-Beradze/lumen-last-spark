extends RefCounted
## The upgrade catalogue and stat application logic for LUMEN.

const LIST := [
	{
		"id": "rapid", "title": "RAPID SPARK", "tag": "OFFENSE", "icon": "rapid", "max_level": 5,
		"desc": "Fire 18% faster.", "accent": Color(0.44, 0.95, 1.0),
	},
	{
		"id": "power", "title": "BRIGHT CORE", "tag": "OFFENSE", "icon": "power", "max_level": 5,
		"desc": "Bolts deal +5 damage.", "accent": Color(1.0, 0.82, 0.42),
	},
	{
		"id": "twin", "title": "TWIN FANG", "tag": "OFFENSE", "icon": "twin", "max_level": 4,
		"desc": "Fire +1 bolt in a wider fan.", "accent": Color(0.48, 1.0, 0.80),
	},
	{
		"id": "pierce", "title": "SPLITTING LIGHT", "tag": "OFFENSE", "icon": "pierce", "max_level": 3,
		"desc": "Bolts pierce +1 enemy.", "accent": Color(0.72, 0.58, 1.0),
	},
	{
		"id": "halo", "title": "GUARDING STAR", "tag": "OFFENSE", "icon": "halo", "max_level": 3,
		"desc": "Summon a burning star that orbits you.", "accent": Color(1.0, 0.86, 0.52),
	},
	{
		"id": "speed", "title": "ZEPHYR STEP", "tag": "MOBILITY", "icon": "speed", "max_level": 4,
		"desc": "Move 8% faster.", "accent": Color(0.52, 0.80, 1.0),
	},
	{
		"id": "dash", "title": "AFTERIMAGE", "tag": "MOBILITY", "icon": "dash", "max_level": 3,
		"desc": "Dash recharges 20% faster and burns for +14 damage.", "accent": Color(0.66, 0.72, 1.0),
	},
	{
		"id": "pulse", "title": "NOVA HEART", "tag": "MOBILITY", "icon": "pulse", "max_level": 4,
		"desc": "Pulse recharges 18% faster and reaches farther.", "accent": Color(0.40, 0.92, 0.96),
	},
	{
		"id": "magnet", "title": "STAR CALL", "tag": "UTILITY", "icon": "magnet", "max_level": 3,
		"desc": "Stardust magnet +45% range.", "accent": Color(1.0, 0.74, 0.38),
	},
	{
		"id": "vitality", "title": "KINDLED HEART", "tag": "SURVIVAL", "icon": "vitality", "max_level": 4,
		"desc": "+20 max vitality. Heal 20.", "accent": Color(1.0, 0.55, 0.66),
	},
	{
		"id": "armor", "title": "EMBER WARD", "tag": "DEFENSE", "icon": "armor", "max_level": 3,
		"desc": "Take 8% less damage.", "accent": Color(0.62, 0.78, 1.0),
	},
]


static func by_id(id: String) -> Dictionary:
	for d in LIST:
		if d.id == id:
			return d
	return LIST[0]


static func roll(levels: Dictionary, rng: RandomNumberGenerator, count: int = 3) -> Array:
	var pool: Array = []
	for d in LIST:
		if int(levels.get(d.id, 0)) < int(d.max_level):
			pool.append(d)
	# Seeded Fisher-Yates shuffle so runs remain reproducible.
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return pool.slice(0, mini(count, pool.size()))


static func apply(id: String, m) -> void:
	match id:
		"rapid":
			m.fire_rate *= 1.18
		"power":
			m.damage += 5.0
		"twin":
			m.multishot += 1
		"pierce":
			m.pierce += 1
		"halo":
			m.halo_count += 1
		"speed":
			m.move_speed *= 1.08
		"dash":
			m.player_dash_cd_max *= 0.80
			m.dash_damage += 14.0
		"pulse":
			m.player_pulse_cd_max *= 0.82
			m.pulse_radius += 18.0
		"magnet":
			m.magnet_radius *= 1.45
		"vitality":
			m.player_max_hp += 20.0
			m.player_hp = minf(m.player_max_hp, m.player_hp + 20.0)
		"armor":
			m.damage_reduction = minf(0.6, m.damage_reduction + 0.08)
