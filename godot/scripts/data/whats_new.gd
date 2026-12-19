class_name WhatsNew
extends RefCounted
## "What's new" (0.11.2): shown once on the title after an update to a profile that has played, listing what changed
## in every version since the one it last saw (Save.data.seen_version). A new profile never sees it (the tutorial
## covers it), and it can be reread from Captain Brask's page. Newest first; keep each version to a few lines.

const NOTES := {
	"0.14.0": [
		["Acts I and II are free", "Acts I and II stay free. Acts III and IV are free on Saturdays and Sundays, by your phone's clock."],
		["The coffee unlock", "One purchase through Google Play opens Acts III and IV every day, Act V, Torment, the Atlas, Greater Rifts and the pinnacle. It is bought once and is yours on that Google account. Locked pages show a lock and open one offer page."],
		["Nothing is lost", "Your save is not touched. A Torment you had earned is kept and returns when you unlock; until then runs use Torment 0. A run in progress is never stopped."],
		["Works offline", "Once unlocked, the game stays unlocked without a connection. The sideload APK has no store, so its offer page says to buy in the Play Store version."],
	],
	"0.13.0": [
		["A wall of bodies", "Packs now hold the screen edge behind rift tears, then charge together. Lockdown waves stream in from breaches instead of appearing all at once."],
		["Threats you can tell apart", "Wardens, Mortars, Firebrands, Hunters and seals each have their own icon, colour and sound."],
		["Bosses turn at half life", "Each act boss roars at half life. In Acts II to V it also calls its pack and gains a new attack. In the bot's runs a Normal fight lasts about a minute to a minute and a half. Act V hits harder late."],
		["Torment adds a rule", "Each tier adds a rule: earlier threats, elite-led packs, a third Lockdown, bursting elites, seals in every act and faster charges. Torment's life and damage rise more gently."],
		["Fragments you can spot", "Rupture, Greed and Dread fragments are white-cored shards with a ring and an icon in their own colour, and picking one up tells you how many of the three you hold."],
		["A less bright late screen", "The ice is darker, hit flashes take the act's colour, and plain damage numbers hide after 4:00 unless you turn them on in Options. Threat warnings are toned down where they pile up: late frames are about half as white, but not every one is under the 15% aim."],
	],
	"0.12.2": [
		["A new name", "Shardfall is now Broken Skies: Rift Survivors. Broken Skies is a series, and Rift Survivors is one game in it. To carry your progress over, use Copy save in the old app, then Paste save in this one."],
	],
	"0.12.1": [
		["Solid ground", "You and the foes stand on frozen water, and the seal's gap and colour are easier to read."],
		["A cleaner screen", "Tips and subtitles stay out of the fight, repeated messages merge, and fewer damage numbers pile up."],
		["Fury and low life", "The low-life warning shows through Berserk. A full meter starts Berserk on an execution, and Brask teaches it."],
		["Mortars and Firebrands act", "They have more life and act sooner, so you see their shells and fire lines before they fall."],
		["Echoes, saves and About", "A run keeps at most 6 hoard Echoes, and three unlocks are now skill goals. Your save keeps a backup copy, and Copy report adds a play log. An About page lists licences."],
	],
	"0.12.0": [
		["More foes reach you", "From 2:00 they come in packs, many of them ahead of you, supply follows your kills, and weapons aim at what you can see."],
		["Real threats", "Late in each act Wardens and Hunter packs make you move; Mortars join in Act II, Firebrands in III and a slamming seal in IV."],
		["Lockdowns", "Twice an act (once in Act I) a ring seals you in for three waves and a mini-champion. Win it and the ring opens."],
		["Fury", "Kill in a chain to build Fury. Walk into a staggered elite to execute it; a full meter starts Berserk."],
		["A heavier score", "The runs now play fast industrial metal, about 140 to 170 BPM, that climbs with the fight. The title and Camp keep their somber bed."],
	],
	"0.11.8": [
		["A sharper title screen", "Menu frames and the crest are drawn at phone resolution, and your exile stands whole and lit."],
		["Smoother menus", "Every page fades in, Back and the Codex open faster, and picking an exile no longer stutters."],
		["A title in time", "The camera glides between screens, and the exile and the rift keep time with the music."],
		["Taps you can feel", "Menu buttons click on time and give a light buzz (Haptics in Options), the Whisperer's cards too."],
	],
	"0.11.7": [
		["A first gift at the Camp", "Doran tempers your first weapon for free, and Sella's Magic gear costs half as much."],
		["Every boss warns you", "The Rogue Exile and the Shard Herald now sound before they strike; the boss music changes halfway."],
		["Clearer fights", "Act IV's foes stand out from its rocks, and danger zones no longer paint over your hero's silhouette."],
	],
	"0.11.6": [
		["A new score", "Electronic music for each act that rises with the fight, brings in the boss and sinks when life runs low."],
		["Sounds that tell things apart", "Each weapon, element hit, reaction, death and pickup has its own sound; boss attacks warn you."],
		["Always find your hero", "No more blinking when hit, your ring shows over the pack, and danger zones no longer paint over you."],
		["A clearer HUD", "Buffs show their names, the light meter is labelled, the streak says what it gives, and Pause has How to play."],
	],
	"0.11.5": [
		["Cards you can compare", "Weapon cards show their numbers, a weapon to level is in every deal, and evolving comes about level 11."],
		["A clearer camp", "Stations say what you can afford, wins name what they unlock, and the Shard Web lists what you can take."],
		["Danger you can see", "Enemy shots and danger zones draw over your own fire and the bodies in them; foes squash when hit."],
		["A truer world", "Trees, rocks and bushes are no longer black holes, each act has its own light, and contrast is back."],
	],
	"0.11.4": [
		["Colours you can tell apart", "New element, rarity and currency colours, checked for colour blindness; statuses glow in their real colours."],
		["A brighter fight", "Lighter scenes, no more white blob on burning foes, and your hero and the foes stand out from the ground."],
		["A gentler start", "One tip at a time, the goal stated, Rift Gates and flask 2 explained, and Next: Act II after a win."],
		["Easier to use", "Bigger buttons, text that fits, subtitles you can read, two taps for what cannot be undone."],
	],
	"0.11.3": [
		["What's new", "This page: after an update, what changed since you last played. Captain Brask can show it again."],
		["The smith's numbers", "Doran shows each weapon's level-1 hit now and after the next temper."],
		["Named hybrids", "Mother Kiln lists the six weapon pairs that fuse into something new."],
	],
	"0.11.2": [
		["Salvage on the way", "Nim can break down weak Normal or Magic finds as you pick them up. Set it at his bench."],
		["New finds marked", "Items found since your last look are marked NEW on the Gear page, and the stash shows how full it is."],
	],
	"0.11.1": [
		["The Wayside Forge", "In a run, Doran's apprentice may set up an anvil: hone a weapon you carry for 80 gold a rank."],
		["A safer stash", "A full stash never throws away a Legendary or an item you locked."],
		["Tempers in runs", "Level-up cards name a weapon's temper, and a kindled pair says when its fusion is ready."],
	],
	"0.11.0": [
		["The Camp", "Between runs, where Gear was: temper weapons, fuse and salvage gear, trade, and learn the ropes."],
		["Rift Ore and Shard Scrap", "Runs bring back ore and salvage gives scrap; the smith and the furnace use both."],
		["Captain Brask's tips", "New exiles get one tip at a time in their first campaign runs. Options > Game turns them off."],
	],
}

## 0.11.2-alpha -> 1102 (major, minor, patch), for ordering.
static func key(v: String) -> int:
	var p := v.split("-")[0].split(".")
	var k := 0
	for i in 3:
		k = k * 100 + (int(p[i]) if i < p.size() else 0)
	return k

## The notes newer than `seen`, newest first: [[version, [[title, text], ...]], ...].
static func since(seen: String) -> Array:
	var ks := key(seen) if seen != "" else 0
	var vs: Array = NOTES.keys()
	vs.sort_custom(func(a, b): return key(a) > key(b))
	var out: Array = []
	for v in vs:
		if key(v) > ks: out.append([v, NOTES[v]])
	return out

## Show it now: the profile has played, has not seen this version, and there is something newer to say.
static func due(d: Dictionary, ver: String) -> bool:
	if int((d.get("stats", {}) as Dictionary).get("runs", 0)) <= 0: return false
	var seen := String(d.get("seen_version", ""))
	return seen != ver and not since(seen if seen != "" else "0.10.6").is_empty()
