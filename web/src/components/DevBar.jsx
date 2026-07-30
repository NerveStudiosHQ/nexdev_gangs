// Browser-preview control bar. Rendered ONLY when the page is not running
// inside FiveM's CEF (see isBrowser in nui.js), so it never ships to players.
//
// Deliberately styled with its own neutral chrome rather than the theme tokens:
// it sits outside the tablet, and if it inherited the skin you could not tell
// where the preview harness ended and the UI under test began.

import { THEMES } from '../themes.js'

// Derived from the theme registry, so adding a skin needs no change here.
const THEME_LIST = Object.entries(THEMES).map(([id, t]) => [id, t.label])

const VIEW_LIST = [
  ['panel', 'Gang panel'],
  ['gangless', 'No gang'],
  ['admin', 'Staff'],
]

const TABS = [
  'dashboard', 'members', 'bank', 'turfs', 'wars',
  'missions', 'contracts', 'logs', 'ranks', 'settings',
]

const btn = (on) =>
  'h-7 px-2.5 rounded-md text-[12px] leading-none cursor-pointer select-none ' +
  'inline-flex items-center whitespace-nowrap transition-colors border ' +
  (on
    ? 'bg-white text-black border-white font-medium'
    : 'bg-white/[0.06] text-white/70 border-white/10 hover:bg-white/[0.12] hover:text-white')

function Group({ label, children }) {
  return (
    <div className="flex items-center gap-1.5">
      <span className="text-[11px] text-white/35 mr-0.5">{label}</span>
      {children}
    </div>
  )
}

export default function DevBar({
  theme, view, tab, booting, locking, settingUp, open,
  onTheme, onView, onTab, onToggleBoot, onToggleLock, onToggleSetup,
  onReplay, onPowerOff, onOpen,
}) {
  return (
    <div
      className="fixed left-1/2 bottom-5 z-50 flex items-center gap-4 rounded-xl px-3 py-2"
      style={{
        transform: 'translateX(-50%)',
        background: 'rgba(16,17,19,.92)',
        border: '1px solid rgba(255,255,255,.10)',
        boxShadow: '0 8px 30px -8px rgba(0,0,0,.8)',
        backdropFilter: 'blur(12px)',
        WebkitBackdropFilter: 'blur(12px)',
        fontFamily: 'Inter, system-ui, sans-serif',
      }}
    >
      {/* A select rather than a button per skin — past three or four, a button
          row runs off the end of the bar. */}
      <Group label="Skin">
        <select
          value={theme}
          onChange={(e) => onTheme(e.target.value)}
          className="h-7 rounded-md bg-white/[0.06] border border-white/10 px-1.5 text-[12px] text-white outline-none cursor-pointer"
        >
          {THEME_LIST.map(([id, name]) => (
            <option key={id} value={id} style={{ background: '#101113' }}>
              {name}
            </option>
          ))}
        </select>
      </Group>

      <div className="h-5 w-px bg-white/10" />

      <Group label="View">
        {VIEW_LIST.map(([id, name]) => (
          <div key={id} className={btn(view === id)} onClick={() => onView(id)}>
            {name}
          </div>
        ))}
      </Group>

      {view === 'panel' && (
        <>
          <div className="h-5 w-px bg-white/10" />
          <Group label="Tab">
            <select
              value={tab}
              onChange={(e) => onTab(e.target.value)}
              className="h-7 rounded-md bg-white/[0.06] border border-white/10 px-1.5 text-[12px] text-white/80 outline-none cursor-pointer"
            >
              {TABS.map((id) => (
                <option key={id} value={id} style={{ background: '#101113' }}>
                  {id}
                </option>
              ))}
            </select>
          </Group>
        </>
      )}

      <div className="h-5 w-px bg-white/10" />

      <Group label="Shell">
        <div className={btn(booting)} onClick={onToggleBoot}>Boot</div>
        <div className={btn(settingUp)} onClick={onToggleSetup}>Setup</div>
        <div className={btn(locking)} onClick={onToggleLock}>Lock</div>
      </Group>

      <div className="h-5 w-px bg-white/10" />

      <div className="flex items-center gap-1.5">
        <div className={btn(false)} onClick={onReplay}>Replay</div>
        {open ? (
          <div className={btn(false)} onClick={onPowerOff}>Power off</div>
        ) : (
          <div className={btn(true)} onClick={onOpen}>Open</div>
        )}
      </div>
    </div>
  )
}
