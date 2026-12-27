extends RefCounted
## Hands-on activities: optional ways to do with your hands what a button already does, or a
## thing to lay out while you talk. One switch (Settings, "Hands-on activities") turns all of
## them off; with it off none of their nodes exist. They judge nothing, score nothing and log
## nothing. Time spent in one is taken out of the wait clock, so it can neither earn nor cost wait
## time (see `hold_clock`).
const KEY := "hands_on"

static func on() -> bool:
	return bool(GameState.get_setting(KEY, true))

## Buttons of an activity (and its switch) stay out of the event log: main has no such buttons, and
## anything worth logging about them is a proposal for the study team, not a side effect.
static func unlogged(b: Button) -> Button:
	b.set_meta("_telemetry_connected", true)
	return b

## Which pieces suit the lesson on the table, or "" when none do.
static func pieces_for(scenario_id: String) -> String:
	if not on():
		return ""
	return str({"discussion_fractions": "fractions", "independent_fractions": "fractions",
		"culturally_responsive_intro": "fractions", "custom_comparing_decimals": "decimals"}.get(scenario_id, ""))
