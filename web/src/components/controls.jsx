import { useEffect, useRef, useState } from 'react'

// Shared primitives. Every colour, radius and typeface comes from the theme
// tokens in ../themes.js, so the same components render as Blacksite, Syndicate
// or Burner depending on Config.Tablet.Theme. Never hardcode a colour here.
//
//   --nex-bg / --nex-bg-alt      page and raised backgrounds
//   --nex-surface / --surface-2  cards, inputs, hover states
//   --nex-border[-strong]        dividers and outlines
//   --nex-text[-strong|-dim|-faint]
//   --nex-accent / --nex-accent-ink   accent fill and text on top of it
//   --nex-radius[-lg]            corner rounding (2px burner … 22px syndicate)

export function Icon({ name, className = 'w-4 h-4', strokeWidth = 2 }) {
  const paths = {
    close: <path d="M18 6 6 18M6 6l12 12" />,
    check: <path d="M20 6 9 17l-5-5" />,
    clock: (
      <>
        <circle cx="12" cy="12" r="9" />
        <path d="M12 7v5l3 2" />
      </>
    ),
    grid: (
      <>
        <rect x="3" y="3" width="7" height="7" rx="1.5" />
        <rect x="14" y="3" width="7" height="7" rx="1.5" />
        <rect x="3" y="14" width="7" height="7" rx="1.5" />
        <rect x="14" y="14" width="7" height="7" rx="1.5" />
      </>
    ),
    shield: <path d="M12 3l7 3v5c0 4.5-3 8.5-7 10-4-1.5-7-5.5-7-10V6l7-3z" />,
    users: (
      <>
        <circle cx="9" cy="8" r="3.5" />
        <path d="M3 20c0-3.3 2.7-6 6-6s6 2.7 6 6" />
        <path d="M16 5.1a3.5 3.5 0 0 1 0 5.8M21 20c0-2.9-2-5.3-4.7-5.9" />
      </>
    ),
    user: (
      <>
        <circle cx="12" cy="8" r="3.5" />
        <path d="M5 20c0-3.9 3.1-7 7-7s7 3.1 7 7" />
      </>
    ),
    crown: <path d="M4 17h16M4 17l-1-9 5.5 4L12 5l3.5 7L21 8l-1 9" />,
    gear: (
      <>
        <circle cx="12" cy="12" r="3" />
        <path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M18.7 5.3l-2.1 2.1M7.4 16.6l-2.1 2.1" />
      </>
    ),
    mail: (
      <>
        <rect x="3" y="5" width="18" height="14" rx="2" />
        <path d="m3 7 9 6 9-6" />
      </>
    ),
    plus: <path d="M12 5v14M5 12h14" />,
    minus: <path d="M5 12h14" />,
    expand: <path d="M9 3H4v5M15 3h5v5M9 21H4v-5M15 21h5v-5" />,
    trash: (
      <>
        <path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13" />
        <path d="M10 11v6M14 11v6" />
      </>
    ),
    arrowUp: <path d="M12 19V5M5 12l7-7 7 7" />,
    arrowDown: <path d="M12 5v14M19 12l-7 7-7-7" />,
    exit: (
      <>
        <path d="M14 4h-8a1 1 0 0 0-1 1v14a1 1 0 0 0 1 1h8" />
        <path d="M10 12h10M17 8l3.5 4-3.5 4" />
      </>
    ),
    map: (
      <>
        <path d="M9 4 3 6v14l6-2 6 2 6-2V4l-6 2-6-2z" />
        <path d="M9 4v14M15 6v14" />
      </>
    ),
    swords: (
      <>
        <path d="M14.5 17.5 3 6V3h3l11.5 11.5" />
        <path d="M13 19l6-6M16 16l4 4M19 21l2-2" />
        <path d="M14.5 6.5 18 3h3v3l-3.5 3.5" />
        <path d="M5 14l4 4M7 17l-3 3M3 19l2 2" />
      </>
    ),
    flag: (
      <>
        <path d="M5 21V4" />
        <path d="M5 4c4-2 6 2 10 0v9c-4 2-6-2-10 0" />
      </>
    ),
    bank: (
      <>
        <path d="M3 21h18" />
        <path d="M6 17v-7M10 17v-7M14 17v-7M18 17v-7" />
        <path d="M4 7 12 3l8 4H4z" />
      </>
    ),
    briefcase: (
      <>
        <rect x="3" y="7" width="18" height="13" rx="2" />
        <path d="M9 7V5a2 2 0 0 1 2-2h2a2 2 0 0 1 2 2v2" />
      </>
    ),
    crosshair: (
      <>
        <circle cx="12" cy="12" r="8" />
        <path d="M12 2v4M12 18v4M2 12h4M18 12h4" />
      </>
    ),
    list: (
      <>
        <path d="M8 6h13M8 12h13M8 18h13" />
        <path d="M3 6h.01M3 12h.01M3 18h.01" />
      </>
    ),
    sliders: (
      <>
        <path d="M4 21v-7M4 10V3M12 21v-9M12 8V3M20 21v-5M20 12V3" />
        <path d="M2 14h4M10 8h4M18 16h4" />
      </>
    ),
    star: <path d="m12 3 2.7 5.8 6.3.8-4.6 4.3 1.2 6.1L12 17l-5.6 3 1.2-6.1L3 9.6l6.3-.8z" />,
    chevron: <path d="m6 9 6 6 6-6" />,
  }
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={strokeWidth}
      strokeLinecap="round"
      strokeLinejoin="round"
      className={className}
    >
      {paths[name] ?? paths.user}
    </svg>
  )
}

