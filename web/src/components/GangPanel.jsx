import { useEffect, useMemo, useRef, useState } from 'react'
import { Icon, Card, PrimaryButton, OutlineButton, TextInput } from './controls.jsx'
import { useConfirm } from './confirm.jsx'
import mapImg from '../assets/map.jpg'

/* Empty Lua tables can cross the NUI boundary as {} instead of [] — never
   trust a list from the game client to be an actual array. */
const arr = (v) => (Array.isArray(v) ? v : [])

function fmtTime(totalSeconds) {
  const s = Math.max(0, Math.floor(totalSeconds))
  const m = Math.floor(s / 60)
  const r = s % 60
  return `${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}`
}

const nowSec = () => Math.floor(Date.now() / 1000)

function fmtMoney(n, cur) {
  return `${cur || '$'}${Math.floor(n || 0).toLocaleString('en-US')}`
}

function timeAgo(ts) {
  const d = Math.max(0, nowSec() - (ts || 0))
  if (d < 60) return 'now'
  if (d < 3600) return `${Math.floor(d / 60)}m`
  if (d < 86400) return `${Math.floor(d / 3600)}h`
  return `${Math.floor(d / 86400)}d`
}

function fmtLong(sec) {
  const s = Math.max(0, Math.floor(sec))
  if (s >= 3600) return `${Math.floor(s / 3600)}h ${Math.floor((s % 3600) / 60)}m`
  return fmtTime(s)
}

function fmtPlaytime(sec) {
  const h = Math.floor((sec || 0) / 3600)
  const m = Math.floor(((sec || 0) % 3600) / 60)
  return h > 0 ? `${h}h ${m}m` : `${m}m`
}

function initials(name) {
  return name
    .split(' ')
    .filter(Boolean)
    .map((w) => w[0])
    .slice(0, 2)
    .join('')
    .toUpperCase()
}

/* Sidebar row: flat, raised neutral background when active. */
function TabItem({ icon, label, count, active, onClick }) {
  return (
    <div
      onClick={onClick}
      className={`relative flex items-center gap-3 h-10 px-3 rounded-[var(--nex-radius)] cursor-pointer select-none ${
        active
          ? 'nex-surface-flat text-[var(--nex-text-strong)]'
          : 'text-[var(--nex-text-dim)] hover:bg-[var(--nex-surface)] hover:text-[var(--nex-text)] transition-colors'
      }`}
    >
      {/* Accent rail on the active item — anchors the eye to the left edge
          instead of relying on a fill alone. */}
      {active && (
        <span
          className="absolute left-0 top-1/2 h-[18px] w-[2px] rounded-full"
          style={{ marginTop: '-9px', background: 'var(--nex-accent)' }}
        />
      )}
      <Icon
        name={icon}
        className="w-[18px] h-[18px] flex-shrink-0"
        strokeWidth={1.75}
        style={active ? { color: 'var(--nex-accent)' } : undefined}
      />
      <span className="text-[13px] font-medium flex-1 truncate">{label}</span>
      {count !== undefined && (
        <span className={`text-[12px] tabular-nums ${active ? 'text-[var(--nex-text-dim)]' : 'text-[var(--nex-text-faint)]'}`}>{count}</span>
      )}
    </div>
  )
}

function Stat({ icon, label, value }) {
  return (
    <Card className="p-4 flex items-center gap-3">
      {/* Icon well is recessed against the raised card — two depths reading
          against each other rather than one flat block. */}
      <div className="nex-sunken flex h-9 w-9 items-center justify-center rounded-[var(--nex-radius)] border border-[var(--nex-border)] text-[var(--nex-text-dim)] flex-shrink-0">
        <Icon name={icon} className="w-[18px] h-[18px]" strokeWidth={1.75} />
      </div>
      <div className="flex flex-col min-w-0 leading-tight gap-0.5">
        <span className="text-[12px] text-[var(--nex-text-dim)]">{label}</span>
        <span className="text-[15px] font-semibold text-[var(--nex-text-strong)] truncate tabular-nums">{value}</span>
      </div>
    </Card>
  )
}

/* Small square icon action used in member rows. */
function IconAction({ icon, title, danger, disabled, onClick }) {
  return (
    <div
      title={title}
      onClick={disabled ? undefined : onClick}
      className={`nex-surface nex-raise flex h-8 w-8 items-center justify-center rounded-[var(--nex-radius)] border cursor-pointer flex-shrink-0 select-none ${
        danger
          ? 'border-[var(--nex-border)] text-[var(--nex-text-dim)] hover:text-[var(--nex-danger)] hover:border-[var(--nex-danger)]'
          : 'border-[var(--nex-border)] text-[var(--nex-text)] hover:text-[var(--nex-text-strong)]'
      } ${disabled ? 'opacity-40 pointer-events-none' : ''}`}
    >
      <Icon name={icon} className="w-4 h-4" strokeWidth={1.75} />
    </div>
  )
}

function DashboardTab({ gang, t, currency }) {
  const repPct = gang.nextLevelRep ? Math.min(100, (gang.rep / gang.nextLevelRep) * 100) : 100
  const col = gang.color ? `rgb(${gang.color.r},${gang.color.g},${gang.color.b})` : 'var(--nex-accent)'
  return (
    <div className="flex min-h-full flex-col gap-4">
      <Card className="p-4 flex items-center gap-4">
        <div
          className="flex h-14 w-14 items-center justify-center rounded-[var(--nex-radius-lg)] text-[15px] font-bold text-[var(--nex-accent-ink)] flex-shrink-0"
          style={{ background: col }}
        >
          {gang.tag}
        </div>
        <div className="flex flex-col min-w-0 flex-1 leading-tight gap-1.5">
          <span className="text-[16px] font-bold text-[var(--nex-text-strong)] truncate">{gang.name}</span>
          <span className="text-[12px] text-[var(--nex-text-dim)]">
            {gang.levelName} · {gang.rep} rep
            {gang.nextLevelRep ? ` · ${t('dashboard.next_level')} ${gang.nextLevelRep}` : ''}
          </span>
          <div className="h-1.5 rounded-full bg-[var(--nex-bg)] overflow-hidden">
            <div className="h-full rounded-full bg-[var(--nex-accent)]" style={{ width: `${repPct}%` }} />
          </div>
        </div>
      </Card>

      <div className="grid grid-cols-3 gap-3">
        <Stat icon="user" label={t('dashboard.online')} value={gang.onlineCount} />
        <Stat icon="users" label={t('dashboard.members')} value={`${gang.memberCount}/${gang.maxMembers}`} />
        <Stat icon="map" label={t('dashboard.turfs')} value={gang.turfsOwned} />
        <Stat icon="bank" label={t('dashboard.bank')} value={fmtMoney(gang.bank, currency)} />
        <Stat icon="arrowUp" label={t('dashboard.income')} value={fmtMoney(gang.dailyIncome, currency)} />
        <Stat icon="star" label={t('dashboard.rep')} value={gang.rep} />
      </div>

      {/* Fills whatever height is left below the stat grid. */}
      <div className="flex min-h-0 flex-1 flex-col gap-1.5">
        <span className="px-1 text-[12px] font-medium text-[var(--nex-text-dim)]">
          {t('dashboard.activity')}
        </span>
        {arr(gang.log).length === 0 && (
          <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('dashboard.no_activity')}</p>
        )}
        {arr(gang.log).slice(0, 14).map((l, i) => (
          <Card key={i} className="px-3 py-2 flex items-center gap-2.5">
            <span className="nex-surface-flat rounded-[var(--nex-radius)] border border-[var(--nex-border)] px-2 py-0.5 text-[11px] font-medium capitalize text-[var(--nex-text-dim)] w-[86px] text-center flex-shrink-0">
              {l.kind}
            </span>
            <span className="text-[12px] text-[var(--nex-text)] flex-1 truncate">{l.text}</span>
            <span className="text-[11px] text-[var(--nex-text-faint)] tabular-nums flex-shrink-0">{timeAgo(l.t)}</span>
          </Card>
        ))}
      </div>
    </div>
  )
}

