-- Third-eye registration. Options appear on other players and on vehicle
-- trunks; every selection round-trips through the server, which re-validates
-- distance, permissions and occupancy.

local function selfFree()
    return not Interact.carrying and not Interact.heldBy and not Interact.trunkNetId
        and not Interact.ziptied and not Interact.bagged
end

local INVITE_ERRORS = {
    target_in_gang = 'They are already in a gang',
    gang_full      = 'Your gang is full',
    too_far        = 'Too far away',
    no_permission  = 'You cannot invite members',
}

local function invitePlayer(entity)
    local serverId = Interact.ServerId(entity)
    if not serverId then return end
    local res = Callback.Await('invitePlayer', { target = serverId })
    if res and res.ok then
        Bridge.Notify('Invite sent', 'success')
    else
        Bridge.Notify(INVITE_ERRORS[res and res.error] or 'Invite failed', 'error')
    end
end

CreateThread(function()
    if not Bridge.Target then
        print('^3[nexdev_gangs] No target resource (ox_target / qb-target) — player interactions disabled, /'
            .. Config.OpenCommand .. ' panel still works^0')
        return
    end

    local playerOptions = {
        {
            name = 'nexdev_gangs_invite',
            label = 'Invite to gang',
            icon = 'fa-solid fa-user-plus',
            canInteract = function(_)
                return GangSelf.inGang and GangSelf.perms.invite == true and selfFree()
            end,
            onSelect = invitePlayer,
        },
        {
            name = 'nexdev_gangs_release',
            label = 'Release',
            icon = 'fa-solid fa-hand',
            canInteract = function(entity)
                return Interact.carrying ~= nil and Interact.ServerId(entity) == Interact.carrying
            end,
            onSelect = function(_) Interact.Release() end,
        },
    }

    if Config.Interact.CarryEnabled then
        playerOptions[#playerOptions + 1] = {
            name = 'nexdev_gangs_carry',
            label = 'Carry',
            icon = 'fa-solid fa-people-carry-box',
            canInteract = function(entity)
                return selfFree() and Interact.CanBeVictim(entity)
            end,
            onSelect = function(entity) Interact.StartHold(entity, 'carry') end,
        }
    end

    if Config.Interact.EscortEnabled then
        playerOptions[#playerOptions + 1] = {
            name = 'nexdev_gangs_escort',
            label = 'Escort',
            icon = 'fa-solid fa-person-walking',
            canInteract = function(entity)
                return selfFree() and Interact.CanBeVictim(entity)
            end,
            onSelect = function(entity) Interact.StartHold(entity, 'escort') end,
        }
    end

    if Config.Interact.Ziptie.Enabled then
        playerOptions[#playerOptions + 1] = {
            name = 'nexdev_gangs_ziptie',
            label = 'Ziptie',
            icon = 'fa-solid fa-handcuffs',
            canInteract = function(entity)
                local sid = Interact.ServerId(entity)
                return sid ~= nil and selfFree()
                    and not Player(sid).state.nex_ziptied
                    and Interact.CanBeVictim(entity)
            end,
            onSelect = Interact.Ziptie,
        }
        playerOptions[#playerOptions + 1] = {
            name = 'nexdev_gangs_cut_ziptie',
            label = 'Cut zipties',
            icon = 'fa-solid fa-scissors',
            canInteract = function(entity)
                local sid = Interact.ServerId(entity)
                return sid ~= nil and selfFree() and Player(sid).state.nex_ziptied == true
            end,
            onSelect = Interact.CutZiptie,
        }
    end

    if Config.Interact.Bag.Enabled then
        playerOptions[#playerOptions + 1] = {
            name = 'nexdev_gangs_bag',
            label = 'Bag head',
            icon = 'fa-solid fa-sack-xmark',
            canInteract = function(entity)
                local sid = Interact.ServerId(entity)
                return sid ~= nil and selfFree()
                    and not Player(sid).state.nex_bagged
                    and Interact.CanBeVictim(entity)
            end,
            onSelect = Interact.BagHead,
        }
        playerOptions[#playerOptions + 1] = {
            name = 'nexdev_gangs_unbag',
            label = 'Remove bag',
            icon = 'fa-solid fa-eye',
            canInteract = function(entity)
                local sid = Interact.ServerId(entity)
                return sid ~= nil and selfFree() and Player(sid).state.nex_bagged == true
            end,
            onSelect = Interact.UnbagHead,
        }
    end

    if Config.Interact.TrunkEnabled then
        playerOptions[#playerOptions + 1] = {
            name = 'nexdev_gangs_trunk_put',
            label = 'Put in trunk',
            icon = 'fa-solid fa-truck-ramp-box',
            canInteract = function(entity)
                -- Either grab a restrained player directly, or stash the one
                -- currently on your shoulder.
                if Interact.carrying and Interact.ServerId(entity) == Interact.carrying then return true end
                return selfFree() and Interact.CanBeVictim(entity)
            end,
            onSelect = function(entity) Interact.PutInTrunk(entity, nil) end,
        }
    end

    Bridge.AddPlayerTargets(playerOptions)

    local vehicleOptions = {
        {
            name = 'nexdev_gangs_trunk_out',
            label = 'Pull player from trunk',
            icon = 'fa-solid fa-truck-ramp-box',
            distance = 3.0,
            canInteract = function(entity)
                return Entity(entity).state.trunkOccupant ~= nil
            end,
            onSelect = function(entity) Interact.FreeFromTrunk(entity) end,
        },
    }

    if Config.Interact.TrunkEnabled then
        vehicleOptions[#vehicleOptions + 1] = {
            name = 'nexdev_gangs_trunk_stash',
            label = 'Put carried player in trunk',
            icon = 'fa-solid fa-box-open',
            distance = 3.0,
            canInteract = function(entity)
                return Interact.carrying ~= nil
                    and not Entity(entity).state.trunkOccupant
                    and GetEntityBoneIndexByName(entity, 'boot') ~= -1
            end,
            onSelect = function(entity) Interact.PutInTrunk(nil, entity) end,
        }
    end

    Bridge.AddVehicleTargets(vehicleOptions)
end)
