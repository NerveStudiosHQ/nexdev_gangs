import { useEffect, useMemo, useRef, useState } from 'react'
import { Icon, Card, PrimaryButton, OutlineButton, TextInput } from './controls.jsx'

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

export default function GangPanel({ data, t, onClose, dispatch }) {
  const inGang = data.inGang
  const gang = data.gang

  const tabs = useMemo(() => {
    if (inGang) {
      return [
        { id: 'overview', icon: 'grid', label: t('tabs.overview') },
        { id: 'members', icon: 'users', label: t('tabs.members'), count: gang.memberCount },
        { id: 'settings', icon: 'gear', label: t('tabs.settings') },
      ]
    }
    return [
      { id: 'create', icon: 'plus', label: t('tabs.create') },
      { id: 'invites', icon: 'mail', label: t('tabs.invites'), count: (data.invites || []).length },
    ]
  }, [inGang, gang, data.invites, t])

  // Tab switching runs in two phases: the sidebar highlights the target
  // immediately, the old content plays its exit animation, then the content
  // swaps and plays the entrance (same pattern as the rentals panel).
  const [activeTab, setActiveTab] = useState(tabs[0].id)
  const [shownTab, setShownTab] = useState(tabs[0].id)
  const [tabAnim, setTabAnim] = useState('in')
  const targetRef = useRef(tabs[0].id)

  // Mode flips (created / joined / left a gang) reset to the first tab.
  useEffect(() => {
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
        className="nex-panel-in relative w-[820px] max-w-full flex flex-col overflow-hidden rounded-[12px] border border-[#2c2e33] bg-[#1a1b1e] text-[#c1c2c5] shadow-[0_20px_60px_rgba(0,0,0,0.65)]"
        style={{ height: 'min(540px, 88vh)' }}
      >
        {/* Header */}
        <div className="flex items-center justify-between h-[56px] px-4 border-b border-[#2c2e33] bg-[#141517] flex-shrink-0">
          <div className="flex items-center gap-2.5">
            <div className="flex h-8 w-8 items-center justify-center rounded-[8px] bg-[#25262b] border border-[#373a40] text-white">
              <Icon name="shield" className="w-[18px] h-[18px]" strokeWidth={1.75} />
            </div>
            <div className="flex flex-col leading-tight">
              <span className="text-[14px] font-semibold text-white whitespace-nowrap">
                {inGang ? gang.name : t('title')}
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
              {inGang && shownTab === 'settings' && (
                <SettingsTab gang={gang} t={t} busy={busy} act={act} armed={armed} arm={arm} />
              )}
              {!inGang && shownTab === 'create' && (
                <CreateTab creation={data.creation} currency={data.currency} t={t} busy={busy} act={act} />
              )}
              {!inGang && shownTab === 'invites' && (
                <InvitesTab invites={data.invites || []} t={t} busy={busy} act={act} />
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
