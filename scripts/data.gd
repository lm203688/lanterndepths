extends RefCounted
class_name LanternData
## Single source of truth for Lantern Depths: content, tuning and store copy.

const VERSION := "1.0"
const APP_NAME := "Lantern Depths"
const SUBTITLE := "No-guess vault roguelite"
const STEPS_PER_ACT := 3
const ACT_COUNT := 3
const TOTAL_VAULTS := 9
const BASE_SONAR := 1
const DAILY_BASE_SCORE_BONUS := 0

const ACTS: Array = [
	{
		"key": "shallows",
		"numeral": "I",
		"name": "The Shallows",
		"tagline": "Moss-lit entry vaults",
		"color": "#4fd1c5",
		"grid": 7,
		"gloom": [7, 8, 9],
		"clear_score": 100,
		"vaults": ["Moss Gate", "Drowned Steps", "Toll-Keeper's Lock"],
	},
	{
		"key": "undertow",
		"numeral": "II",
		"name": "The Undertow",
		"tagline": "Cold water, older stones",
		"color": "#6ea8fe",
		"grid": 8,
		"gloom": [10, 11, 12],
		"clear_score": 150,
		"vaults": ["Bell Cistern", "Choir of Bells", "Bell-Warden's Lock"],
	},
	{
		"key": "crown",
		"numeral": "III",
		"name": "The Sunken Crown",
		"tagline": "The vault that drowned a king",
		"color": "#c084fc",
		"grid": 8,
		"gloom": [12, 13, 14],
		"clear_score": 200,
		"vaults": ["Last Stair", "Crown Antechamber", "The Sunken Crown"],
	},
]

const DELVER_ORDER := ["mira", "bram", "ysolde"]

const DELVERS: Dictionary = {
	"mira": {
		"name": "Mira",
		"epithet": "The Cartographer",
		"desc": "She mapped these halls before the water came. Mira trusts a wide opening and a steady count.",
		"trait": "Surveyor: every vault opens with 2 extra safe tiles revealed.",
		"palette": "#4fd1c5",
		"hp": 3,
		"sonar_bonus": 0,
		"survey_bonus": 2,
		"preflag_bonus": 0,
		"unlock": "",
	},
	"bram": {
		"name": "Bram",
		"epithet": "The Deep Ear",
		"desc": "He listens for the hollow ring of gloom. Bram carries fewer Vigils, but his ear finds safe stone.",
		"trait": "Deep Ear: starts every vault with 1 extra Sonar charge.",
		"palette": "#ffc857",
		"hp": 3,
		"sonar_bonus": 1,
		"survey_bonus": 0,
		"preflag_bonus": 0,
		"unlock": "reach_act2",
	},
	"ysolde": {
		"name": "Ysolde",
		"epithet": "The Red Thread",
		"desc": "She ties red thread to every gloom she hears. One knot is always waiting when she opens a vault.",
		"trait": "Red Thread: every vault starts with 1 gloom already flagged.",
		"palette": "#c084fc",
		"hp": 3,
		"sonar_bonus": 0,
		"survey_bonus": 0,
		"preflag_bonus": 1,
		"unlock": "win_run",
	},
}

const RELIC_ORDER := [
	"brass_compass", "echo_reed", "thread_spool", "warden_nail", "gilded_pick",
	"candle_stub", "pocket_sundial", "bone_chisel", "tally_cord", "tide_bell",
]

