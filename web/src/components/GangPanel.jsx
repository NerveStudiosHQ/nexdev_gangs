import { useEffect, useMemo, useRef, useState } from 'react'
import { Icon, Card, PrimaryButton, OutlineButton, TextInput } from './controls.jsx'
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

function initials(name) {
  return name
    .split(' ')
    .filter(Boolean)
    .map((w) => w[0])
    .slice(0, 2)
    .join('')
    .toUpperCase()
}

/* Two-step destructive actions: first click arms, second confirms, and the
   armed state decays after a few seconds. */
function useArm(ms = 3000) {
  const [armed, setArmed] = useState(null)
  const timer = useRef(null)
  useEffect(() => () => clearTimeout(timer.current), [])
  const arm = (key) => {
    setArmed(key)
    clearTimeout(timer.current)
    timer.current = setTimeout(() => setArmed(null), ms)
  }
  const clear = () => {
    clearTimeout(timer.current)
    setArmed(null)
  }
  return [armed, arm, clear]
}

/* Mantine NavLink: flat row, raised neutral background when active. */
function TabItem({ icon, label, count, active, onClick }) {
  return (
    <div
      onClick={onClick}
      className={`flex items-center gap-3 h-10 px-3 rounded-[8px] cursor-pointer transition-colors ${
        active ? 'bg-[#2c2e33] text-white' : 'text-[#909296] hover:bg-[#25262b] hover:text-[#c1c2c5]'
      }`}
    >
      <Icon name={icon} className="w-[18px] h-[18px] flex-shrink-0" strokeWidth={1.75} />
      <span className="text-[14px] font-medium flex-1 truncate">{label}</span>
      {count !== undefined && (
        <span className={`text-[12px] tabular-nums ${active ? 'text-[#909296]' : 'text-[#5c5f66]'}`}>{count}</span>
      )}
    </div>
  )
}

function Stat({ icon, label, value }) {
  return (
    <Card className="p-4 flex items-center gap-3">
      <div className="flex h-9 w-9 items-center justify-center rounded-[8px] bg-[#141517] border border-[#2c2e33] text-[#c1c2c5] flex-shrink-0">
        <Icon name={icon} className="w-[18px] h-[18px]" strokeWidth={1.75} />
      </div>
      <div className="flex flex-col min-w-0 leading-tight">
        <span className="text-[12px] text-[#909296]">{label}</span>
        <span className="text-[15px] font-semibold text-white truncate">{value}</span>
      </div>
    </Card>
  )
}

/* Small square icon action used in member rows. */
function IconAction({ icon, title, danger, armed, disabled, onClick }) {
  return (
    <div
      title={title}
      onClick={disabled ? undefined : onClick}
      className={`flex h-8 w-8 items-center justify-center rounded-[8px] border cursor-pointer transition-colors flex-shrink-0 ${
        armed
          ? 'bg-white border-white text-black'
          : danger
            ? 'bg-[#25262b] border-[#373a40] text-[#909296] hover:text-white hover:border-[#909296]'
            : 'bg-[#25262b] border-[#373a40] text-[#c1c2c5] hover:bg-[#2c2e33] hover:text-white'
      } ${disabled ? 'opacity-40 pointer-events-none' : ''}`}
    >
      <Icon name={icon} className="w-4 h-4" strokeWidth={1.75} />
    </div>
  )
}

function OverviewTab({ gang, t }) {
  const founded = new Date(gang.created * 1000).toLocaleDateString()
  return (
    <>
      <div className="grid grid-cols-2 gap-3">
        <Stat icon="users" label={t('overview.members')} value={`${gang.memberCount} / ${gang.maxMembers}`} />
        <Stat icon="user" label={t('overview.online')} value={gang.onlineCount} />
        <Stat icon="shield" label={t('overview.your_rank')} value={gang.ranks[gang.myRank - 1] || gang.myRank} />
        <Stat icon="clock" label={t('overview.founded')} value={founded} />
      </div>
      {gang.myPerms.invite && (
        <p className="px-1 text-[12px] leading-relaxed text-[#909296]">{t('overview.invite_hint')}</p>
      )}
    </>
  )
}

