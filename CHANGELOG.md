# Changelog

All notable changes to **nexdev_gangs** are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/) and this project
adheres to [Semantic Versioning](https://semver.org/).

> How releases work: bump `version` in `fxmanifest.lua`, add a matching
> `## vX.Y.Z` section at the top of this file, then push to `main`. The release
> workflow tags the version, pulls these notes straight from this file, and posts
> them to Discord.
>
> Use `### Added`, `### Changed`, `### Fixed`, `### Removed` and `### Notes`
> subheadings — those map to the sections of the Discord announcement. Anything
> written outside them still gets posted, it just lands under Notes.

## v1.0.0 — unreleased

### Added
- **Three selectable tablet skins**, from the Gang Tablet design concepts:
  `blacksite` (dark tactical firmware), `syndicate` (frosted glass over a lit
  gradient) and `burner` (green phosphor CRT). Pick one with
  `Config.Tablet.Theme`; every tab works identically in each.
- The panel renders inside a **physical tablet shell** — bezel, hardware
  buttons, screen glare — scaled to fit any resolution from a fixed 1208x830
  layout, so proportions never drift.
- Optional cold-boot animation (`Config.Tablet.Boot`, once per session) and a
  cosmetic PIN lock screen (`Config.Tablet.Lock`).
- **MySQL storage through oxmysql.** Gangs, members, notes, strikes, activity
  logs, bank transactions, claimed turfs, influence, wars, war cooldowns and
  contracts each get their own table, all prefixed `nexdev_gangs_` and created
  automatically on first start — there is no `.sql` file to import.
- Foreign keys with `ON DELETE CASCADE` throughout, so disbanding a gang (or
  deleting its row by hand) clears everything that belonged to it.
- Writes are batched into a single transaction 500ms after a change rather than
  re-serialising the whole dataset, so a busy turf tick costs one round trip.

### Notes
- **Requires oxmysql** — `ensure oxmysql` before this resource.
- Gang state loads asynchronously. Until it is in memory the panel reports the
  service as unavailable and the turf/mission ticks hold off, rather than acting
  on — and then saving over — empty state.
- The UI's colours, corner radii and typefaces all come from theme tokens
  (`web/src/themes.js`) instead of hardcoded hex, so a screen is written once
  and renders in every skin. The turf map tints with the active skin too.
- Earlier development builds stored everything in resource KVPs. If you have a
  test server on one of those, the first start migrates that data into MySQL
  automatically — only when the gang table is empty — and leaves the KVP in
  place as a cold backup. Fresh installs skip it entirely.
- Baseline entry. Changes from this version onward are tracked here.
