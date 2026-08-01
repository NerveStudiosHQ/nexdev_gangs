import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { resolveTheme, themeStyle, THEMES } from '../themes.js'
import PowerScreen from './PowerScreen.jsx'
import PinScreen from './PinScreen.jsx'
import { ConfirmProvider } from './confirm.jsx'

const SCREEN_W = 1208
const SCREEN_H = 830

const MARGIN = 48

function useFit(ref) {
  const [scale, setScale] = useState(1)
  useLayoutEffect(() => {
    const fit = () => {
      const el = ref.current
      if (!el) return
      const w = el.offsetWidth || SCREEN_W
      const h = el.offsetHeight || SCREEN_H
      const s = Math.min(
        (window.innerWidth - MARGIN) / w,
        (window.innerHeight - MARGIN) / h,
        1
      )

      setScale(s > 0.995 ? 1 : s)
    }
    fit()
    window.addEventListener('resize', fit)
    return () => window.removeEventListener('resize', fit)
  }, [ref])
  return scale
}

export default function Tablet({
  shell, gangName, exiting, powering, onPowerOff, onPin, t, children,
}) {
  const theme = resolveTheme(shell?.theme)
  const deviceRef = useRef(null)
  const scale = useFit(deviceRef)

  const gate = shell?.stage === 'setup' ? 'setup' : shell?.stage === 'lock' ? 'lock' : 'os'

  const [stage, setStage] = useState(() => (shell?.boot ? 'boot' : gate))

  useEffect(() => {
    setStage(shell?.boot ? 'boot' : gate)
  }, [shell?.boot, gate, shell?.theme])

  const bootDone = useCallback(() => setStage(gate), [gate])

  const submitPin = useCallback(
    async (pin, confirm) => {
      const res = await onPin(stage === 'setup' ? 'deviceSetup' : 'deviceUnlock', { pin, confirm })
      if (res && res.ok) setStage('os')
      return res
    },
    [onPin, stage]
  )

  const name = gangName || 'Crew'

  return (
    <div className="absolute inset-0 flex items-center justify-center">

      <div
        ref={deviceRef}
        className={`${exiting ? 'nexdev-panel-out' : 'nexdev-panel-in'} nexdev-theme-${theme} relative`}
        style={{
          ...themeStyle(theme),
          padding: 'var(--nexdev-rail)',
          borderRadius: 'var(--nexdev-device-radius)',
          background: 'var(--nexdev-rail-metal)',
          boxShadow:

            'inset 0 1px 0 rgba(255,255,255,.55), inset 0 -1px 0 rgba(0,0,0,.55),' +
            'inset 1px 0 0 rgba(255,255,255,.18), inset -1px 0 0 rgba(0,0,0,.35),' +
            '0 2px 3px rgba(0,0,0,.6), 0 70px 120px -34px rgba(0,0,0,.9),' +
            '0 24px 56px -22px rgba(0,0,0,.7)',

          transform: scale === 1 ? undefined : `scale(${scale})`,
          transformOrigin: 'center',
          fontFamily: 'var(--nexdev-font)',
        }}
      >

        <div
          className="absolute"
          style={{
            top: 'calc(var(--nexdev-btn-out) * -1)',
            right: '128px',
            width: '86px',
            height: 'var(--nexdev-btn-out)',
            borderRadius: '2px 2px 0 0',
            background: 'var(--nexdev-btn-metal)',

            boxShadow: 'inset 0 1px 0 rgba(255,255,255,.28), 0 1px 0 rgba(0,0,0,.55)',
          }}
        />
        {[0, 1].map((i) => (
          <div
            key={i}
            className="absolute"
            style={{
              right: 'calc(var(--nexdev-btn-out) * -1)',
              top: `${110 + i * 78}px`,
              width: 'var(--nexdev-btn-out)',
              height: '62px',
              borderRadius: '0 2px 2px 0',
              background: 'var(--nexdev-btn-metal)',
              boxShadow: 'inset -1px 0 0 rgba(255,255,255,.2), -1px 0 0 rgba(0,0,0,.55)',
            }}
          />
        ))}

        <div
          className="relative"
          style={{
            padding: 'var(--nexdev-bezel)',
            borderRadius: 'calc(var(--nexdev-device-radius) - var(--nexdev-rail))',
            background: 'var(--nexdev-glass-front)',
            boxShadow: 'inset 0 0 0 1px rgba(0,0,0,.9)',
          }}
        >

          <div
            className="relative overflow-hidden"
            style={{
              width: SCREEN_W,
              height: SCREEN_H,
              borderRadius: 'var(--nexdev-screen-radius)',
              background: 'var(--nexdev-screen)',
              boxShadow: 'var(--nexdev-screen-ring)',
            }}
          >

          <div className="pointer-events-none absolute inset-0" style={{ background: 'var(--nexdev-wash)' }} />
          <div className="nexdev-grain pointer-events-none absolute inset-0" />

          <div className="relative h-full w-full" style={{ color: 'var(--nexdev-text)' }}>

            {powering ? (
              <PowerScreen theme={theme} mode="shutdown" gangName={name} onDone={onPowerOff} />
            ) : (
              <>
                {stage === 'boot' && (
                  <PowerScreen theme={theme} mode="boot" gangName={name} onDone={bootDone} />
                )}
                {(stage === 'setup' || stage === 'lock') && (
                  <PinScreen
                    theme={theme}
                    mode={stage}
                    gangName={name}
                    pinLength={shell?.pinLength || 4}
                    lockedFor={shell?.lockedFor}
                    onSubmit={submitPin}
                  />
                )}

                {stage === 'os' && (
                  <div className="relative h-full w-full nexdev-fade-in">
                    <ConfirmProvider t={t}>{children}</ConfirmProvider>
                  </div>
                )}
              </>
            )}
          </div>

          <div
            className="pointer-events-none absolute inset-0"
            style={{
              opacity: 'var(--nexdev-scanline)',
              background:
                'repeating-linear-gradient(180deg, rgba(0,0,0,.9) 0px, rgba(0,0,0,.9) 1px,' +
                'rgba(0,0,0,0) 1px, rgba(0,0,0,0) 3px)',
            }}
          />

            <div
              className="pointer-events-none absolute inset-0"
              style={{
                background:
                  'linear-gradient(122deg, rgba(255,255,255,.07) 0%, rgba(255,255,255,.02) 18%,' +
                  'rgba(255,255,255,0) 38%)',
              }}
            />
            <div
              className="pointer-events-none absolute inset-0"
              style={{ boxShadow: 'inset 0 0 90px rgba(0,0,0,.45)' }}
            />
          </div>
        </div>
      </div>
    </div>
  )
}

export { THEMES }
