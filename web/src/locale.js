// UI strings with English defaults. The game client may ship a localized
// subtree together with the open message; any key missing from a translation
// falls back to these values so the panel never renders an empty label.

export const UI_DEFAULTS = {
  title: 'Gang',
  no_gang_title: 'No gang',
  tabs: {
    overview: 'Overview',
    members: 'Members',
    turfs: 'Turf Map',
    wars: 'Wars',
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
    disabled_hint: 'Gangs are founded by server staff — ask an admin.',
  },
  invites: {
    empty_title: 'No pending invites',
    empty_hint: 'A gang member can invite you by targeting you with the third eye.',
    invited_by: 'Invited by',
    expires: 'expires in',
    accept: 'Accept',
    decline: 'Decline',
  },
  turfs: {
    unclaimed: 'Unclaimed',
    held_by: 'Held by',
    your_turf: 'Your turf',
    claimed_turf: 'Claimed turf',
    heat: 'Control',
    standings: 'Influence',
    hint: 'Stand your crew inside a turf to build influence. Influence decays while nobody is around, and war kills inside a turf steal it.',
    select_hint: 'Select a turf on the map for details.',
    claim_name: 'New turf name',
    claim_submit: 'Claim this spot',
    claim_hint: 'Plants a turf centered on where you are standing right now.',
    claim_limit: 'Your gang already holds its maximum number of claimed turfs.',
    abandon: 'Abandon turf',
    abandon_confirm: 'Confirm abandon',
  },
  wars: {
    active: 'Active wars',
    incoming: 'Incoming proposals',
    outgoing: 'Outgoing proposals',
    declare: 'Declare war',
    declare_hint: 'The other gang must accept before the war starts.',
    no_wars: 'No wars — for now',
    no_wars_hint: 'Declare a war below, or wait for a rival to come knocking.',
    no_permission_hint: 'Your rank cannot declare or respond to wars.',
    proposed_by: 'Proposed by',
    expires: 'expires in',
    ends: 'ends in',
    until_surrender: 'until surrender',
    kills: 'Kills',
    accept: 'Accept',
    deny: 'Deny',
    cancel: 'Withdraw',
    cancel_confirm: 'Confirm withdraw',
    surrender: 'Surrender',
    surrender_confirm: 'Confirm surrender',
    declare_action: 'Declare',
    declare_confirm: 'Confirm',
    status_proposed: 'Proposal pending',
    status_active: 'At war',
    status_cooldown: 'Cooldown',
    no_rivals: 'No other gangs on the server yet.',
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
    war_exists: 'A war or proposal with that gang already exists',
    war_cooldown: 'Too soon — that feud needs time to cool off',
    war_gone: 'That war no longer exists',
    turf_disabled: 'Claiming turfs is disabled on this server',
    turf_limit: 'Your gang cannot claim any more turfs',
    turf_too_close: 'Too close to an existing turf',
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
