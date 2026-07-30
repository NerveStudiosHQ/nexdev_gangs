import { useState } from 'react'

// First-run setup and the lock screen. Both are the same keypad with different
// copy, so the device feels like one thing.
//
// Nothing here decides whether the tablet opens — `onSubmit` goes to the server,
// which holds the PIN and only returns the panel data when it matches. This
// component just collects digits and reports what came back.

function Dots({ length, filled, bad }) {
  return (
    <div className={`flex gap-3 ${bad ? 'nex-shake' : ''}`}>
      {Array.from({ length }).map((_, i) => (
        <div
          key={i}
          className="h-[13px] w-[13px] rounded-full transition-colors"
          style={{
            background: i < filled ? 'var(--nex-accent)' : 'transparent',
            border: `1px solid ${i < filled ? 'var(--nex-accent)' : 'var(--nex-border-strong)'}`,
          }}
        />
      ))}
    </div>
  )
}

function Keypad({ theme, onDigit, onBack, disabled }) {
  return (
    <div className={`grid grid-cols-3 gap-3 ${disabled ? 'opacity-40 pointer-events-none' : ''}`}>
      {['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '<'].map((d, i) =>
        d === '' ? (
          <div key={i} />
        ) : (
          <div
            key={i}
            onClick={() => (d === '<' ? onBack() : onDigit(d))}
            className="nex-surface nex-raise flex h-[54px] w-[54px] cursor-pointer select-none items-center justify-center text-[18px] border border-[var(--nex-border)]"
            style={{
              fontFamily: 'var(--nex-font)',
              color: 'var(--nex-text)',
              borderRadius: theme === 'syndicate' ? '50%' : 'var(--nex-radius)',
            }}
          >
            {d}
          </div>
        )
      )}
    </div>
  )
}

const COPY = {
  setup: {
    blacksite: { title: 'Set up this device', enter: 'Choose a device code', again: 'Enter it again' },
    syndicate: { title: 'Set up your tablet', enter: 'Choose a passcode', again: 'Confirm your passcode' },
    burner: { title: 'New device', enter: '> Set a device code', again: '> Confirm it' },
  },
  lock: {
    blacksite: { title: null, enter: 'Enter device code' },
    syndicate: { title: null, enter: 'Enter your passcode' },
    burner: { title: null, enter: '> Auth required' },
  },
}

function fmtWait(sec) {
  const m = Math.floor(sec / 60)
  const s = sec % 60
  return m > 0 ? `${m}m ${s}s` : `${s}s`
}

/**
 * @param mode      'setup' | 'lock'
 * @param onSubmit  (pin, confirm) => Promise<{ ok, error, triesLeft, lockedFor }>
 */
export default function PinScreen({ theme, mode, gangName, pinLength, lockedFor, onSubmit }) {
  // Same guard as PowerScreen: an unknown skin must fall back, not crash.
  const copy = COPY[mode][theme] || COPY[mode].blacksite
  const [entry, setEntry] = useState('')
  const [first, setFirst] = useState(null) // setup: the first pass
  const [note, setNote] = useState(null)
  const [bad, setBad] = useState(false)
  const [busy, setBusy] = useState(false)
  const [wait, setWait] = useState(lockedFor || 0)

  const confirming = mode === 'setup' && first !== null
  const label = confirming ? copy.again : copy.enter

  const fail = (msg) => {
    setBad(true)
    setNote(msg)
    setTimeout(() => {
      setBad(false)
      setEntry('')
    }, 420)
  }

  const commit = async (pin) => {
    if (mode === 'setup' && first === null) {
      // Hold the first pass and ask for it again — never send a PIN the player
      // has only typed once.
      setFirst(pin)
      setEntry('')
      setNote(null)
      return
    }
    if (mode === 'setup' && pin !== first) {
      setFirst(null)
      return fail('Those did not match — start again')
    }

    setBusy(true)
    const res = await onSubmit(pin, first ?? pin)
    setBusy(false)
    if (res && res.ok) return // parent swaps the screen out

    if (res?.lockedFor) {
      setWait(res.lockedFor)
      setEntry('')
      setNote(null)
      return
    }
    setFirst(null)
    fail(
      res?.error === 'pin_wrong'
        ? res.triesLeft != null
          ? `Wrong code — ${res.triesLeft} ${res.triesLeft === 1 ? 'try' : 'tries'} left`
          : 'Wrong code'
        : res?.error === 'pin_mismatch'
          ? 'Those did not match — start again'
          : res?.error === 'pin_invalid'
            ? `Use ${pinLength} digits`
            : 'Something went wrong'
    )
  }

  const press = (d) => {
    if (busy || wait > 0 || entry.length >= pinLength) return
    const next = entry + d
    setEntry(next)
    setNote(null)
    if (next.length === pinLength) setTimeout(() => commit(next), 130)
  }

  return (
    <div className="absolute inset-0 flex flex-col items-center justify-center gap-6 nex-fade-in">
      <div
        className="nex-display leading-none"
        style={{
          fontFamily: 'var(--nex-font-display)',
          fontSize: theme === 'burner' ? '38px' : '26px',
          color: 'var(--nex-text-strong)',
          textShadow: 'var(--nex-glow)',
        }}
      >
        {theme === 'burner' ? `[ ${gangName} ]` : copy.title || gangName}
      </div>

      {mode === 'setup' && copy.title && theme !== 'burner' && (
        <div className="text-[13px] -mt-3" style={{ color: 'var(--nex-text-dim)' }}>
          {gangName}
        </div>
      )}

      <div
        className="text-[13px]"
        style={{
          fontFamily: 'var(--nex-font)',
          color: bad || wait > 0 ? 'var(--nex-danger)' : 'var(--nex-text-dim)',
        }}
      >
        {wait > 0 ? `Device locked — try again in ${fmtWait(wait)}` : note || label}
      </div>

      <Dots length={pinLength} filled={entry.length} bad={bad} />

      <Keypad
        theme={theme}
        disabled={busy || wait > 0}
        onDigit={press}
        onBack={() => setEntry(entry.slice(0, -1))}
      />

      {mode === 'setup' && (
        <div
          className="max-w-[380px] text-center text-[12px] leading-relaxed"
          style={{ color: 'var(--nex-text-faint)' }}
        >
          This code is saved to your character and asked for every time you open
          the tablet. It is an in-character device code — don't reuse one that
          means something to you in real life.
        </div>
      )}
    </div>
  )
}
