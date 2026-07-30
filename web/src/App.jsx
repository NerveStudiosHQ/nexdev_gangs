import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { createT } from './locale.js'
import { nui, isBrowser } from './nui.js'
import GangPanel from './components/GangPanel.jsx'
import AdminPanel from './components/AdminPanel.jsx'
import Tablet from './components/Tablet.jsx'
import DevBar from './components/DevBar.jsx'
import { DEFAULT_THEME, THEMES } from './themes.js'

// Dev preview data so the panel is visible in a plain browser.
// Append ?gangless to the URL to preview the create/invites view.
const MOCK_GANG = {
  inGang: true,
  currency: '$',
  turf: {
    canWar: true,
    custom: { enabled: true, cost: 2500, radius: 150, max: 2, count: 1, canManage: true, canCreate: true },
    zones: [
      { id: 'custom-1', label: 'The Docks', x: 850, y: -2960, radius: 150, heat: 0.4, owner: { id: 'vagos', name: 'Vagos', tag: 'VGS', color: { r: 240, g: 160, b: 40 } }, mine: true, custom: true, mineCreated: true, standings: [
        { id: 'vagos', name: 'Vagos', tag: 'VGS', color: { r: 240, g: 160, b: 40 }, pts: 40, max: 100 },
      ] },
      { id: 'grove', label: 'Grove Street', x: 105, y: -1940, radius: 190, heat: 0.85, owner: { id: 'vagos', name: 'Vagos', tag: 'VGS', color: { r: 240, g: 160, b: 40 } }, mine: true, standings: [
        { id: 'vagos', name: 'Vagos', tag: 'VGS', color: { r: 240, g: 160, b: 40 }, pts: 85, max: 100 },
        { id: 'ballas', name: 'Ballas', tag: 'BLS', color: { r: 171, g: 60, b: 230 }, pts: 30, max: 100 },
      ] },
      { id: 'rancho', label: 'Rancho', x: 430, y: -1720, radius: 200, heat: 0.5, owner: { id: 'ballas', name: 'Ballas', tag: 'BLS', color: { r: 171, g: 60, b: 230 } }, mine: false, standings: [
        { id: 'ballas', name: 'Ballas', tag: 'BLS', color: { r: 171, g: 60, b: 230 }, pts: 50, max: 100 },
      ] },
      { id: 'chamberlain', label: 'Chamberlain Hills', x: -190, y: -1650, radius: 200, heat: 0, owner: null, mine: false, standings: [] },
      { id: 'strawberry', label: 'Strawberry', x: 240, y: -1400, radius: 180, heat: 0.3, owner: { id: 'vagos', name: 'Vagos', tag: 'VGS' }, mine: true, standings: [
        { id: 'vagos', name: 'Vagos', tag: 'VGS', pts: 30, max: 100 },
      ] },
      { id: 'lamesa', label: 'La Mesa', x: 760, y: -950, radius: 220, heat: 0, owner: null, mine: false, standings: [] },
      { id: 'vespucci', label: 'Vespucci Beach', x: -1180, y: -1500, radius: 220, heat: 0, owner: null, mine: false, standings: [] },
      { id: 'mirrorpark', label: 'Mirror Park', x: 1100, y: -640, radius: 200, heat: 0, owner: null, mine: false, standings: [] },
      { id: 'vinewood', label: 'East Vinewood', x: 400, y: 100, radius: 230, heat: 0, owner: null, mine: false, standings: [] },
      { id: 'sandy', label: 'Sandy Shores', x: 1850, y: 3680, radius: 300, heat: 0.6, owner: { id: 'lost', name: 'The Lost', tag: 'LST', color: { r: 240, g: 200, b: 80 } }, mine: false, standings: [
        { id: 'lost', name: 'The Lost', tag: 'LST', color: { r: 240, g: 200, b: 80 }, pts: 60, max: 100 },
      ] },
      { id: 'paleto', label: 'Paleto Bay', x: -230, y: 6200, radius: 280, heat: 0, owner: null, mine: false, standings: [] },
    ],
    wars: [
      { id: 'war-1', state: 'active', role: 'attacker', other: { id: 'ballas', name: 'Ballas', tag: 'BLS' }, proposedBy: 'Rico Suarez', endsIn: 1830, myKills: 4, theirKills: 2, canRespond: false },
      { id: 'war-2', state: 'proposed', role: 'defender', other: { id: 'lost', name: 'The Lost', tag: 'LST' }, proposedBy: 'Johnny K', expiresIn: 900, myKills: 0, theirKills: 0, canRespond: true },
    ],
    rivals: [
      { id: 'ballas', name: 'Ballas', tag: 'BLS', status: 'active' },
      { id: 'families', name: 'Families', tag: 'FAM', status: null },
      { id: 'lost', name: 'The Lost', tag: 'LST', status: 'proposed' },
    ],
  },
  ops: {
    canMissions: true,
    canContracts: true,
    missionsEnabled: true,
    contractsEnabled: true,
    contractMin: 1000,
    offers: [
      { id: 1, type: 'delivery', label: 'Package run', desc: 'Pick up a package and get it across town.', reward: 1200, rep: 10 },
      { id: 2, type: 'cartheft', label: 'Boost a car', desc: 'Bring any car to the chop spot. No questions.', reward: 1800, rep: 15 },
      { id: 3, type: 'extortion', label: 'Shake down a store', desc: 'Remind them who runs this block.', reward: 900, rep: 12 },
    ],
    offerResetIn: 420,
    cooldown: 0,
    active: null,
    contracts: [
      { id: 'contract-1', targetName: 'Chad Mulligan', reward: 5000, reason: 'Talked to the cops', by: 'VGS', expiresIn: 82000, mine: true },
      { id: 'contract-2', targetName: 'Ballas Runner', reward: 2500, reason: 'No reason given', by: 'LST', expiresIn: 41000, mine: false },
    ],
  },
  gang: {
    id: 'vagos',
    name: 'Vagos',
    tag: 'VGS',
    color: { r: 240, g: 160, b: 40 },
    created: 1735689600,
    maxMembers: 24,
    memberCount: 5,
    onlineCount: 3,
    myRank: 6,
    myPerms: {
      invite: true, kick: true, promote: true, war: true, turf: true,
      deposit: true, withdraw: true, logs: true, missions: true,
      contracts: true, manage: true, ranks: true,
    },
    ranks: ['Prospect', 'Member', 'Veteran', 'Shot Caller', 'Enforcer', 'Underboss', 'Boss'],
    ranksFull: [
      { name: 'Prospect', perms: {} },
      { name: 'Member', perms: { deposit: true } },
      { name: 'Veteran', perms: { deposit: true, missions: true } },
      { name: 'Shot Caller', perms: { deposit: true, missions: true, invite: true, contracts: true } },
      { name: 'Enforcer', perms: { deposit: true, missions: true, invite: true, contracts: true, kick: true, logs: true, manage: true } },
      { name: 'Underboss', perms: { deposit: true, withdraw: true, missions: true, invite: true, contracts: true, kick: true, logs: true, manage: true, promote: true, war: true } },
      { name: 'Boss', perms: { invite: true, kick: true, promote: true, disband: true, war: true, turf: true, deposit: true, withdraw: true, logs: true, missions: true, contracts: true, manage: true, ranks: true } },
    ],
    bank: 48250,
    rep: 620,
    level: 3,
    levelName: 'Made Crew',
    nextLevelRep: 900,
    dailyIncome: 3400,
    turfsOwned: 3,
    stats: { kills: 24, deaths: 11, captures: 5, missions: 12, contracts: 3, earned: 96000 },
    // Deliberately long: a live gang keeps up to Config.Bank.MaxTx (50) and
    // Config.Log.Max (80) entries, so a 5-row preview makes every list look
    // half-empty and hides real layout problems.
    tx: [
      { t: 1784880000, kind: 'territory', by: null, amount: 400, bal: 48250 },
      { t: 1784872000, kind: 'mission', by: 'Rico Suarez', amount: 1400, bal: 47850 },
      { t: 1784860000, kind: 'deposit', by: 'Danny Ortega', amount: 5000, bal: 46450 },
      { t: 1784840000, kind: 'withdraw', by: 'Manny Herrera', amount: -8000, bal: 41450 },
      { t: 1784830000, kind: 'contract', by: 'Little T', amount: 5000, bal: 49450 },
      { t: 1784812000, kind: 'territory', by: null, amount: 300, bal: 44450 },
      { t: 1784795000, kind: 'contract_escrow', by: 'Rico Suarez', amount: -5000, bal: 44150 },
      { t: 1784780000, kind: 'mission', by: 'Little T', amount: 2100, bal: 49150 },
      { t: 1784764000, kind: 'deposit', by: 'Fresh Cut', amount: 750, bal: 47050 },
      { t: 1784750000, kind: 'territory', by: null, amount: 400, bal: 46300 },
      { t: 1784736000, kind: 'withdraw', by: 'Manny Herrera', amount: -12000, bal: 45900 },
      { t: 1784720000, kind: 'mission', by: 'Danny Ortega', amount: 1650, bal: 57900 },
      { t: 1784705000, kind: 'contract_refund', by: null, amount: 2500, bal: 56250 },
      { t: 1784690000, kind: 'territory', by: null, amount: 300, bal: 53750 },
    ],
    log: [
      { t: 1784881000, kind: 'turf', text: 'Captured Grove Street' },
      { t: 1784875000, kind: 'mission', text: 'Rico Suarez completed "Package run" (+$1400)' },
      { t: 1784868000, kind: 'bank', text: 'Danny Ortega deposited $5000' },
      { t: 1784850000, kind: 'member', text: 'Manny Herrera promoted Little T to Enforcer' },
      { t: 1784820000, kind: 'contract', text: 'Little T claimed the contract on Snitch (+$5000)' },
      { t: 1784800000, kind: 'member', text: 'Fresh Cut joined the gang' },
      { t: 1784786000, kind: 'turf', text: 'Lost control of Rancho' },
      { t: 1784771000, kind: 'rep', text: 'Reached level Made Crew' },
      { t: 1784758000, kind: 'contract', text: 'Rico Suarez placed a $5000 contract on Chad Mulligan' },
      { t: 1784742000, kind: 'bank', text: 'Manny Herrera withdrew $12000' },
      { t: 1784730000, kind: 'mission', text: 'Little T completed "Boost a car" (+$2100)' },
      { t: 1784716000, kind: 'member', text: 'Manny Herrera gave Danny Ortega a strike: Left the stash unlocked' },
      { t: 1784701000, kind: 'turf', text: 'Captured Strawberry' },
      { t: 1784688000, kind: 'contract', text: 'Contract on Ballas Runner expired — refunded' },
      { t: 1784670000, kind: 'member', text: 'Rico Suarez updated the rank ladder' },
      { t: 1784652000, kind: 'turf', text: 'Captured The Docks' },
    ],
    members: [
      { key: 'a1', name: 'Manny Herrera', callsign: 'Jefe', rank: 7, rankName: 'Boss', online: true, self: false, boss: true, joined: 1735689600, lastSeen: 1784881000, playtime: 432000, notes: [], strikes: [] },
      { key: 'a2', name: 'Rico Suarez', callsign: null, rank: 6, rankName: 'Underboss', online: true, self: true, boss: false, joined: 1736689600, lastSeen: 1784881000, playtime: 251000, notes: [], strikes: [] },
      { key: 'a3', name: 'Little T', callsign: 'Smoke', rank: 5, rankName: 'Enforcer', online: false, self: false, boss: false, joined: 1746689600, lastSeen: 1784800000, playtime: 98000, notes: [{ t: 1784700000, by: 'Rico Suarez', text: 'Solid in the war last week' }], strikes: [] },
      { key: 'a4', name: 'Danny Ortega', callsign: null, rank: 2, rankName: 'Member', online: true, self: false, boss: false, joined: 1766689600, lastSeen: 1784881000, playtime: 43000, notes: [], strikes: [{ t: 1784600000, by: 'Manny Herrera', text: 'Left the stash unlocked' }] },
      { key: 'a5', name: 'Fresh Cut', callsign: null, rank: 1, rankName: 'Prospect', online: false, self: false, boss: false, joined: 1784500000, lastSeen: 1784700000, playtime: 7200, notes: [], strikes: [] },
    ],
  },
}

