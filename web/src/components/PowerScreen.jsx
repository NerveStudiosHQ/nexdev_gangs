import { useEffect, useMemo, useState } from 'react'

// Power-on and power-off sequences. Same component both ways — only the copy,
// the direction of the progress bar and the ending differ — so the tablet feels
// like one device booting and halting rather than two unrelated screens.

/**
 * Procedurally generated gear outline: alternating tip and root arcs around the
 * circle, so the teeth are real geometry that mesh correctly rather than a
 * decorative cog glyph.
 */
function gearPath(tipR, rootR, teeth) {
  const step = (Math.PI * 2) / teeth
  const tipHalf = step * 0.17
  const rootHalf = step * 0.3
  const pts = []
  for (let i = 0; i < teeth; i++) {
    const a = i * step
    pts.push([rootR * Math.cos(a - rootHalf), rootR * Math.sin(a - rootHalf)])
    pts.push([tipR * Math.cos(a - tipHalf), tipR * Math.sin(a - tipHalf)])
    pts.push([tipR * Math.cos(a + tipHalf), tipR * Math.sin(a + tipHalf)])
    pts.push([rootR * Math.cos(a + rootHalf), rootR * Math.sin(a + rootHalf)])
  }
  return 'M' + pts.map(([x, y]) => `${x.toFixed(2)},${y.toFixed(2)}`).join('L') + 'Z'
}

/** One gear, rotating about its own centre. */
function Gear({ teeth, tipR, rootR, hubR, spokes, seconds, reverse, dx = 0, dy = 0, width }) {
  const d = useMemo(() => gearPath(tipR, rootR, teeth), [tipR, rootR, teeth])
  return (
    <g transform={`translate(${dx} ${dy})`}>
      <g
        className="nex-spin"
        style={{
          animationDuration: `${seconds}s`,
          animationDirection: reverse ? 'reverse' : 'normal',
          transformOrigin: '0px 0px',
        }}
      >
        <path d={d} fill="none" stroke="currentColor" strokeWidth={width} strokeLinejoin="round" />
        <circle cx="0" cy="0" r={hubR} fill="none" stroke="currentColor" strokeWidth={width} />
        {/* Spokes make the rotation legible — a plain ring reads as static. */}
        {Array.from({ length: spokes }).map((_, i) => {
          const a = (i / spokes) * Math.PI * 2
          return (
            <line
              key={i}
              x1={hubR * Math.cos(a)}
              y1={hubR * Math.sin(a)}
              x2={rootR * 0.94 * Math.cos(a)}
              y2={rootR * 0.94 * Math.sin(a)}
              stroke="currentColor"
              strokeWidth={width * 0.8}
              strokeLinecap="round"
            />
          )
        })}
      </g>
    </g>
  )
}

/**
 * Blacksite runs a meshing pair. The small gear carries 9 teeth to the large
 * gear's 14, so its period is 9/14 of the large one — the ratio a real gear
 * train would turn at, which is what stops it looking like two loose spinners.
 */
