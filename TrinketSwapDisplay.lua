local _, K = ...
local L = K.L
local S = K.TrinketSwap

local border = {bgFile = K.media.solid, edgeFile = K.media.solid, edgeSize = 1}
local pickerTimer = "trinket-swap-picker-close"
local columns, visibleRows, iconSize, gap, padding = 6, 2, 27, 3, 4

local function hideTooltip(owner)
    if owner and GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function addItemTooltip(id, name)
    local loaded = type(GameTooltip.SetItemByID) == "function"
        and pcall(GameTooltip.SetItemByID, GameTooltip, id)
    if not loaded or K.Number(GameTooltip:NumLines(), 0) == 0 then
        GameTooltip:ClearLines()
        GameTooltip:AddLine(name, 1, .82, 0)
    end
end

local function swapLabel(frame, point)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint(point, 0, point == "BOTTOM" and 2 or 0)
    label:SetText(L["换"])
    label:SetTextColor(1, 1, 1, 1)
    return label
end

local function sizeLabel(label, size)
    local ratio = K.locale == "enUS" and .28 or .50
    local fontSize = math.max(6, math.min(20, math.floor(size * ratio + .5)))
    label:SetFont(GameFontNormal:GetFont(), fontSize, "OUTLINE")
end

function S:ClosePicker()
    local picker = self.picker
    if not picker or not picker.owner then return end
    K:CancelAfter(pickerTimer)
    if picker.owner.pickerOutline then picker.owner.pickerOutline:Hide() end
    picker.owner = nil
    picker:Hide()
end

function S:CheckPickerHover()
    local picker = self.picker
    if not picker or not picker.owner then return end
    K:After(pickerTimer, .17, function()
        local owner = picker.owner
        if owner and not K.IsMouseOver(owner) and not K.IsMouseOver(picker) then self:ClosePicker() end
    end)
end