const MOCK_GANGLESS = {
  inGang: false,
  currency: '$',
  creation: { enabled: false, cost: 5000 },
  invites: [
    { gangId: 'vagos', gangName: 'Vagos', tag: 'VGS', by: 'Manny Herrera', expiresIn: 95 },
  ],
}

const MOCK_ADMIN = {
  players: [
    { id: 3, name: 'Manny Herrera', inGang: true },
    { id: 7, name: 'Dee Walker', inGang: false },
    { id: 12, name: 'Sasha Lin', inGang: false },
  ],
  gangs: [
    { id: 'ballas', name: 'Ballas', tag: 'BLS', color: { r: 171, g: 60, b: 230 }, members: 8 },
    { id: 'lost', name: 'The Lost', tag: 'LST', color: { r: 240, g: 200, b: 80 }, members: 6 },
    { id: 'vagos', name: 'Vagos', tag: 'VGS', color: { r: 240, g: 160, b: 40 }, members: 5 },
  ],
}

// Browser preview: ?theme=blacksite|syndicate|burner previews a skin, and
// ?boot / ?lock / ?shutdown exercise the shell's power-on, lock and power-off
// screens. The CEF url has no query string, so in-game behavior comes purely
// from Config.Tablet.
const previewFlag = (name) =>
  isBrowser && new URLSearchParams(window.location.search).has(name)

