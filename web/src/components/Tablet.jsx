import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { resolveTheme, themeStyle, THEMES } from '../themes.js'
import PowerScreen from './PowerScreen.jsx'
import PinScreen from './PinScreen.jsx'
import { ConfirmProvider } from './confirm.jsx'

// The physical device around the panel: bezel, hardware buttons, and the
// per-theme screen treatment (gradient wash, scanlines, glare). Everything the
// panel itself renders lives inside <Screen>, styled from the theme tokens.
//
// Authored against a fixed 1208x830 screen like the design doc, then scaled to
// fit whatever resolution the player runs so proportions never drift.
const SCREEN_W = 1208
const SCREEN_H = 830

// Breathing room left around the device when it has to be scaled down.
const MARGIN = 48

/**
 * Returns 1 whenever the device fits the viewport, and only shrinks it when it
 * genuinely does not.
 *
 * The device is sized to fit 1920x1080 unscaled, which is what the overwhelming
 * majority of players run — so on a normal setup there is no transform on the
 * subtree at all and text rasterises at native resolution. Scaling by a
 * fractional amount "to leave a nice margin" is what made it blurry before.
 *
 * Runs as a layout effect so the scale is applied before the first paint;
 * measuring in a passive effect drew the device at 1:1 and then snapped it.
 */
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
      // Snap near-1 values to exactly 1 so we never apply a 0.98-ish transform
      // for the sake of a couple of pixels.
      setScale(s > 0.995 ? 1 : s)
    }
    fit()
    window.addEventListener('resize', fit)
    return () => window.removeEventListener('resize', fit)
  }, [ref])
  return scale
}

/**
 * Device shell. `shell` is the payload the Lua client sends alongside the panel
 * data: { theme, boot, stage, pinLength, lockedFor }. `shell.stage` is decided
 * by the SERVER — the UI never chooses whether the tablet is locked, and the
 * panel data does not exist on this client until the PIN has been accepted.
 */
