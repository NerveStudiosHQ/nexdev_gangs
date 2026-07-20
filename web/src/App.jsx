import { useEffect, useMemo, useState } from 'react'
import { createT } from './locale.js'
import { nui, isBrowser } from './nui.js'
import GangPanel from './components/GangPanel.jsx'

// Dev preview data so the panel is visible in a plain browser.
// Append ?gangless to the URL to preview the create/invites view.
const MOCK_GANG = {
  inGang: true,
  currency: '$',
  gang: {
    id: 'vagos',
    name: 'Vagos',
    tag: 'VGS',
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
  creation: { enabled: true, cost: 5000 },
  invites: [
    { gangId: 'vagos', gangName: 'Vagos', tag: 'VGS', by: 'Manny Herrera', expiresIn: 95 },
  ],
}

export default function App() {
  const [data, setData] = useState(
    isBrowser ? (window.location.search.includes('gangless') ? MOCK_GANGLESS : MOCK_GANG) : null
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
          setData(d.data || null)
          break
        case 'update':
          setData(d.data || null)
          break
        case 'close':
          setData(null)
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
      if (e.key === 'Escape' && data) close()
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  })

  const close = () => {
    setData(null)
    nui('close')
  }

  // Send an action to the Lua client; the server verdict comes back as the
  // response and successful mutations carry the fresh panel data.
  const dispatch = async (name, payload = {}) => {
    const res = await nui(name, payload)
    if (res && res.data) setData(res.data)
    return res
  }

  return (
    <div className={`relative h-full w-full ${isBrowser ? 'browser-bg' : ''}`}>
      {data && <GangPanel data={data} t={t} onClose={close} dispatch={dispatch} />}
    </div>
  )
}
