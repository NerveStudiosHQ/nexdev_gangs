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