const RELICS: Dictionary = {
	"brass_compass": {
		"name": "Brass Compass",
		"desc": "+1 extra safe tile opened at the start of every vault.",
		"palette": "#ffc857",
		"icon": "compass",
		"tag": "SURVEY",
	},
	"echo_reed": {
		"name": "Echo Reed",
		"desc": "+1 Sonar charge in every vault.",
		"palette": "#4fd1c5",
		"icon": "reed",
		"tag": "SONAR",
	},
	"thread_spool": {
		"name": "Thread Spool",
		"desc": "Every vault starts with 1 extra gloom already flagged.",
		"palette": "#c084fc",
		"icon": "spool",
		"tag": "FLAG",
	},
	"warden_nail": {
		"name": "Warden's Nail",
		"desc": "Gain 1 max Vigil and heal 1 Vigil when you take it.",
		"palette": "#ff8a4c",
		"icon": "nail",
		"tag": "VIGIL",
	},
	"gilded_pick": {
		"name": "Gilded Pick",
		"desc": "+25% Sparks earned from clear rewards and bonuses.",
		"palette": "#ffc857",
		"icon": "pick",
		"tag": "SPARKS",
	},
	"candle_stub": {
		"name": "Candle Stub",
		"desc": "The first gloom hit in each Act costs no Vigil.",
		"palette": "#ffd166",
		"icon": "candle",
		"tag": "WARD",
	},
	"pocket_sundial": {
		"name": "Pocket Sundial",
		"desc": "+50 Renown for every vault cleared.",
		"palette": "#6ea8fe",
		"icon": "sundial",
		"tag": "SCORE",
	},
	"bone_chisel": {
		"name": "Bone Chisel",
		"desc": "+40 bonus Renown for every flawless vault.",
		"palette": "#e8dcc0",
		"icon": "chisel",
		"tag": "SCORE",
	},
	"tally_cord": {
		"name": "Tally Cord",
		"desc": "+6 Renown for every correct flag at vault clear.",
		"palette": "#ff9f68",
		"icon": "cord",
		"tag": "SCORE",
	},
	"tide_bell": {
		"name": "Tide Bell",
		"desc": "Heal 1 Vigil whenever a vault is cleared.",
		"palette": "#4fd1c5",
		"icon": "bell",
		"tag": "HEAL",
	},
}

const CHARM_ORDER := ["wax", "wick", "survey", "echo", "ward", "purse"]

const CHARMS: Dictionary = {
	"wax": {
		"name": "Thick Wax",
		"desc": "Gain 1 extra max Vigil.",
		"palette": "#ff8a4c",
		"icon": "candle",
		"costs": [840],
		"values": [0, 1],
		"unit": "Vigil",
	},
	"wick": {
		"name": "Long Wick",
		"desc": "+10% Sparks per rank.",
		"palette": "#ffc857",
		"icon": "pick",
		"costs": [360, 1080, 2160, 3480],
		"values": [0, 10, 20, 30, 40],
		"unit": "% Sparks",
	},
	"survey": {
		"name": "Survey Kit",
		"desc": "+1 opening tile per vault per rank.",
		"palette": "#4fd1c5",
		"icon": "compass",
		"costs": [480, 1440, 2880],
		"values": [0, 1, 2, 3],
		"unit": "tile",
	},
	"echo": {
		"name": "Echo Horn",
		"desc": "+1 Sonar charge per vault per rank.",
		"palette": "#6ea8fe",
		"icon": "reed",
		"costs": [600, 1980],
		"values": [0, 1, 2],
		"unit": "Sonar",
	},
	"ward": {
		"name": "Ward Polish",
		"desc": "Absorbs the first gloom hit each run.",
		"palette": "#ffd166",
		"icon": "candle",
		"costs": [1260],
		"values": [0, 1],
		"unit": "hit",
	},
	"purse": {
		"name": "Warden's Purse",
		"desc": "+2 Sparks per flawless vault per rank.",
		"palette": "#c084fc",
		"icon": "bell",
		"costs": [420, 1200, 2460],
		"values": [0, 2, 4, 6],
		"unit": "Sparks",
	},
}

const ACHIEVEMENTS: Dictionary = {
	"first_light": {"name": "First Light", "desc": "Clear your first vault."},
	"vaultbreaker": {"name": "Vaultbreaker", "desc": "Clear all nine vaults in one run."},
	"quiet_hands": {"name": "Quiet Hands", "desc": "Clear a vault without spending Sonar."},
	"relic_keeper": {"name": "Packed Satchel", "desc": "Hold five relics at once."},
}