function GearRig({ theme }) {
  if (theme === 'blacksite') {
    const BIG = 5.4
    return (
      <svg viewBox="-52 -46 128 104" width="164" height="132" style={{ color: 'var(--nex-accent)' }}>
        <Gear teeth={14} tipR={34} rootR={26} hubR={9} spokes={5} seconds={BIG} width={2.1} />
        <Gear
          teeth={9}
          tipR={22}
          rootR={16}
          hubR={6}
          spokes={4}
          seconds={BIG * (9 / 14)}
          reverse
          dx={49}
          dy={12}
          width={1.9}
        />
      </svg>
    )
  }

  if (theme === 'burner') {
    return (
      <svg viewBox="-46 -46 92 92" width="118" height="118" style={{ color: 'var(--nex-accent)' }}>
        <g style={{ filter: 'drop-shadow(0 0 5px rgba(92,255,155,.55))' }}>
          <Gear teeth={12} tipR={40} rootR={30} hubR={10} spokes={6} seconds={4.2} width={2.4} />
        </g>
      </svg>
    )
  }

  // Vice: the gear as a bent neon tube — a soft wide stroke under a hot thin
  // one, inside a bloom, with a dashed tube ring counter-rotating behind it.
  if (theme === 'vice') {
    return (
      <svg viewBox="-56 -56 112 112" width="134" height="134" style={{ color: 'var(--nex-accent)' }}>
        <g style={{ filter: 'drop-shadow(0 0 7px rgba(255,99,187,.65))' }}>
          <circle
            className="nex-spin"
            cx="0" cy="0" r="50"
            fill="none" stroke="currentColor" strokeWidth="1.4" opacity="0.5"
            strokeDasharray="3 11" strokeLinecap="round"
            style={{ animationDuration: '9s', animationDirection: 'reverse', transformOrigin: '0px 0px' }}
          />
          {/* Tube glass, then the filament inside it. */}
          <g opacity="0.34">
            <Gear teeth={12} tipR={34} rootR={26} hubR={9} spokes={4} seconds={5.6} width={6} />
          </g>
          <Gear teeth={12} tipR={34} rootR={26} hubR={9} spokes={4} seconds={5.6} width={1.7} />
        </g>
      </svg>
    )
  }

  // Money: a watch movement. A slow heavy wheel inside a fine-toothed brass
  // ring turning the other way — unhurried on purpose.
  if (theme === 'money') {
    return (
      <svg viewBox="-58 -58 116 116" width="134" height="134" style={{ color: 'var(--nex-accent)' }}>
        <circle cx="0" cy="0" r="53" fill="none" stroke="currentColor" strokeWidth="0.8" opacity="0.28" />
        <Gear teeth={40} tipR={51} rootR={46} hubR={44} spokes={0} seconds={26} reverse width={0.9} />
        <Gear teeth={11} tipR={31} rootR={23} hubR={7} spokes={5} seconds={11} width={1.6} />
      </svg>
    )
  }

  // Broadsheet: press rollers. Two fine-line gears stacked and meshing, drawn
  // like a compass diagram rather than a machine.
  if (theme === 'broadsheet') {
    return (
      <svg viewBox="-40 -60 80 120" width="112" height="150" style={{ color: 'var(--nex-accent)' }}>
        <Gear teeth={13} tipR={27} rootR={20} hubR={6} spokes={0} seconds={7} dy={-28} width={1.2} />
        <Gear teeth={13} tipR={27} rootR={20} hubR={6} spokes={0} seconds={7} reverse dy={28} width={1.2} />
        {/* The sheet passing between them. */}
        <line x1="-34" y1="0" x2="34" y2="0" stroke="currentColor" strokeWidth="1" opacity="0.32" />
      </svg>
    )
  }

  // Old Blood: one heavy wheel and a ratchet pawl that does NOT turn — it just
  // rests on the teeth. Nothing here glows.
  if (theme === 'oldblood') {
    return (
      <svg viewBox="-52 -52 104 104" width="126" height="126" style={{ color: 'var(--nex-accent)' }}>
        <Gear teeth={13} tipR={38} rootR={29} hubR={10} spokes={6} seconds={9} width={2.6} />
        <path
          d="M 30 -40 L 38 -12 L 30 -6"
          fill="none" stroke="currentColor" strokeWidth="2.2"
          strokeLinecap="round" strokeLinejoin="round" opacity="0.65"
        />
        <circle cx="30" cy="-40" r="2.6" fill="currentColor" opacity="0.65" />
      </svg>
    )
  }

  // Drydock: yard machinery. A chunky drive gear, a chain running off it, and
  // the idler pulley it drives.
  if (theme === 'drydock') {
    return (
      <svg viewBox="-50 -46 132 100" width="160" height="122" style={{ color: 'var(--nex-accent)' }}>
        <circle
          className="nex-spin"
          cx="0" cy="0" r="43"
          fill="none" stroke="currentColor" strokeWidth="2.6" opacity="0.3"
          strokeDasharray="5 6"
          style={{ animationDuration: '6s', transformOrigin: '0px 0px' }}
        />
        <Gear teeth={15} tipR={36} rootR={28} hubR={11} spokes={7} seconds={6} width={2.8} />
        <Gear teeth={8} tipR={17} rootR={12} hubR={5} spokes={4} seconds={6 * (8 / 15)} reverse dx={60} dy={8} width={2.4} />
      </svg>
    )
  }

  // Syndicate: a soft gear inside a sweeping ring.
  return (
    <svg viewBox="-56 -56 112 112" width="132" height="132" style={{ color: 'var(--nex-accent)' }}>
      <circle cx="0" cy="0" r="51" fill="none" stroke="currentColor" strokeWidth="2" opacity="0.16" />
      <circle
        className="nex-spin"
        cx="0"
        cy="0"
        r="51"
        fill="none"
        stroke="currentColor"
        strokeWidth="2"
        strokeLinecap="round"
        strokeDasharray="52 269"
        style={{ animationDuration: '1.5s', transformOrigin: '0px 0px' }}
      />
      <g opacity="0.95">
        <Gear teeth={12} tipR={34} rootR={26} hubR={9} spokes={5} seconds={6} width={2} />
      </g>
    </svg>
  )
}

