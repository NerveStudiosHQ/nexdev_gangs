import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react'
import { PrimaryButton, OutlineButton } from './controls.jsx'
import { isBrowser } from '../nui.js'

const Ctx = createContext(() => Promise.resolve(false))

export const useConfirm = () => useContext(Ctx)

function Dialog({ req, onResolve, t }) {
  const { title, body, action, danger } = req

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

      <div
        className="nexdev-dialog-scrim nexdev-fade-in absolute inset-0"
        style={{ background: 'var(--nexdev-scrim)' }}
        onClick={() => onResolve(false)}
      />

      <div
        className="nexdev-dialog-in relative flex w-[440px] max-w-full flex-col gap-4 p-6"
        style={{
          borderRadius: 'var(--nexdev-radius-lg)',
          border: '1px solid var(--nexdev-border-strong)',
          backgroundColor: 'var(--nexdev-popover)',
          backgroundImage: 'var(--nexdev-sheen)',
          boxShadow: 'var(--nexdev-edge), var(--nexdev-shadow-lift)',
        }}
      >
        <div className="flex flex-col gap-2">
          <span
            className="nexdev-display text-[17px] font-semibold leading-snug"
            style={{
              fontFamily: 'var(--nexdev-font-display)',
              color: 'var(--nexdev-text-strong)',
              textShadow: 'var(--nexdev-glow)',
            }}
          >
            {title}
          </span>
          {body && (
            <span className="text-[13px] leading-relaxed" style={{ color: 'var(--nexdev-text-dim)' }}>
              {body}
            </span>
          )}
        </div>

        <div className="flex items-center justify-end gap-2">
          <OutlineButton muted small onClick={() => onResolve(false)}>
            {t('confirm.cancel')}
          </OutlineButton>
          {danger ? (

            <div
              onClick={() => onResolve(true)}
              className="nexdev-surface nexdev-raise inline-flex h-8 cursor-pointer select-none items-center justify-center whitespace-nowrap rounded-[var(--nexdev-radius)] border px-3.5 text-[13px] font-semibold"
              style={{ borderColor: 'var(--nexdev-danger)', color: 'var(--nexdev-danger)' }}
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

  useEffect(() => () => resolver.current && resolver.current(false), [])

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
