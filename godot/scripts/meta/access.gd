class_name Access
## Pure rules for the coffee unlock: which run configs may start. No state, no clock; the caller passes both.
## Stage index 0-4 = Acts I-V. Acts I-II are always free, III-IV on weekends, everything else needs the unlock.

## Local Saturday or Sunday. `dt` is as from Time.get_datetime_dict_from_system() (weekday 0 = Sunday, 6 = Saturday).
static func is_weekend(dt: Dictionary) -> bool:
	var d := int(dt.get("weekday", 1))
	return d == 6 or d == 0

static func act_open(stage: int, unlocked: bool, weekend: bool) -> bool:
	if stage <= 1: return true
	if stage <= 3: return unlocked or weekend
	return unlocked

## "" when the run may start, else why not: "act", "rift", "atlas" or "pinnacle".
static func run_block(cfg: Dictionary, unlocked: bool, weekend: bool) -> String:
	match String(cfg.get("mode", "")):
		"campaign":
			return "" if act_open(int(cfg.get("stage", 0)), unlocked, weekend) else "act"
		"rift": return "" if unlocked else "rift"
		"atlas": return "" if unlocked else "atlas"
		"pinnacle": return "" if unlocked else "pinnacle"
	return ""                                    # bench, selftest, bot: not gated

## Torment a run uses: the saved level when unlocked, else 0 (the save keeps its level).
static func run_torment(saved: int, unlocked: bool) -> int:
	return saved if unlocked else 0
