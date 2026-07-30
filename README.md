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
  turf starts owned by the claiming gang. Claims are stored in the database,
  can be abandoned from the tablet, and admins can prune them with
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
  cooldowns between rematches. Turf and war state is stored in the database
  alongside the gangs.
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
- **MySQL storage via oxmysql** — every gang, member, turf, war and contract
  lives in normalised tables you can query and back up. See
  [Database](#database) below.
- Framework auto-detect: **qbx_core**, **qb-core**, **es_extended** (plus a
  standalone fallback keyed on the license identifier).

## Install

1. Drop the resource in your resources folder as `nexdev_gangs`.
2. Build the UI (only needed when you change `web/src`; a prebuilt `web/dist`
   ships with the resource):
   ```
   cd web
   bun install
   bun run build
   ```
   For UI work, `bun run dev` starts Vite with hot reload. The preview shows a
   control bar along the bottom to switch skin, view (gang panel / no gang /
   staff), tab, and the boot and lock screens, plus **Replay** to re-run the
   power-on sequence and **Power off** to watch the shutdown. Your choices are
   remembered across reloads. The bar only renders outside FiveM — in game
   `GetParentResourceName` exists, so it never draws for players.

   URL params still work if you prefer them: `?theme=burner&tab=bank&boot`.
3. `ensure nexdev_gangs` after your framework, oxmysql and target resource.

## Database

Requires [oxmysql](https://github.com/overextended/oxmysql). **No `.sql` file to
import** — the tables are created on first start, and every one is prefixed
`nexdev_gangs_`:

| Table | Holds |
| --- | --- |
| `nexdev_gangs_gangs` | identity, color, bank, rep, stats, rank ladder |
| `nexdev_gangs_members` | membership, rank, callsign, join date, last seen, playtime |
| `nexdev_gangs_member_notes` / `_member_strikes` | per-member notes and strikes |
| `nexdev_gangs_logs` | the activity log |
| `nexdev_gangs_transactions` | gang bank history |
| `nexdev_gangs_turf_zones` | boss-claimed turfs |
| `nexdev_gangs_turf_influence` | per-gang influence per zone |
| `nexdev_gangs_wars` / `_war_cooldowns` | wars and post-war cooldowns |
| `nexdev_gangs_contracts` | the open contract board |
| `nexdev_gangs_devices` | per-character tablet PIN + lockout state |
| `nexdev_gangs_counters` | sequences behind the `war-N` / `custom-N` / `contract-N` ids |

Everything hangs off `nexdev_gangs_gangs` with `ON DELETE CASCADE`, so
disbanding a gang removes its members, history, turfs, wars and contracts in one
statement — and dropping a row by hand in phpMyAdmin does the same.

Writes are batched: a change flags what is dirty and a single transaction 500ms
later persists it, so a busy turf tick is one round trip rather than dozens.

**Coming from an earlier dev build?** Earlier builds stored everything in
resource KVPs. Nothing to do: on first start the old KVP is read, written into
MySQL, and flagged as migrated. The KVP data is deliberately left in place as a
cold backup, and the migration only runs when `nexdev_gangs_gangs` is empty, so
it can never overwrite existing data. Fresh installs skip it entirely.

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
- `Config.Tablet` — tablet prop/animation, plus the panel **skin**
  (`Theme`) and the cold-boot / lock-screen flourishes. See
  [Skins](#skins) below.
- `Config.IsRestrained` — extend to match your handcuff resource (state bags
  and common cuff/hands-up anims are covered out of the box).

## Device setup & PIN

With `Config.Tablet.Lock = true`, a character opening the tablet for the first
time is walked through **setup** and picks their own code. After that the tablet
asks for it on every open.

- The PIN is stored **per character** in `nexdev_gangs_devices`, so it survives
  joining, leaving and disbanding gangs.
- It is checked **on the server**. The panel payload is not sent to the client
  until the code matches, so a locked tablet genuinely withholds the gang data
  rather than hiding a screen the player could skip past.
- Wrong entries are throttled and lock the device out
  (`Config.Tablet.MaxPinFails` / `LockoutSeconds`).
- Forgotten codes: `gangs_pin_reset <serverId | identifier>` from the console or
  an admin. That clears the row and sends them back through setup — there is no
  way to read a PIN back out.
- `Config.Tablet.PinLength` accepts 4–8 digits.

It is an **in-character device code, not a credential**: four digits, stored as
entered so staff can reset it. Tell players not to reuse a PIN that means
anything to them in real life.

## Skins

The panel ships with **eight** complete looks. Pick one with
`Config.Tablet.Theme` — every tab works identically in all of them, so this is
purely how the tablet looks. Each skin restyles the device too (bezel, rail,
corner radii), its boot and shutdown copy, the tint of the turf map, its own
loading mechanism, and its own way of dying when you power it off:

| Skin | Loading mechanism | Power-off |
| --- | --- | --- |
| `blacksite` | meshing pair, 14 teeth driving 9 | power rail drops, failed restarts |
| `syndicate` | gear inside a sweeping ring | dims like a device sleeping |
| `burner` | one heavy wheel, phosphor bloom | CRT crushes to a scanline |
| `vice` | neon tube gear in a dashed ring | tube stutters, surges, gutters out |
| `money` | watch movement, 40-tooth brass ring | vault shutter closes to centre |
| `broadsheet` | press rollers with the sheet between | page rolls up, paper lifting |
| `oldblood` | one wheel and a ratchet pawl | ember cooling, warm and slow |
| `drydock` | drive gear, chain, idler pulley | bulkhead creeps then slams |

| `Theme` | Look |
| --- | --- |
| `'blacksite'` *(default)* | Tactical firmware. Amber on near-black, tight corners, dense rows. |
| `'syndicate'` | Frosted glass over a lit purple/pink/blue gradient. Rounded and airy. |
| `'burner'` | Stolen hardware. Green phosphor CRT with scanlines and a slow scan sweep. |
| `'vice'` | Purple neon. Violet-black glass, hot magenta signage with a real bloom, cold cyan reflection. |
| `'money'` | Black and gold. Obsidian and brushed brass, champagne accent, serif headings. |
| `'broadsheet'` | **The light one.** Warm off-white paper, ink-black serif, one deep navy accent. |
| `'oldblood'` | Oxblood and charcoal. Leather and brass, heavy and quiet — nothing glows. |
| `'drydock'` | Bead-blasted steel. Cold blue-grey glass, arc-light cyan, chunky machined hardware. |

Two optional flourishes sit alongside it:

```lua
Config.Tablet.Boot = true   -- cold-boot animation, once per session
Config.Tablet.Lock = false  -- PIN lock screen before the panel opens
Config.Tablet.Pin  = '4021'
```

The PIN is **cosmetic**. It is checked in the UI and never by the server, so it
is a prop rather than a security control — anyone who can open the tablet can
already see the data. It is off by default.

Skins are one set of components driven by CSS custom properties
(`web/src/themes.js`), not eight forks of the UI, so a change to a screen lands
in all of them at once. To add a ninth, copy a block in `themes.js` (44 tokens,
all required), add its name to `VALID_THEMES` in `client/panel.lua`, optionally
give it boot/shutdown copy in `web/src/components/PowerScreen.jsx` (it falls back
safely if you do not), and rebuild the UI. Preview any skin in
a browser with `?theme=burner` (plus `&boot` or `&lock` to exercise the shell).

## Admin commands

`gangs_create` and `gangs_disband` work from the server console / txAdmin, or
in game for players with the `nexdev_gangs.admin` ace permission.

- `gangs_list` — print all gangs (console only).
- `gangs_create <serverId> <tag> <name...>` — found a gang with that player as boss.
- `gangs_disband <gangId>` — force-disband.
- `gangs_turf_list` — print all boss-claimed turfs (console only).
- `gangs_turf_delete <zoneId>` — remove a claimed turf (console only).
- `gangs_pin_reset <serverId | identifier>` — clear a character's tablet PIN.

## Notes

- With no target resource running, the interaction options are disabled but
  the gang panel still works.
- Restraint state is checked on the acting client (death and anims replicate);
  distance, occupancy and permissions are re-checked on the server.
- `/release` is a fallback command for putting down a carried player.
