local _, K = ...
local L = K.L
local P = {prefix = "PLPWR"}
K.PallyPowerSync = P

-- PallyPower's Forever class slots and blessing IDs are wire values, not spell IDs.
local classSlots = {WARRIOR=1, ROGUE=2, PRIEST=3, DRUID=4, PALADIN=5, HUNTER=6, MAGE=7, WARLOCK=8, SHAMAN=9}
local blessings = {wisdom=1, might=2, kings=3}
local requestJob = "team-buffs-pally-request"
local snapshotJob = "team-buffs-pally-snapshot"
local clearJob = "team-buffs-pally-clear"

local function plainText(value)
    return K.Plain(value) and type(value) == "string" and value ~= "" and value or nil
end

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and K.Plain(value) then return value end
end

local function nameKey(name)
    local character, realm = name:match("^([^-]+)%-(.+)$")
    if not realm then return name:lower() end
    return character:lower() .. "-" .. realm:gsub("%s+", ""):lower()
end

local function indexName(names, key, member)
    if names[key] == nil then names[key] = member
    elseif names[key] ~= member then names[key] = false end
end

local function indexMemberName(names, member, name, realm)
    if not name or name == UNKNOWNOBJECT then return end
    local character = name:match("^[^-]+")
    if not character then return end
    indexName(names, nameKey(character), member)
    local qualified = character == name and realm and character .. "-" .. realm or name
    indexName(names, nameKey(qualified), member)
end

local function instanceGroup()
    return LE_PARTY_CATEGORY_INSTANCE and call(IsInGroup, LE_PARTY_CATEGORY_INSTANCE) == true
        and call(IsInInstance) == true
end

function P:Pause()
    if not self.active then return end
    -- Keep confirmed assignments through combat. Discard an unfinished snapshot
    -- and request it again after the roster has been checked.
    self.paused, self.needsSync, self.clearing, self.pending = true, nil, nil, nil
    K:CancelAfter(requestJob)
    K:CancelAfter(snapshotJob)
    K:CancelAfter(clearJob)
end

function P:Reset()
    self:Pause()
    self.active, self.paused = nil, nil
    self.members, self.names, self.plans, self.free = nil, nil, nil, nil
end

function P:QueueRequest(retry)
    if not self.active or self.paused then return end
    self.needsSync = true
    local delay = math.max(.35, (self.nextRequest or 0) - GetTime())
    K:After(requestJob, delay, function()
        if not P.active or not P.needsSync or InCombatLockdown() or call(IsInGroup) ~= true then return end
        local api = C_ChatInfo
        if api.AreOutgoingAddonChatMessagesRestricted and call(api.AreOutgoingAddonChatMessagesRestricted) ~= false then return end
        local channel = instanceGroup() and "INSTANCE_CHAT" or call(IsInRaid) == true and "RAID" or "PARTY"
        P.nextRequest = GetTime() + 10
        -- Only request a snapshot. PallyPower's assignment commands are receive-only here.
        local result = call(api.SendAddonMessage, P.prefix, "REQ", channel)
        if result == 0 or result == true then
            P.needsSync = nil
        elseif result == 3 and not retry then
            -- The public addon-message API reports throttling as result 3.
            P:QueueRequest(true)
        end
    end)
end

function P:ApplyRoster(roster, complete, playerGUID, playerClass, paladinCount)
    local slot = classSlots[playerClass]
    if not complete then self:Pause();return end
    if not slot or paladinCount < 2 or not C_ChatInfo then self:Reset();return end
    if not self.registered then
        local api = C_ChatInfo
        local result = call(api.RegisterAddonMessagePrefix, self.prefix)
        self.registered = result == true or result == 0 or result == 1
            or call(api.IsAddonMessagePrefixRegistered, self.prefix) == true
        if not self.registered then return end
    end

    local changed = not self.active or self.paused
    self.paused = nil
    local previous = self.members or {}
    local names, members = {}, {}
    local realm = call(GetNormalizedRealmName) or call(GetRealmName)
    for _, member in ipairs(roster) do
        members[member.guid] = member
        indexMemberName(names, member, member.name, realm)
        local fullName = plainText(call(GetUnitName, member.unit, true))
        if fullName ~= member.name then indexMemberName(names, member, fullName, realm) end
        local old = previous[member.guid]
        if not old or (member.class == "PALADIN" and old.online ~= member.online) then
            changed = true
        end
    end
    self.active, self.members, self.names = true, members, names
    self.playerGUID, self.slot = playerGUID, slot
    self.plans, self.pending, self.free = self.plans or {}, self.pending or {}, self.free or {}
    for guid, member in pairs(previous) do
        local current = members[guid]
        if not current or (member.class == "PALADIN" and current.online ~= member.online) then
            self.plans[guid], self.pending[guid], self.free[guid] = nil, nil, nil
            changed = true
        end
    end
    if changed then self:QueueRequest() end
end

function P:CanAssign(sender, member, leader)
    return member and member.class == "PALADIN"
        and (sender.guid == member.guid or leader or self.free[member.guid])
end

function P:SetAssignment(guid, field, value, senderGUID)
    local plan = self.pending[guid] or self.plans[guid]
    if not plan then plan = {};self.plans[guid] = plan end
    if field == "personal" then
        plan.personalFrom = value and senderGUID or nil
        if plan.awaitingEnd then plan.personalSeen = true end
    end
    if plan[field] == value then return false end
    plan[field] = value
    return not self.pending[guid]
end