function MemberDetail({ gang, m, t, busy, act }) {
  const confirm = useConfirm()
  const [callsign, setCallsign] = useState(m.callsign || '')
  const [note, setNote] = useState('')
  const [strike, setStrike] = useState('')
  const canManage = gang.myPerms.manage && (m.self || m.rank < gang.myRank)
  const canManageOthers = gang.myPerms.manage && !m.self && m.rank < gang.myRank
  const clearKey = `strikes:${m.key}`
  return (
    <div className="flex flex-col gap-3 border-t border-[var(--nex-border)] pt-2.5">
      <div className="grid grid-cols-3 gap-3">
        <div className="flex flex-col leading-tight">
          <span className="text-[11px] text-[var(--nex-text-dim)]">{t('members.joined')}</span>
          <span className="text-[13px] font-medium text-[var(--nex-text-strong)]">
            {new Date((m.joined || 0) * 1000).toLocaleDateString()}
          </span>
        </div>
        <div className="flex flex-col leading-tight">
          <span className="text-[11px] text-[var(--nex-text-dim)]">{t('members.last_online')}</span>
          <span className="text-[13px] font-medium text-[var(--nex-text-strong)]">
            {m.online ? t('members.online') : timeAgo(m.lastSeen)}
          </span>
        </div>
        <div className="flex flex-col leading-tight">
          <span className="text-[11px] text-[var(--nex-text-dim)]">{t('members.playtime')}</span>
          <span className="text-[13px] font-medium text-[var(--nex-text-strong)]">{fmtPlaytime(m.playtime)}</span>
        </div>
      </div>

      {canManage && (
        <div className="flex items-center gap-2">
          <span className="text-[12px] text-[var(--nex-text-dim)] w-16 flex-shrink-0">{t('members.callsign')}</span>
          <TextInput
            value={callsign}
            onChange={setCallsign}
            maxLength={14}
            placeholder={t('members.callsign_placeholder')}
            className="flex-1"
          />
          <OutlineButton
            small
            disabled={busy !== null || callsign === (m.callsign || '')}
            onClick={() => act('setCallsign', { member: m.key, callsign })}
          >
            {t('members.save')}
          </OutlineButton>
        </div>
      )}

      <div className="flex flex-col gap-1.5">
        <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">{t('members.notes')}</span>
        {arr(m.notes).length === 0 && <p className="text-[12px] text-[var(--nex-text-faint)]">{t('members.no_notes')}</p>}
        {arr(m.notes).map((n, i) => (
          <div key={i} className="flex items-center gap-2 rounded-[var(--nex-radius)] bg-[var(--nex-bg)] px-2.5 py-1.5">
            <span className="text-[12px] text-[var(--nex-text)] flex-1">{n.text}</span>
            <span className="text-[11px] text-[var(--nex-text-faint)]">{n.by} · {timeAgo(n.t)}</span>
            {canManageOthers && (
              <span
                className="text-[var(--nex-text-faint)] hover:text-[var(--nex-text-strong)] cursor-pointer"
                onClick={() => act('delNote', { member: m.key, index: i + 1 })}
              >
                <Icon name="close" className="w-3 h-3" />
              </span>
            )}
          </div>
        ))}
        {canManageOthers && (
          <div className="flex items-center gap-2">
            <TextInput value={note} onChange={setNote} maxLength={100} placeholder={t('members.add_note')} className="flex-1" />
            <OutlineButton
              small
              disabled={busy !== null || note.trim().length === 0}
              onClick={() => {
                act('addNote', { member: m.key, text: note.trim() })
                setNote('')
              }}
            >
              {t('members.save')}
            </OutlineButton>
          </div>
        )}
      </div>

      <div className="flex flex-col gap-1.5">
        <div className="flex items-center justify-between">
          <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">
            {t('members.strikes')} ({arr(m.strikes).length})
          </span>
          {canManageOthers && arr(m.strikes).length > 0 && (
            <OutlineButton
              small
              muted
              disabled={busy !== null}
              onClick={async () => { if (await confirm({ title: t('members.clear_confirm'), body: t('confirm.clear_body'), action: t('members.clear_strikes'), danger: true })) act('clearStrikes', { member: m.key }) }}
            >
              {t('members.clear_strikes')}
            </OutlineButton>
          )}
        </div>
        {arr(m.strikes).map((s, i) => (
          <div key={i} className="flex items-center gap-2 rounded-[var(--nex-radius)] bg-[var(--nex-bg)] px-2.5 py-1.5 border border-[var(--nex-border)]">
            <span className="text-[12px] text-[var(--nex-text-strong)] flex-1">{s.text}</span>
            <span className="text-[11px] text-[var(--nex-text-faint)]">{s.by} · {timeAgo(s.t)}</span>
          </div>
        ))}
        {canManageOthers && (
          <div className="flex items-center gap-2">
            <TextInput value={strike} onChange={setStrike} maxLength={100} placeholder={t('members.add_strike')} className="flex-1" />
            <PrimaryButton
              small
              disabled={busy !== null || strike.trim().length === 0}
              onClick={() => {
                act('addStrike', { member: m.key, reason: strike.trim() })
                setStrike('')
              }}
            >
              {t('members.give_strike')}
            </PrimaryButton>
          </div>
        )}
      </div>
    </div>
  )
}

function MembersTab({ gang, t, busy, act }) {
  const confirm = useConfirm()
  const [openKey, setOpenKey] = useState(null)
  const myRank = gang.myRank
  return (
    <div className="flex flex-col gap-2">
      {arr(gang.members).map((m) => {
        const canAct = !m.self && m.rank < myRank
        const canPromote = gang.myPerms.promote && canAct && m.rank + 1 < myRank
        const canDemote = gang.myPerms.promote && canAct && m.rank > 1
        const canKick = gang.myPerms.kick && canAct
        const kickKey = `kick:${m.key}`
        const open = openKey === m.key
        return (
          <Card key={m.key} className="p-3 flex flex-col gap-2.5">
            <div
              className="flex items-center gap-3 cursor-pointer"
              onClick={() => setOpenKey(open ? null : m.key)}
            >
              <div className="relative flex h-9 w-9 items-center justify-center rounded-[var(--nex-radius)] bg-[var(--nex-bg)] border border-[var(--nex-surface-2)] text-[12px] font-semibold text-[var(--nex-text)] flex-shrink-0">
                {m.boss ? <Icon name="crown" className="w-[18px] h-[18px]" strokeWidth={1.75} /> : initials(m.name)}
                <span
                  className={`absolute -bottom-0.5 -right-0.5 h-2.5 w-2.5 rounded-full border-2 border-[var(--nex-surface)] ${
                    m.online ? 'bg-[var(--nex-accent)]' : 'bg-[var(--nex-text-faint)]'
                  }`}
                />
              </div>
              <div className="flex flex-col min-w-0 flex-1 leading-tight">
                <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] truncate">
                  {m.name}
                  {m.callsign && <span className="ml-2 text-[12px] font-medium text-[var(--nex-text-dim)]">“{m.callsign}”</span>}
                  {m.self && <span className="ml-2 text-[11px] font-medium text-[var(--nex-text-dim)]">({t('members.you')})</span>}
                </span>
                <span className="text-[12px] text-[var(--nex-text-dim)]">
                  {m.rankName} · {m.online ? t('members.online') : t('members.offline')}
                  {arr(m.strikes).length > 0 && ` · ${arr(m.strikes).length}⚠`}
                </span>
              </div>
              <div className="flex items-center gap-1.5">
                {canPromote && (
                  <IconAction
                    icon="arrowUp"
                    title={t('members.promote')}
                    disabled={busy !== null}
                    onClick={(e) => {
                      e.stopPropagation()
                      act('setRank', { member: m.key, rank: m.rank + 1 })
                    }}
                  />
                )}
                {canDemote && (
                  <IconAction
                    icon="arrowDown"
                    title={t('members.demote')}
                    disabled={busy !== null}
                    onClick={(e) => {
                      e.stopPropagation()
                      act('setRank', { member: m.key, rank: m.rank - 1 })
                    }}
                  />
                )}
                {canKick && (
                  <IconAction
                    icon="trash"
                    title={t('members.kick')}
                    danger
                    disabled={busy !== null}
                    onClick={async (e) => {
                      e.stopPropagation()
                      const ok = await confirm({
                        title: t('members.kick_confirm'),
                        body: t('confirm.kick_body'),
                        action: t('members.kick'),
                        danger: true,
                      })
                      if (ok) act('kick', { member: m.key })
                    }}
                  />
                )}
              </div>
            </div>
            {open && (
              <MemberDetail
                key={`${m.key}:${arr(m.notes).length}:${arr(m.strikes).length}:${m.callsign || ''}`}
                gang={gang}
                m={m}
                t={t}
                busy={busy}
                act={act}
               
               
              />
            )}
          </Card>
        )
      })}
    </div>
  )
}

