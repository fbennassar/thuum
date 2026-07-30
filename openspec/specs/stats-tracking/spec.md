# stats-tracking — thuum

## Purpose
Automatic playtime accumulation and last-played date per game, stored in `games.json`.

## Requirements

**ST-1: Last Played Update**
The system SHALL set `stats.last_played` (ISO 8601 date) for the launched game immediately before execution.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| First play | game has no stats object | game launched | `stats.last_played` created with current date |
| Repeat play | game has existing stats | game launched | `last_played` overwritten with current date |

**ST-2: Playtime Accumulation**
The system SHALL accumulate `stats.playtime_minutes` via an EXIT trap that computes elapsed minutes from a recorded launch timestamp. ±1 minute drift is acceptable.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Normal session | game runs 25 min | game exits normally | `playtime_minutes` incremented by 25 |
| Game crash | game crashes after 10 min | EXIT trap fires | `playtime_minutes` incremented by ~10 |
| Detached mode | game launched detached | thuum process exits | trap fires, minutes still recorded |

**ST-3: Atomic Write**
The system MUST write stats to a temp file then `mv` over `games.json` to prevent corruption.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Successful write | stats computed | jq outputs to temp | temp atomically replaces games.json |
| Write failure | disk full or jq error | write attempted | original games.json preserved, error to stderr |
