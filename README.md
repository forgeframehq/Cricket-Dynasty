# Cricket Boss 2027

A T20 franchise cricket manager for Android by ForgeFrame, built with Godot 4.7 (GDScript, GL Compatibility, landscape, all UI built in code). Every league, franchise, ground and player is made up: no real teams, leagues or players.

## Install on your phone

The APK is built by GitHub Actions (Actions → Build Android APK → Run workflow) and attached to the **latest** release:
`releases/download/latest/CricketDynasty.apk`. Builds are signed with the debug key in `tools/debug.keystore`, so new builds install over old ones and keep your save.

## What's in the game

- Four T20 franchise leagues (India, Australia, England, West Indies), eight franchises each, 14 league games plus playoffs.
- Ball-by-ball match engine with over-by-over decisions (bowler, field, batting intent), pitch report, toss, dew, reviews, instant result.
- Team sheet (XI + reserves), Batting and Bowling plans for simmed games.
- Players rated 1–20 in 20 attributes across batting, bowling, fielding and mental/physical; scouting shows ranges that narrow.
- Auction every year: mini auctions with contracts carrying over, a mega auction every third season with up to 4 retentions at price slabs, unsold players cheaper on day two, one academy match card per auction.
- Academy graduates enter the auction pool at the lowest base price; only their franchise sees their true ratings.
- Staff market (batting, bowling, fielding coaches, physio, head scout) with star ratings and a separate staff budget; retired stars become staff.
- Owner with a personality (win-now, money-minded, youth-focused), season goals and a confidence meter; sacked at zero, job offers by reputation.
- International duty windows, injuries, injury replacements from unsold players, age-based development.
- Ground facilities (stadium, academy, training, medical, analytics, commercial).

## Dev tools

- `godot --headless --path . -- --seasontest years=N [sack]` simulates N seasons and reports errors and balance numbers.
- `xvfb-run godot --path . --resolution 1600x720 -- --shots` walks every screen and saves screenshots to `/tmp/shots`.