function SettingsTab({ gang, t, busy, act }) {
  const confirm = useConfirm()
  const isBoss = gang.myRank === gang.ranks.length
  const bossBlocked = isBoss && gang.memberCount > 1
  return (
    <div className="flex min-h-full flex-col gap-4">
      <Card className="p-4 flex items-center justify-between gap-4">
        <div className="flex flex-col min-w-0 leading-tight">
          <span className="text-[13px] font-semibold text-[var(--nex-text-strong)]">{t('settings.leave')}</span>
          <span className="text-[12px] text-[var(--nex-text-dim)]">
            {bossBlocked ? t('settings.boss_leave_hint') : t('settings.leave_hint')}
          </span>
        </div>
        <OutlineButton
          small
          disabled={busy !== null || bossBlocked}
          onClick={async () => { if (await confirm({ title: t('settings.leave_confirm'), body: t('settings.leave_hint'), action: t('settings.leave'), danger: true })) act('leave') }}
        >
          {t('settings.leave')}
          <Icon name="exit" className="w-3.5 h-3.5" strokeWidth={1.75} />
        </OutlineButton>
      </Card>

      {gang.myPerms.disband && (
        <Card className="p-4 flex items-center justify-between gap-4 border-[var(--nex-surface-2)] bg-[var(--nex-bg)]">
          <div className="flex flex-col min-w-0 leading-tight">
            <span className="text-[13px] font-semibold text-[var(--nex-text-strong)]">{t('settings.disband')}</span>
            <span className="text-[12px] text-[var(--nex-text-dim)]">{t('settings.disband_hint')}</span>
          </div>
          <PrimaryButton
            small
            disabled={busy !== null}
            onClick={async () => { if (await confirm({ title: t('settings.disband_confirm'), body: t('settings.disband_hint'), action: t('settings.disband'), danger: true })) act('disband') }}
          >
            {t('settings.disband')}
            <Icon name="trash" className="w-3.5 h-3.5" strokeWidth={1.75} />
          </PrimaryButton>
        </Card>
      )}
    </div>
  )
}

function CreateTab({ creation, currency, t, busy, act }) {
  const [name, setName] = useState('')
  const [tag, setTag] = useState('')
  const valid = name.trim().length >= 3 && tag.trim().length >= 2

  if (!creation.enabled) {
    return (
      <Card className="p-5 flex flex-col items-center gap-2 text-center">
        <Icon name="shield" className="w-6 h-6 text-[var(--nex-text-faint)]" strokeWidth={1.5} />
        <span className="text-[13px] text-[var(--nex-text-dim)]">{t('create.disabled_hint')}</span>
      </Card>
    )
  }

  return (
    <Card className="p-5 flex flex-col gap-4">
      <div className="flex flex-col gap-1.5">
        <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">{t('create.name_label')}</span>
        <TextInput value={name} onChange={setName} maxLength={24} placeholder={t('create.name_placeholder')} />
      </div>
      <div className="flex flex-col gap-1.5">
        <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">{t('create.tag_label')}</span>
        <TextInput
          value={tag}
          onChange={(v) => setTag(v.toUpperCase())}
          maxLength={5}
          placeholder={t('create.tag_placeholder')}
          className="w-32"
        />
      </div>
      <div className="flex items-center justify-between border-t border-[var(--nex-border)] pt-4">
        <span className="text-[13px] text-[var(--nex-text-dim)]">
          {t('create.cost')}{' '}
          <span className="font-semibold text-[var(--nex-text-strong)] tabular-nums">
            {creation.cost > 0 ? `${currency}${creation.cost}` : t('create.free')}
          </span>
        </span>
        <PrimaryButton
          small
          disabled={!valid || busy !== null}
          onClick={() => act('create', { name: name.trim(), tag: tag.trim() })}
        >
          {busy === 'create' ? t('create.submitting') : t('create.submit')}
          {busy !== 'create' && <Icon name="plus" className="w-3.5 h-3.5" strokeWidth={2} />}
        </PrimaryButton>
      </div>
    </Card>
  )
}

function InvitesTab({ invites, t, busy, act }) {
  // Expiry counts down locally; the server re-validates on accept regardless.
  const [receivedAt] = useState(() => Date.now())
  const [now, setNow] = useState(Date.now())
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 1000)
    return () => clearInterval(id)
  }, [])
  const elapsed = (now - receivedAt) / 1000
  const live = invites.filter((i) => i.expiresIn - elapsed > 0)

  if (live.length === 0) {
    return (
      <Card className="p-5 flex flex-col items-center gap-2 text-center">
        <Icon name="mail" className="w-6 h-6 text-[var(--nex-text-faint)]" strokeWidth={1.5} />
        <span className="text-[13px] font-semibold text-[var(--nex-text-strong)]">{t('invites.empty_title')}</span>
        <span className="text-[12px] text-[var(--nex-text-dim)]">{t('invites.empty_hint')}</span>
      </Card>
    )
  }

  return (
    <div className="flex flex-col gap-2">
      {live.map((inv) => (
        <Card key={inv.gangId} className="p-4 flex items-center gap-3">
          <div className="flex h-9 w-9 items-center justify-center rounded-[var(--nex-radius)] bg-[var(--nex-bg)] border border-[var(--nex-surface-2)] text-[var(--nex-text)] flex-shrink-0">
            <Icon name="shield" className="w-[18px] h-[18px]" strokeWidth={1.75} />
          </div>
          <div className="flex flex-col min-w-0 flex-1 leading-tight">
            <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] truncate">
              {inv.gangName} <span className="text-[var(--nex-text-dim)] font-medium">[{inv.tag}]</span>
            </span>
            <span className="text-[12px] text-[var(--nex-text-dim)] tabular-nums">
              {t('invites.invited_by')} {inv.by} · {t('invites.expires')} {fmtTime(inv.expiresIn - elapsed)}
            </span>
          </div>
          <OutlineButton small muted disabled={busy !== null} onClick={() => act('declineInvite', { gangId: inv.gangId })}>
            {t('invites.decline')}
          </OutlineButton>
          <PrimaryButton small disabled={busy !== null} onClick={() => act('acceptInvite', { gangId: inv.gangId })}>
            {t('invites.accept')}
          </PrimaryButton>
        </Card>
      ))}
    </div>
  )
}

/* Heat map over the actual GTA V atlas map. Zones sit at their true world
   coordinates via the standard leaflet-tile transform (px/256 of the full
   canvas = 0.02072x + 117.3, -0.0205y + 172.8), adjusted for the crop baked
   into map.jpg. The map scrolls vertically (the island is tall); on mount it
   centers on the zones. Grayscale filter keeps the strict black/white theme —
   heat = fill opacity, your turf reads white, rivals gray. */
const MAP_CAL = {
  ax: 0.02072, bx: 117.3, // full-canvas px_x/256 = ax * worldX + bx
  ay: -0.0205, by: 172.8, // full-canvas px_y/256 = ay * worldY + by
  full: 2816,             // stitched canvas size the crop was taken from
  crop: { x: 310, y: 56, w: 1999, h: 2676 },
}

