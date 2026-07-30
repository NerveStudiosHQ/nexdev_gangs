export const RESOURCE =
  typeof window.GetParentResourceName === 'function'
    ? window.GetParentResourceName()
    : 'nexdev_gangs'

export const isBrowser = typeof window.GetParentResourceName !== 'function'

export async function nui(name, data = {}) {
  if (isBrowser) return {}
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