function MembersTab({ gang, t, busy, act, armed, arm }) {
  const myRank = gang.myRank
  return (
    <div className="flex flex-col gap-2">
      {gang.members.map((m) => {
        const canManage = !m.self && m.rank < myRank
        const canPromote = gang.myPerms.promote && canManage && m.rank + 1 < myRank
        const canDemote = gang.myPerms.promote && canManage && m.rank > 1
        const canKick = gang.myPerms.kick && canManage
        const kickKey = `kick:${m.key}`
        return (
          <Card key={m.key} className="p-3 flex items-center gap-3">
            <div className="relative flex h-9 w-9 items-center justify-center rounded-[8px] bg-[#141517] border border-[#2c2e33] text-[12px] font-semibold text-[#c1c2c5] flex-shrink-0">
              {m.boss ? <Icon name="crown" className="w-[18px] h-[18px]" strokeWidth={1.75} /> : initials(m.name)}
              <span
                className={`absolute -bottom-0.5 -right-0.5 h-2.5 w-2.5 rounded-full border-2 border-[#25262b] ${
                  m.online ? 'bg-white' : 'bg-[#5c5f66]'
                }`}
              />
            </div>
            <div className="flex flex-col min-w-0 flex-1 leading-tight">
              <span className="text-[14px] font-semibold text-white truncate">
                {m.name}
                {m.self && <span className="ml-2 text-[11px] font-medium text-[#909296]">({t('members.you')})</span>}
              </span>
              <span className="text-[12px] text-[#909296]">
                {m.rankName} · {m.online ? t('members.online') : t('members.offline')}
              </span>
            </div>
            <div className="flex items-center gap-1.5">
              {canPromote && (
                <IconAction
                  icon="arrowUp"
                  title={t('members.promote')}
                  disabled={busy !== null}
                  onClick={() => act('setRank', { member: m.key, rank: m.rank + 1 })}
                />
              )}
              {canDemote && (
                <IconAction
                  icon="arrowDown"
                  title={t('members.demote')}
                  disabled={busy !== null}
                  onClick={() => act('setRank', { member: m.key, rank: m.rank - 1 })}
                />
              )}
              {canKick && (
                <IconAction
                  icon="trash"
                  title={armed === kickKey ? t('members.kick_confirm') : t('members.kick')}
                  danger
                  armed={armed === kickKey}
                  disabled={busy !== null}
                  onClick={() => (armed === kickKey ? act('kick', { member: m.key }) : arm(kickKey))}
                />
              )}
            </div>
          </Card>
        )
      })}
    </div>
  )
}