export default function Tablet({
  shell, gangName, exiting, powering, onPowerOff, onPin, t, children,
}) {
  const theme = resolveTheme(shell?.theme)
  const deviceRef = useRef(null)
  const scale = useFit(deviceRef)

  // Where the device lands once any boot animation is done.
  const gate = shell?.stage === 'setup' ? 'setup' : shell?.stage === 'lock' ? 'lock' : 'os'

  const [stage, setStage] = useState(() => (shell?.boot ? 'boot' : gate))

  // A shell change mid-session (reopened, resource restart) re-evaluates the
  // gate rather than stranding the panel on a screen it already cleared.
  useEffect(() => {
    setStage(shell?.boot ? 'boot' : gate)
  }, [shell?.boot, gate, shell?.theme])

  const bootDone = useCallback(() => setStage(gate), [gate])

  // Hands the PIN to the server. Only advance on a genuine ok.
  const submitPin = useCallback(
    async (pin, confirm) => {
      const res = await onPin(stage === 'setup' ? 'deviceSetup' : 'deviceUnlock', { pin, confirm })
      if (res && res.ok) setStage('os')
      return res
    },
    [onPin, stage]
  )

  // The gang's name as they wrote it — not force-capitalised.
  const name = gangName || 'Crew'

  return (
    <div className="absolute inset-0 flex items-center justify-center">
      {/* Device. Built the way a real tablet is: a thin machined rail around a
          black glass front, with the display inset into the glass. Corner radii
          are concentric (rail = glass + rail width = screen + bezel) — getting
          that wrong is what makes a mockup read as a rounded rectangle instead
          of a device. */}
      <div
        ref={deviceRef}
        className={`${exiting ? 'nex-panel-out' : 'nex-panel-in'} nex-theme-${theme} relative`}
        style={{
          ...themeStyle(theme),
          padding: 'var(--nex-rail)',
          borderRadius: 'var(--nex-device-radius)',
          background: 'var(--nex-rail-metal)',
          boxShadow:
            // Outer contact shadow + the specular top edge and dark underside
            // that give the rail its machined look.
            'inset 0 1px 0 rgba(255,255,255,.55), inset 0 -1px 0 rgba(0,0,0,.55),' +
            'inset 1px 0 0 rgba(255,255,255,.18), inset -1px 0 0 rgba(0,0,0,.35),' +
            '0 2px 3px rgba(0,0,0,.6), 0 70px 120px -34px rgba(0,0,0,.9),' +
            '0 24px 56px -22px rgba(0,0,0,.7)',
          // Omitted entirely at 1:1 so there is no composited layer and text
          // rasterises natively. Only set when the viewport forces a shrink.
          transform: scale === 1 ? undefined : `scale(${scale})`,
          transformOrigin: 'center',
          fontFamily: 'var(--nex-font)',
        }}
      >
        {/* Side buttons — inset into the rail, so they sit just outside it and
            share its metal. Power on the top edge, volume pair on the right. */}
        <div
          className="absolute"
          style={{
            top: 'calc(var(--nex-btn-out) * -1)',
            right: '128px',
            width: '86px',
            height: 'var(--nex-btn-out)',
            borderRadius: '2px 2px 0 0',
            background: 'var(--nex-btn-metal)',
            // The seam where the button meets the rail is what stops it reading
            // as a bar floating beside the device.
            boxShadow: 'inset 0 1px 0 rgba(255,255,255,.28), 0 1px 0 rgba(0,0,0,.55)',
          }}
        />
        {[0, 1].map((i) => (
          <div
            key={i}
            className="absolute"
            style={{
              right: 'calc(var(--nex-btn-out) * -1)',
              top: `${110 + i * 78}px`,
              width: 'var(--nex-btn-out)',
              height: '62px',
              borderRadius: '0 2px 2px 0',
              background: 'var(--nex-btn-metal)',
              boxShadow: 'inset -1px 0 0 rgba(255,255,255,.2), -1px 0 0 rgba(0,0,0,.55)',
            }}
          />
        ))}

        {/* Black glass front. The bezel a player actually sees. */}
        <div
          className="relative"
          style={{
            padding: 'var(--nex-bezel)',
            borderRadius: 'calc(var(--nex-device-radius) - var(--nex-rail))',
            background: 'var(--nex-glass-front)',
            boxShadow: 'inset 0 0 0 1px rgba(0,0,0,.9)',
          }}
        >
          {/* Screen */}
          <div
            className="relative overflow-hidden"
            style={{
              width: SCREEN_W,
              height: SCREEN_H,
              borderRadius: 'var(--nex-screen-radius)',
              background: 'var(--nex-screen)',
              boxShadow: 'var(--nex-screen-ring)',
            }}
          >
          {/* Per-theme colour wash behind the UI, then a fine grain over it so
              large flat areas and the syndicate gradient do not band. */}
          <div className="pointer-events-none absolute inset-0" style={{ background: 'var(--nex-wash)' }} />
          <div className="nex-grain pointer-events-none absolute inset-0" />

          <div className="relative h-full w-full" style={{ color: 'var(--nex-text)' }}>
            {/* Powering off takes over the screen from whatever was on it. */}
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
                {/* ConfirmProvider sits here so its dialogs are positioned
                    against the screen and clipped by the device frame. */}
                {stage === 'os' && (
                  <div className="relative h-full w-full nex-fade-in">
                    <ConfirmProvider t={t}>{children}</ConfirmProvider>
                  </div>
                )}
              </>
            )}
          </div>

          {/* CRT scanlines — burner only (opacity token is 0 elsewhere). */}
          <div
            className="pointer-events-none absolute inset-0"
            style={{
              opacity: 'var(--nex-scanline)',
              background:
                'repeating-linear-gradient(180deg, rgba(0,0,0,.9) 0px, rgba(0,0,0,.9) 1px,' +
                'rgba(0,0,0,0) 1px, rgba(0,0,0,0) 3px)',
            }}
          />
            {/* Glass: a soft sheen raking across the top-left, and the darker
                edge where the panel meets the bezel. */}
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
