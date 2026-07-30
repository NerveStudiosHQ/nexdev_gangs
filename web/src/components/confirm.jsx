import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react'
import { PrimaryButton, OutlineButton } from './controls.jsx'
import { isBrowser } from '../nui.js'

// Confirmation dialogs, rendered INSIDE the tablet screen so they are clipped by
// the device frame like everything else — never a browser-level overlay.
//
// The old pattern was "click the button twice": the first click armed it and
// relabelled it "Confirm kick", and the state decayed after three seconds. That
// is easy to trigger by accident and gives no room to say what is about to
// happen. This replaces it with a real modal over a blurred backdrop.
//
// Promise-based so call sites read straight down:
//   if (await confirm({ title, body, action, danger })) act('kick', …)

const Ctx = createContext(() => Promise.resolve(false))

export const useConfirm = () => useContext(Ctx)

function Dialog({ req, onResolve, t }) {
  const { title, body, action, danger } = req

  // Escape cancels and Enter confirms. Capture phase + stopPropagation so
  // Escape closes the dialog instead of powering the tablet down.
  useEffect(() => {
    const onKey = (e) => {
      if (e.key !== 'Escape' && e.key !== 'Enter') return
      e.stopPropagation()
      e.preventDefault()
      onResolve(e.key === 'Enter')
    }
    document.addEventListener('keydown', onKey, true)
    return () => document.removeEventListener('keydown', onKey, true)
  }, [onResolve])

  return (
    <div className="absolute inset-0 z-50 flex items-center justify-center p-8">
      {/* Backdrop: the panel behind is blurred and veiled in the skin's own
          scrim tint, so the dialog reads as being in front of the UI rather
          than pasted on top of it. */}
      <div
        className="nex-dialog-scrim nex-fade-in absolute inset-0"
        style={{ background: 'var(--nex-scrim)' }}
        onClick={() => onResolve(false)}
      />

      <div
        className="nex-dialog-in relative flex w-[440px] max-w-full flex-col gap-4 p-6"
        style={{
          borderRadius: 'var(--nex-radius-lg)',
          border: '1px solid var(--nex-border-strong)',
          backgroundColor: 'var(--nex-popover)',
          backgroundImage: 'var(--nex-sheen)',
          boxShadow: 'var(--nex-edge), var(--nex-shadow-lift)',
        }}
      >
        <div className="flex flex-col gap-2">
          <span
            className="nex-display text-[17px] font-semibold leading-snug"
            style={{
              fontFamily: 'var(--nex-font-display)',
              color: 'var(--nex-text-strong)',
              textShadow: 'var(--nex-glow)',
            }}
          >
            {title}
          </span>
          {body && (
            <span className="text-[13px] leading-relaxed" style={{ color: 'var(--nex-text-dim)' }}>
              {body}
            </span>
          )}
        </div>

        <div className="flex items-center justify-end gap-2">
          <OutlineButton muted small onClick={() => onResolve(false)}>
            {t('confirm.cancel')}
          </OutlineButton>
          {danger ? (
            // Destructive actions do not get the accent fill — an outlined
            // danger button makes the irreversible option the deliberate one.
            <div
              onClick={() => onResolve(true)}
              className="nex-surface nex-raise inline-flex h-8 cursor-pointer select-none items-center justify-center whitespace-nowrap rounded-[var(--nex-radius)] border px-3.5 text-[13px] font-semibold"
              style={{ borderColor: 'var(--nex-danger)', color: 'var(--nex-danger)' }}
            >
              {action || t('confirm.yes')}
            </div>
          ) : (
            <PrimaryButton small onClick={() => onResolve(true)}>
              {action || t('confirm.yes')}
            </PrimaryButton>
          )}
        </div>
      </div>
    </div>
  )
}

/**
 * Mount inside the tablet screen. Everything below it can call useConfirm().
 * `t` is threaded in so the dialog's own buttons localise like the rest.
 */
export function ConfirmProvider({ t, children }) {
  const [req, setReq] = useState(null)
  const resolver = useRef(null)

  const confirm = useCallback((options) => {
    return new Promise((resolve) => {
      resolver.current = resolve
      setReq(options || {})
    })
  }, [])

  const onResolve = useCallback((value) => {
    setReq(null)
    const r = resolver.current
    resolver.current = null
    if (r) r(value)
  }, [])

  // A tablet close or theme swap while a dialog is open must not leave the
  // promise hanging forever.
  useEffect(() => () => resolver.current && resolver.current(false), [])

  // Browser preview only: lets a dialog be raised from the console for design
  // review without hunting for a destructive button to click.
  //   __nexConfirm({ title: 'Leave gang', body: '…', action: 'Leave', danger: true })
  useEffect(() => {
    if (!isBrowser) return
    window.__nexConfirm = confirm
    return () => delete window.__nexConfirm
  }, [confirm])

  return (
    <Ctx.Provider value={confirm}>
      {children}
      {req && <Dialog req={req} onResolve={onResolve} t={t} />}
    </Ctx.Provider>
  )
}