function previewShell() {
  if (!isBrowser) return null
  const q = new URLSearchParams(window.location.search)
  const saved = (() => {
    try {
      return JSON.parse(localStorage.getItem('nexdev_gangs.preview') || 'null')
    } catch {
      return null
    }
  })()
  // An explicit ?theme= wins over the remembered choice.
  const theme = q.get('theme') || saved?.theme
  const boot = q.has('boot') || (!q.has('theme') && saved?.boot) || false
  const lock = q.has('lock') || (!q.has('theme') && saved?.lock) || false
  // ?stage=setup|lock previews the device gate; the DevBar toggles the same
  // field. In game this is decided by the server, never the URL.
  const stage = q.get('stage')
  return {
    theme: THEMES[theme] ? theme : DEFAULT_THEME,
    boot,
    stage: stage === 'setup' || stage === 'lock' ? stage : lock ? 'lock' : 'open',
    pinLength: 4,
  }
}

// Preview choices survive a reload / hot-reload so you are not re-picking a
// skin every time Vite refreshes. Browser only.
const PREF_KEY = 'nexdev_gangs.preview'
function loadPref() {
  if (!isBrowser) return null
  try {
    return JSON.parse(localStorage.getItem(PREF_KEY) || 'null')
  } catch {
    return null
  }
}
function savePref(p) {
  if (!isBrowser) return
  try {
    localStorage.setItem(PREF_KEY, JSON.stringify(p))
  } catch {
    /* private mode — preview just won't remember */
  }
}

