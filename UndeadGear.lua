local _, K = ...
local L = K.L
local M = {items={}, waiting={}, requested={}}
K.UndeadGear = M

local refreshKey = "undead-gear-reminder"
local events = {"PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}

-- Verified gear whose combat effect is exclusively against undead.
local knownUndeadGear = {
    [13209]={name=L["黎明之印"],icon="Interface\\Icons\\inv_misc_armorkit_18",onlyUndead=true},
}

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function flag(value)
    if not K.Plain(value) then return end
    if type(value) == "boolean" then return value end
    if value == 1 then return true elseif value == 0 then return false end
end

local function text(value)
    if K.Plain(value) and type(value) == "string" and value ~= "" then return value end
end

local function readable(value)
    return K.Plain(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function positiveID(value)
    value = K.Number(value)
    if value and value > 0 then return value end
end

local function targetIsUndead()
    local name, creatureType = call(UnitCreatureType, "target")
    name = text(name)
    local lower = name and name:lower():match("^%s*(.-)%s*$")
    if lower == "亡灵" or lower == "亡靈" or lower == "不死族" or lower == "不死生物" or lower == "undead" then return true end
    local id = positiveID(creatureType)
    if id and id ~= 10 then return id == 6 end
    if not lower or lower == "" or lower == "未指定" or lower == "未分类" or lower == "未分類" or lower == "未知"
        or lower == "not specified" or lower == "unknown" then return end
    return false
end

local function targetIsHostile()
    local reaction = K.Number(call(UnitReaction, "target", "player"))
    if reaction and reaction >= 1 and reaction <= 8 then return reaction <= 3 end
    local enemy = flag(call(UnitIsEnemy, "player", "target"))
    if enemy ~= nil then return enemy end
    return flag(call(UnitCanAttack, "player", "target")) == true
end

local function targetLevelEligible()
    local level = K.Number(call(UnitLevel, "target")) or K.Number(call(UnitEffectiveLevel, "target"))
    return level == 63 or level == -1
end

function M:Mode()
    if not flag(call(UnitExists, "target")) or flag(call(UnitIsPlayer, "target"))
        or flag(call(UnitPlayerControlled, "target")) or not targetIsHostile() or not targetLevelEligible()
        or flag(call(UnitIsDeadOrGhost, "target")) or K.PlayerIsDead() then return end
    local undead, db = targetIsUndead(), K.db.undeadGear
    if undead == true and db.suggest then return "suggest" end
    if undead == false and db.warn then return "warn" end
end

local undeadTerms = {"亡灵", "亡靈", "不死族", "不死生物", "undead"}
local otherTypes = {"恶魔", "惡魔", "野兽", "野獸", "龙类", "龍類", "元素", "巨人", "人型", "人形",
    "机械", "機械", "畸变", "畸變", "demon", "beast", "dragonkin", "elemental", "giant",
    "humanoid", "mechanical", "aberration"}
local combatTerms = {"攻击强度", "攻擊強度", "伤害", "傷害", "法术强度", "法術強度", "法術能量",
    "爆击", "爆擊", "暴击", "命中", "护甲", "護甲", "格挡", "格擋", "attack power", "damage",
    "spell power", "critical strike", "hit rating", "hit chance", "armor", "block", "dodge", "parry"}
local relations = {"对", "對", "抗击", "抗擊", "战斗时", "戰鬥時", "作战时", "作戰時", "受到",
    "against ", "fighting ", "attack ", "attacking ", " to ", " vs ", " from ", " targets"}
local nonCombatTerms = {"经验", "經驗", "声望", "聲望", "experience", "reputation", "tracking", "追踪", "追蹤"}

local function contains(value, terms)
    for _,term in ipairs(terms) do
        if value:find(term, 1, true) then return true end
    end
    return false
end

local function effectLine(value, kind)
    local types = Enum and Enum.TooltipDataLineType
    if types and kind ~= nil and (kind == types.ItemSpellTriggerOnEquip
        or kind == types.ItemSpellTriggerOnUse or kind == types.ItemSpellTriggerOnProc) then return true end
    return value:match("^%s*装备%s*:") or value:match("^%s*裝備%s*:")
        or value:match("^%s*使用%s*:") or value:match("^%s*equip%s*:") or value:match("^%s*use%s*:")
        or value:match("^%s*chance on hit%s*:")
end

function M.Classify(lines)
    local undead, other = false, false
    for _,line in ipairs(lines) do
        if not readable(line) then return end
        local value = text(line.leftText)
        if not K.Plain(line.leftText) or not K.Plain(line.type) then return end
        if value then
            value = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("：", ":"):lower()
            if effectLine(value, line.type) then
                value = value:gsub("。", "\n"):gsub("；", "\n"):gsub("%.%s+", "\n"):gsub(";%s+", "\n")
                for clause in value:gmatch("[^\r\n]+") do
                    if contains(clause, combatTerms) and contains(clause, relations) and not contains(clause, nonCombatTerms) then
                        undead = undead or contains(clause, undeadTerms)
                        other = other or contains(clause, otherTypes)
                    end
                end
            end
        end
    end
    return undead, undead and not other
end

function M:ReadItem(id)
    local known = self.items[id]
    if known ~= nil then return known end

    local fixed = knownUndeadGear[id]
    local itemAPI = C_Item
    local dataID, _, _, location, icon = call(itemAPI and itemAPI.GetItemInfoInstant or GetItemInfoInstant, id)
    local onlyUndead = fixed and fixed.onlyUndead
    if not fixed then
        if not positiveID(dataID) or not K.Plain(location) or type(location) ~= "string" then return end
        if location == "" or location == "INVTYPE_NON_EQUIP_IGNORE" or location == "INVTYPE_BAG"
            or location == "INVTYPE_QUIVER" or location == "INVTYPE_REAGENTBAG" then
            self.items[id] = false
            return false
        end
        if flag(call(itemAPI and itemAPI.IsItemDataCachedByID, id)) == false then return end
        local data = call(C_TooltipInfo and C_TooltipInfo.GetItemByID, id)
        local lines = readable(data) and data.lines
        if not readable(lines) or #lines < 2 then return end
        local undead
        undead, onlyUndead = self.Classify(lines)
        if undead == nil then return end
        if not undead then
            self.items[id] = false
            return false
        end
    end
    local name, _, _, _, minLevel = call(itemAPI and itemAPI.GetItemInfo or GetItemInfo, id)
    local item = {name=text(name) or text(call(itemAPI and itemAPI.GetItemNameByID, id)) or (fixed and fixed.name) or (L["物品 "]..id),
        icon=positiveID(icon) or (fixed and fixed.icon) or 134400,
        minLevel=positiveID(minLevel), onlyUndead=onlyUndead}
    self.items[id] = item
    return item
end

local function equippedItems()
    local ids, seen = {}, {}
    for slot=1,19 do
        local id = positiveID(call(GetInventoryItemID, "player", slot))
        if id and not seen[id] then
            seen[id] = true
            ids[#ids+1] = id
        end
    end
    return ids, seen
end

function M:BagItems()
    if self.bags then return self.bags end
    local ids, seen = {}, {}
    for bag=0,NUM_BAG_SLOTS or 4 do
        local slots = K.Number(call(C_Container and C_Container.GetContainerNumSlots, bag), 0)
        for slot=1,slots do
            local id = positiveID(call(C_Container and C_Container.GetContainerItemID, bag, slot))
            if id and not seen[id] then
                seen[id] = true
                ids[#ids+1] = id
            end
        end
    end
    self.bags = ids
    return ids
end

function M:Create()
    if self.frame then return end
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:SetFrameStrata("HIGH")
    frame:SetPoint("TOP", UIParent, "TOP", 0, -186)
    frame:SetWidth(380)
    frame:SetClampedToScreen(true)
    frame:SetBackdrop({bgFile=K.media.solid, edgeFile=K.media.solid, edgeSize=1})
    frame:SetBackdropColor(.04, .045, .055, .97)
    frame:EnableMouse(true)
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then
            self.dismissed = true
            K:CancelAfter(refreshKey)
            self:Hide()
        end
    end)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 12, -10)
    frame.title:SetPoint("TOPRIGHT", -12, -10)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)
    frame.body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.body:SetPoint("TOPLEFT", 12, -36)
    frame.body:SetPoint("TOPRIGHT", -12, -36)
    frame.body:SetJustifyH("LEFT")
    frame.body:SetWordWrap(true)
    frame:Hide()
    self.frame = frame
end

function M:Show(mode, lines)
    self:Create()
    local frame = self.frame
    local target = text(call(UnitName, "target"))
    local suggest = mode == "suggest"
    local title = suggest and L["亡灵目标 · 可换装备"] or L["非亡灵目标 · 亡灵加成不生效"]
    frame.title:SetText(target and (title.." · "..target) or title)
    if suggest then
        frame.title:SetTextColor(.99, .81, .46)
        frame:SetBackdropBorderColor(.61, .45, .25, 1)
    else
        frame.title:SetTextColor(unpack(K.theme.accent))
        frame:SetBackdropBorderColor(unpack(K.theme.accent))
    end
    frame.body:SetText(table.concat(lines, "\n"))
    frame:SetHeight(46+math.max(#lines*20, frame.body:GetStringHeight()))
    frame:Show()
end

function M:Hide()
    self.waiting = {}
    if self.frame then self.frame:Hide() end
end

function M:Refresh()
    local mode = not self.dismissed and self:Mode()
    if not mode then self:Hide(); return end
    local equipped, worn = equippedItems()
    local suggest = mode == "suggest"
    local ids = suggest and self:BagItems() or equipped
    local level = positiveID(call(UnitLevel, "player"))
    local lines, seen = {}, {}
    self.waiting = {}
    local function add(id)
        if seen[id] or suggest and worn[id] then return end
        seen[id] = true
        local item = self:ReadItem(id)
        if item == nil then
            self.waiting[id] = true
            if not self.requested[id] then
                self.requested[id] = true
                call(C_Item and C_Item.RequestLoadItemDataByID, id)
            end
        elseif item and ((suggest and (not item.minLevel or not level or level >= item.minLevel))
            or (not suggest and item.onlyUndead)) then
            lines[#lines+1] = "|T"..item.icon..":17:17:0:0:64:64:5:59:5:59|t  "..item.name
        end
    end
    for _,id in ipairs(ids) do add(id) end
    if suggest then
        local itemCount = C_Item and C_Item.GetItemCount or GetItemCount
        for id in pairs(knownUndeadGear) do
            if not seen[id] and not worn[id] and positiveID(call(itemCount, id, false, false, false, false)) then
                add(id)
            end
        end
    end
    if #lines > 0 then self:Show(mode, lines)
    elseif self.frame then self.frame:Hide() end
end

function M:OnEvent(event, itemID)
    if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        self.dismissed = nil
        if event == "PLAYER_ENTERING_WORLD" then self.bags = nil; self.requested = {} end
        K:CancelAfter(refreshKey)
        self:Refresh()
        K:After(refreshKey, .15, function() self:Refresh() end)
        return
    end
    if event == "BAG_UPDATE_DELAYED" then self.bags = nil end
    if self.dismissed then return end
    if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        if not self.waiting[positiveID(itemID)] then return end
    end
    K:After(refreshKey, .05, function() self:Refresh() end)
end

function M:Apply()
    local db = K.db.undeadGear
    if not (db.suggest or db.warn) then
        if self.events then self.events:UnregisterAllEvents() end
        K:CancelAfter(refreshKey)
        self.dismissed, self.bags = nil, nil
        self:Hide()
        return
    end
    if not self.events then
        self.events = CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, ...) self:OnEvent(...) end)
    end
    for _,event in ipairs(events) do pcall(self.events.RegisterEvent, self.events, event) end
    pcall(self.events.RegisterUnitEvent, self.events, "UNIT_FLAGS", "target")
    pcall(self.events.RegisterUnitEvent, self.events, "UNIT_LEVEL", "target")
    pcall(self.events.RegisterUnitEvent, self.events, "UNIT_FACTION", "target")
    self:Refresh()
end

K:RegisterModule("UndeadGear", nil, function() M:Apply() end)
