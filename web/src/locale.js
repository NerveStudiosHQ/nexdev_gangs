// UI strings with English defaults. The game client may ship a localized
// subtree together with the open message; any key missing from a translation
// falls back to these values so the panel never renders an empty label.

export const UI_DEFAULTS = {
  title: 'Gang',
  no_gang_title: 'No gang',
  tabs: {
    overview: 'Overview',
    members: 'Members',
    settings: 'Settings',
    create: 'Create a gang',
    invites: 'Invites',
  },
  overview: {
    members: 'Members',
    online: 'Online now',
    your_rank: 'Your rank',
    founded: 'Founded',
    invite_hint: 'Invite players by targeting them with the third eye.',
  },
  members: {
    online: 'Online',
    offline: 'Offline',
    you: 'You',
    promote: 'Promote',
    demote: 'Demote',
    kick: 'Kick',
    kick_confirm: 'Confirm kick',
  },
  settings: {
    leave: 'Leave gang',
    leave_hint: 'You will need a new invite to come back.',
    leave_confirm: 'Confirm leave',
    boss_leave_hint: 'The boss cannot leave while members remain — disband instead.',
    disband: 'Disband gang',
    disband_hint: 'Removes every member permanently. This cannot be undone.',
    disband_confirm: 'Confirm disband',
  },
  create: {
    name_label: 'Gang name',
    name_placeholder: 'e.g. Vagos',
    tag_label: 'Tag',
    tag_placeholder: 'e.g. VGS',
    cost: 'Founding cost',
    free: 'Free',
    submit: 'Found gang',
    submitting: 'Founding…',
    disabled_hint: 'Founding new gangs is disabled on this server.',
  },
  invites: {
    empty_title: 'No pending invites',
    empty_hint: 'A gang member can invite you by targeting you with the third eye.',
    invited_by: 'Invited by',
    expires: 'expires in',
    accept: 'Accept',
    decline: 'Decline',
  },
  errors: {
    already_in_gang: 'You are already in a gang',
    creation_disabled: 'Founding new gangs is disabled',
    bad_name: 'Name or tag is invalid',
    name_taken: 'That name or tag is already taken',
    no_money: 'You cannot afford the founding cost',
    no_gang: 'You are not in a gang',
    no_permission: 'You do not have permission to do that',
    gang_full: 'The gang is full',
    invite_expired: 'That invite has expired',
    boss_cannot_leave: 'The boss cannot leave — disband or transfer first',
    too_far: 'Too far away',
    slow_down: 'Slow down…',
    bad_request: 'Something went wrong',
    generic: 'Something went wrong',
  },
}

function lookup(obj, path) {
  return path.split('.').reduce((node, key) => (node && typeof node === 'object' ? node[key] : undefined), obj)
}

/** Returns t(key): localized string, falling back to English, then the key. */
export function createT(overrides) {
  return (key) => {
    const o = overrides ? lookup(overrides, key) : undefined
    if (typeof o === 'string' && o !== '') return o
    const d = lookup(UI_DEFAULTS, key)
    return typeof d === 'string' ? d : key
  }
}