function TurfMap({ zones, selected, onSelect }) {
  const VW = 1000
  const VH = Math.round((VW * MAP_CAL.crop.h) / MAP_CAL.crop.w)
  const ux = (wx) => ((((MAP_CAL.ax * wx + MAP_CAL.bx) / 256) * MAP_CAL.full - MAP_CAL.crop.x) / MAP_CAL.crop.w) * VW
  const uy = (wy) => ((((MAP_CAL.ay * wy + MAP_CAL.by) / 256) * MAP_CAL.full - MAP_CAL.crop.y) / MAP_CAL.crop.h) * VH
  const ur = (r) => (((MAP_CAL.ax * r) / 256) * MAP_CAL.full / MAP_CAL.crop.w) * VW
  const vh = (w) => (w * VH) / VW

  // Zoom/pan: view = visible viewBox ({x, y, w}; height follows the aspect).
  // Starts fitted to the whole island; wheel zooms at the cursor, drag pans.
  const boxRef = useRef(null)
  const [box, setBox] = useState({ w: 600, h: 440 })
  const [view, setView] = useState({ x: 0, y: 0, w: VW })
  const drag = useRef({ active: false, moved: 0, sx: 0, sy: 0, vx: 0, vy: 0 })

  useEffect(() => {
    const el = boxRef.current
    if (!el) return
    const measure = () => setBox({ w: el.clientWidth || 600, h: el.clientHeight || 440 })
    measure()
    window.addEventListener('resize', measure)
    return () => window.removeEventListener('resize', measure)
  }, [])

  const clampView = (v) => {
    const w = Math.min(Math.max(v.w, VW / 10), VW)
    return {
      w,
      x: Math.min(Math.max(v.x, 0), VW - w),
      y: Math.min(Math.max(v.y, 0), Math.max(0, VH - vh(w))),
    }
  }

  // Rendered px per viewBox unit under preserveAspectRatio 'meet'.
  const pxScale = Math.min(box.w / view.w, box.h / vh(view.w)) || 1
  // Multiply screen-px sizes by k to get viewBox units — keeps text, strokes
  // and minimum circle sizes constant on screen at every zoom level.
  const k = 1 / pxScale

  const zoomAt = (clientX, clientY, factor) => {
    const el = boxRef.current
    if (!el) return
    const rect = el.getBoundingClientRect()
    setView((v) => {
      const scale = Math.min(rect.width / v.w, rect.height / vh(v.w))
      const padX = (rect.width - v.w * scale) / 2
      const padY = (rect.height - vh(v.w) * scale) / 2
      const svgX = v.x + (clientX - rect.left - padX) / scale
      const svgY = v.y + (clientY - rect.top - padY) / scale
      const w = Math.min(Math.max(v.w * factor, VW / 10), VW)
      const f = w / v.w
      return clampView({ w, x: svgX - (svgX - v.x) * f, y: svgY - (svgY - v.y) * f })
    })
  }

  // Native listener: React's synthetic wheel can't preventDefault (passive),
  // and the tab content behind the map would scroll otherwise.
  useEffect(() => {
    const el = boxRef.current
    if (!el) return
    const onWheel = (e) => {
      e.preventDefault()
      zoomAt(e.clientX, e.clientY, e.deltaY < 0 ? 1 / 1.3 : 1.3)
    }
    el.addEventListener('wheel', onWheel, { passive: false })
    return () => el.removeEventListener('wheel', onWheel)
  }, []) // eslint-disable-line react-hooks/exhaustive-deps

  const onPointerDown = (e) => {
    drag.current = { active: true, moved: 0, sx: e.clientX, sy: e.clientY, vx: view.x, vy: view.y }
    e.currentTarget.setPointerCapture(e.pointerId)
  }
  const onPointerMove = (e) => {
    const d = drag.current
    if (!d.active) return
    const dx = e.clientX - d.sx
    const dy = e.clientY - d.sy
    d.moved = Math.max(d.moved, Math.abs(dx) + Math.abs(dy))
    setView((v) => clampView({ w: v.w, x: d.vx - dx / pxScale, y: d.vy - dy / pxScale }))
  }
  const onPointerUp = () => {
    drag.current.active = false
  }

  const zoomCenter = (factor) => {
    const el = boxRef.current
    if (!el) return
    const rect = el.getBoundingClientRect()
    zoomAt(rect.left + rect.width / 2, rect.top + rect.height / 2, factor)
  }

  const mapBtn =
    'flex h-7 w-7 items-center justify-center rounded-[var(--nex-radius)] border border-[var(--nex-border)] bg-[var(--nex-bg-alt)] text-[var(--nex-text)] cursor-pointer hover:bg-[var(--nex-surface-2)] hover:text-[var(--nex-text-strong)] transition-colors'

  return (
    <div
      ref={boxRef}
      className="relative h-full w-full overflow-hidden rounded-[var(--nex-radius)] border border-[var(--nex-surface-2)] bg-[var(--nex-screen-2)]"
    >
      <svg
        viewBox={`${view.x} ${view.y} ${view.w} ${vh(view.w)}`}
        className="h-full w-full block cursor-grab active:cursor-grabbing touch-none"
        onPointerDown={onPointerDown}
        onPointerMove={onPointerMove}
        onPointerUp={onPointerUp}
        onPointerCancel={onPointerUp}
      >
        <image
          href={mapImg}
          x="0"
          y="0"
          width={VW}
          height={VH}
          preserveAspectRatio="none"
          style={{ filter: 'var(--nex-map-filter)' }}
        />
        {zones.map((z) => {
          const x = ux(z.x)
          const y = uy(z.y)
          const r = Math.max(ur(z.radius), 11 * k)
          const isSel = selected === z.id
          const col = z.owner && z.owner.color
            ? `rgb(${z.owner.color.r},${z.owner.color.g},${z.owner.color.b})`
            : 'var(--nex-accent)'
          const fillOpacity = z.owner ? (z.mine ? 0.3 + z.heat * 0.35 : 0.18 + z.heat * 0.3) : 0.05
          return (
            <g
              key={z.id}
              onClick={() => {
                if (drag.current.moved > 5) return
                onSelect(isSel ? null : z.id)
              }}
              className="cursor-pointer"
            >
              {/* Colours go through `style` rather than presentation
                  attributes so the theme's custom properties resolve. */}
              <circle
                cx={x}
                cy={y}
                r={r}
                fillOpacity={fillOpacity}
                strokeOpacity={z.owner || isSel ? 1 : 0.55}
                strokeWidth={(isSel ? 2.5 : 1.5) * k}
                strokeDasharray={z.owner ? undefined : `${5 * k} ${5 * k}`}
                style={{ fill: col, stroke: isSel ? 'var(--nex-accent)' : col }}
              />
              {z.mine && !isSel && (
                <circle
                  cx={x}
                  cy={y}
                  r={r + 3 * k}
                  strokeOpacity="0.85"
                  strokeWidth={1.25 * k}
                  style={{ fill: 'none', stroke: 'var(--nex-accent)' }}
                />
              )}
              <text
                x={x}
                y={y}
                dy={3.5 * k}
                textAnchor="middle"
                fontSize={10.5 * k}
                fontWeight="700"
                strokeWidth={0.45 * k}
                paintOrder="stroke"
                className="pointer-events-none select-none"
                style={{
                  fill: z.mine || isSel
                    ? 'var(--nex-accent)'
                    : z.owner ? 'var(--nex-text-strong)' : 'var(--nex-text)',
                  stroke: 'var(--nex-screen)',
                }}
              >
                {z.owner ? z.owner.tag : '·'}
              </text>
            </g>
          )
        })}
      </svg>
      <div className="absolute top-2 right-2 flex flex-col gap-1.5">
        <div className={mapBtn} onClick={() => zoomCenter(1 / 1.5)}>
          <Icon name="plus" className="w-3.5 h-3.5" strokeWidth={2} />
        </div>
        <div className={mapBtn} onClick={() => zoomCenter(1.5)}>
          <Icon name="minus" className="w-3.5 h-3.5" strokeWidth={2} />
        </div>
        <div className={mapBtn} onClick={() => setView({ x: 0, y: 0, w: VW })}>
          <Icon name="expand" className="w-3.5 h-3.5" strokeWidth={2} />
        </div>
      </div>
    </div>
  )
}