function S:CreatePicker()
    local picker = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    picker:SetFrameStrata("HIGH")
    picker:SetClampedToScreen(true)
    picker:SetBackdrop(border)
    picker:SetBackdropColor(0, 0, 0, .88)
    picker:SetBackdropBorderColor(.28, .16, .20, 1)
    picker:EnableMouse(true)
    picker:EnableMouseWheel(true)
    picker:Hide()
    picker.icons = {}
    self.picker = picker

    local function scroll(_, delta)
        local lastRow = math.max(0, math.ceil(#picker.entries / columns) - visibleRows)
        if delta == 0 then return end
        local row = K.Clamp(picker.row + (delta > 0 and -1 or 1), 0, lastRow)
        if row == picker.row then return end
        picker.row = row
        self:LayoutPicker()
    end
    picker:SetScript("OnMouseWheel", scroll)
    picker:SetScript("OnLeave", function() self:CheckPickerHover() end)

    for index = 1, columns * visibleRows do
        local button = CreateFrame("Button", nil, picker)
        button:SetSize(iconSize, iconSize)
        local x = padding + (index - 1) % columns * (iconSize + gap)
        local y = padding + math.floor((index - 1) / columns) * (iconSize + gap)
        button:SetPoint("TOPLEFT", x, -y)
        button:EnableMouse(true)
        button:EnableMouseWheel(true)
        button:RegisterForClicks("LeftButtonUp")
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetAllPoints()
        button.icon:SetTexCoord(.075, .925, .075, .925)
        for _,edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
            local highlight = button:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetColorTexture(1, 1, 1, 1)
            if edge == "TOP" or edge == "BOTTOM" then
                highlight:SetPoint(edge.."LEFT", button, edge.."LEFT")
                highlight:SetPoint(edge.."RIGHT", button, edge.."RIGHT")
                highlight:SetHeight(1)
            else
                highlight:SetPoint("TOP"..edge, button, "TOP"..edge)
                highlight:SetPoint("BOTTOM"..edge, button, "BOTTOM"..edge)
                highlight:SetWidth(1)
            end
        end

        button:SetScript("OnClick", function(icon)
            local owner = picker.owner
            if owner and icon.itemID and self:RequestItem(owner.slot, icon.itemID) then self:ClosePicker() end
        end)
        button:SetScript("OnMouseWheel", scroll)
        button:SetScript("OnLeave", function() self:CheckPickerHover() end)
        picker.icons[index] = button
    end
end

function S:LayoutPicker()
    local picker = self.picker
    local count = #picker.entries
    local rows, width = math.min(visibleRows, math.ceil(count / columns)), math.min(columns, count)
    picker:SetSize(2 * padding + width * (iconSize + gap) - gap, 2 * padding + rows * (iconSize + gap) - gap)
    for index, button in ipairs(picker.icons) do
        local entry = picker.entries[picker.row * columns + index]
        button.itemID = entry and entry.value
        if entry then button.icon:SetTexture(self:ItemTexture(entry.value)) end
        button:SetShown(entry ~= nil)
    end
end

function S:RefreshPicker()
    local picker = self.picker
    local owner = picker and picker.owner
    if not owner then return end
    if not owner:IsVisible() or not self.db.manual or (K.Movers and K.Movers.editing) then
        self:ClosePicker()
        return
    end
    local entries = self:ReplacementChoices(owner.slot)
    if #entries == 0 then self:ClosePicker(); return end
    picker.entries = entries
    picker.row = K.Clamp(picker.row, 0, math.max(0, math.ceil(#entries / columns) - visibleRows))
    self:LayoutPicker()
    local upward = self.db.pickerDirection == "UP"
    local above = UIParent:GetHeight() - (owner:GetTop() or 0)
    local below = owner:GetBottom() or 0
    local preferred, opposite = upward and above or below, upward and below or above
    if preferred < picker:GetHeight() + 2 and opposite > preferred then upward = not upward end

    picker:ClearAllPoints()
    if upward then
        picker:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 2)
    else
        picker:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    end
    if owner.pickerOutline then owner.pickerOutline:Show() end
    picker:Show()
end

function S:OpenPicker(owner)
    if not self.db or not self.db.manual or (K.Movers and K.Movers.editing) then return end
    if not self.picker then self:CreatePicker() end
    if self.picker.owner == owner then return end
    self:ClosePicker()
    self.picker.owner, self.picker.row = owner, 0
    self:RefreshPicker()
end

function S:LayoutMonitorBadge(button)
    local badge = button.swapBadge
    if not badge or InCombatLockdown() then return end
    local db = K.db.trinkets
    local mainSize = math.floor(K.Clamp(db.size, 16, 100) + .5)
    local size = math.max(16, math.floor(mainSize * K.Clamp(db.swapBadgeScale, 40, 100) / 100 + .5))
    if badge.layoutSize ~= size then
        badge:SetSize(size, size)
        sizeLabel(badge.label, size)
        badge.layoutSize = size
    end
end

function S:AttachMonitor(button)
    local badge = CreateFrame("Frame", nil, button, "BackdropTemplate")
    badge:SetBackdrop(border)
    badge:SetBackdropColor(0, 0, 0, 1)
    badge:SetBackdropBorderColor(1, 1, 1, 1)
    badge:SetFrameLevel(button:GetFrameLevel() + 15)
    badge:SetPoint("TOPLEFT", button, "TOPLEFT")
    badge:EnableMouse(false)
    badge.icon = badge:CreateTexture(nil, "ARTWORK")
    badge.icon:SetPoint("TOPLEFT", 1, -1)
    badge.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    badge.icon:SetTexCoord(.075, .925, .075, .925)
    badge.label = swapLabel(badge, "BOTTOM")
    badge:Hide()
    button.swapBadge = badge
    self:LayoutMonitorBadge(button)

    local outline = CreateFrame("Frame", nil, button, "BackdropTemplate")
    outline:SetAllPoints(button)
    outline:SetFrameLevel(button:GetFrameLevel() + 16)
    outline:SetBackdrop({edgeFile = K.media.solid, edgeSize = 1})
    outline:SetBackdropBorderColor(1, 1, 1, 1)
    outline:EnableMouse(false)
    outline:Hide()
    button.pickerOutline = outline

    button:HookScript("OnLeave", function() self:CheckPickerHover() end)
    button:HookScript("OnShow", function() self:RefreshDisplay() end)
    button:HookScript("OnHide", function(owner)
        hideTooltip(owner)
        if self.picker and self.picker.owner == owner then self:ClosePicker() end
        self:RefreshDisplay()
    end)
    button:HookScript("PostClick", function(owner, mouse, down)
        if mouse == "RightButton" and not down then self:Cancel(owner.slot) end
    end)
end

-- Give manual requests a visible destination when the monitor itself is hidden.
function S:CreateQueueDisplay()
    local frame = CreateFrame("Frame", "KzzRaidToolboxTrinketSwapQueue", UIParent)
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 22, -45)
    frame:SetSize(84, 36)
    frame:SetFrameStrata("HIGH")
    self.frame = frame
    for _, slot in ipairs(self.slots) do
        local button = CreateFrame("Button", nil, frame, "BackdropTemplate")
        button:SetSize(36, 36)
        button:SetBackdrop(border)
        button:SetBackdropColor(0, 0, 0, .8)
        button:SetBackdropBorderColor(1, 1, 1, 1)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetPoint("TOPLEFT", 2, -2)
        button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        button.icon:SetTexCoord(.075, .925, .075, .925)
        button.swapLabel = swapLabel(button, "CENTER")
        sizeLabel(button.swapLabel, 36)
        local number = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        number:SetPoint("BOTTOMRIGHT", -3, 3)
        number:SetText(slot - 12)
        button:RegisterForClicks("RightButtonUp")
        button:SetScript("OnClick", function() self:Cancel(slot) end)
        button:SetScript("OnEnter", function(owner)
            local request = self.pending[slot]
            if not request then return end
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            addItemTooltip(request.id, self:Label(request.id))
            if self.flight and self.flight.request == request then
                GameTooltip:AddLine(L["正在更换"], 1, .82, 0)
            else
                GameTooltip:AddLine(slot == 13 and L["等待换到饰品上槽"] or L["等待换到饰品下槽"], 1, .82, 0)
                GameTooltip:AddLine(L["右键取消排队"], .75, .75, .75)
            end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", hideTooltip)
        button:Hide()
        self.buttons[slot] = button
    end
end

function S:RefreshDisplay()
    local count = 0
    for _, slot in ipairs(self.slots) do
        local request, flight = self.pending[slot], self.flight
        local target = request and request.id or (flight and flight.slot == slot and flight.id)
            or self.automaticPending[slot]
        local monitor = K.Trinkets.buttons[slot]
        local badge = monitor and monitor.swapBadge
        local onMonitor = badge and monitor:IsVisible()
        if badge then
            self:LayoutMonitorBadge(monitor)
            if target and onMonitor then badge.icon:SetTexture(self:ItemTexture(target)) end
            badge:SetShown(target ~= nil and onMonitor == true)
        end

        if request and not onMonitor then
            if not self.frame then self:CreateQueueDisplay() end
            local button = self.buttons[slot]
            button:ClearAllPoints()
            button:SetPoint("LEFT", self.frame, "LEFT", count * 41, 0)
            button.icon:SetTexture(self:ItemTexture(request.id))
            button:Show()
            count = count + 1
        elseif self.frame then
            local button = self.buttons[slot]
            hideTooltip(button)
            button:Hide()
        end
    end
    if self.frame then self.frame:SetShown(count > 0) end
end
