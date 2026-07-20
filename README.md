# nexdev_gangs

Gang system with third-eye player interactions for FiveM. Players found and
manage gangs through a NUI panel, and interact with other players through the
third eye: invite them, carry or escort them, and stash them in vehicle trunks.

## Features

- **Gang management panel** (`/gang`, default key `F7`): create a gang,
  overview stats, member list with promote/demote/kick, invites, leave/disband.
- **Configurable rank ladder** with per-rank permissions (invite, kick,
  promote, disband). The founder holds the unique boss rank.
- **Third-eye player options** (ox_target or qb-target):
  - *Invite to gang* — for members with the invite permission.
  - *Carry* (fireman's carry) and *Escort* — victims must be restrained
    (dead / cuffed / hands-up) by default; configurable.
  - *Put in trunk* — directly, or stash the player you are carrying by
    targeting a vehicle's boot. Victims can hold **E** to break out
    (configurable hold time), and anyone can pull them back out via the trunk.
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
- `Config.Interact` — toggle carry/escort/trunk, gang-only restriction,
  restraint requirement, distances, trunk escape.
- `Config.IsRestrained` — extend to match your handcuff resource (state bags
  and common cuff/hands-up anims are covered out of the box).

## Server console commands

- `gangs_list` — print all gangs.
- `gangs_create <serverId> <tag> <name...>` — found a gang with that player as boss.
- `gangs_disband <gangId>` — force-disband.

## Notes

- With no target resource running, the interaction options are disabled but
  the gang panel still works.
- Restraint state is checked on the acting client (death and anims replicate);
  distance, occupancy and permissions are re-checked on the server.
- `/release` is a fallback command for putting down a carried player.