// Control heights come off one scale so buttons, inputs and selects line up on
// the same baseline wherever they sit next to each other.
const H = { sm: 'h-8 px-3.5 text-[13px]', md: 'h-9 px-4 text-[13px]' }

// Kept at the top so the primitives below can share it.
export const CONTROL_H = H

/** Filled button in the theme accent. Layered, and it lifts on hover. */
export function PrimaryButton({ children, onClick, small, disabled, className = '' }) {
  return (
    <div
      onClick={disabled ? undefined : onClick}
      className={`nex-accent-fill ${small ? H.sm : H.md} inline-flex items-center justify-center gap-2 text-[var(--nex-accent-ink)] rounded-[var(--nex-radius)] font-semibold cursor-pointer whitespace-nowrap select-none transition-shadow duration-150 ${
        disabled ? 'opacity-40 pointer-events-none' : ''
      } ${className}`}
    >
      {children}
    </div>
  )
}

/** Default variant (layered surface); muted = borderless subtle variant. */
export function OutlineButton({ children, onClick, muted, small, disabled, className = '' }) {
  return (
    <div
      onClick={disabled ? undefined : onClick}
      className={`${small ? H.sm : H.md} inline-flex items-center justify-center gap-2 rounded-[var(--nex-radius)] font-medium cursor-pointer whitespace-nowrap select-none ${
        muted
          ? 'text-[var(--nex-text-dim)] hover:bg-[var(--nex-surface)] hover:text-[var(--nex-text)] transition-colors'
          : 'nex-surface nex-raise border border-[var(--nex-border)] text-[var(--nex-text)] hover:text-[var(--nex-text-strong)]'
      } ${disabled ? 'opacity-40 pointer-events-none' : ''} ${className}`}
    >
      {children}
    </div>
  )
}

/**
 * Bordered surface. Frosted under syndicate, machined under blacksite, flat
 * with phosphor bleed under burner — all from the same tokens.
 * `raised` adds the hover lift for cards that are clickable.
 */
export function Card({ children, raised, className = '' }) {
  return (
    <div
      className={`nex-glass nex-surface ${raised ? 'nex-raise' : ''} rounded-[var(--nex-radius)] border border-[var(--nex-border)] ${className}`}
    >
      {children}
    </div>
  )
}

/**
 * Themed dropdown. Replaces `<select>`, which renders its popup with the
 * operating system's own chrome — unstyleable, and jarringly wrong against any
 * of the skins.
 *
 * The list is absolutely positioned rather than portalled, so it flips above the
 * trigger when there is no room below and caps its own height with internal
 * scrolling. That keeps it from being clipped by the scrolling panes it sits in
 * without needing to escape the transformed tablet subtree.
 *
 * @param options [{ value, label, hint, disabled }]
 */