const COPY = {
  blacksite: {
    boot: ['Power-on self test', 'Mesh link established', 'Encryption ready', 'Mounting crew volume'],
    shutdown: ['Flushing buffers', 'Dropping mesh link', 'Sealing crew volume', 'Powering off'],
    bootTitle: 'Blacksite OS',
    downTitle: 'Shutting down',
    bootSub: '%GANG%',
    downSub: '%GANG%',
    foot: 'Secure boot · Node verified',
    downFoot: 'Device locks on power off',
  },
  syndicate: {
    boot: ['Starting services', 'Restoring your session', 'Syncing crew data', 'Almost there'],
    shutdown: ['Saving your session', 'Syncing changes', 'Signing out', 'See you soon'],
    bootTitle: 'Welcome back',
    downTitle: 'Signing out',
    bootSub: '%GANG%',
    downSub: '%GANG%',
    foot: 'Secured · End-to-end encrypted',
    downFoot: 'Your session is saved',
  },
  burner: {
    // Terminal prompts, but sentence case — this skin's typeface is already
    // monospace, which is where its character comes from.
    boot: ['> Memory check ok', '> Node 07 handshake', '> Uplink established', '> Decrypting volume'],
    shutdown: ['> Purging tmp', '> Dropping uplink', '> Zeroing keys', '> Halt'],
    bootTitle: 'Burner//net',
    downTitle: 'Burning down',
    // The title already carries the gang name on this skin, so the subline
    // reports device state instead of repeating it.
    bootSub: 'Node 07 · cold boot',
    downSub: 'Burning down',
    foot: 'Keys rotated 41m ago',
    downFoot: 'No trace left on device',
  },

  vice: {
    boot: ['Warming the tubes', 'Signal locked', 'Colour calibrated', 'Lighting the sign'],
    shutdown: ['Killing the sign', 'Dropping the signal', 'Cooling the tubes', 'Going dark'],
    bootTitle: 'Vice',
    downTitle: 'Going dark',
    bootSub: '%GANG%',
    downSub: '%GANG%',
    foot: 'Encrypted · Line clean',
    downFoot: 'Nothing left glowing',
  },
  money: {
    boot: ['Verifying holdings', 'Reconciling ledger', 'Accounts current', 'Good evening'],
    shutdown: ['Closing the ledger', 'Sealing the books', 'Vault locked', 'Goodnight'],
    bootTitle: 'Good evening',
    downTitle: 'Closing the books',
    bootSub: '%GANG%',
    downSub: '%GANG%',
    foot: 'Private client · Discreet',
    downFoot: 'Your books are sealed',
  },
  broadsheet: {
    boot: ['Opening the ledger', 'Setting the page', 'Ink dry', 'Ready'],
    shutdown: ['Filing the page', 'Closing the ledger', 'Desk cleared', 'Goodnight'],
    bootTitle: 'The ledger',
    downTitle: 'Closing up',
    bootSub: '%GANG%',
    downSub: '%GANG%',
    foot: 'Bound and filed',
    downFoot: 'Everything is on the record',
  },
  oldblood: {
    boot: ['Opening the book', 'Names recalled', 'Debts counted', 'The family is in'],
    shutdown: ['Settling accounts', 'Closing the book', 'Lights out', 'Goodnight'],
    bootTitle: 'The family',
    downTitle: 'Closing the book',
    bootSub: '%GANG%',
    downSub: '%GANG%',
    foot: 'Nothing forgotten',
    downFoot: 'The book remembers',
  },
  drydock: {
    boot: ['Cold start', 'Bus check', 'Uplink to the yard', 'Manifest loaded'],
    shutdown: ['Saving the manifest', 'Dropping the uplink', 'Powering the bus down', 'Secured'],
    bootTitle: 'Drydock',
    downTitle: 'Powering down',
    bootSub: '%GANG%',
    downSub: '%GANG%',
    foot: 'Hardened · Yard link up',
    downFoot: 'Unit secured',
  },
}