function SettingsTab({ gang, t, busy, act, armed, arm }) {
  const isBoss = gang.myRank === gang.ranks.length
  const bossBlocked = isBoss && gang.memberCount > 1
  return (
    <div className="flex flex-col gap-3">
      <Card className="p-4 flex items-center justify-between gap-4">
        <div className="flex flex-col min-w-0 leading-tight">
          <span className="text-[13px] font-semibold text-white">{t('settings.leave')}</span>
          <span className="text-[12px] text-[#909296]">
            {bossBlocked ? t('settings.boss_leave_hint') : t('settings.leave_hint')}
          </span>
        </div>
        <OutlineButton
          small
          disabled={busy !== null || bossBlocked}
          onClick={() => (armed === 'leave' ? act('leave') : arm('leave'))}
        >
          {armed === 'leave' ? t('settings.leave_confirm') : t('settings.leave')}
          <Icon name="exit" className="w-3.5 h-3.5" strokeWidth={1.75} />
        </OutlineButton>
      </Card>

      {gang.myPerms.disband && (
        <Card className="p-4 flex items-center justify-between gap-4 border-[#2c2e33] bg-[#141517]">
          <div className="flex flex-col min-w-0 leading-tight">
            <span className="text-[13px] font-semibold text-white">{t('settings.disband')}</span>
            <span className="text-[12px] text-[#909296]">{t('settings.disband_hint')}</span>
          </div>
          <PrimaryButton
            small
            disabled={busy !== null}
            onClick={() => (armed === 'disband' ? act('disband') : arm('disband'))}
          >
            {armed === 'disband' ? t('settings.disband_confirm') : t('settings.disband')}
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
        <Icon name="shield" className="w-6 h-6 text-[#5c5f66]" strokeWidth={1.5} />
        <span className="text-[13px] text-[#909296]">{t('create.disabled_hint')}</span>
      </Card>
    )
  }

  return (
    <Card className="p-5 flex flex-col gap-4">
      <div className="flex flex-col gap-1.5">
        <span className="text-[12px] font-medium text-[#909296]">{t('create.name_label')}</span>
        <TextInput value={name} onChange={setName} maxLength={24} placeholder={t('create.name_placeholder')} />
      </div>
      <div className="flex flex-col gap-1.5">
        <span className="text-[12px] font-medium text-[#909296]">{t('create.tag_label')}</span>
        <TextInput
          value={tag}
          onChange={(v) => setTag(v.toUpperCase())}
          maxLength={5}
          placeholder={t('create.tag_placeholder')}
          className="w-32"
        />
      </div>
      <div className="flex items-center justify-between border-t border-[#373a40] pt-4">
        <span className="text-[13px] text-[#909296]">
          {t('create.cost')}{' '}
          <span className="font-semibold text-white tabular-nums">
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
        <Icon name="mail" className="w-6 h-6 text-[#5c5f66]" strokeWidth={1.5} />
        <span className="text-[13px] font-semibold text-white">{t('invites.empty_title')}</span>
        <span className="text-[12px] text-[#909296]">{t('invites.empty_hint')}</span>
      </Card>
    )
  }

  return (
    <div className="flex flex-col gap-2">
      {live.map((inv) => (
        <Card key={inv.gangId} className="p-4 flex items-center gap-3">
          <div className="flex h-9 w-9 items-center justify-center rounded-[8px] bg-[#141517] border border-[#2c2e33] text-[#c1c2c5] flex-shrink-0">
            <Icon name="shield" className="w-[18px] h-[18px]" strokeWidth={1.75} />
          </div>
          <div className="flex flex-col min-w-0 flex-1 leading-tight">
            <span className="text-[14px] font-semibold text-white truncate">
              {inv.gangName} <span className="text-[#909296] font-medium">[{inv.tag}]</span>
            </span>
            <span className="text-[12px] text-[#909296] tabular-nums">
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
    'flex h-7 w-7 items-center justify-center rounded-[6px] border border-[#373a40] bg-[#1a1b1e]/90 text-[#c1c2c5] cursor-pointer hover:bg-[#2c2e33] hover:text-white transition-colors'

  return (
    <div
      ref={boxRef}
      className="relative h-full w-full overflow-hidden rounded-[8px] border border-[#2c2e33] bg-[#0e0f11]"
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
          style={{ filter: 'grayscale(1) brightness(0.38) contrast(1.25)' }}
        />
        {zones.map((z) => {
          const x = ux(z.x)
          const y = uy(z.y)
          const r = Math.max(ur(z.radius), 11 * k)
          const isSel = selected === z.id
          const col = z.owner && z.owner.color ? `rgb(${z.owner.color.r},${z.owner.color.g},${z.owner.color.b})` : '#ffffff'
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
              <circle
                cx={x}
                cy={y}
                r={r}
                fill={col}
                fillOpacity={fillOpacity}
                stroke={isSel ? '#ffffff' : col}
                strokeOpacity={z.owner || isSel ? 1 : 0.55}
                strokeWidth={(isSel ? 2.5 : 1.5) * k}
                strokeDasharray={z.owner ? undefined : `${5 * k} ${5 * k}`}
              />
              {z.mine && !isSel && (
                <circle
                  cx={x}
                  cy={y}
                  r={r + 3 * k}
                  fill="none"
                  stroke="#ffffff"
                  strokeOpacity="0.85"
                  strokeWidth={1.25 * k}
                />
              )}
              <text
                x={x}
                y={y}
                dy={3.5 * k}
                textAnchor="middle"
                fontSize={10.5 * k}
                fontWeight="700"
                fill={z.mine || isSel ? '#ffffff' : z.owner ? '#e9ecef' : '#c1c2c5'}
                stroke="#000000"
                strokeWidth={0.45 * k}
                paintOrder="stroke"
                className="pointer-events-none select-none"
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

function TurfsTab({ turf, t, busy, act, armed, arm, currency }) {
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
                className={`rounded-[8px] border px-3 py-2 cursor-pointer transition-colors ${
                  isSel
                    ? 'border-[#909296] bg-[#2c2e33]'
                    : 'border-[#373a40] bg-[#25262b] hover:bg-[#2c2e33]'
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-1.5 min-w-0">
                    <span
                      className="h-2 w-2 rounded-full flex-shrink-0"
                      style={{
                        background: z.owner && z.owner.color
                          ? `rgb(${z.owner.color.r},${z.owner.color.g},${z.owner.color.b})`
                          : '#5c5f66',
                      }}
                    />
                    <span className="text-[13px] font-semibold text-white truncate">{z.label}</span>
                  </span>
                  <span className="text-[12px] text-[#909296] tabular-nums flex-shrink-0">
                    {Math.round(z.heat * 100)}%
                  </span>
                </div>
                <span className="text-[11px] text-[#909296] block truncate">
                  {z.owner
                    ? z.mine
                      ? t('turfs.your_turf')
                      : `${t('turfs.held_by')} ${z.owner.name} [${z.owner.tag}]`
                    : t('turfs.unclaimed')}
                  {z.custom ? ` · ${t('turfs.claimed_turf')}` : ''}
                </span>
                {isSel && (arr(z.standings).length > 0 || (z.custom && z.mineCreated && custom.canManage)) && (
                  <div className="flex flex-col gap-1 border-t border-[#373a40] mt-2 pt-2">
                    {arr(z.standings).map((s) => (
                      <div key={s.id} className="flex items-center gap-2">
                        <span className="w-10 text-[11px] font-semibold text-[#c1c2c5] truncate">[{s.tag}]</span>
                        <div className="flex-1 h-1.5 rounded-full bg-[#141517] overflow-hidden">
                          <div
                            className="h-full rounded-full"
                            style={{
                              width: `${Math.min(100, (s.pts / s.max) * 100)}%`,
                              background: s.color ? `rgb(${s.color.r},${s.color.g},${s.color.b})` : '#ffffff',
                              opacity: z.owner && s.id === z.owner.id ? 1 : 0.45,
                            }}
                          />
                        </div>
                        <span className="w-7 text-right text-[11px] text-[#909296] tabular-nums">{s.pts}</span>
                      </div>
                    ))}
                    {z.custom && z.mineCreated && custom.canManage && (
                      <OutlineButton
                        small
                        muted
                        disabled={busy !== null}
                        className="mt-1 self-start"
                        onClick={(e) => {
                          e.stopPropagation()
                          if (armed === `abandon:${z.id}`) act('removeTurf', { zoneId: z.id })
                          else arm(`abandon:${z.id}`)
                        }}
                      >
                        {armed === `abandon:${z.id}` ? t('turfs.abandon_confirm') : t('turfs.abandon')}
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
          <div className="flex-shrink-0 flex flex-col gap-1.5 border-t border-[#2c2e33] mt-2 pt-2.5">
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
                <p className="text-[11px] leading-snug text-[#909296]">{t('turfs.claim_hint')}</p>
              </>
            ) : (
              <p className="text-[11px] leading-snug text-[#909296]">{t('turfs.claim_limit')}</p>
            )}
          </div>
        )}
        <p className="pt-2 text-[11px] leading-relaxed text-[#909296] flex-shrink-0">{t('turfs.hint')}</p>
      </div>
    </div>
  )
}

function WarCard({ war, t, elapsed, busy, act, armed, arm, canWar }) {
  const active = war.state === 'active'
  const surrenderKey = `surrender:${war.id}`
  const cancelKey = `cancel:${war.id}`
  const timeLeft = active
    ? war.endsIn < 0
      ? t('wars.until_surrender')
      : `${t('wars.ends')} ${fmtTime(war.endsIn - elapsed)}`
    : `${t('wars.expires')} ${fmtTime(war.expiresIn - elapsed)}`

  return (
    <Card className={`p-4 flex items-center gap-3 ${active ? 'border-[#909296]' : ''}`}>
      <div className="flex h-9 w-9 items-center justify-center rounded-[8px] bg-[#141517] border border-[#2c2e33] text-[#c1c2c5] flex-shrink-0">
        <Icon name={active ? 'swords' : 'flag'} className="w-[18px] h-[18px]" strokeWidth={1.75} />
      </div>
      <div className="flex flex-col min-w-0 flex-1 leading-tight">
        <span className="text-[14px] font-semibold text-white truncate">
          {war.other.name} <span className="text-[#909296] font-medium">[{war.other.tag}]</span>
        </span>
        <span className="text-[12px] text-[#909296] tabular-nums">
          {active
            ? `${t('wars.kills')} ${war.myKills} : ${war.theirKills} · ${timeLeft}`
            : `${t('wars.proposed_by')} ${war.proposedBy} · ${timeLeft}`}
        </span>
      </div>
      {active && canWar && (
        <OutlineButton
          small
          disabled={busy !== null}
          onClick={() => (armed === surrenderKey ? act('surrenderWar', { warId: war.id }) : arm(surrenderKey))}
        >
          {armed === surrenderKey ? t('wars.surrender_confirm') : t('wars.surrender')}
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
          onClick={() => (armed === cancelKey ? act('cancelWar', { warId: war.id }) : arm(cancelKey))}
        >
          {armed === cancelKey ? t('wars.cancel_confirm') : t('wars.cancel')}
        </OutlineButton>
      )}
    </Card>
  )
}

function WarsTab({ turf, t, busy, act, armed, arm }) {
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
        <p className="px-1 text-[12px] leading-relaxed text-[#909296]">{t('wars.no_permission_hint')}</p>
      )}

      {sections.length === 0 && (
        <Card className="p-5 flex flex-col items-center gap-2 text-center">
          <Icon name="swords" className="w-6 h-6 text-[#5c5f66]" strokeWidth={1.5} />
          <span className="text-[13px] font-semibold text-white">{t('wars.no_wars')}</span>
          <span className="text-[12px] text-[#909296]">{t('wars.no_wars_hint')}</span>
        </Card>
      )}

      {sections.map((s) => (
        <div key={s.key} className="flex flex-col gap-2">
          <span className="px-1 text-[11px] font-medium text-[#909296] uppercase tracking-wide">{s.label}</span>
          {s.wars.map((w) => (
            <WarCard
              key={w.id}
              war={w}
              t={t}
              elapsed={elapsed}
              busy={busy}
              act={act}
              armed={armed}
              arm={arm}
              canWar={turf.canWar}
            />
          ))}
        </div>
      ))}

      {turf.canWar && (
        <div className="flex flex-col gap-2">
          <span className="px-1 text-[11px] font-medium text-[#909296] uppercase tracking-wide">{t('wars.declare')}</span>
          {rivals.length === 0 ? (
            <p className="px-1 text-[12px] text-[#909296]">{t('wars.no_rivals')}</p>
          ) : (
            rivals.map((r) => {
              const declareKey = `declare:${r.id}`
              return (
                <Card key={r.id} className="p-3 flex items-center gap-3">
                  <div className="flex flex-col min-w-0 flex-1 leading-tight">
                    <span className="text-[14px] font-semibold text-white truncate">
                      {r.name} <span className="text-[#909296] font-medium">[{r.tag}]</span>
                    </span>
                    {r.status && <span className="text-[12px] text-[#909296]">{statusLabel[r.status] || r.status}</span>}
                  </div>
                  {!r.status && (
                    <OutlineButton
                      small
                      disabled={busy !== null}
                      onClick={() => (armed === declareKey ? act('proposeWar', { target: r.id }) : arm(declareKey))}
                    >
                      {armed === declareKey ? t('wars.declare_confirm') : t('wars.declare_action')}
                      <Icon name="swords" className="w-3.5 h-3.5" strokeWidth={1.75} />
                    </OutlineButton>
                  )}
                </Card>
              )
            })
          )}
          <p className="px-1 text-[12px] leading-relaxed text-[#909296]">{t('wars.declare_hint')}</p>
        </div>
      )}
    </div>
  )
}

export default function GangPanel({ data, t, onClose, dispatch }) {
  const inGang = data.inGang
  const gang = data.gang

  const tabs = useMemo(() => {
    if (inGang) {
      const list = [
        { id: 'overview', icon: 'grid', label: t('tabs.overview') },
        { id: 'members', icon: 'users', label: t('tabs.members'), count: gang.memberCount },
      ]
      if (data.turf) {
        list.push({ id: 'turfs', icon: 'map', label: t('tabs.turfs') })
        list.push({ id: 'wars', icon: 'swords', label: t('tabs.wars'), count: arr(data.turf.wars).length })
      }
      list.push({ id: 'settings', icon: 'gear', label: t('tabs.settings') })
      return list
    }
    return [
      { id: 'create', icon: 'plus', label: t('tabs.create') },
      { id: 'invites', icon: 'mail', label: t('tabs.invites'), count: arr(data.invites).length },
    ]
  }, [inGang, gang, data.turf, data.invites, t])

  // Tab switching runs in two phases: the sidebar highlights the target
  // immediately, the old content plays its exit animation, then the content
  // swaps and plays the entrance (same pattern as the rentals panel).
  // ?tab=<id> preselects a tab — dev/browser previews only; the CEF url has
  // no query string so in-game behavior is unchanged.
  const urlTab = new URLSearchParams(window.location.search).get('tab')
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
  const [armed, arm, clearArm] = useArm()

  // Errors auto-clear so the footer never shows a stale message.
  useEffect(() => {
    if (!error) return
    const id = setTimeout(() => setError(null), 4000)
    return () => clearTimeout(id)
  }, [error])

  const act = async (name, payload) => {
    if (busy) return
    setError(null)
    clearArm()
    setBusy(name)
    const res = await dispatch(name, payload)
    setBusy(null)
    if (!res || res.ok === false) {
      setError(t(`errors.${res?.error || 'generic'}`))
    }
  }

  return (
    <div className="pointer-events-auto absolute inset-0 flex items-center justify-center p-6">
      <div
        className="nex-panel-in relative w-[920px] max-w-full flex flex-col overflow-hidden rounded-[12px] border border-[#2c2e33] bg-[#1a1b1e] text-[#c1c2c5] shadow-[0_20px_60px_rgba(0,0,0,0.65)]"
        style={{ height: 'min(620px, 90vh)' }}
      >
        {/* Header */}
        <div className="flex items-center justify-between h-[56px] px-4 border-b border-[#2c2e33] bg-[#141517] flex-shrink-0">
          <div className="flex items-center gap-2.5">
            <div className="flex h-8 w-8 items-center justify-center rounded-[8px] bg-[#25262b] border border-[#373a40] text-white">
              <Icon name="shield" className="w-[18px] h-[18px]" strokeWidth={1.75} />
            </div>
            <div className="flex flex-col leading-tight">
              <span className="flex items-center gap-2 text-[14px] font-semibold text-white whitespace-nowrap">
                {inGang ? gang.name : t('title')}
                {inGang && gang.color && (
                  <span
                    className="h-2.5 w-2.5 rounded-full"
                    style={{ background: `rgb(${gang.color.r},${gang.color.g},${gang.color.b})` }}
                  />
                )}
              </span>
              <span className="text-[11px] text-[#909296] whitespace-nowrap">
                {inGang ? `[${gang.tag}] · ${gang.ranks[gang.myRank - 1] || ''}` : t('no_gang_title')}
              </span>
            </div>
          </div>
          <div
            onClick={onClose}
            className="flex h-8 w-8 items-center justify-center rounded-[8px] text-[#909296] cursor-pointer hover:bg-[#25262b] hover:text-white transition-colors"
          >
            <Icon name="close" className="w-4 h-4" />
          </div>
        </div>

        {/* Body */}
        <div className="flex flex-1 min-h-0">
          {/* Sidebar */}
          <div className="w-[212px] flex-shrink-0 flex flex-col border-r border-[#2c2e33] bg-[#141517] p-3">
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
              className={`${tabAnim === 'out' ? 'nex-tab-out' : 'nex-tab-in'} flex-1 overflow-y-auto [scrollbar-gutter:stable] px-5 pt-5 pb-4 flex flex-col gap-3 min-h-0`}
            >
              {inGang && shownTab === 'overview' && <OverviewTab gang={gang} t={t} />}
              {inGang && shownTab === 'members' && (
                <MembersTab gang={gang} t={t} busy={busy} act={act} armed={armed} arm={arm} />
              )}
              {inGang && shownTab === 'turfs' && data.turf && (
                <TurfsTab
                  turf={data.turf}
                  t={t}
                  busy={busy}
                  act={act}
                  armed={armed}
                  arm={arm}
                  currency={data.currency}
                />
              )}
              {inGang && shownTab === 'wars' && data.turf && (
                <WarsTab turf={data.turf} t={t} busy={busy} act={act} armed={armed} arm={arm} />
              )}
              {inGang && shownTab === 'settings' && (
                <SettingsTab gang={gang} t={t} busy={busy} act={act} armed={armed} arm={arm} />
              )}
              {!inGang && shownTab === 'create' && (
                <CreateTab creation={data.creation} currency={data.currency} t={t} busy={busy} act={act} />
              )}
              {!inGang && shownTab === 'invites' && (
                <InvitesTab invites={arr(data.invites)} t={t} busy={busy} act={act} />
              )}
            </div>

            {/* Footer */}
            <div className="flex items-center justify-between gap-3 px-5 py-3.5 border-t border-[#2c2e33]">
              <span className="text-[13px] font-medium text-[#909296] tabular-nums">
                {inGang
                  ? `${gang.memberCount}/${gang.maxMembers} ${t('tabs.members').toLowerCase()} · ${gang.onlineCount} ${t('members.online').toLowerCase()}`
                  : ''}
              </span>
              {error && <span className="nex-fade-in text-[13px] font-medium text-white text-right">{error}</span>}
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