function P:ReadSelf(sender, data)
    local assignments = data:match("^[0-9a-fn]*@([0-9n]+)$")
    if not assignments or #assignments < self.slot then return false end
    local guid = sender.guid
    local previous = self.pending[guid] or self.plans[guid]
    -- Personal exceptions arrive in separate messages after the class snapshot.
    self.pending[guid] = {
        awaitingEnd = true,
        class = tonumber(assignments:sub(self.slot, self.slot)),
        personal = previous and previous.personal,
        personalFrom = previous and previous.personalFrom,
    }
    K:After(snapshotJob, .8, function()
        if not P.active or P.paused then return end
        for id, plan in pairs(P.pending) do P.plans[id] = plan end
        P.pending = {}
        K.TeamBuffs:Queue()
    end)
    return true
end

function P:ReadPersonal(sender, data, leader)
    local changed = false
    for entry in data:gmatch("[^@]+") do
        local caster, class, target, value = entry:match("^(%S+) (%d+) (%S+) (%-?%d+)$")
        if caster and tonumber(class) == self.slot then
            local player = self.names[nameKey(target:gsub("_", " "))]
            local member = self.names[nameKey(caster:gsub("_", " "))]
            if player and player.guid == self.playerGUID and self:CanAssign(sender, member, leader) then
                value = tonumber(value)
                if self:SetAssignment(member.guid, "personal", value ~= 0 and value or nil, sender.guid) then changed = true end
            end
        end
    end
    return changed
end

function P:ReadClass(sender, command, data, leader)
    local caster, value
    if command == "PASSIGN" then
        local assignments
        caster, assignments = data:match("^(.+)@([0-9n]+)$")
        if not assignments or #assignments < self.slot then return false end
        value = tonumber(assignments:sub(self.slot, self.slot)) or 0
    elseif command == "MASSIGN" then
        caster, value = data:match("^(.+) (%-?%d+)$")
    else
        local class
        caster, class, value = data:match("^(.+) (%d+) (%-?%d+)$")
        if tonumber(class) ~= self.slot then return false end
    end
    local member = caster and self.names[nameKey(caster)]
    return self:CanAssign(sender, member, leader) and self:SetAssignment(member.guid, "class", tonumber(value))
end

function P:ReadMessage(prefix, message, channel, senderName)
    if not self.active or self.paused or plainText(prefix) ~= self.prefix then return end
    message, channel, senderName = plainText(message), plainText(channel), plainText(senderName)
    if not message or not senderName or (channel ~= "PARTY" and channel ~= "RAID"
        and channel ~= "INSTANCE_CHAT" and channel ~= "WHISPER") then return end
    local sender = self.names[nameKey(senderName)]
    if not sender or call(UnitGUID, sender.unit) ~= sender.guid then return end

    local command, data = message:match("^(%u+)%s*(.*)$")
    if command == "SELF" and sender.class == "PALADIN" then return self:ReadSelf(sender, data) end
    if command == "FREEASSIGN" and sender.class == "PALADIN" then
        local allow = data:match("^(%u+)")
        if allow ~= "YES" and allow ~= "NO" then return end
        self.free[sender.guid] = allow == "YES"
        local plan = self.pending[sender.guid] or self.plans[sender.guid]
        if plan and plan.awaitingEnd then
            -- The sender ended its snapshot without an override for us. A
            -- separate assignment from another authorized player can still apply.
            plan.awaitingEnd = nil
            if not plan.personalSeen and plan.personalFrom == sender.guid then
                plan.personal, plan.personalFrom = nil, nil
            end
            self.plans[sender.guid], self.pending[sender.guid] = plan, nil
            return true
        end
        return
    end

    if command ~= "ASSIGN" and command ~= "PASSIGN" and command ~= "MASSIGN"
        and command ~= "NASSIGN" and command ~= "CLEAR" then return end
    local leader = not instanceGroup() and (call(UnitIsGroupLeader, sender.unit) == true
        or call(UnitIsGroupAssistant, sender.unit) == true)
    if command == "NASSIGN" then return self:ReadPersonal(sender, data, leader) end
    if command == "CLEAR" then
        if data ~= "" and data ~= "SKIP" then return end
        for guid in pairs(self.members) do
            if leader or (self.free[guid] and self.members[guid].class == "PALADIN") then
                self.plans[guid], self.pending[guid] = nil, nil
            end
        end
        -- Applying a preset sends CLEAR followed by the new class and personal rows.
        if leader then
            self.clearing = true
            K:After(clearJob, .7, function()
                P.clearing = nil
                K.TeamBuffs:Queue()
            end)
        end
        return true
    end
    return self:ReadClass(sender, command, data, leader)
end

function P:Provider(key, roster, observedGUID)
    if not self.active or self.paused then return end
    if self.clearing or next(self.pending) then return nil,L["PallyPower 正在同步分配，请稍候。"] end
    local wanted = blessings[key]
    if not wanted then return end
    local member, personal, duplicate, unavailable
    for _, candidate in ipairs(roster) do
        local plan = self.plans[candidate.guid]
        local assigned = plan and (plan.personal or plan.class)
        if assigned == wanted and (not candidate.online or not candidate.name) then
            unavailable = true
        elseif assigned == wanted then
            local isPersonal = plan.personal ~= nil
            if not member or (isPersonal and not personal) then
                member, personal, duplicate = candidate, isPersonal, false
            elseif personal == isPersonal then
                duplicate = true
            end
        end
    end
    if duplicate then return nil,L["PallyPower 分给了多个骑士，请核对分配。"],true end
    if member then return member end
    if unavailable then return nil,L["PallyPower 分配的骑士暂时无法联系。"] end
    -- Partial sync: don't ask a remembered caster who already has a different assignment.
    local plan = observedGUID and self.plans[observedGUID]
    local other = plan and (plan.personal or plan.class)
    if other and other > 0 and other ~= wanted then
        return nil,L["PallyPower 已为原施法者分配了其他祝福。"],true
    end
end
