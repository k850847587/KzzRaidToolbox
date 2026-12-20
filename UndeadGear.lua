local _, K = ...
local L = K.L
local M = {items={}, waiting={}, requested={}}
K.UndeadGear = M

local refreshKey = "undead-gear-reminder"
local retryKey = "undead-gear-target-retry"
local events = {"PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "ENCOUNTER_START", "ENCOUNTER_END", "ADDON_RESTRICTION_STATE_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}

-- Verified gear whose combat effect is exclusively against undead.
local knownUndeadGear = {
    [13209]={name=L["黎明之印"],icon="Interface\\Icons\\inv_misc_armorkit_18",onlyUndead=true},
    [19812]={name=L["黎明符文"],icon="Interface\\Icons\\inv_misc_rune_06",onlyUndead=true},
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

local function targetType()
    local name, creatureType = call(UnitCreatureType, "target")
    name = text(name)
    local lower = name and name:lower():match("^%s*(.-)%s*$")
    if lower == "亡灵" or lower == "亡靈" or lower == "不死族" or lower == "不死生物" or lower == "undead" then return "undead" end
    local id = positiveID(creatureType)
    if id then return id == 6 and "undead" or "other" end
    if lower and lower ~= "" and lower ~= "未知" and lower ~= "unknown" then return "other" end
    if not K.Plain(creatureType) then return "restricted", creatureType end
end

local function targetIsHostile()
    local enemy = flag(call(UnitIsEnemy, "player", "target"))
    if enemy == true then return true end
    local reaction = K.Number(call(UnitReaction, "target", "player"))
    if reaction and reaction >= 1 and reaction <= 8 then return reaction <= 3 end
    if enemy ~= nil then return enemy end
    return flag(call(UnitCanAttack, "player", "target")) == true
end

local function targetLevelEligible()
    local level = K.Number(call(UnitLevel, "target"))
    local effective = K.Number(call(UnitEffectiveLevel, "target"))
    if level == 63 or level == -1 or effective == 63 or effective == -1 then return true end
    if (not level or level == 0) and (not effective or effective == 0) then
        return text(call(UnitClassification, "target")) == "worldboss"
    end
    return false
end

function M:Mode()
    if not flag(call(UnitExists, "target")) or flag(call(UnitIsPlayer, "target"))
        or flag(call(UnitPlayerControlled, "target")) or not targetIsHostile() or not targetLevelEligible()
        or flag(call(UnitIsDeadOrGhost, "target")) or K.PlayerIsDead() then return end
    local kind, nativeType = targetType()
    local db = K.db.undeadGear
    if kind == "undead" and db.suggest then return "suggest" end
    if kind == "other" and db.warn then return "warn" end
    if kind == "restricted" and (db.suggest or db.warn) then return kind, nativeType end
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
    local isEquipped = C_Item and C_Item.IsEquippedItem or IsEquippedItem
    for id in pairs(knownUndeadGear) do
        if not seen[id] and flag(call(isEquipped, id)) then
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

local cardWidth = 380

local function createCard(parent)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetWidth(cardWidth)
    frame:SetBackdrop({bgFile=K.media.solid, edgeFile=K.media.solid, edgeSize=1})
    frame:SetBackdropColor(.04, .045, .055, .97)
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
    return frame
end

local function paintCard(frame, mode, lines, target)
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
    local height = 46+math.max(#lines*20, K.Number(frame.body:GetStringHeight(), 0))
    frame:SetHeight(height)
    return height
end

function M:Dismiss()
    self.dismissed = true
    K:CancelAfter(refreshKey)
    K:CancelAfter(retryKey)
    self:Hide()
end

function M:Create()
    if self.frame then return end
    local frame = createCard(UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetPoint("TOP", UIParent, "TOP", 0, -186)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then self:Dismiss() end
    end)
    self.frame = frame
end

function M:Show(mode, lines)
    if self.native then self.native.clip:Hide() end
    self:Create()
    paintCard(self.frame, mode, lines, text(call(UnitName, "target")))
    self.frame:Show()
end

-- The Forever client can protect a target's creature type during an encounter.
-- A native status bar selects the visible card without Lua reading the protected ID.
function M:CreateRestricted()
    local clip = CreateFrame("Frame", nil, UIParent)
    clip:SetFrameStrata("HIGH")
    clip:SetPoint("TOP", UIParent, "TOP", 0, -186)
    clip:SetClipsChildren(true)
    clip:EnableMouse(false)
    clip:Hide()

    local stride, lastType = cardWidth+4, 8
    clip:SetWidth(stride)
    local ruler = CreateFrame("StatusBar", nil, clip)
    ruler:SetPoint("TOPRIGHT", clip, "TOPRIGHT")
    ruler:SetSize(lastType*stride, 1)
    ruler:SetStatusBarTexture(K.media.solid)
    ruler:SetMinMaxValues(0, lastType)
    ruler:SetReverseFill(true)
    ruler:SetAlpha(0)
    ruler:EnableMouse(false)

    local cards = {}
    for id=1,lastType do
        cards[id] = createCard(clip)
        cards[id]:EnableMouse(false)
    end
    self.native = {clip=clip, ruler=ruler, fill=ruler:GetStatusBarTexture(), cards=cards, stride=stride}

    -- The viewport does not intercept clicks when the selected card is empty.
    pcall(clip.RegisterEvent, clip, "GLOBAL_MOUSE_UP")
    clip:SetScript("OnEvent", function(owner, _, button)
        if button == "LeftButton" and owner:IsShown() and K.IsMouseOver(owner) then self:Dismiss() end
    end)
end

function M:ShowRestricted(nativeType, suggestions, warnings)
    if self.frame then self.frame:Hide() end
    if #suggestions == 0 and #warnings == 0 then
        if self.native then self.native.clip:Hide() end
        return
    end
    if not self.native then self:CreateRestricted() end
    local native = self.native
    local target, height = text(call(UnitName, "target")), 0
    for id, card in ipairs(native.cards) do
        -- Undead is type 6. All supported types above 7 share the final card.
        local mode = id == 6 and "suggest" or "warn"
        local lines = mode == "suggest" and suggestions or warnings
        if #lines == 0 then card:Hide()
        else
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", native.clip, "TOPLEFT", 2, 0)
            height = math.max(height, paintCard(card, mode, lines, target))
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", native.fill, "TOPLEFT", (id-1)*native.stride+2, 0)
            card:Show()
        end
    end
    native.clip:SetHeight(height)
    local ok = pcall(native.ruler.SetValue, native.ruler, nativeType)
    native.clip:SetShown(ok)
end

function M:HideDisplays()
    if self.frame then self.frame:Hide() end
    if self.native then self.native.clip:Hide() end
end

function M:Hide()
    self.waiting = {}
    self:HideDisplays()
end

function M:GearLines(mode, equipped, worn)
    local suggest = mode == "suggest"
    local ids = suggest and self:BagItems() or equipped
    local level = positiveID(call(UnitLevel, "player"))
    local lines, seen = {}, {}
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
    return lines
end

function M:Refresh()
    local mode, nativeType
    if not self.dismissed then mode, nativeType = self:Mode() end
    if not mode then self:Hide(); return end
    local equipped, worn = equippedItems()
    self.waiting = {}
    if mode == "restricted" then
        local db = K.db.undeadGear
        local suggestions = db.suggest and self:GearLines("suggest", equipped, worn) or {}
        local warnings = db.warn and self:GearLines("warn", equipped, worn) or {}
        self:ShowRestricted(nativeType, suggestions, warnings)
        return
    end
    local lines = self:GearLines(mode, equipped, worn)
    if #lines > 0 then self:Show(mode, lines)
    else self:HideDisplays() end
end

function M:OnEvent(event, itemID)
    if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_EQUIPMENT_CHANGED" then
        self.dismissed = nil
        if event == "PLAYER_ENTERING_WORLD" then self.bags = nil; self.requested = {} end
        if event == "PLAYER_EQUIPMENT_CHANGED" then self.bags = nil end
        K:CancelAfter(refreshKey)
        self:Refresh()
        K:After(refreshKey, .15, function() self:Refresh() end)
        K:After(retryKey, .5, function() self:Refresh() end)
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
        K:CancelAfter(retryKey)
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
    pcall(self.events.RegisterUnitEvent, self.events, "UNIT_NAME_UPDATE", "target")
    pcall(self.events.RegisterUnitEvent, self.events, "UNIT_CLASSIFICATION_CHANGED", "target")
    self:Refresh()
end

K:RegisterModule("UndeadGear", nil, function() M:Apply() end)
