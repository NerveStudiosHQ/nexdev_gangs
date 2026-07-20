// Resolve the FiveM resource name so fetch() hits the right NUI callback host.
// Falls back to 'nexdev_gangs' when running in a plain browser (dev preview).
export const RESOURCE =
  typeof window.GetParentResourceName === 'function'
    ? window.GetParentResourceName()
    : 'nexdev_gangs'

export const isBrowser = typeof window.GetParentResourceName !== 'function'

// POST a callback to the Lua client. Returns parsed JSON (or {}).
export async function nui(name, data = {}) {
  if (isBrowser) return {} // no-op in dev preview
  try {
    const res = await fetch(`https://${RESOURCE}/${name}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data),
    })
    return await res.json().catch(() => ({}))
  } catch {
    return {}
  }
}
