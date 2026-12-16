local _, K = ...
local L = K.L
local S = {
    slots = {13, 14}, pending = {}, automaticPending = {}, worn = {}, equippedAt = {},
    cooldownEnds = {}, bagCooldownEnds = {}, failed = {}, buttons = {}, setItems = {{}, {}},
}
K.TrinketSwap = S

local defaultQueues = {[13] = {0, 0}, [14] = {0, 0}}
local defaults = {manual = true, automatic = false, followEquipmentSet = false, pickerDirection = "DOWN",
    queuesByTalent = {defaultQueues, defaultQueues}, hold = {}}
local timerKey, talentTimerKey = "trinket-swap", "trinket-swap-talent"
local container = C_Container
local item = C_Item
local placeholder = 134400

BINDING_HEADER_KZZRAIDTRINKETSWAP = L["KZZ 打本工具箱"]
BINDING_NAME_KZZRAIDTRINKETUPPER = L["鼠标指向换到饰品上槽"]
BINDING_NAME_KZZRAIDTRINKETLOWER = L["鼠标指向换到饰品下槽"]

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function ownedID(value)
    local id = K.Number(value, 0)
    return id > 0 and id == math.floor(id) and id or nil
end

local function talentGroup(value)
    local group = K.Number(value)
    if group == 1 or group == 2 then return group end
end

function S:RefreshTalent()
    local specs = C_SpecializationInfo
    local group = talentGroup(call(specs and specs.GetActiveSpecGroup)) or talentGroup(call(GetActiveTalentGroup))
    if group then
        local activeConfig = ownedID(call(C_ClassTalents and C_ClassTalents.GetActiveConfigID))
        local groupConfig = ownedID(call(specs and specs.GetCombatConfigIDForSpecGroup, group))
        -- Talent group and combat config can be updated by separate notifications.
        if (self.expectedTalent and group ~= self.expectedTalent)
            or (activeConfig and groupConfig and activeConfig ~= groupConfig) then
            group = nil
        else
            self.expectedTalent = nil
        end
    end
    if self.activeTalent ~= group then
        self.activeTalent = group
        self.talentReadyAt = GetTime() + .25
        wipe(self.failed)
        K:Signal("TRINKET_SWAP")
    end
    return group
end

function S:QueueTalentRefresh()
    self:RefreshTalent()
    self:Wake()
    K:After(talentTimerKey, .25, function()
        self:RefreshTalent()
        self:Wake()
    end)
end

local function trinketID(value)
    if not K.Plain(value) or (type(value) ~= "number" and type(value) ~= "string") then return end
    local id, _, _, equipLocation = call(item and item.GetItemInfoInstant or GetItemInfoInstant, value)
    if K.Plain(equipLocation) and equipLocation == "INVTYPE_TRINKET" then return ownedID(id) end
end

local function readEquipment(slot)
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    if ok and K.Plain(id) then return ownedID(id) or 0 end
end

local function wornID(slot)
    return ownedID(readEquipment(slot))
end

local function otherSlot(slot)
    return slot == 13 and 14 or 13
end

local function inCombat()
    return InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function boundSetItems(talent)
    local toolbox = KzzToolbox
    local switch = toolbox and toolbox.db and toolbox.TalentSwitch
    local equipment = C_EquipmentSet
    local slots = {}
    if not switch or not equipment then return slots end

    local name = call(switch.Binding, switch, talent)
    if not K.Plain(name) or type(name) ~= "string" or name == "" then return slots end
    local setID = K.Number(call(equipment.GetEquipmentSetID, name))
    if not setID or setID < 0 then return slots end
    local itemIDs = call(equipment.GetItemIDs, setID)
    if not K.Plain(itemIDs) or type(itemIDs) ~= "table" then return slots end

    local ignored = call(equipment.GetIgnoredSlots, setID)
    if not K.Plain(ignored) or type(ignored) ~= "table" then ignored = nil end
    local reserved = {}
    for _, slot in ipairs(S.slots) do
        local skip = ignored and ignored[slot]
        local id = K.Plain(skip) and not skip and ownedID(itemIDs[slot])
        if id and not reserved[id] then
            slots[slot], reserved[id] = id, true
        end
    end
    return slots
end

function S:PrimaryItem(talent, slot)
    local id = self.db.followEquipmentSet and self.setItems[talent][slot]
    if id then return id, true end
    return self.db.queuesByTalent[talent][slot][1], false