// A skin without its own copy must never crash the tablet — COPY[theme] used to
// be indexed blind, so any new theme white-screened on `copy[mode]`.
const FALLBACK = COPY.blacksite

// How each skin's screen dies. Defined in index.css; the duration is supplied
// inline from OFF_MS so the animation and the JS teardown cannot drift.
const OFF_ANIM = {
  blacksite: 'nex-flicker-off', // power rail drops, a couple of failed restarts
  syndicate: 'nex-dim-off', //    consumer device going to sleep
  burner: 'nex-crt-off', //       CRT loses deflection, crushes to a scanline
  vice: 'nex-neon-off', //        neon tube stutters, surges, then gutters out
  money: 'nex-shutter-off', //    a vault shutter closing from both edges
  broadsheet: 'nex-page-off', //  the page filed away, paper lifting as it goes
  oldblood: 'nex-ember-off', //   an ember cooling — slow, warm, no flicker
  drydock: 'nex-bulkhead-off', // a bulkhead slamming down
}

// Sequence lengths, in ms. Shutdown is deliberately close to boot: the player
// has already regained control by then (nui('close') fires the instant ESC is
// pressed), so the only thing a short sequence buys is an unreadable one.
// Tune here — nothing else depends on these numbers.
const WORK_MS = { boot: 1600, shutdown: 1600 }

// The power-off flourish that follows a shutdown's status lines.
const OFF_MS = 560

// Status lines are revealed across this fraction of the work phase, so the
// last one — the one that actually says "Powering off" — holds on screen
// instead of appearing on the exact frame the screen tears down.
const REVEAL_SPAN = 0.72

/**
 * @param mode   'boot' | 'shutdown'
 * @param onDone fired once the sequence (including the power-off flourish) ends
 */
