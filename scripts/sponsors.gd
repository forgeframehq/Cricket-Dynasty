extends RefCounted
# Sponsors (Sudhi, 2026-12-19: like Football Dynasty). Four deals per franchise: shirt front, shirt back, stadium
# naming rights and the kit partner. Each slot gets three offers (guaranteed money, a mix, or mostly bonuses for
# reaching the playoffs and winning the title). Money goes to the BANK, never to the auction purse.
# Brands are fictional (the 30-logo set made for Football Dynasty, white artwork in assets/sponsors).

const BRANDS = [["Novajet", "Airline"], ["Veltra", "Sportswear"], ["Aurum Bank", "Bank"], ["Kestrel Air", "Airline"],
	["Pulsedyn", "Energy drink"], ["Apex Motors", "Cars"], ["Terraspark", "Telecom"], ["Bluehaven", "Insurance"],
	["Orbitel", "Telecom"], ["Fusionx", "Sportswear"], ["Ironpeak", "Cement"], ["Solaris Energy", "Power"],
	["Nexora", "Fintech"], ["Zentro", "Mobile phones"], ["Corvus", "Security"], ["Halcyon", "Hotels"],
	["Voltaic", "Electric scooters"], ["Meridian", "Paints"], ["Quanta", "Electronics"], ["Titanforge", "Steel"],
	["Lumen", "Lighting"], ["Skylark", "Travel"], ["Riverstone", "Real estate"], ["Onyx Tech", "Laptops"],
	["Atlas Freight", "Logistics"], ["Emberly", "Tea"], ["Northgate", "Investments"], ["Vanta", "Sportswear"],
	["Kairos", "Watches"], ["Crestline", "Insurance"]]
const KIT_BRANDS = ["Veltra", "Fusionx", "Vanta", "Kairos"]
# seven boxes like a real T20 franchise (Sudhi 2026-12-19); naming rights only once the stadium is level 4 or more
const SLOTS = ["shirt", "back", "sleeve", "helmet", "boards", "naming", "kit"]
const SLOT_NAMES = {"shirt": "Shirt front", "back": "Shirt back", "sleeve": "Sleeve", "helmet": "Helmet and cap",
	"boards": "Stadium boards", "naming": "Stadium naming rights", "kit": "Kit partner"}
const SLOT_SHARE = {"shirt": 0.30, "back": 0.10, "sleeve": 0.07, "helmet": 0.09, "boards": 0.10, "naming": 0.20, "kit": 0.14}
const NAMING_LEVEL = 4


static func slots_for(c: Dictionary) -> Array:
	return SLOTS.filter(func(sl): return sl != "naming" or int(c.get("fac", {}).get("stadium", 1)) >= NAMING_LEVEL)
const TYPES = [["Guaranteed", 1.0, 0.0, 3], ["Balanced", 0.75, 0.6, 2], ["Win bonus", 0.45, 1.6, 1]]


static func logo(nm: String) -> Texture2D:
	var path = "res://assets/sponsors/%s.png" % nm.to_lower().replace(" ", "_")
	return load(path) if ResourceLoader.exists(path) else null


static func season_value(c: Dictionary, lg: Dictionary) -> float:
	# what the franchise's commercial pull is worth in a season (the same scale the AI franchises earn)
	return (400000 + float(c.rep) * 30000) * (0.8 + c.fac.commercial * 0.15) * [0, 0.4, 0.8, 1.6][int(lg.tier)]


static func offers(c: Dictionary, lg: Dictionary, slot: String, seed_v: int) -> Array:
	var r = RandomNumberGenerator.new()
	r.seed = seed_v
	var base = season_value(c, lg) * SLOT_SHARE[slot]
	var pool = KIT_BRANDS.duplicate() if slot == "kit" else BRANDS.map(func(b): return b[0]).filter(func(n): return not n in KIT_BRANDS)
	var taken = []
	for k in c.get("sponsors", {}):
		taken.append(str(c.sponsors[k].brand))
	pool = pool.filter(func(n): return not n in taken)
	var out = []
	for t in TYPES:
		if pool.is_empty():
			break
		var i = r.randi() % pool.size()
		var nm = pool[i]
		pool.remove_at(i)
		var yr = int(G.nice(base * t[1] * r.randf_range(0.92, 1.08)))
		out.append({"brand": nm, "slot": slot, "type": t[0], "per_year": yr, "years": t[3],
			"playoffs": int(G.nice(base * t[2] * 0.35)), "title": int(G.nice(base * t[2]))})
	return out


static func sector(nm: String) -> String:
	for b in BRANDS:
		if b[0] == nm:
			return b[1]
	return ""


static func refresh_offers(c: Dictionary, lg: Dictionary):
	# open slots get three offers each (kept until the slot is filled)
	if not c.has("sponsors"):
		c["sponsors"] = {}
	if not c.has("sp_offers"):
		c["sp_offers"] = {}
	for slot in slots_for(c):
		if not c.sponsors.has(slot) and not c.sp_offers.has(slot):
			c.sp_offers[slot] = offers(c, lg, slot, int(G.s.year) * 131 + c.id * 17 + slot.hash())


static func sign_deal(c: Dictionary, slot: String, i: int):
	var o = c.sp_offers[slot][i]
	c.sponsors[slot] = o.duplicate()
	c.sponsors[slot]["left"] = int(o.years)
	c.sp_offers.erase(slot)


static func open_slots(c: Dictionary) -> Array:
	return slots_for(c).filter(func(sl): return not c.get("sponsors", {}).has(sl))


static func season_pay(c: Dictionary, lg: Dictionary) -> int:
	# the start of the season: unsigned slots get the safest offer (the board signs it), then every deal pays its year
	refresh_offers(c, lg)
	var signed = []
	for slot in slots_for(c):
		if not c.sponsors.has(slot) and c.sp_offers.has(slot) and not c.sp_offers[slot].is_empty():
			sign_deal(c, slot, 0)
			signed.append("%s (%s)" % [c.sponsors[slot].brand, SLOT_NAMES[slot].to_lower()])
	if not signed.is_empty():
		G.msg("The board signed sponsors", "No deal was chosen in time, so the board took the guaranteed offers: %s." % ", ".join(signed), "club", null, true)
	var t = 0
	for slot in c.sponsors:
		t += int(c.sponsors[slot].per_year)
	return t


static func season_end(c: Dictionary, lg: Dictionary, finish: int, champion: bool) -> int:
	# bonuses for the playoffs and the title, then a year off every deal; finished deals open their slot again
	var bonus = 0
	for slot in c.get("sponsors", {}).keys():
		var d = c.sponsors[slot]
		if finish <= 4:
			bonus += int(d.get("playoffs", 0))
		if champion:
			bonus += int(d.get("title", 0))
		d.left = int(d.left) - 1
		if d.left <= 0:
			c.sponsors.erase(slot)
	if not open_slots(c).is_empty():
		refresh_offers(c, lg)
		G.msg("Sponsor deals to sign", "%d sponsor slot%s open for next season. Pick the offers on the Sponsors tab." % [open_slots(c).size(), "" if open_slots(c).size() == 1 else "s are"], "club", null, true)
	return bonus
