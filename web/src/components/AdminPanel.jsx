import { useEffect, useRef, useState } from 'react'
import { Icon, Card, PrimaryButton, OutlineButton, TextInput } from './controls.jsx'

const arr = (v) => (Array.isArray(v) ? v : [])

const rgb = (c) => `rgb(${c.r},${c.g},${c.b})`

const PRESETS = [
  { r: 224, g: 50, b: 50 },
  { r: 255, g: 133, b: 85 },
  { r: 240, g: 200, b: 80 },
  { r: 114, g: 204, b: 114 },
  { r: 0, g: 150, b: 150 },
  { r: 93, g: 182, b: 229 },
  { r: 171, g: 60, b: 230 },
  { r: 255, g: 105, b: 180 },
]

/* RGB selector: live swatch, preset row, and one gradient slider per channel. */
export function ColorPicker({ value, onChange }) {
  const track = (ch) => {
    const lo = { ...value, [ch]: 0 }
    const hi = { ...value, [ch]: 255 }
    return `linear-gradient(to right, ${rgb(lo)}, ${rgb(hi)})`
  }
  return (
    <div className="flex flex-col gap-2.5">
      <div className="flex items-center gap-2">
        <div
          className="h-9 w-9 rounded-[8px] border border-[#373a40] flex-shrink-0"
          style={{ background: rgb(value) }}
        />
        <div className="flex items-center gap-1.5 flex-wrap">
          {PRESETS.map((p, i) => (
            <div
              key={i}
              onClick={() => onChange({ ...p })}
              className="h-5 w-5 rounded-[5px] border border-black/40 cursor-pointer hover:scale-110 transition-transform"
              style={{ background: rgb(p) }}
            />
          ))}
        </div>
      </div>
      {['r', 'g', 'b'].map((ch) => (
        <div key={ch} className="flex items-center gap-2.5">
          <span className="w-3 text-[11px] font-semibold uppercase text-[#909296]">{ch}</span>
          <input
            type="range"
            min="0"
            max="255"
            value={value[ch]}
            onChange={(e) => onChange({ ...value, [ch]: Number(e.target.value) })}
            className="nex-slider flex-1"
            style={{ background: track(ch) }}
          />
          <span className="w-8 text-right text-[12px] tabular-nums text-[#c1c2c5]">{value[ch]}</span>
        </div>
      ))}
    </div>
  )
}

function useArm(ms = 3000) {
  const [armed, setArmed] = useState(null)
  const timer = useRef(null)
  useEffect(() => () => clearTimeout(timer.current), [])
  const arm = (key) => {
    setArmed(key)
    clearTimeout(timer.current)
    timer.current = setTimeout(() => setArmed(null), ms)
  }
  const clear = () => {
    clearTimeout(timer.current)
    setArmed(null)
  }
  return [armed, arm, clear]
}