end

function S:ClearRepeatedChoices(talent)
    local queues = self.db.queuesByTalent[talent]
    local reserved, linked = {}, {}
    for _, slot in ipairs(self.slots) do
        local id, fromSet = self:PrimaryItem(talent, slot)
        if fromSet then reserved[id], linked[slot] = true, true end
    end

    -- Reserve the set-linked primaries, then keep regular primaries before backups.
    local changed = false
    for position = 1, 2 do
        for _, slot in ipairs(self.slots) do
            if position ~= 1 or not linked[slot] then
                local id = ownedID(queues[slot][position])
                if id and reserved[id] then
                    queues[slot][position] = 0
                    if talent == self.activeTalent then self.failed[slot] = nil end
                    changed = true
                elseif id then
                    reserved[id] = true
                end
            end
        end
    end
    return changed
end

function S:RefreshSetItems()
    if self.db.followEquipmentSet and inCombat() then return end
    local changed = false
    for talent = 1, 2 do
        local current = self.db.followEquipmentSet and boundSetItems(talent) or {}
        local old = self.setItems[talent]
        self.setItems[talent] = current
        for _, slot in ipairs(self.slots) do
            if current[slot] ~= old[slot] then
                if talent == self.activeTalent then self.failed[slot] = nil end
                changed = true
            end
        end
        if self:ClearRepeatedChoices(talent) then changed = true end
    end
    if changed then
        K:Signal("TRINKET_SWAP")
        self:Wake()
    end
end

local function refreshFollowedSets()
    if S.db.followEquipmentSet then S:RefreshSetItems() end
end

local function watchToolboxSets()
    local toolbox = KzzToolbox
    if not toolbox or type(toolbox.Subscribe) ~= "function" then return end
    toolbox:Subscribe("TALENT_SWITCH", S, refreshFollowedSets)
    toolbox:Subscribe("SETTINGS", S, refreshFollowedSets)
end

local function itemName(id)
    local name = call(item and item.GetItemNameByID, id)
    if K.Plain(name) and type(name) == "string" and name ~= "" then return name end
    return L["物品 "] .. id
end

local function bagID(bag, index)
    return ownedID(call(container and container.GetContainerItemID, bag, index))
end

