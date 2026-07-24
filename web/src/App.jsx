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
  gang: {
    id: 'vagos',
    name: 'Vagos',
    tag: 'VGS',
    color: { r: 240, g: 160, b: 40 },
    created: 1735689600,
    maxMembers: 20,
    memberCount: 5,
    onlineCount: 3,
    myRank: 4,
    myPerms: { invite: true, kick: true, promote: true },
    ranks: ['Recruit', 'Member', 'Enforcer', 'Underboss', 'Boss'],
    members: [
      { key: 'a1', name: 'Manny Herrera', rank: 5, rankName: 'Boss', online: true, self: false, boss: true },
      { key: 'a2', name: 'Rico Suarez', rank: 4, rankName: 'Underboss', online: true, self: true, boss: false },
      { key: 'a3', name: 'Little T', rank: 3, rankName: 'Enforcer', online: false, self: false, boss: false },
      { key: 'a4', name: 'Danny Ortega', rank: 2, rankName: 'Member', online: true, self: false, boss: false },
      { key: 'a5', name: 'Fresh Cut', rank: 1, rankName: 'Recruit', online: false, self: false, boss: false },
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
