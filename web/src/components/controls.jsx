// Mantine-inspired dark primitives, shared style with nexdev_rentals.
// Strictly black and white: Mantine's dark gray scale with white as the
// only accent.
//   #1a1b1e body · #141517 dark.8 · #25262b dark.6 (surfaces/inputs)
//   #2c2e33 dark.5 (dividers/hover) · #373a40 dark.4 (borders)
//   #c1c2c5 text · #909296 dimmed · #ffffff accent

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

/** Mantine filled button (white). */
export function PrimaryButton({ children, onClick, small, disabled, className = '' }) {
  return (
    <div
      onClick={disabled ? undefined : onClick}
      className={`${small ? 'h-8 px-3.5 text-[13px]' : 'h-9 px-[18px] text-[14px]'} inline-flex items-center justify-center gap-2 bg-white text-black rounded-[8px] font-semibold cursor-pointer whitespace-nowrap hover:bg-white/[0.85] transition-colors ${
        disabled ? 'opacity-40 pointer-events-none' : ''
      } ${className}`}
    >
      {children}
    </div>
  )
}

/** Mantine default variant (dark surface + border); muted = subtle variant. */
export function OutlineButton({ children, onClick, muted, small, disabled, className = '' }) {
  return (
    <div
      onClick={disabled ? undefined : onClick}
      className={`${small ? 'h-8 px-3.5 text-[13px]' : 'h-9 px-[18px] text-[14px]'} inline-flex items-center justify-center gap-2 rounded-[8px] font-medium cursor-pointer whitespace-nowrap transition-colors ${
        muted
          ? 'text-[#909296] hover:bg-[#25262b] hover:text-[#c1c2c5]'
          : 'bg-[#25262b] border border-[#373a40] text-[#c1c2c5] hover:bg-[#2c2e33] hover:text-white'
      } ${disabled ? 'opacity-40 pointer-events-none' : ''} ${className}`}
    >
      {children}
    </div>
  )
}

/** Paper: bordered dark surface. */
export function Card({ children, className = '' }) {
  return (
    <div className={`rounded-[8px] border border-[#373a40] bg-[#25262b] ${className}`}>
      {children}
    </div>
  )
}

/** Mantine dark text input. */
export function TextInput({ value, onChange, placeholder, maxLength, className = '' }) {
  return (
    <input
      type="text"
      value={value}
      maxLength={maxLength}
      placeholder={placeholder}
      onChange={(e) => onChange(e.target.value)}
      className={`h-9 w-full rounded-[8px] border border-[#373a40] bg-[#25262b] px-3 text-[14px] text-white placeholder-[#5c5f66] outline-none focus:border-[#909296] transition-colors ${className}`}
    />
  )
}