function TurfsTab({ turf, t, busy, act, currency }) {
  const confirm = useConfirm()
  const [selected, setSelected] = useState(null)
  const [claimName, setClaimName] = useState('')
  const zones = arr(turf.zones)
  const custom = turf.custom || {}
  if (zones.length === 0 && !custom.canManage) return null

  return (
    <div className="h-full min-h-0 flex gap-3">
      <div className="flex-1 min-w-0">
        <TurfMap zones={zones} selected={selected} onSelect={setSelected} />
      </div>

      {/* Turf list: everything visible next to the map, nothing below a fold.
          Selecting a row (or a circle) expands its influence standings. */}
      <div className="w-[250px] flex-shrink-0 flex flex-col min-h-0">
        <div className="flex-1 min-h-0 overflow-y-auto [scrollbar-gutter:stable] flex flex-col gap-1.5">
          {zones.map((z) => {
            const isSel = selected === z.id
            return (
              <div
                key={z.id}
                onClick={() => setSelected(isSel ? null : z.id)}
                className={`rounded-[var(--nex-radius)] border px-3 py-2 cursor-pointer transition-colors ${
                  isSel
                    ? 'border-[var(--nex-text-dim)] bg-[var(--nex-surface-2)]'
                    : 'border-[var(--nex-border)] bg-[var(--nex-surface)] hover:bg-[var(--nex-surface-2)]'
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-1.5 min-w-0">
                    <span
                      className="h-2 w-2 rounded-full flex-shrink-0"
                      style={{
                        background: z.owner && z.owner.color
                          ? `rgb(${z.owner.color.r},${z.owner.color.g},${z.owner.color.b})`
                          : 'var(--nex-text-faint)',
                      }}
                    />
                    <span className="text-[13px] font-semibold text-[var(--nex-text-strong)] truncate">{z.label}</span>
                  </span>
                  <span className="text-[12px] text-[var(--nex-text-dim)] tabular-nums flex-shrink-0">
                    {Math.round(z.heat * 100)}%
                  </span>
                </div>
                <span className="text-[11px] text-[var(--nex-text-dim)] block truncate">
                  {z.owner
                    ? z.mine
                      ? t('turfs.your_turf')
                      : `${t('turfs.held_by')} ${z.owner.name} [${z.owner.tag}]`
                    : t('turfs.unclaimed')}
                  {z.custom ? ` · ${t('turfs.claimed_turf')}` : ''}
                </span>
                {isSel && (arr(z.standings).length > 0 || (z.custom && z.mineCreated && custom.canManage)) && (
                  <div className="flex flex-col gap-1 border-t border-[var(--nex-border)] mt-2 pt-2">
                    {arr(z.standings).map((s) => (
                      <div key={s.id} className="flex items-center gap-2">
                        <span className="w-10 text-[11px] font-semibold text-[var(--nex-text)] truncate">[{s.tag}]</span>
                        <div className="flex-1 h-1.5 rounded-full bg-[var(--nex-bg)] overflow-hidden">
                          <div
                            className="h-full rounded-full"
                            style={{
                              width: `${Math.min(100, (s.pts / s.max) * 100)}%`,
                              background: s.color ? `rgb(${s.color.r},${s.color.g},${s.color.b})` : 'var(--nex-accent)',
                              opacity: z.owner && s.id === z.owner.id ? 1 : 0.45,
                            }}
                          />
                        </div>
                        <span className="w-7 text-right text-[11px] text-[var(--nex-text-dim)] tabular-nums">{s.pts}</span>
                      </div>
                    ))}
                    {z.custom && z.mineCreated && custom.canManage && (
                      <OutlineButton
                        small
                        muted
                        disabled={busy !== null}
                        className="mt-1 self-start"
                        onClick={async (e) => {
                          e.stopPropagation()
                          const ok = await confirm({
                            title: t('turfs.abandon_confirm'),
                            body: t('confirm.abandon_turf_body'),
                            action: t('turfs.abandon'),
                            danger: true,
                          })
                          if (ok) act('removeTurf', { zoneId: z.id })
                        }}
                      >
                        {t('turfs.abandon')}
                      </OutlineButton>
                    )}
                  </div>
                )}
              </div>
            )
          })}
        </div>

        {/* Claiming: plants a new turf at the player's current position. */}
        {custom.enabled && custom.canManage && (
          <div className="flex-shrink-0 flex flex-col gap-1.5 border-t border-[var(--nex-surface-2)] mt-2 pt-2.5">
            {custom.canCreate ? (
              <>
                <TextInput
                  value={claimName}
                  onChange={setClaimName}
                  maxLength={24}
                  placeholder={t('turfs.claim_name')}
                />
                <PrimaryButton
                  small
                  disabled={claimName.trim().length < 3 || busy !== null}
                  onClick={() => {
                    act('createTurf', { label: claimName.trim() })
                    setClaimName('')
                  }}
                >
                  {t('turfs.claim_submit')}
                  {custom.cost > 0 && <span className="tabular-nums">· {currency}{custom.cost}</span>}
                </PrimaryButton>
                <p className="text-[11px] leading-snug text-[var(--nex-text-dim)]">{t('turfs.claim_hint')}</p>
              </>
            ) : (
              <p className="text-[11px] leading-snug text-[var(--nex-text-dim)]">{t('turfs.claim_limit')}</p>
            )}
          </div>
        )}
        <p className="pt-2 text-[11px] leading-relaxed text-[var(--nex-text-dim)] flex-shrink-0">{t('turfs.hint')}</p>
      </div>
    </div>
  )
}

function WarCard({ war, t, elapsed, busy, act, canWar }) {
  const confirm = useConfirm()
  const active = war.state === 'active'
  const surrenderKey = `surrender:${war.id}`
  const cancelKey = `cancel:${war.id}`
  const timeLeft = active
    ? war.endsIn < 0
      ? t('wars.until_surrender')
      : `${t('wars.ends')} ${fmtTime(war.endsIn - elapsed)}`
    : `${t('wars.expires')} ${fmtTime(war.expiresIn - elapsed)}`

  return (
    <Card className={`p-4 flex items-center gap-3 ${active ? 'border-[var(--nex-text-dim)]' : ''}`}>
      <div className="flex h-9 w-9 items-center justify-center rounded-[var(--nex-radius)] bg-[var(--nex-bg)] border border-[var(--nex-surface-2)] text-[var(--nex-text)] flex-shrink-0">
        <Icon name={active ? 'swords' : 'flag'} className="w-[18px] h-[18px]" strokeWidth={1.75} />
      </div>
      <div className="flex flex-col min-w-0 flex-1 leading-tight">
        <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] truncate">
          {war.other.name} <span className="text-[var(--nex-text-dim)] font-medium">[{war.other.tag}]</span>
        </span>
        <span className="text-[12px] text-[var(--nex-text-dim)] tabular-nums">
          {active
            ? `${t('wars.kills')} ${war.myKills} : ${war.theirKills} · ${timeLeft}`
            : `${t('wars.proposed_by')} ${war.proposedBy} · ${timeLeft}`}
        </span>
      </div>
      {active && canWar && (
        <OutlineButton
          small
          disabled={busy !== null}
          onClick={async () => { if (await confirm({ title: t('wars.surrender_confirm'), body: t('confirm.surrender_body'), action: t('wars.surrender'), danger: true })) act('surrenderWar', { warId: war.id }) }}
        >
          {t('wars.surrender')}
        </OutlineButton>
      )}
      {war.canRespond && (
        <>
          <OutlineButton small muted disabled={busy !== null} onClick={() => act('respondWar', { warId: war.id, accept: false })}>
            {t('wars.deny')}
          </OutlineButton>
          <PrimaryButton small disabled={busy !== null} onClick={() => act('respondWar', { warId: war.id, accept: true })}>
            {t('wars.accept')}
          </PrimaryButton>
        </>
      )}
      {!active && war.role === 'attacker' && canWar && (
        <OutlineButton
          small
          muted
          disabled={busy !== null}
          onClick={async () => { if (await confirm({ title: t('wars.cancel_confirm'), body: t('confirm.withdraw_war_body'), action: t('wars.cancel') })) act('cancelWar', { warId: war.id }) }}
        >
          {t('wars.cancel')}
        </OutlineButton>
      )}
    </Card>
  )
}

function WarsTab({ turf, t, busy, act }) {
  const confirm = useConfirm()
  // Countdowns tick locally; the server re-validates every action anyway.
  const [receivedAt] = useState(() => Date.now())
  const [now, setNow] = useState(Date.now())
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 1000)
    return () => clearInterval(id)
  }, [])
  const elapsed = (now - receivedAt) / 1000

  const wars = arr(turf.wars)
  const rivals = arr(turf.rivals)
  const sections = [
    { key: 'active', label: t('wars.active'), wars: wars.filter((w) => w.state === 'active') },
    { key: 'incoming', label: t('wars.incoming'), wars: wars.filter((w) => w.state === 'proposed' && w.role === 'defender') },
    { key: 'outgoing', label: t('wars.outgoing'), wars: wars.filter((w) => w.state === 'proposed' && w.role === 'attacker') },
  ].filter((s) => s.wars.length > 0)

  const statusLabel = { proposed: t('wars.status_proposed'), active: t('wars.status_active'), cooldown: t('wars.status_cooldown') }

  return (
    <div className="flex flex-col gap-4">
      {!turf.canWar && (
        <p className="px-1 text-[12px] leading-relaxed text-[var(--nex-text-dim)]">{t('wars.no_permission_hint')}</p>
      )}

      {sections.length === 0 && (
        <Card className="p-5 flex flex-col items-center gap-2 text-center">
          <Icon name="swords" className="w-6 h-6 text-[var(--nex-text-faint)]" strokeWidth={1.5} />
          <span className="text-[13px] font-semibold text-[var(--nex-text-strong)]">{t('wars.no_wars')}</span>
          <span className="text-[12px] text-[var(--nex-text-dim)]">{t('wars.no_wars_hint')}</span>
        </Card>
      )}

      {sections.map((s) => (
        <div key={s.key} className="flex flex-col gap-2">
          <span className="px-1 text-[12px] font-medium text-[var(--nex-text-dim)]">{s.label}</span>
          {s.wars.map((w) => (
            <WarCard
              key={w.id}
              war={w}
              t={t}
              elapsed={elapsed}
              busy={busy}
              act={act}
             
             
              canWar={turf.canWar}
            />
          ))}
        </div>
      ))}

      {turf.canWar && (
        <div className="flex flex-col gap-2">
          <span className="px-1 text-[12px] font-medium text-[var(--nex-text-dim)]">{t('wars.declare')}</span>
          {rivals.length === 0 ? (
            <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('wars.no_rivals')}</p>
          ) : (
            rivals.map((r) => {
              const declareKey = `declare:${r.id}`
              return (
                <Card key={r.id} className="p-3 flex items-center gap-3">
                  <div className="flex flex-col min-w-0 flex-1 leading-tight">
                    <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] truncate">
                      {r.name} <span className="text-[var(--nex-text-dim)] font-medium">[{r.tag}]</span>
                    </span>
                    {r.status && <span className="text-[12px] text-[var(--nex-text-dim)]">{statusLabel[r.status] || r.status}</span>}
                  </div>
                  {!r.status && (
                    <OutlineButton
                      small
                      disabled={busy !== null}
                      onClick={async () => { if (await confirm({ title: t('wars.declare_confirm'), body: t('confirm.declare_body'), action: t('wars.declare_action') })) act('proposeWar', { target: r.id }) }}
                    >
                      {t('wars.declare_action')}
                      <Icon name="swords" className="w-3.5 h-3.5" strokeWidth={1.75} />
                    </OutlineButton>
                  )}
                </Card>
              )
            })
          )}
          <p className="px-1 text-[12px] leading-relaxed text-[var(--nex-text-dim)]">{t('wars.declare_hint')}</p>
        </div>
      )}
    </div>
  )
}

function BankTab({ gang, t, busy, act, currency }) {
  const [amount, setAmount] = useState('')
  const val = Math.floor(Number(amount)) || 0
  const kindLabel = (k) => {
    const v = t(`bank.kind_${k}`)
    return v.startsWith('bank.') ? k : v
  }
  return (
    <div className="flex min-h-full flex-col gap-4">
      <Card className="p-4 flex items-center justify-between gap-4 flex-wrap">
        <div className="flex flex-col leading-tight">
          <span className="text-[12px] text-[var(--nex-text-dim)]">{t('bank.balance')}</span>
          <span className="text-[22px] font-bold text-[var(--nex-text-strong)] tabular-nums">{fmtMoney(gang.bank, currency)}</span>
        </div>
        {(gang.myPerms.deposit || gang.myPerms.withdraw) && (
          <div className="flex items-center gap-2">
            <TextInput
              value={amount}
              onChange={(v) => setAmount(v.replace(/[^0-9]/g, ''))}
              placeholder={t('bank.amount')}
              className="w-32"
            />
            {gang.myPerms.deposit && (
              <PrimaryButton
                small
                disabled={val < 1 || busy !== null}
                onClick={() => {
                  act('bankDeposit', { amount: val })
                  setAmount('')
                }}
              >
                {t('bank.deposit')}
              </PrimaryButton>
            )}
            {gang.myPerms.withdraw && (
              <OutlineButton
                small
                disabled={val < 1 || busy !== null}
                onClick={() => {
                  act('bankWithdraw', { amount: val })
                  setAmount('')
                }}
              >
                {t('bank.withdraw')}
              </OutlineButton>
            )}
          </div>
        )}
      </Card>

      <div className="flex min-h-0 flex-1 flex-col gap-1.5">
        <span className="px-1 text-[12px] font-medium text-[var(--nex-text-dim)]">{t('bank.history')}</span>
        {arr(gang.tx).length === 0 && <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('bank.empty')}</p>}
        {arr(gang.tx).map((x, i) => (
          <Card key={i} className="px-3 py-2 flex items-center gap-3">
            <span
              className={`text-[13px] font-bold tabular-nums w-24 flex-shrink-0 ${
                x.amount >= 0 ? 'text-[var(--nex-text-strong)]' : 'text-[var(--nex-text-dim)]'
              }`}
            >
              {x.amount >= 0 ? '+' : '−'}{fmtMoney(Math.abs(x.amount), currency)}
            </span>
            <span className="text-[12px] text-[var(--nex-text)] flex-1 truncate">
              {kindLabel(x.kind)}
              {x.by ? ` · ${x.by}` : ''}
            </span>
            <span className="text-[11px] text-[var(--nex-text-faint)] tabular-nums flex-shrink-0">{fmtMoney(x.bal, currency)}</span>
            <span className="text-[11px] text-[var(--nex-text-faint)] tabular-nums w-10 text-right flex-shrink-0">{timeAgo(x.t)}</span>
          </Card>
        ))}
      </div>
    </div>
  )
}

function MissionsTab({ ops, t, busy, act, currency }) {
  const confirm = useConfirm()
  const [receivedAt] = useState(() => Date.now())
  const [now, setNow] = useState(Date.now())
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 1000)
    return () => clearInterval(id)
  }, [])
  const elapsed = (now - receivedAt) / 1000

  if (!ops.missionsEnabled) {
    return <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('missions.disabled')}</p>
  }
  const cooldown = Math.max(0, ops.cooldown - elapsed)
  const stageLabel = (s) => {
    const v = t(`missions.stage_${s}`)
    return v.startsWith('missions.') ? s : v
  }

  return (
    <div className="flex min-h-full flex-col gap-4">
      {!ops.canMissions && <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('missions.no_permission_hint')}</p>}

      {ops.active ? (
        <Card className="p-4 flex flex-col gap-2.5">
          <div className="flex items-center justify-between gap-3">
            <div className="flex flex-col leading-tight min-w-0">
              <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] truncate">{ops.active.label}</span>
              <span className="text-[12px] text-[var(--nex-text-dim)]">
                {stageLabel(ops.active.stage)} · {t('missions.started_by')} {ops.active.starter}
              </span>
            </div>
            <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] tabular-nums flex-shrink-0">
              {fmtTime(Math.max(0, ops.active.timeLeft - elapsed))}
            </span>
          </div>
          <div className="flex items-center justify-between border-t border-[var(--nex-border)] pt-2.5">
            <span className="text-[13px] text-[var(--nex-text-dim)]">
              {t('missions.reward')}{' '}
              <span className="text-[var(--nex-text-strong)] font-semibold tabular-nums">{fmtMoney(ops.active.reward, currency)}</span>
            </span>
            {ops.canMissions && (
              <OutlineButton
                small
                disabled={busy !== null}
                onClick={async () => { if (await confirm({ title: t('missions.abandon_confirm'), body: t('confirm.abandon_mission_body'), action: t('missions.abandon'), danger: true })) act('abandonMission') }}
              >
                {t('missions.abandon')}
              </OutlineButton>
            )}
          </div>
        </Card>
      ) : (
        <>
          {cooldown > 0 && (
            <p className="px-1 text-[12px] text-[var(--nex-text-dim)] tabular-nums">
              {t('missions.cooldown')} {fmtTime(cooldown)}
            </p>
          )}
          <div className="flex items-center justify-between px-1">
            <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">{t('missions.offers')}</span>
            <span className="text-[11px] text-[var(--nex-text-faint)] tabular-nums">
              {t('missions.resets')} {fmtTime(Math.max(0, ops.offerResetIn - elapsed))}
            </span>
          </div>
          {arr(ops.offers).map((o) => (
            <Card key={o.id} className="p-3.5 flex items-center gap-3">
              <div className="flex h-9 w-9 items-center justify-center rounded-[var(--nex-radius)] bg-[var(--nex-bg)] border border-[var(--nex-surface-2)] text-[var(--nex-text)] flex-shrink-0">
                <Icon name="briefcase" className="w-[18px] h-[18px]" strokeWidth={1.75} />
              </div>
              <div className="flex flex-col min-w-0 flex-1 leading-tight">
                <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] truncate">{o.label}</span>
                <span className="text-[12px] text-[var(--nex-text-dim)] truncate">{o.desc}</span>
              </div>
              <div className="flex flex-col items-end leading-tight flex-shrink-0">
                <span className="text-[13px] font-semibold text-[var(--nex-text-strong)] tabular-nums">{fmtMoney(o.reward, currency)}</span>
                <span className="text-[11px] text-[var(--nex-text-dim)]">+{o.rep} rep</span>
              </div>
              {ops.canMissions && (
                <PrimaryButton
                  small
                  disabled={busy !== null || cooldown > 0}
                  onClick={() => act('startMission', { offer: o.id })}
                >
                  {t('missions.start')}
                </PrimaryButton>
              )}
            </Card>
          ))}
        </>
      )}
    </div>
  )
}

function ContractsTab({ ops, t, busy, act, currency }) {
  const confirm = useConfirm()
  const [receivedAt] = useState(() => Date.now())
  const [now, setNow] = useState(Date.now())
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 1000)
    return () => clearInterval(id)
  }, [])
  const elapsed = (now - receivedAt) / 1000

  const [target, setTarget] = useState('')
  const [reward, setReward] = useState('')
  const [reason, setReason] = useState('')
  const rewardVal = Math.floor(Number(reward)) || 0
  const valid = Number(target) > 0 && rewardVal >= (ops.contractMin || 0)

  return (
    <div className="flex min-h-full flex-col gap-4">
      {ops.contractsEnabled && ops.canContracts && (
        <Card className="p-4 flex flex-col gap-3">
          <span className="text-[13px] font-semibold text-[var(--nex-text-strong)]">{t('contracts.place')}</span>
          <div className="flex gap-3">
            <div className="flex flex-col gap-1.5 w-32">
              <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">{t('contracts.target')}</span>
              <TextInput value={target} onChange={(v) => setTarget(v.replace(/[^0-9]/g, ''))} placeholder="#" />
            </div>
            <div className="flex flex-col gap-1.5 w-36">
              <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">
                {t('contracts.reward')} (min {fmtMoney(ops.contractMin, currency)})
              </span>
              <TextInput value={reward} onChange={(v) => setReward(v.replace(/[^0-9]/g, ''))} placeholder="0" />
            </div>
            <div className="flex flex-col gap-1.5 flex-1">
              <span className="text-[12px] font-medium text-[var(--nex-text-dim)]">{t('contracts.reason')}</span>
              <TextInput value={reason} onChange={setReason} maxLength={80} placeholder="…" />
            </div>
          </div>
          <div className="flex items-center justify-between border-t border-[var(--nex-border)] pt-3">
            <span className="text-[11px] text-[var(--nex-text-dim)] flex-1 pr-4">{t('contracts.escrow_hint')}</span>
            <PrimaryButton
              small
              disabled={!valid || busy !== null}
              onClick={() => {
                act('placeContract', { target: Number(target), reward: rewardVal, reason: reason.trim() })
                setTarget('')
                setReward('')
                setReason('')
              }}
            >
              {t('contracts.submit')}
              <Icon name="crosshair" className="w-3.5 h-3.5" strokeWidth={1.75} />
            </PrimaryButton>
          </div>
        </Card>
      )}
      {!ops.canContracts && <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('contracts.no_permission_hint')}</p>}

      <div className="flex flex-col gap-1.5">
        <span className="px-1 text-[12px] font-medium text-[var(--nex-text-dim)]">{t('contracts.open')}</span>
        {arr(ops.contracts).length === 0 && <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('contracts.none')}</p>}
        {arr(ops.contracts).map((c) => {
          const cancelKey = `ccancel:${c.id}`
          return (
            <Card key={c.id} className="p-3 flex items-center gap-3">
              <div className="flex h-9 w-9 items-center justify-center rounded-[var(--nex-radius)] bg-[var(--nex-bg)] border border-[var(--nex-surface-2)] text-[var(--nex-text)] flex-shrink-0">
                <Icon name="crosshair" className="w-[18px] h-[18px]" strokeWidth={1.75} />
              </div>
              <div className="flex flex-col min-w-0 flex-1 leading-tight">
                <span className="text-[14px] font-semibold text-[var(--nex-text-strong)] truncate">
                  {c.targetName}
                  <span className="ml-2 text-[13px] font-semibold text-[var(--nex-text)] tabular-nums">
                    {fmtMoney(c.reward, currency)}
                  </span>
                </span>
                <span className="text-[12px] text-[var(--nex-text-dim)] truncate">
                  {c.reason} · {t('contracts.by')} [{c.by}] · {t('contracts.expires')}{' '}
                  {fmtLong(Math.max(0, c.expiresIn - elapsed))}
                </span>
              </div>
              {c.mine && ops.canContracts && (
                <OutlineButton
                  small
                  muted
                  disabled={busy !== null}
                  onClick={async () => { if (await confirm({ title: t('contracts.cancel_confirm'), body: t('confirm.cancel_contract_body'), action: t('contracts.cancel') })) act('cancelContract', { id: c.id }) }}
                >
                  {t('contracts.cancel')}
                </OutlineButton>
              )}
            </Card>
          )
        })}
      </div>
    </div>
  )
}

function LogsTab({ gang, t }) {
  const [filter, setFilter] = useState('all')
  const logs = arr(gang.log)
  const kinds = [...new Set(logs.map((l) => l.kind))]
  const shown = filter === 'all' ? logs : logs.filter((l) => l.kind === filter)
  const label = (k) => {
    const v = t(`logs.kind_${k}`)
    return v.startsWith('logs.') ? k : v
  }
  const chip = (id, text) => (
    <span
      key={id}
      onClick={() => setFilter(id)}
      className={`px-2.5 py-1 rounded-full text-[11px] font-medium cursor-pointer select-none border transition-colors ${
        filter === id
          ? 'bg-[var(--nex-accent)] text-[var(--nex-accent-ink)] border-[var(--nex-accent)]'
          : 'bg-[var(--nex-surface)] text-[var(--nex-text-dim)] border-[var(--nex-border)] hover:text-[var(--nex-text-strong)]'
      }`}
    >
      {text}
    </span>
  )
  return (
    <div className="flex min-h-full flex-col gap-4">
      <div className="flex items-center gap-1.5 flex-wrap px-1">
        {chip('all', t('logs.all'))}
        {kinds.map((k) => chip(k, label(k)))}
      </div>
      {shown.length === 0 && <p className="px-1 text-[12px] text-[var(--nex-text-dim)]">{t('logs.empty')}</p>}
      <div className="flex min-h-0 flex-1 flex-col gap-1.5">
        {shown.map((l, i) => (
          <Card key={i} className="px-3 py-2 flex items-center gap-2.5">
            <span className="nex-surface-flat rounded-[var(--nex-radius)] border border-[var(--nex-border)] px-2 py-0.5 text-[11px] font-medium capitalize text-[var(--nex-text-dim)] w-[86px] text-center flex-shrink-0">
              {label(l.kind)}
            </span>
            <span className="text-[12px] text-[var(--nex-text)] flex-1">{l.text}</span>
            <span className="text-[11px] text-[var(--nex-text-faint)] tabular-nums flex-shrink-0">{timeAgo(l.t)}</span>
          </Card>
        ))}
      </div>
    </div>
  )
}

const PERM_LIST = [
  'invite', 'kick', 'promote', 'war', 'turf', 'deposit', 'withdraw',
  'logs', 'missions', 'contracts', 'manage', 'ranks', 'disband',
]

function RanksTab({ gang, t, busy, act }) {
  const [ranks, setRanks] = useState(() =>
    arr(gang.ranksFull).map((r) => ({ name: r.name, perms: { ...(r.perms || {}) } }))
  )
  const update = (i, patch) => {
    setRanks((prev) => prev.map((r, j) => (j === i ? { ...r, ...patch } : r)))
  }
  const togglePerm = (i, key) => {
    setRanks((prev) =>
      prev.map((r, j) =>
        j === i ? { ...r, perms: { ...r.perms, [key]: !r.perms[key] } } : r
      )
    )
  }
  const addRank = () => {
    setRanks((prev) => [...prev.slice(0, -1), { name: 'New Rank', perms: {} }, prev[prev.length - 1]])
  }
  const removeRank = (i) => {
    setRanks((prev) => prev.filter((_, j) => j !== i))
  }
  const valid = ranks.length >= 2 && ranks.every((r) => r.name.trim().length >= 2)

  return (
    <div className="flex min-h-full flex-col gap-4">
      <p className="px-1 text-[12px] leading-relaxed text-[var(--nex-text-dim)]">{t('ranks.hint')}</p>
      {ranks.map((r, i) => {
        const isBoss = i === ranks.length - 1
        return (
          <Card key={i} className="p-3 flex flex-col gap-2">
            <div className="flex items-center gap-2.5">
              <span className="w-6 text-center text-[12px] font-semibold text-[var(--nex-text-faint)] tabular-nums flex-shrink-0">
                {i + 1}
              </span>
              <TextInput
                value={r.name}
                onChange={(v) => update(i, { name: v })}
                maxLength={18}
                placeholder={t('ranks.name_placeholder')}
                className="w-44"
              />
              {isBoss && <Icon name="crown" className="w-4 h-4 text-[var(--nex-text)]" strokeWidth={1.75} />}
              <span className="flex-1" />
              {!isBoss && ranks.length > 2 && (
                <OutlineButton small muted disabled={busy !== null} onClick={() => removeRank(i)}>
                  {t('ranks.remove')}
                </OutlineButton>
              )}
            </div>
            <div className="flex items-center gap-1.5 flex-wrap pl-8">
              {PERM_LIST.map((key) => {
                const on = isBoss || r.perms[key] === true
                return (
                  <span
                    key={key}
                    onClick={isBoss ? undefined : () => togglePerm(i, key)}
                    className={`px-2 py-0.5 rounded-full text-[10.5px] font-medium select-none border transition-colors ${
                      on
                        ? 'bg-[var(--nex-accent)] text-[var(--nex-accent-ink)] border-[var(--nex-accent)]'
                        : 'bg-[var(--nex-bg)] text-[var(--nex-text-dim)] border-[var(--nex-border)] hover:text-[var(--nex-text-strong)]'
                    } ${isBoss ? 'opacity-60' : 'cursor-pointer'}`}
                  >
                    {t(`ranks.perm_${key}`)}
                  </span>
                )
              })}
            </div>
          </Card>
        )
      })}
      <div className="flex items-center justify-between">
        <OutlineButton small disabled={busy !== null || ranks.length >= 10} onClick={addRank}>
          {t('ranks.add')}
          <Icon name="plus" className="w-3.5 h-3.5" strokeWidth={2} />
        </OutlineButton>
        <PrimaryButton small disabled={!valid || busy !== null} onClick={() => act('updateRanks', { ranks })}>
          {t('ranks.save')}
        </PrimaryButton>
      </div>
    </div>
  )
}

export default function GangPanel({ data, t, onClose, dispatch, initialTab }) {
  const inGang = data.inGang
  const gang = data.gang

  const tabs = useMemo(() => {
    if (inGang) {
      const list = [
        { id: 'dashboard', icon: 'grid', label: t('tabs.dashboard') },
        { id: 'members', icon: 'users', label: t('tabs.members'), count: gang.memberCount },
        { id: 'bank', icon: 'bank', label: t('tabs.bank') },
      ]
      if (data.turf) {
        list.push({ id: 'turfs', icon: 'map', label: t('tabs.turfs') })
        list.push({ id: 'wars', icon: 'swords', label: t('tabs.wars'), count: arr(data.turf.wars).length })
      }
      if (data.ops) {
        list.push({ id: 'missions', icon: 'briefcase', label: t('tabs.missions') })
        list.push({ id: 'contracts', icon: 'crosshair', label: t('tabs.contracts'), count: arr(data.ops.contracts).length })
      }
      if (gang.myPerms.logs) list.push({ id: 'logs', icon: 'list', label: t('tabs.logs') })
      if (gang.myPerms.ranks) list.push({ id: 'ranks', icon: 'sliders', label: t('tabs.ranks') })
      list.push({ id: 'settings', icon: 'gear', label: t('tabs.settings') })
      return list
    }
    return [
      { id: 'create', icon: 'plus', label: t('tabs.create') },
      { id: 'invites', icon: 'mail', label: t('tabs.invites'), count: arr(data.invites).length },
    ]
  }, [inGang, gang, data.turf, data.ops, data.invites, t])

  // Tab switching runs in two phases: the sidebar highlights the target
  // immediately, the old content plays its exit animation, then the content
  // swaps and plays the entrance (same pattern as the rentals panel).
  // ?tab=<id> preselects a tab — dev/browser previews only; the CEF url has
  // no query string so in-game behavior is unchanged.
  // `initialTab` comes from the browser preview bar; ?tab=<id> still works.
  const urlTab = initialTab || new URLSearchParams(window.location.search).get('tab')
  const firstTab = tabs.some((tab) => tab.id === urlTab) ? urlTab : tabs[0].id
  const [activeTab, setActiveTab] = useState(firstTab)
  const [shownTab, setShownTab] = useState(firstTab)
  const [tabAnim, setTabAnim] = useState('in')
  const targetRef = useRef(firstTab)

  // Mode flips (created / joined / left a gang) reset to the first tab.
  // Compare against the previous value instead of skipping the first run —
  // StrictMode double-invokes effects, which a didMount flag mishandles.
  const prevInGang = useRef(inGang)
  useEffect(() => {
    if (prevInGang.current === inGang) return
    prevInGang.current = inGang
    targetRef.current = tabs[0].id
    setActiveTab(tabs[0].id)
    setShownTab(tabs[0].id)
    setTabAnim('in')
  }, [inGang]) // eslint-disable-line react-hooks/exhaustive-deps

  const switchTab = (id) => {
    if (id === targetRef.current) return
    targetRef.current = id
    setActiveTab(id)
    setTabAnim('out')
    setTimeout(() => {
      setShownTab(targetRef.current)
      setTabAnim('in')
    }, 140)
  }

  const [busy, setBusy] = useState(null) // action name in flight
  const [error, setError] = useState(null)

  // Errors auto-clear so the footer never shows a stale message.
  useEffect(() => {
    if (!error) return
    const id = setTimeout(() => setError(null), 4000)
    return () => clearTimeout(id)
  }, [error])

  const act = async (name, payload) => {
    if (busy) return
    setError(null)
    setBusy(name)
    const res = await dispatch(name, payload)
    setBusy(null)
    if (!res || res.ok === false) {
      setError(t(`errors.${res?.error || 'generic'}`))
    }
  }

  return (
    // Fills the tablet screen; the device shell supplies the bezel and chrome.
    <div className="pointer-events-auto h-full w-full">
      <div className="relative flex h-full w-full flex-col overflow-hidden bg-[var(--nex-bg-alt)] text-[var(--nex-text)]">
        {/* Burner CRT sweep — hidden by CSS under the other themes. */}
        <div className="nex-sweep" />

        {/* Header — sits above the content plane, so it carries the sheen and a
            shadow that falls onto the body. */}
        <div
          className="nex-glass relative z-10 flex items-center justify-between h-[70px] px-6 flex-shrink-0 border-b border-[var(--nex-border)]"
          style={{
            backgroundColor: 'var(--nex-bg)',
            backgroundImage: 'var(--nex-sheen)',
            boxShadow: '0 1px 0 rgba(0,0,0,.35), 0 8px 20px -14px rgba(0,0,0,.7)',
          }}
        >
          <div className="flex items-center gap-2.5">
            <div className="flex h-8 w-8 items-center justify-center rounded-[var(--nex-radius)] bg-[var(--nex-surface)] border border-[var(--nex-border)] text-[var(--nex-text-strong)]">
              <Icon name="shield" className="w-[18px] h-[18px]" strokeWidth={1.75} />
            </div>
            <div className="flex flex-col leading-tight">
              <span className="flex items-center gap-2 text-[14px] font-semibold text-[var(--nex-text-strong)] whitespace-nowrap">
                {inGang ? gang.name : t('title')}
                {inGang && gang.color && (
                  <span
                    className="h-2.5 w-2.5 rounded-full"
                    style={{ background: `rgb(${gang.color.r},${gang.color.g},${gang.color.b})` }}
                  />
                )}
              </span>
              <span className="text-[11px] text-[var(--nex-text-dim)] whitespace-nowrap">
                {inGang ? `[${gang.tag}] · ${gang.ranks[gang.myRank - 1] || ''}` : t('no_gang_title')}
              </span>
            </div>
          </div>
          {/* No close button: ESC powers the tablet down. */}
        </div>

        {/* Body */}
        <div className="flex flex-1 min-h-0">
          {/* Sidebar */}
          {/* Sidebar sits a plane behind the content: darker base, its own
              inner edge, and a shadow cast to the right. */}
          <div
            className="w-[264px] flex-shrink-0 flex flex-col p-3 border-r border-[var(--nex-border)]"
            style={{
              backgroundColor: 'var(--nex-bg)',
              boxShadow: 'inset -1px 0 0 rgba(0,0,0,.28), 6px 0 18px -14px rgba(0,0,0,.75)',
            }}
          >
            <div className="flex flex-col gap-1">
              {tabs.map((tab) => (
                <TabItem
                  key={tab.id}
                  icon={tab.icon}
                  label={tab.label}
                  count={tab.count}
                  active={activeTab === tab.id}
                  onClick={() => switchTab(tab.id)}
                />
              ))}
            </div>
          </div>

          {/* Content */}
          <div className="relative flex-1 flex flex-col min-w-0">
            <div
              key={shownTab}
              className={`${tabAnim === 'out' ? 'nex-tab-out' : 'nex-tab-in'} flex-1 overflow-y-auto [scrollbar-gutter:stable] px-7 pt-6 pb-5 flex flex-col gap-4 min-h-0`}
            >
              {inGang && shownTab === 'dashboard' && <DashboardTab gang={gang} t={t} currency={data.currency} />}
              {inGang && shownTab === 'members' && (
                <MembersTab gang={gang} t={t} busy={busy} act={act} />
              )}
              {inGang && shownTab === 'bank' && (
                <BankTab gang={gang} t={t} busy={busy} act={act} currency={data.currency} />
              )}
              {inGang && shownTab === 'turfs' && data.turf && (
                <TurfsTab
                  turf={data.turf}
                  t={t}
                  busy={busy}
                  act={act}
                 
                 
                  currency={data.currency}
                />
              )}
              {inGang && shownTab === 'wars' && data.turf && (
                <WarsTab turf={data.turf} t={t} busy={busy} act={act} />
              )}
              {inGang && shownTab === 'missions' && data.ops && (
                <MissionsTab ops={data.ops} t={t} busy={busy} act={act} currency={data.currency} />
              )}
              {inGang && shownTab === 'contracts' && data.ops && (
                <ContractsTab ops={data.ops} t={t} busy={busy} act={act} currency={data.currency} />
              )}
              {inGang && shownTab === 'logs' && <LogsTab gang={gang} t={t} />}
              {inGang && shownTab === 'ranks' && (
                <RanksTab gang={gang} t={t} busy={busy} act={act} />
              )}
              {inGang && shownTab === 'settings' && (
                <SettingsTab gang={gang} t={t} busy={busy} act={act} />
              )}
              {!inGang && shownTab === 'create' && (
                <CreateTab creation={data.creation} currency={data.currency} t={t} busy={busy} act={act} />
              )}
              {!inGang && shownTab === 'invites' && (
                <InvitesTab invites={arr(data.invites)} t={t} busy={busy} act={act} />
              )}
            </div>

            {/* Footer */}
            <div className="flex items-center justify-between gap-3 px-5 py-3.5 border-t border-[var(--nex-surface-2)]">
              <span className="text-[13px] font-medium text-[var(--nex-text-dim)] tabular-nums">
                {inGang
                  ? `${gang.memberCount}/${gang.maxMembers} ${t('tabs.members').toLowerCase()} · ${gang.onlineCount} ${t('members.online').toLowerCase()}`
                  : ''}
              </span>
              {error && <span className="nex-fade-in text-[13px] font-medium text-[var(--nex-text-strong)] text-right">{error}</span>}
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