const HELP_PAGES: Array = [
	{
		"title": "Read the Stones",
		"art": "dig",
		"lines": [
			"Tap a covered tile to dig it. A safe tile shows a number.",
			"A number counts the gloom tiles that touch it, up to eight neighbors.",
			"An empty safe tile opens its neighbors for free.",
		],
	},
	{
		"title": "Mark the Gloom",
		"art": "flag",
		"lines": [
			"Switch to FLAG mode, then tap a covered tile to pin it.",
			"Pinned tiles stay covered. Tap again in FLAG mode to remove a pin.",
			"A wrong pin hides safe stone. Remove it before you can clear the vault.",
		],
	},
	{
		"title": "Every Board Is Fair",
		"art": "fair",
		"lines": [
			"Each vault is built so simple counting can finish it. You never need a blind guess.",
			"When counting stalls, spend one Sonar charge to open a safe tile.",
			"Sonar picks a hidden safe tile beside your open ground.",
		],
	},
	{
		"title": "Descend Three Acts",
		"art": "acts",
		"lines": [
			"Clear three vaults in each Act. Each Act is deeper and denser than the last.",
			"A gloom hit costs one Vigil. Lose every Vigil and the run ends.",
			"Win a vault to pick one of three relics for the rest of the run.",
		],
	},
]

const TIPS: Array = [
	"A 1 touches one gloom. Pin it, then dig its covered neighbors.",
	"Tap SONAR when counting stalls. It opens a safe tile beside your ground.",
	"FLAG mode pins gloom. Switch back to DIG to open safe tiles.",
	"Flawless vaults pay extra Sparks. One clean count is worth two risks.",
	"A wrong flag blocks a safe tile. Clear it and the count resumes.",
	"Candle Stub absorbs the first gloom hit in each Act. It re-arms when you descend.",
	"Daily Descent shares one date-seeded run and turns your Charms off.",
]

const METADATA_COPY := {
	"name": "Lantern Depths",
	"subtitle": "No-guess vault roguelite",
	"promo": "Dig by logic. Light the dark. Every vault can be solved without a guess.",
	"keywords": "minesweeper roguelike,logic puzzle,offline game,dungeon crawl,roguelite,no guess",
	"short": "A no-guess minesweeper roguelite. Clear nine vaults across three Acts by counting gloom, pinning tiles and spending Sonar. Offline, premium, no ads, no IAP.",
}


static func act(a: int) -> Dictionary:
	return ACTS[clampi(a, 0, ACT_COUNT - 1)]


static func delver(gid: String) -> Dictionary:
	return DELVERS.get(gid, DELVERS["mira"])


static func relic(rid: String) -> Dictionary:
	return RELICS.get(rid, RELICS["brass_compass"])


static func charm(cid: String) -> Dictionary:
	return CHARMS.get(cid, CHARMS["wax"])


static func charm_max_rank(cid: String) -> int:
	return int(charm(cid)["costs"].size())


static func vault_name(act_idx: int, step_idx: int) -> String:
	var a: Dictionary = act(act_idx)
	return String(a["vaults"][clampi(step_idx, 0, STEPS_PER_ACT - 1)])


static func vault_grid(act_idx: int, step_idx: int) -> int:
	var a: Dictionary = act(act_idx)
	return int(a["grid"])


static func vault_gloom(act_idx: int, step_idx: int) -> int:
	var a: Dictionary = act(act_idx)
	return int(a["gloom"][clampi(step_idx, 0, STEPS_PER_ACT - 1)])


static func date_seed(date_str: String) -> int:
	var h: int = 2166136261
	for i in range(date_str.length()):
		h = int((h ^ date_str.unicode_at(i)) * 16777619) & 0x7fffffff
	return h


static func achievement_name(aid: String) -> String:
	return String(ACHIEVEMENTS.get(aid, {"name": aid})["name"])