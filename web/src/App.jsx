import { useEffect, useMemo, useState } from 'react'
import { createT } from './locale.js'
import { nui, isBrowser } from './nui.js'
import GangPanel from './components/GangPanel.jsx'
import AdminPanel from './components/AdminPanel.jsx'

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
    tx: [
      { t: 1784880000, kind: 'territory', by: null, amount: 400, bal: 48250 },
      { t: 1784872000, kind: 'mission', by: 'Rico Suarez', amount: 1400, bal: 47850 },
      { t: 1784860000, kind: 'deposit', by: 'Danny Ortega', amount: 5000, bal: 46450 },
      { t: 1784840000, kind: 'withdraw', by: 'Manny Herrera', amount: -8000, bal: 41450 },
      { t: 1784830000, kind: 'contract', by: 'Little T', amount: 5000, bal: 49450 },
    ],
    log: [
      { t: 1784881000, kind: 'turf', text: 'Captured Grove Street' },
      { t: 1784875000, kind: 'mission', text: 'Rico Suarez completed "Package run" (+$1400)' },
      { t: 1784868000, kind: 'bank', text: 'Danny Ortega deposited $5000' },
      { t: 1784850000, kind: 'member', text: 'Manny Herrera promoted Little T to Enforcer' },
      { t: 1784820000, kind: 'contract', text: 'Little T claimed the contract on Snitch (+$5000)' },
      { t: 1784800000, kind: 'member', text: 'Fresh Cut joined the gang' },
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

export default function App() {
  const [data, setData] = useState(
    isBrowser && !window.location.search.includes('admin')
      ? (window.location.search.includes('gangless') ? MOCK_GANGLESS : MOCK_GANG)
      : null
  )
  const [adminData, setAdminData] = useState(
    isBrowser && window.location.search.includes('admin') ? MOCK_ADMIN : null
  )
  const [uiLocale, setUiLocale] = useState(null)
  const t = useMemo(() => createT(uiLocale), [uiLocale])

  // ---- Messages from the Lua client ----
  useEffect(() => {
    const onMessage = (e) => {
      const d = e.data || {}
      switch (d.action) {
        case 'open':
          if (d.locale) setUiLocale(d.locale)
          setAdminData(null)
          setData(d.data || null)
          break
        case 'openAdmin':
          setData(null)
          setAdminData(d.data || null)
          break
        case 'update':
          setData(d.data || null)
          break
        case 'close':
          setData(null)
          setAdminData(null)
          break
        default:
          break
      }
    }
    window.addEventListener('message', onMessage)
    return () => window.removeEventListener('message', onMessage)
  }, [])

  // ---- ESC closes the panel ----
  useEffect(() => {
    const onKey = (e) => {
      if (e.key === 'Escape' && (data || adminData)) close()
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  })

  const close = () => {
    setData(null)
    setAdminData(null)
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

  return (
    <div className={`relative h-full w-full ${isBrowser ? 'browser-bg' : ''}`}>
      {data && <GangPanel data={data} t={t} onClose={close} dispatch={dispatch} />}
      {adminData && (
        <AdminPanel data={adminData} t={t} onClose={close} dispatch={dispatch} onData={setAdminData} />
      )}
    </div>
  )
}