function initialView() {
  if (!isBrowser) return 'panel'
  const q = window.location.search
  if (q.includes('admin')) return 'admin'
  if (q.includes('gangless')) return 'gangless'
  return loadPref()?.view || 'panel'
}

const VIEW_DATA = { panel: MOCK_GANG, gangless: MOCK_GANGLESS }

export default function App() {
  const [view, setView] = useState(initialView)
  const [data, setData] = useState(() =>
    isBrowser && initialView() !== 'admin' ? VIEW_DATA[initialView()] : null
  )
  const [adminData, setAdminData] = useState(() =>
    isBrowser && initialView() === 'admin' ? MOCK_ADMIN : null
  )
  // Device skin + boot/lock flags, sent by the Lua client alongside the data.
  const [shell, setShell] = useState(previewShell)
  // Bumped to remount the tablet so a boot/lock sequence replays on demand.
  const [replayKey, setReplayKey] = useState(0)
  const [previewTab, setPreviewTab] = useState(
    () => (isBrowser && new URLSearchParams(window.location.search).get('tab')) || 'dashboard'
  )
  // True from the moment Lua opens the device, even before any panel data
  // arrives — a PIN-gated tablet shows setup/lock with no data behind it.
  const [shellOpen, setShellOpen] = useState(isBrowser)
  const [uiLocale, setUiLocale] = useState(null)
  const t = useMemo(() => createT(uiLocale), [uiLocale])

  // Closing runs in two beats: the tablet plays its power-off sequence, then
  // the whole device fades out. `powering` drives the first, `exiting` the
  // second (matching .nex-panel-out in index.css).
  const [powering, setPowering] = useState(() => previewFlag('shutdown'))
  const [exiting, setExiting] = useState(false)
  const exitTimer = useRef(null)

  // The window message listener is registered once, so anything it reads must
  // come from a ref — a closure over `powering` would be frozen at its
  // first-render value and the guard below would never fire.
  const closing = useRef(previewFlag('shutdown'))
  const shellRef = useRef(null)
  shellRef.current = shell

  const cancelExit = () => {
    if (exitTimer.current) {
      clearTimeout(exitTimer.current)
      exitTimer.current = null
    }
    closing.current = false
    setPowering(false)
    setExiting(false)
  }

  const unmount = () => {
    closing.current = false
    setPowering(false)
    setExiting(false)
    setData(null)
    setAdminData(null)
    setShellOpen(false)
  }

  // Called when the power-off sequence finishes: fade the device, then unmount.
  const finishClose = useCallback(() => {
    setExiting(true)
    exitTimer.current = setTimeout(() => {
      exitTimer.current = null
      unmount()
    }, 160)
  }, [])

  const beginClose = (instant) => {
    // Ref, not state: a close already in flight must never be restarted or cut
    // short by a later message.
    if (closing.current) return
    closing.current = true
    // Config.Tablet.Boot off — skip straight to the fade, no sequence to play.
    if (instant || shellRef.current?.boot === false) return finishClose()
    setPowering(true)
  }

  useEffect(() => () => cancelExit(), [])

  // ---- Messages from the Lua client ----
  useEffect(() => {
    const onMessage = (e) => {
      const d = e.data || {}
      switch (d.action) {
        case 'open':
          // Reopening mid-fade must abort the pending unmount, or the tablet
          // would vanish a moment after it reappeared.
          cancelExit()
          if (d.locale) setUiLocale(d.locale)
          if (d.shell) setShell(d.shell)
          setAdminData(null)
          // `data` is absent while a PIN gates the device; the shell still opens
          // so the setup / lock screen can render.
          setData(d.data || null)
          setShellOpen(true)
          break
        case 'openAdmin':
          cancelExit()
          if (d.shell) setShell(d.shell)
          setData(null)
          setAdminData(d.data || null)
          break
        case 'update':
          setData(d.data || null)
          break
        case 'close':
          // Lua closed us (died, got cuffed, resource stopped) — no ceremony.
          beginClose(true)
          break
        default:
          break
      }
    }
    window.addEventListener('message', onMessage)
    return () => window.removeEventListener('message', onMessage)
  }, [])

  // ---- ESC powers the tablet down ----
  useEffect(() => {
    const onKey = (e) => {
      if (e.key === 'Escape' && (data || adminData)) close()
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  })

  // The panel no longer has a close button, so ESC is the only way out. Tell
  // Lua immediately: focus and the tablet prop are released the instant the key
  // is pressed, and the power-off sequence plays over the top rather than
  // holding the player hostage to an animation.

  const close = () => {
    if (closing.current) return
    // Start the sequence first, so a synchronous reply from Lua cannot land
    // before the guard is armed.
    beginClose()
    nui('close')
  }

  // Send an action to the Lua client; the server verdict comes back as the
  // response and successful mutations carry the fresh panel data. Admin
  // responses carry `adminData` instead — AdminPanel consumes those itself.
  const dispatch = async (name, payload = {}) => {
    const res = await nui(name, payload)
    if (res && res.data) setData(res.data)
    return res
  }

  // The tablet is open before the panel data exists when a PIN gates it, so
  // `open` cannot depend on data alone.
  const gated = shell?.stage === 'setup' || shell?.stage === 'lock'
  const open = data || adminData || (gated && shellOpen)
  const gangName = data?.inGang ? data.gang.name : adminData ? 'Staff' : t('title')

  // Setup / unlock. The server returns the panel payload only on success, which
  // is the moment the tablet actually has something to show.
  const submitPin = async (name, payload) => {
    // Browser preview has no server: accept any code so the flow is walkable,
    // except 0000 which stands in for a wrong PIN so that path is reviewable too.
    if (isBrowser) {
      if (name === 'deviceUnlock' && payload.pin === '0000') {
        return { ok: false, error: 'pin_wrong', triesLeft: 3 }
      }
      setData(MOCK_GANG)
      setShell((s) => ({ ...s, stage: 'open' }))
      return { ok: true }
    }
    const res = await nui(name, payload)
    if (res && res.ok && res.data) {
      setData(res.data)
      setShell((s) => ({ ...s, stage: 'open' }))
    }
    return res || { ok: false, error: 'generic' }
  }

  // ---- Browser preview controls (stripped in game: isBrowser is false) ----
  const showView = (next, nextShell) => {
    cancelExit()
    const s = nextShell || shell
    setShell(s)
    setView(next)
    setAdminData(next === 'admin' ? MOCK_ADMIN : null)
    setData(next === 'admin' ? null : VIEW_DATA[next])
    setReplayKey((k) => k + 1)
    savePref({ theme: s?.theme, boot: s?.boot, lock: s?.lock, view: next })
  }

  const devBar = isBrowser ? (
    <DevBar
      theme={shell?.theme || DEFAULT_THEME}
      view={view}
      tab={previewTab}
      booting={!!shell?.boot}
      locking={shell?.stage === 'lock'}
      settingUp={shell?.stage === 'setup'}
      open={!!open}
      onTheme={(id) => showView(view, { ...shell, theme: id })}
      onView={(v) => showView(v)}
      onTab={(id) => {
        setPreviewTab(id)
        setReplayKey((k) => k + 1)
      }}
      onToggleBoot={() => showView(view, { ...shell, boot: !shell?.boot })}
      onToggleLock={() =>
        showView(view, {
          ...shell,
          stage: shell?.stage === 'lock' ? 'open' : 'lock',
          pinLength: 4,
        })
      }
      onToggleSetup={() =>
        showView(view, {
          ...shell,
          stage: shell?.stage === 'setup' ? 'open' : 'setup',
          pinLength: 4,
        })
      }
      onReplay={() => showView(view)}
      onPowerOff={close}
      onOpen={() => showView(view)}
    />
  ) : null

  return (
    <div className={`relative h-full w-full ${isBrowser ? 'browser-bg' : ''}`}>
      {open && (
        <Tablet
          key={replayKey}
          shell={shell}
          gangName={gangName}
          exiting={exiting}
          powering={powering}
          onPowerOff={finishClose}
          onPin={submitPin}
          t={t}
        >
          {data && (
            <GangPanel
              data={data}
              t={t}
              onClose={close}
              dispatch={dispatch}
              initialTab={isBrowser ? previewTab : undefined}
            />
          )}
          {adminData && (
            <AdminPanel data={adminData} t={t} onClose={close} dispatch={dispatch} onData={setAdminData} />
          )}
        </Tablet>
      )}
      {devBar}
    </div>
  )
}
