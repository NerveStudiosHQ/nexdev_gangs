# nexdev_gangs

Gang system with third-eye player interactions for FiveM. Players found and
manage gangs through a NUI panel, and interact with other players through the
third eye: invite them, carry or escort them, and stash them in vehicle trunks.

## Features

- **Gang tablet** (`/gang`, default key `F7`): the panel plays as a tablet in
  the player's hands (prop + animation, configurable) with a full dashboard,
  member management, bank, turf map, wars, missions, contracts, logs and a
  rank editor.
- **Dashboard**: gang identity (tag logo in gang color), reputation level with
  progress bar, online members, turfs owned, bank balance, daily income, and a
  recent-activity feed.
- **Gang bank**: deposit/withdraw gated by rank permissions, transaction
  history, and automatic territory income per owned turf
  (`Config.Bank.TurfIncomePerHour`).
- **Per-gang editable ranks**: each gang copies `Config.Ranks` at creation;
  the boss renames ranks, adds/removes them (2–10), and toggles 13 permissions
  per rank from the tablet (invite, kick, promote, disband, war, turf,
  deposit, withdraw, logs, missions, contracts, manage, ranks).
- **Member management**: callsigns, member notes, a strike/warning system,
  join date, last online, and server-tracked playtime — all manageable
  offline, with promote/demote/kick as before.
- **Reputation**: earned from war kills, turf captures, missions and
  contracts. Levels (`Config.Rep.Levels`) grant extra member slots and show on
  the dashboard.
- **Missions**: rotating NPC job offers (package runs, car boosts, store
  shakedowns) started from the tablet — waypointed multi-stage runtime with
  hold-to-interact, server-validated positions, payouts to the gang bank.
- **Contracts**: rank-gated player-placed hits with bank-escrowed rewards,
  server-wide contract board, kill claims validated like war kills, expiry
  refunds.
- **Activity log**: bank movements, promotions, strikes, turf captures, wars,
  missions and contracts — filterable Logs tab for ranked members, recent feed
  on the dashboard.
- **Admin-only gang creation** (default): players cannot found gangs from the
  panel. Staff with the ace permission `nexdev_gangs.admin`
  (`add_ace group.admin nexdev_gangs.admin allow`) use the in-game **Gang
  Admin panel** (`/gangadmin`): create a gang for an online player with an
  **RGB color selector** (sliders + presets), recolor or disband existing
  gangs. The gang color drives the tablet turf map, influence bars, and the
  pause-map blips (nearest GTA blip color). `gangs_create` still works from
  the server console / txAdmin. Set `Config.Creation.Enabled = true` to let
  players found gangs themselves.
- **Boss-claimed turfs**: members with the `turf` rank permission (boss by
  default) can claim a new turf from the tablet, centered where they stand —
  optional cost, per-gang limit, minimum gap to existing turfs, and the new
  turf starts owned by the claiming gang. Claims persist in the KVP, can be
  abandoned from the tablet, and admins can prune them with
  `gangs_turf_list` / `gangs_turf_delete`.
- **Turfs with a heat map**: config-defined zones track per-gang influence —
  standing members earn it on a server tick, absence decays it, and the top
  gang owns the turf. The tablet's *Turf Map* tab renders the heat map
  (opacity = control) with per-turf influence standings, and the pause-menu
  map shows colored radius blips (stable color per gang, alpha = heat).
- **Gang wars, agreed on the tablet**: ranked members declare war on another
  gang; the defender's ranked members **accept or deny** from their tablet's
  *Wars* tab. Active wars boost turf capture speed against the enemy, war
  kills inside a turf steal influence and count on the scoreboard, and wars
  end by timer (winner by kills), surrender, or proposal expiry — with
  cooldowns between rematches. Turf/war state persists in KVPs like gangs.
- **Third-eye player options** (ox_target or qb-target):
  - *Invite to gang* — for members with the invite permission.
  - *Carry* (fireman's carry) and *Escort* — victims must be restrained
    (dead / cuffed / hands-up) by default; configurable.
  - *Put in trunk* — directly, or stash the player you are carrying by
    targeting a vehicle's boot. When you are holding the victim the stash is
    choreographed (`TrunkThrowAnim`): you auto-walk to the boot, the trunk
    pops, then both players play the paired drag-into-van kidnap scene
    (`random@kidnap_girl`) before the victim settles in and the lid shuts —
    or a simple heave, or instant (configurable). Victims can hold **E** to
    break out (configurable hold time), and anyone can pull them back out.
  - *Ziptie* / *Cut zipties* — a ziptied player is stuck in the cuffed pose,
    cannot fight, use weapons, sprint or enter/exit vehicles, and counts as
    restrained for carry/escort/trunk. Victims can hold **E** to struggle free
    (configurable); anyone can cut them loose. Optionally requires and
    consumes an inventory item (`Config.Interact.Ziptie.Item`).
  - *Bag head* / *Remove bag* — blacks out the victim's screen and attaches a
    bag prop that every player can see. Optionally consumes an item.
- **Server-authoritative**: distances, permissions, occupancy, rate limits and
  all gang mutations are validated server side; the client only does world
  work (attachments, anims, doors) after approval.
- **No database** — gang data persists as JSON in resource KVPs.
- Framework auto-detect: **qbx_core**, **qb-core**, **es_extended** (plus a
  standalone fallback keyed on the license identifier).

## Install

1. Drop the resource in your resources folder as `nexdev_gangs`.
2. Build the UI (only needed when you change `web/src`; a prebuilt `web/dist`
   ships with the resource):
   ```
   cd web
   npm install
   npm run build
   ```
3. `ensure nexdev_gangs` after your framework and target resource.

## Configure

Everything lives in `config.lua`:

- `Config.Ranks` — the rank ladder and permissions. The last entry is the boss.
- `Config.Creation` — allow/deny founding from the panel, cost, name limits.
- `Config.Interact` — toggle carry/escort/trunk/ziptie/bag, gang-only
  restriction, restraint requirement, distances, trunk and ziptie escape,
  optional ziptie/bag items, bag prop model.
- `Config.Turf` — zones (id, label, coords, radius), influence tuning
  (tick, gain, decay, ownership threshold), war rules (proposal expiry,
  duration, cooldown, kill influence), pause-map blip palette.
- `Config.Tablet` — toggle the tablet prop/animation for the panel.
- `Config.IsRestrained` — extend to match your handcuff resource (state bags
  and common cuff/hands-up anims are covered out of the box).

## Admin commands

`gangs_create` and `gangs_disband` work from the server console / txAdmin, or
in game for players with the `nexdev_gangs.admin` ace permission.

- `gangs_list` — print all gangs (console only).
- `gangs_create <serverId> <tag> <name...>` — found a gang with that player as boss.
- `gangs_disband <gangId>` — force-disband.
- `gangs_turf_list` — print all boss-claimed turfs (console only).
- `gangs_turf_delete <zoneId>` — remove a claimed turf (console only).

## Notes

- With no target resource running, the interaction options are disabled but
  the gang panel still works.
- Restraint state is checked on the acting client (death and anims replicate);
  distance, occupancy and permissions are re-checked on the server.
- `/release` is a fallback command for putting down a carried player.