export default function AdminPanel({ data, t, onClose, dispatch, onData }) {
  const players = arr(data.players)
  const gangs = arr(data.gangs)

  const [target, setTarget] = useState('')
  const [name, setName] = useState('')
  const [tag, setTag] = useState('')
  const [color, setColor] = useState({ ...PRESETS[0] })
  const [editing, setEditing] = useState(null) // gangId whose color is being edited
  const [editColor, setEditColor] = useState({ ...PRESETS[0] })

  const [busy, setBusy] = useState(null)
  const [error, setError] = useState(null)
  const [armed, arm, clearArm] = useArm()

  useEffect(() => {
    if (!error) return
    const id = setTimeout(() => setError(null), 4000)
    return () => clearTimeout(id)
  }, [error])

  const act = async (nuiName, payload) => {
    if (busy) return
    setError(null)
    clearArm()
    setBusy(nuiName)
    const res = await dispatch(nuiName, payload)
    setBusy(null)
    if (!res || res.ok === false) {
      setError(t(`errors.${res?.error || 'generic'}`))
      return false
    }
    if (res.adminData) onData(res.adminData)
    return true
  }

  const eligible = players.filter((p) => !p.inGang)
  const valid = target !== '' && name.trim().length >= 3 && tag.trim().length >= 2

  return (
    <div className="pointer-events-auto absolute inset-0 flex items-center justify-center p-6">
      <div className="nex-panel-in relative w-[560px] max-w-full flex flex-col overflow-hidden rounded-[12px] border border-[#2c2e33] bg-[#1a1b1e] text-[#c1c2c5] shadow-[0_20px_60px_rgba(0,0,0,0.65)]"
        style={{ height: 'min(620px, 90vh)' }}
      >
        {/* Header */}
        <div className="flex items-center justify-between h-[56px] px-4 border-b border-[#2c2e33] bg-[#141517] flex-shrink-0">
          <div className="flex items-center gap-2.5">
            <div className="flex h-8 w-8 items-center justify-center rounded-[8px] bg-[#25262b] border border-[#373a40] text-white">
              <Icon name="crown" className="w-[18px] h-[18px]" strokeWidth={1.75} />
            </div>
            <div className="flex flex-col leading-tight">
              <span className="text-[14px] font-semibold text-white">{t('admin.title')}</span>
              <span className="text-[11px] text-[#909296]">{t('admin.subtitle')}</span>
            </div>
          </div>
          <div
            onClick={onClose}
            className="flex h-8 w-8 items-center justify-center rounded-[8px] text-[#909296] cursor-pointer hover:bg-[#25262b] hover:text-white transition-colors"
          >
            <Icon name="close" className="w-4 h-4" />
          </div>
        </div>

        {/* Body */}
        <div className="flex-1 min-h-0 overflow-y-auto [scrollbar-gutter:stable] px-5 pt-5 pb-4 flex flex-col gap-4">
          {/* Create */}
          <Card className="p-4 flex flex-col gap-3">
            <span className="text-[13px] font-semibold text-white">{t('admin.create')}</span>
            <div className="flex flex-col gap-1.5">
              <span className="text-[12px] font-medium text-[#909296]">{t('admin.player')}</span>
              <select
                value={target}
                onChange={(e) => setTarget(e.target.value)}
                className="h-9 w-full rounded-[8px] border border-[#373a40] bg-[#25262b] px-2.5 text-[14px] text-white outline-none focus:border-[#909296]"
              >
                <option value="">{eligible.length === 0 ? t('admin.no_players') : '—'}</option>
                {players.map((p) => (
                  <option key={p.id} value={p.id} disabled={p.inGang}>
                    [{p.id}] {p.name}
                    {p.inGang ? ` — ${t('admin.player_in_gang')}` : ''}
                  </option>
                ))}
              </select>
            </div>
            <div className="flex gap-3">
              <div className="flex flex-col gap-1.5 flex-1">
                <span className="text-[12px] font-medium text-[#909296]">{t('admin.name_label')}</span>
                <TextInput value={name} onChange={setName} maxLength={24} placeholder={t('create.name_placeholder')} />
              </div>
              <div className="flex flex-col gap-1.5 w-28">
                <span className="text-[12px] font-medium text-[#909296]">{t('admin.tag_label')}</span>
                <TextInput value={tag} onChange={(v) => setTag(v.toUpperCase())} maxLength={5} placeholder={t('create.tag_placeholder')} />
              </div>
            </div>
            <div className="flex flex-col gap-1.5">
              <span className="text-[12px] font-medium text-[#909296]">{t('admin.color_label')}</span>
              <ColorPicker value={color} onChange={setColor} />
            </div>
            <div className="flex justify-end border-t border-[#373a40] pt-3">
              <PrimaryButton
                small
                disabled={!valid || busy !== null}
                onClick={async () => {
                  const ok = await act('adminCreate', { target: Number(target), name: name.trim(), tag: tag.trim(), color })
                  if (ok) {
                    setTarget('')
                    setName('')
                    setTag('')
                  }
                }}
              >
                {t('admin.submit')}
                <Icon name="plus" className="w-3.5 h-3.5" strokeWidth={2} />
              </PrimaryButton>
            </div>
          </Card>

          {/* Existing gangs */}
          <div className="flex flex-col gap-2">
            <span className="px-1 text-[11px] font-medium text-[#909296] uppercase tracking-wide">{t('admin.gangs')}</span>
            {gangs.length === 0 && <p className="px-1 text-[12px] text-[#909296]">{t('admin.no_gangs')}</p>}
            {gangs.map((g) => {
              const isEditing = editing === g.id
              const disbandKey = `disband:${g.id}`
              return (
                <Card key={g.id} className="p-3 flex flex-col gap-2.5">
                  <div className="flex items-center gap-3">
                    <div
                      className="h-6 w-6 rounded-[6px] border border-black/40 flex-shrink-0"
                      style={{ background: rgb(g.color || PRESETS[0]) }}
                    />
                    <div className="flex flex-col min-w-0 flex-1 leading-tight">
                      <span className="text-[14px] font-semibold text-white truncate">
                        {g.name} <span className="text-[#909296] font-medium">[{g.tag}]</span>
                      </span>
                      <span className="text-[12px] text-[#909296]">
                        {g.members} {t('admin.members')}
                      </span>
                    </div>
                    <OutlineButton
                      small
                      muted
                      disabled={busy !== null}
                      onClick={() => {
                        if (isEditing) {
                          setEditing(null)
                        } else {
                          setEditing(g.id)
                          setEditColor({ ...(g.color || PRESETS[0]) })
                        }
                      }}
                    >
                      {t('admin.recolor')}
                    </OutlineButton>
                    <OutlineButton
                      small
                      disabled={busy !== null}
                      onClick={() =>
                        armed === disbandKey ? act('adminDisband', { gangId: g.id }) : arm(disbandKey)
                      }
                    >
                      {armed === disbandKey ? t('admin.disband_confirm') : t('admin.disband')}
                    </OutlineButton>
                  </div>
                  {isEditing && (
                    <div className="flex flex-col gap-2.5 border-t border-[#373a40] pt-2.5">
                      <ColorPicker value={editColor} onChange={setEditColor} />
                      <div className="flex justify-end">
                        <PrimaryButton
                          small
                          disabled={busy !== null}
                          onClick={async () => {
                            const ok = await act('adminColor', { gangId: g.id, color: editColor })
                            if (ok) setEditing(null)
                          }}
                        >
                          {t('admin.save_color')}
                        </PrimaryButton>
                      </div>
                    </div>
                  )}
                </Card>
              )
            })}
          </div>
        </div>

        {/* Footer */}
        <div className="flex items-center justify-end gap-3 px-5 py-3 border-t border-[#2c2e33] flex-shrink-0 min-h-[44px]">
          {error && <span className="nex-fade-in text-[13px] font-medium text-white text-right">{error}</span>}
        </div>
      </div>
    </div>
  )
}
