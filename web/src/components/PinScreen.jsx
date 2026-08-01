import { useState } from 'react'

function Dots({ length, filled, bad }) {
  return (
    <div className={`flex gap-3 ${bad ? 'nexdev-shake' : ''}`}>
      {Array.from({ length }).map((_, i) => (
        <div
          key={i}
          className="h-[13px] w-[13px] rounded-full transition-colors"
          style={{
            background: i < filled ? 'var(--nexdev-accent)' : 'transparent',
            border: `1px solid ${i < filled ? 'var(--nexdev-accent)' : 'var(--nexdev-border-strong)'}`,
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
            className="nexdev-surface nexdev-raise flex h-[54px] w-[54px] cursor-pointer select-none items-center justify-center text-[18px] border border-[var(--nexdev-border)]"
            style={{
              fontFamily: 'var(--nexdev-font)',
              color: 'var(--nexdev-text)',
              borderRadius: theme === 'syndicate' ? '50%' : 'var(--nexdev-radius)',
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

export default function PinScreen({ theme, mode, gangName, pinLength, lockedFor, onSubmit }) {

  const copy = COPY[mode][theme] || COPY[mode].blacksite
  const [entry, setEntry] = useState('')
  const [first, setFirst] = useState(null)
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
    if (res && res.ok) return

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
    <div className="absolute inset-0 flex flex-col items-center justify-center gap-6 nexdev-fade-in">
      <div
        className="nexdev-display leading-none"
        style={{
          fontFamily: 'var(--nexdev-font-display)',
          fontSize: theme === 'burner' ? '38px' : '26px',
          color: 'var(--nexdev-text-strong)',
          textShadow: 'var(--nexdev-glow)',
        }}
      >
        {theme === 'burner' ? `[ ${gangName} ]` : copy.title || gangName}
      </div>

      {mode === 'setup' && copy.title && theme !== 'burner' && (
        <div className="text-[13px] -mt-3" style={{ color: 'var(--nexdev-text-dim)' }}>
          {gangName}
        </div>
      )}

      <div
        className="text-[13px]"
        style={{
          fontFamily: 'var(--nexdev-font)',
          color: bad || wait > 0 ? 'var(--nexdev-danger)' : 'var(--nexdev-text-dim)',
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
          style={{ color: 'var(--nexdev-text-faint)' }}
        >
          This code is saved to your character and asked for every time you open
          the tablet. It is an in-character device code — don't reuse one that
          means something to you in real life.
        </div>
      )}
    </div>
  )
}