export function Select({ value, onChange, options = [], placeholder = '—', className = '' }) {
  const [open, setOpen] = useState(false)
  const [up, setUp] = useState(false)
  const wrapRef = useRef(null)
  const current = options.find((o) => String(o.value) === String(value))

  // Close on outside click or Escape, matching how the rest of the panel's
  // dismissable UI behaves.
  useEffect(() => {
    if (!open) return
    const onDown = (e) => {
      if (wrapRef.current && !wrapRef.current.contains(e.target)) setOpen(false)
    }
    const onKey = (e) => {
      if (e.key === 'Escape') {
        e.stopPropagation()
        setOpen(false)
      }
    }
    document.addEventListener('mousedown', onDown)
    document.addEventListener('keydown', onKey, true)
    return () => {
      document.removeEventListener('mousedown', onDown)
      document.removeEventListener('keydown', onKey, true)
    }
  }, [open])

  const toggle = () => {
    const el = wrapRef.current
    if (el) {
      // Open upward when the list would run past the bottom of the screen.
      const r = el.getBoundingClientRect()
      setUp(window.innerHeight - r.bottom < 220 && r.top > 220)
    }
    setOpen((v) => !v)
  }

  return (
    <div ref={wrapRef} className={`relative ${className}`}>
      <div
        onClick={toggle}
        className={`nex-surface nex-raise ${H.md} flex w-full cursor-pointer select-none items-center justify-between gap-2 rounded-[var(--nex-radius)] border ${
          open ? 'border-[var(--nex-accent)]' : 'border-[var(--nex-border)]'
        }`}
      >
        <span
          className="truncate"
          style={{ color: current ? 'var(--nex-text-strong)' : 'var(--nex-text-faint)' }}
        >
          {current ? current.label : placeholder}
        </span>
        <Icon
          name="chevron"
          className={`w-4 h-4 flex-shrink-0 transition-transform duration-150 ${open ? 'rotate-180' : ''}`}
          strokeWidth={1.9}
        />
      </div>

      {open && (
        <div
          className="nex-glass nex-fade-in absolute left-0 right-0 z-40 overflow-y-auto rounded-[var(--nex-radius)] border border-[var(--nex-border)] py-1"
          style={{
            [up ? 'bottom' : 'top']: 'calc(100% + 6px)',
            maxHeight: '220px',
            // --nex-popover, not --nex-surface: the card surfaces are
            // translucent on the glass skin, and a menu has to occlude what it
            // covers or the form behind it reads straight through.
            backgroundColor: 'var(--nex-popover)',
            backgroundImage: 'var(--nex-sheen)',
            boxShadow: 'var(--nex-edge), var(--nex-shadow-lift)',
          }}
        >
          {options.length === 0 && (
            <div className="px-3 py-2 text-[13px]" style={{ color: 'var(--nex-text-faint)' }}>
              {placeholder}
            </div>
          )}
          {options.map((o) => {
            const active = String(o.value) === String(value)
            return (
              <div
                key={o.value}
                onClick={() => {
                  if (o.disabled) return
                  onChange(o.value)
                  setOpen(false)
                }}
                className={`flex items-center justify-between gap-3 px-3 h-9 text-[13px] ${
                  o.disabled
                    ? 'opacity-40 cursor-not-allowed'
                    : 'cursor-pointer hover:bg-[var(--nex-surface-2)]'
                }`}
                style={{ color: active ? 'var(--nex-accent)' : 'var(--nex-text)' }}
              >
                <span className="truncate">{o.label}</span>
                {o.hint && (
                  <span className="text-[11px] flex-shrink-0" style={{ color: 'var(--nex-text-faint)' }}>
                    {o.hint}
                  </span>
                )}
                {active && !o.hint && (
                  <Icon name="check" className="w-4 h-4 flex-shrink-0" strokeWidth={2} />
                )}
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}

/** Single-line text input. Recessed, so it reads as something you type into. */
export function TextInput({ value, onChange, placeholder, maxLength, className = '' }) {
  return (
    <input
      type="text"
      value={value}
      maxLength={maxLength}
      placeholder={placeholder}
      onChange={(e) => onChange(e.target.value)}
      className={`nex-sunken ${H.md} w-full rounded-[var(--nex-radius)] border border-[var(--nex-border)] text-[var(--nex-text-strong)] placeholder-[var(--nex-text-faint)] outline-none focus:border-[var(--nex-accent)] transition-colors ${className}`}
    />
  )
}