export default function PowerScreen({ theme, mode, gangName, onDone }) {
  const copy = COPY[theme] || FALLBACK
  const lines = copy[mode]
  const isDown = mode === 'shutdown'
  const [phase, setPhase] = useState('work')
  const [step, setStep] = useState(0)

  useEffect(() => {
    const work = WORK_MS[mode]
    const per = (work * REVEAL_SPAN) / lines.length
    const ticks = lines.map((_, i) => setTimeout(() => setStep(i + 1), per * (i + 1)))
    // Only a shutdown gets the power-off flourish; a boot fades straight into
    // the panel.
    const end = setTimeout(() => (isDown ? setPhase('off') : onDone()), work)
    const off = isDown ? setTimeout(onDone, work + OFF_MS) : null
    return () => {
      ticks.forEach(clearTimeout)
      clearTimeout(end)
      if (off) clearTimeout(off)
    }
  }, [mode, lines.length, isDown, onDone])

  const offClass = phase === 'off' ? OFF_ANIM[theme] || 'nex-dim-off' : ''

  // Everything uses the skin's own typeface. Burner reads as a terminal because
  // its theme font is already monospace — not because this screen forces one.
  const centred = theme !== 'blacksite'

  // The power-off animations are timed from OFF_MS rather than a duration baked
  // into the stylesheet, so the JS teardown and the CSS can never drift apart.
  const offStyle = phase === 'off' ? { animationDuration: `${OFF_MS}ms` } : undefined

  return (
    <>
      {/* Drawn outside the collapsing layer so it is not crushed with it. */}
      {phase === 'off' && theme === 'burner' && (
        <div className="nex-crt-line" style={offStyle} />
      )}
      <div className={`absolute inset-0 overflow-hidden ${offClass}`} style={offStyle}>
      <div
        className={`nex-fade-in flex h-full w-full items-center justify-center gap-10 ${
          centred ? 'flex-col' : 'flex-row'
        }`}
      >
        <GearRig theme={theme} />

        <div
          className={`flex flex-col gap-3 ${centred ? 'items-center' : 'items-start'}`}
          style={{ minWidth: centred ? undefined : '340px' }}
        >
          <div
            className="nex-display leading-none"
            style={{
              fontFamily: 'var(--nex-font-display)',
              fontSize: theme === 'burner' ? '40px' : '28px',
              fontWeight: theme === 'syndicate' ? 700 : 600,
              color: 'var(--nex-text-strong)',
              textShadow: 'var(--nex-glow)',
            }}
          >
            {theme === 'burner' ? `[ ${gangName} ]` : isDown ? copy.downTitle : copy.bootTitle}
          </div>

          <div
            style={{
              fontFamily: 'var(--nex-font)',
              fontSize: '13px',
              color: 'var(--nex-text-dim)',
            }}
          >
            {(isDown ? copy.downSub : copy.bootSub).replace('%GANG%', gangName)}
          </div>

          {/* Progress: fills on boot, drains on shutdown. */}
          <div
            className="overflow-hidden"
            style={{
              width: centred ? '260px' : '330px',
              height: theme === 'burner' ? '10px' : '3px',
              marginTop: '6px',
              background: theme === 'burner' ? 'transparent' : 'var(--nex-surface-2)',
              border: theme === 'burner' ? '1px solid var(--nex-border)' : 'none',
              borderRadius: theme === 'syndicate' ? '999px' : '2px',
            }}
          >
            <div
              className={isDown ? 'nex-bar-drain' : 'nex-bar-fill'}
              style={{
                height: '100%',
                background: 'var(--nex-accent)',
                animationDuration: `${WORK_MS[mode]}ms`,
                boxShadow: 'var(--nex-glow)',
              }}
            />
          </div>

          {/* Status lines reveal one at a time as the bar advances. */}
          <div
            className={`flex flex-col gap-1 ${centred ? 'items-center' : 'items-start'}`}
            style={{
              fontFamily: 'var(--nex-font)',
              fontSize: '13px',
              color: 'var(--nex-text-dim)',
              minHeight: '84px',
              marginTop: '4px',
            }}
          >
            {lines.slice(0, step).map((l, i) => (
              <div
                key={l}
                className="nex-fade-in"
                style={{ color: i === step - 1 ? 'var(--nex-text)' : 'var(--nex-text-faint)' }}
              >
                {l}
              </div>
            ))}
          </div>
        </div>
      </div>

      <div
        className="absolute inset-x-0 bottom-6 text-center"
        style={{
          fontFamily: 'var(--nex-font)',
          fontSize: '12px',
          color: 'var(--nex-text-faint)',
        }}
      >
        {isDown ? copy.downFoot : copy.foot}
      </div>
      </div>
    </>
  )
}