function S:Bags()
    if self.bags then return self.bags end
    local bags = {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local count = K.Number(call(container and container.GetContainerNumSlots, bag), 0)
        for index = 1, count do
            local id = bagID(bag, index)
            if id and not bags[id] then bags[id] = {bag = bag, index = index} end
        end
    end
    self.bags = bags
    return bags
end

function S:ItemTexture(id)
    return K.Number(call(item and item.GetItemIconByID, id), placeholder)
end

function S:Label(id)
    if not ownedID(id) then return L["未选择"] end
    return ("|T%d:16:16:0:0|t  %s"):format(self:ItemTexture(id), itemName(id))
end

function S:ReservedItems(talent, slot, position)
    local queues = self.db.queuesByTalent[talent]
    local reserved = {}
    for _, other in ipairs(self.slots) do
        local primary = ownedID(self:PrimaryItem(talent, other))
        local backup = ownedID(queues[other][2])
        if primary and (other ~= slot or position ~= 1) then reserved[primary] = true end
        if backup and (other ~= slot or position ~= 2) then reserved[backup] = true end
    end
    return reserved
end

function S:Choices(talent, slot, position)
    local choices = self:OwnedTrinkets(self:ReservedItems(talent, slot, position))
    table.insert(choices, 1, {value = 0, label = L["未选择"]})
    return choices
end

function S:OwnedTrinkets(seen, first)
    local choices = {}
    local function add(id)
        if not trinketID(id) or seen[id] then return end
        seen[id] = true
        choices[#choices + 1] = {value = id, label = self:Label(id), name = itemName(id)}
    end
    for id in pairs(self:Bags()) do add(id) end
    for _, slot in ipairs(self.slots) do add(wornID(slot)) end
    table.sort(choices, function(a, b)
        if a.value == first then return b.value ~= first end
        if b.value == first then return false end
        if a.name == b.name then return a.value < b.value end
        return a.name < b.name
    end)
    return choices
end

function S:ReplacementChoices(slot)
    local current, talent = wornID(slot), self.activeTalent
    local seen = {}
    if current then seen[current] = true end
    local first = self.automaticPending[slot]
    if not first and talent then
        local primary = self:PrimaryItem(talent, slot)
        first = current == primary and self.db.queuesByTalent[talent][slot][2] or primary
    end
    return self:OwnedTrinkets(seen, first)
end

function S:SetChoice(talent, slot, position, id)
    local queues = self.db.queuesByTalent[talent]
    local queue = queues and queues[slot]
    if not queue or (position ~= 1 and position ~= 2) then return end
    local _, fromSet = self:PrimaryItem(talent, slot)
    if position == 1 and fromSet then return end
    if id ~= 0 then
        id = trinketID(id)
        if not id then return end
        if self:ReservedItems(talent, slot, position)[id] then id = 0 end
    end
    queue[position] = id
    if talent == self.activeTalent then self:Resume(slot)
    else K:Signal("TRINKET_SWAP") end
end

function S:IsHeld(slot)
    local held = self.db.hold[slot]
    return held and held == wornID(slot)
end

function S:Resume(slot)
    self.db.hold[slot], self.failed[slot] = nil, nil
    K:Signal("TRINKET_SWAP")
    self:Wake()
end

function S:HoveredItem()
    local foci = call(GetMouseFoci)
    local focus = K.Plain(foci) and type(foci) == "table" and foci[1]
    for _ = 1, 5 do
        if not K.Plain(focus) or not focus or call(focus.IsForbidden, focus) then break end
        for _, slot in ipairs(self.slots) do
            local monitor = K.Trinkets.buttons[slot]
            local equipment = _G[slot == 13 and "CharacterTrinket0Slot" or "CharacterTrinket1Slot"]
            if focus == monitor or focus == equipment then return wornID(slot), slot end
        end
        local bag = K.Number(focus.bagId or focus.bagID or call(focus.GetBagID, focus))
        local index = bag and K.Number(focus.slotId or focus.slotID or call(focus.GetID, focus))
        local id = index and bagID(bag, index)
        if id then return trinketID(id) end
        focus = call(focus.GetParent, focus)
    end
    if GameTooltip and not call(GameTooltip.IsForbidden, GameTooltip) and GameTooltip:IsShown() then
        local _, link = call(GameTooltip.GetItem, GameTooltip)
        return trinketID(link)
    end
end

function S:Cancel(slot)
    local request = self.pending[slot]
    if not request or (self.flight and self.flight.request == request) then return end
    self.pending[slot] = nil
    self:RefreshDisplay()
    self:Wake()
end

function S:RequestHovered(slot)
    if not self.db or not self.db.manual or (slot ~= 13 and slot ~= 14) then return end
    local id, sourceSlot = self:HoveredItem()
    if not id then
        K:Print(L["请把鼠标放在要更换的饰品上。"])
        return
    end
    return self:RequestItem(slot, id, sourceSlot)
end

function S:RequestItem(slot, id, sourceSlot)
    if not self.db or not self.db.manual or (slot ~= 13 and slot ~= 14) then return end
    id = trinketID(id)
    if not id then return end
    self.bags = nil
    if not self:Bags()[id] and wornID(13) ~= id and wornID(14) ~= id then
        K:Print(L["这件饰品需要在背包里或已装备。"])
        return
    end
    local other = otherSlot(slot)
    if self.pending[other] and self.pending[other].id == id then self.pending[other] = nil end
    self.pending[slot] = {id = id, sourceSlot = sourceSlot}
    self:RefreshDisplay()
    self:Wake()
    return true
end

function S:ObserveEquipment(now)
    local changed, complete = false, true
    for _, slot in ipairs(self.slots) do
        local id = readEquipment(slot)
        if id == nil then complete = false end
        local previous = self.worn[slot]
        if id ~= nil and id ~= previous then
            if previous ~= nil then
                self.equippedAt[slot] = now
                changed = true
            end
            self.worn[slot] = id
            if self.db.hold[slot] ~= id then self.db.hold[slot] = nil end
        end
    end
    if changed then
        self.bags = nil
        wipe(self.failed)
        K:Signal("TRINKET_SWAP")
    end
    return complete
end

local function secondsUntil(timestamp, now)
    return math.max(0, (timestamp or 0) - now)
end

function S:Cooldown(id, equippedSlot, now)
    local savedEnd = self.cooldownEnds[id]
    local saved = secondsUntil(savedEnd, now)
    if equippedSlot then
        local start, duration, remaining = K.Trinkets:ReadCooldown({slot = equippedSlot, itemID = id})
        if not remaining then return end
        local equippedAt = self.equippedAt[equippedSlot]
        -- The short cooldown applied when fitting a trinket must not trigger another swap.
        if remaining > 0 and equippedAt and duration <= 30.5 and math.abs(start - equippedAt) < 1.5 then
            return saved
        end
        return remaining
    end

    local bag = self:Bags()[id]
    if not bag then return end
    local start, duration = call(container and container.GetContainerItemCooldown, bag.bag, bag.index)
    start, duration = K.Number(start), K.Number(duration)
    if not start or not duration then
        start, duration = call(item and item.GetItemCooldown, id)
        start, duration = K.Number(start), K.Number(duration)
    end
    if not start or not duration then return saved > 0 and saved or nil end
    local remaining = start > 0 and duration > 1.5 and secondsUntil(start + duration, now) or 0
    if saved > 0 then
        -- Some clients only expose the cooldown while equipped. Once a bag
        -- reading has confirmed it, the next ready reading also detects resets.
        if remaining > 0 and remaining + .1 >= saved then
            self.bagCooldownEnds[id] = savedEnd
        elseif remaining == 0 and self.bagCooldownEnds[id] == savedEnd then
            self.cooldownEnds[id], self.bagCooldownEnds[id] = nil, nil
            return 0
        end
    end
    return math.max(remaining, saved)
end

function S:RememberCooldown(slot, now)
    local id = self.worn[slot]
    if not ownedID(id) then return end
    local seconds = self:Cooldown(id, slot, now)
    if seconds then self.cooldownEnds[id] = seconds > 0 and now + seconds or nil end
end

local function cursorItem()
    local kind, id, link = GetCursorInfo()
    if K.Plain(kind) and kind == "item" then return ownedID(id) or trinketID(link) end
end

local function equip(id, destination, sourceSlot, bag, pairedID)
    local equipByName = item and item.EquipItemByName or EquipItemByName
    if not sourceSlot and pairedID ~= id and equipByName then
        return pcall(equipByName, id, destination)
    end

    -- Use the specific source when moving an equipped trinket or an identical bag copy.
    local sent = false
    local ok = pcall(function()
        if sourceSlot then PickupInventoryItem(sourceSlot)
        else container.PickupContainerItem(bag.bag, bag.index) end
        if cursorItem() ~= id then return end
        PickupInventoryItem(destination)
        sent = true
    end)
    if CursorHasItem() then ClearCursor() end
    return ok and sent
end

function S:StartSwap(slot, id, request, now)
    local other = otherSlot(slot)
    local bag, sourceSlot = self:Bags()[id]
    if bag and bagID(bag.bag, bag.index) ~= id then
        self.bags = nil
        bag = self:Bags()[id]
    end
    if request and self.worn[other] == id and (request.sourceSlot == other or not bag) then sourceSlot = other end
    if not bag and not sourceSlot then return "missing" end
    local info = bag and not sourceSlot and call(container.GetContainerItemInfo, bag.bag, bag.index)
    local targetLocked = call(IsInventoryItemLocked, slot)
    local sourceLocked = sourceSlot and call(IsInventoryItemLocked, sourceSlot)
    if (K.Plain(targetLocked) and targetLocked == true) or (K.Plain(sourceLocked) and sourceLocked == true)
        or (K.Plain(info) and type(info) == "table" and K.Plain(info.isLocked) and info.isLocked == true) then
        return "locked"
    end

    self:RememberCooldown(slot, now)
    if sourceSlot then self:RememberCooldown(sourceSlot, now) end
    local flight = {slot = slot, id = id, request = request, sourceSlot = sourceSlot,
        deadline = now + 1.5, talent = self.activeTalent}
    self.flight = flight
    if not equip(id, slot, sourceSlot, bag, self.worn[other]) then
        self.flight = nil
        return "failed"
    end
    self:Wake(.14)
    return "started"
end

function S:FinishManual(slot, request, success, sourceSlot)
    if success then
        self.db.hold[slot] = request.id
        if sourceSlot and ownedID(self.worn[sourceSlot]) then self.db.hold[sourceSlot] = self.worn[sourceSlot] end
    end
    if self.pending[slot] == request then
        self.pending[slot] = nil
        if not success then K:Print(L["未能更换 "] .. itemName(request.id) .. L["，请检查饰品是否可装备。"]) end
    end
    self:RefreshDisplay()
    K:Signal("TRINKET_SWAP")
end

function S:AutomaticChoice(slot, primary, backup, now)
    if self:IsHeld(slot) then return end
    primary, backup = ownedID(primary), ownedID(backup)
    if not primary or not backup or primary == backup then return end

    local current = self.worn[slot]
    local first = self:Cooldown(primary, current == primary and slot or nil, now)
    local second = self:Cooldown(backup, current == backup and slot or nil, now)
    local due
    if first and first > 0 then due = first end
    if second and second > 0 then due = math.min(due or second, second) end

    local wanted
    if current == primary then
        if first and first > 0 and second == 0 then wanted = backup end
    elseif current == backup then
        if first == 0 or (second and second > 0) then wanted = primary end
    else
        wanted = first and first > 0 and second == 0 and backup or primary
    end
    if not wanted or self.failed[slot] == wanted or not self:Bags()[wanted] then return nil, due end
    return wanted, due
end

function S:HasWork()
    if self.flight or next(self.pending) then return true end
    if not self.db.automatic or not self.activeTalent then return false end
    local talent = self.activeTalent
    local queues = self.db.queuesByTalent[talent]
    for _, slot in ipairs(self.slots) do
        local primary, backup = ownedID(self:PrimaryItem(talent, slot)), ownedID(queues[slot][2])
        if primary and backup and primary ~= backup then return true end
    end
    return false
end

function S:Wake(delay)
    if not self.db then return end
    if not self:HasWork() then
        if next(self.automaticPending) then
            wipe(self.automaticPending)
            self:RefreshDisplay()
        end
        return
    end
    delay = delay or .05
    local due = GetTime() + delay
    if self.due and self.due <= due then return end
    self.due = due
    K:After(timerKey, delay, function()
        self.due = nil
        self:Process()
    end)
end

function S:ProcessManual(now, talent)
    local flight = self.flight
    if flight then
        local success = self.worn[flight.slot] == flight.id
        if not success and now < flight.deadline then self:Wake(.15); return end
        self.flight = nil
        if flight.request then
            if success or not flight.interrupted then
                self:FinishManual(flight.slot, flight.request, success, flight.sourceSlot)
            end
        elseif not success and not flight.interrupted and flight.talent == talent then
            self.failed[flight.slot] = flight.id
        end
        self.bags = nil
        self:Wake(.16)
        return
    end

    local cursor = GetCursorInfo()
    if not K.Plain(cursor) or cursor ~= nil or (SpellIsTargeting and SpellIsTargeting())
        or UnitIsDeadOrGhost("player") then return end

    for _, slot in ipairs(self.slots) do
        local request = self.pending[slot]
        if request then
            if self.worn[slot] == request.id then
                self:FinishManual(slot, request, true)
            else
                local result = self:StartSwap(slot, request.id, request, now)
                if result == "started" then return end
                if result == "locked" then
                    request.lockedUntil = request.lockedUntil or now + 4
                    if now < request.lockedUntil then self:Wake(.25)
                    else self:FinishManual(slot, request, false) end
                else
                    self:FinishManual(slot, request, false)
                end
            end
        end
    end
    return not next(self.pending)
end

function S:PlanAutomatic(talent, now)
    wipe(self.automaticPending)
    local due
    if self.db.automatic and talent then
        local queues = self.db.queuesByTalent[talent]
        for _, slot in ipairs(self.slots) do
            local wanted, wait = self:AutomaticChoice(slot, self:PrimaryItem(talent, slot), queues[slot][2], now)
            self.automaticPending[slot] = wanted
            if wait then due = math.min(due or wait, wait) end
        end
    end
    self:RefreshDisplay()
    if due then self:Wake(math.max(.12, due + .06)) end
end

function S:Process()
    local now = GetTime()
    local equipmentKnown = self:ObserveEquipment(now)
    local combat = inCombat()
    local talent = self.activeTalent
    if combat then
        if self.flight then self.flight.interrupted = true end
    else
        talent = self:RefreshTalent()
    end
    local canSwap = not combat and equipmentKnown and self:ProcessManual(now, talent)
    self:PlanAutomatic(equipmentKnown and talent, now)
    if not canSwap or not next(self.automaticPending) then return end
    if self.talentReadyAt and now < self.talentReadyAt then
        self:Wake(self.talentReadyAt - now)
        return
    end

    for _, slot in ipairs(self.slots) do
        local wanted = self.automaticPending[slot]
        if wanted then
            local result = self:StartSwap(slot, wanted, nil, now)
            if result == "started" then return end
            if result ~= "locked" then
                self.failed[slot] = wanted
                self.automaticPending[slot] = nil
            end
        end
    end
    self:RefreshDisplay()
end

function S:ReleaseOnUse(unit, spellID)
    if not K.Plain(unit) or unit ~= "player" or not ownedID(spellID) or not next(self.db.hold) then return end
    local talent = self:RefreshTalent()
    if not talent then return end
    local queues = self.db.queuesByTalent[talent]
    for _, slot in ipairs(self.slots) do
        local id, queue = self.db.hold[slot], queues[slot]
        if id and (id == self:PrimaryItem(talent, slot) or id == queue[2]) and id == wornID(slot) then
            local _, useSpell = call(item and item.GetItemSpell or GetItemSpell, id)
            if ownedID(useSpell) == spellID then self:Resume(slot) end
        end
    end
end

function S:Apply()
    self:RefreshTalent()
    if not self.db.manual then
        wipe(self.pending)
        self:ClosePicker()
    end
    if not self.db.automatic then wipe(self.automaticPending) end
    self:RefreshSetItems()
    self:RefreshDisplay()
    if self:HasWork() then self:Wake()
    else self.due = nil; K:CancelAfter(timerKey) end
    K:Signal("TRINKET_SWAP")
end

K:RegisterModule("TrinketSwap", function()
    KzzRaidToolboxTrinketSwapDB = type(KzzRaidToolboxTrinketSwapDB) == "table" and KzzRaidToolboxTrinketSwapDB or {}
    local db = KzzRaidToolboxTrinketSwapDB
    if type(db.queues) == "table" then
        if type(db.queuesByTalent) ~= "table" then db.queuesByTalent = {} end
        for group = 1, 2 do
            if db.queuesByTalent[group] == nil then db.queuesByTalent[group] = K.Copy(db.queues) end
        end
        db.queues = nil
    end
    S.db = K.Merge(db, defaults)
    S:RefreshTalent()
    watchToolboxSets()
    K:On("ADDON_LOADED", S, function(_, name)
        if name == "KzzToolbox" then
            watchToolboxSets()
            refreshFollowedSets()
        end
    end)
    K:On("EQUIPMENT_SETS_CHANGED", S, refreshFollowedSets)
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED"}) do
        K:On(event, S, function(name, slot)
            if name == "PLAYER_EQUIPMENT_CHANGED" and slot ~= 13 and slot ~= 14 then return end
            S.bags = nil
            S:ObserveEquipment(GetTime())
            S:RefreshPicker()
            if name == "PLAYER_ENTERING_WORLD" then
                S.expectedTalent = nil
                refreshFollowedSets()
                S:QueueTalentRefresh()
            else
                S:Wake()
            end
            K:Signal("TRINKET_SWAP")
        end)
    end
    for _, event in ipairs({"ACTIVE_TALENT_GROUP_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE",
        "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED"}) do
        K:On(event, S, function(name, value)
            if name == "PLAYER_SPECIALIZATION_CHANGED" and (not K.Plain(value) or (value and value ~= "player")) then return end
            if name == "ACTIVE_TALENT_GROUP_CHANGED" then S.expectedTalent = talentGroup(value) end
            S:QueueTalentRefresh()
        end)
    end
    for _, event in ipairs({"PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_COOLDOWN",
        "SPELL_UPDATE_COOLDOWN", "ITEM_LOCK_CHANGED", "CURSOR_CHANGED", "PLAYER_ALIVE", "PLAYER_UNGHOST"}) do
        K:On(event, S, function(name)
            if name == "PLAYER_REGEN_ENABLED" then
                S.bags = nil
                S:RefreshTalent()
                refreshFollowedSets()
            end
            S:Wake()
        end)
    end
    K:On("UNIT_SPELLCAST_SUCCEEDED", S, function(_, unit, _, spellID) S:ReleaseOnUse(unit, spellID) end)
    for _, event in ipairs({"UPDATE_BINDINGS", "GET_ITEM_INFO_RECEIVED"}) do
        K:On(event, S, function() K:Signal("TRINKET_SWAP") end)
    end
end, function() S:Apply() end)
