local _, K = ...
local L = K.L
local Enhancement = { timers = {}, bigWigsBars = {}, bigWigsSerial = 0, hiddenBars = {}, hiddenNative = {}, previews = {} }
K.DBMEnhancement = Enhancement

K.defaults.dbmEnhancement = K.Merge(K.defaults.dbmEnhancement or {}, { enabled = true, hideDBM = true, autoRole = false })
K.defaults.dbmCountdown = K.Merge(K.defaults.dbmCountdown or {}, {
    enabled = true, locked = true, hideNative = true, hidePullNumbers = true, pullSeconds = 10, breakMinutes = 5,
    width = 260, height = 23, fontSize = 14,
    pullColor = { .92, .43, .22, 1 }, breakColor = { .24, .73, .61, 1 },
    point = "CENTER", relative = "CENTER", x = 0, y = 194,
})
K.defaults.dbmTimeline = K.Merge(K.defaults.dbmTimeline or {}, {
    enabled = true, locked = true, window = 10, length = 255, size = 38, fontSize = 18,
    nameSide = "LEFT", nameGap = 0,
    point = "TOPLEFT", relative = "CENTER", x = 318, y = 145,
})
K.defaults.dbmFullTimers = K.Merge(K.defaults.dbmFullTimers or {}, {
    enabled = true, locked = true, growth = "DOWN", fillElapsed = false, hideOnTimeline = false, showBorder = false,
    limit = 10, width = 258, height = 21, fontSize = 13, spacing = 3,
    aboveSeconds = 0, alwaysShowAbove = false,
    point = "TOP", relative = "CENTER", x = -426, y = 232,
})

local playerCountdown = Enum and Enum.StartTimerType and Enum.StartTimerType.PlayerCountdown or 2
local pullIcon, breakIcon, fallbackIcon = 132349, 136106, 134400
local fallbackColor = { .78, .49, .22, 1 }
local fullFillOpacity = .78
local fullBackground = { .036, .048, .068, .66 }
local fullBorder = { .27, .33, .40, .96 }
local fullPanel = {
    bgFile = K.media.solid, edgeFile = K.media.solid, edgeSize = 1,
}
local fullText = { .96, .953, .932, 1 }
local fullShadow = { .09, .10, .12, .93 }
local timelineNumberFont = [[Interface\AddOns\SharedMedia\fonts\yellowjacket\Rurutia.ttf]]
local views = {
    { key = "dbmCountdown", module = "DBMCountdown", title = L["开怪与休息倒计时"] },
    { key = "dbmTimeline", module = "DBMTimeline", title = L["DBM 竖向时间轴"] },
    { key = "dbmFullTimers", module = "DBMFullTimers", title = L["DBM 全程计时条"] },
}
local hookedBars, hookedNative = {}, {}

function Enhancement:TimelineSuppressed()
    local api = _G.RurutiaTimelineAPI
    if type(api) == "table" and type(api.IsTimerProviderReady) == "function" then
        local ok, ready = pcall(api.IsTimerProviderReady)
        if ok and K.Plain(ready) and type(ready) == "boolean" then return ready end
    end
    -- Older RTL versions may only expose their persisted switch.
    if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Rurutia_Timeline")) then
        return false
    end
    local settings = _G.RurutiaTimelineDB
    return type(settings) == "table" and settings.enabled ~= false
end

function Enhancement:BindRurutiaTimeline()
    local api = _G.RurutiaTimelineAPI
    if type(api) ~= "table" or self.rurutiaAPI == api or type(api.RegisterProviderCallback) ~= "function" then return end
    local ok = pcall(api.RegisterProviderCallback, self, function()
        if self.rurutiaActive ~= self:TimelineSuppressed() then self:Refresh(true) end
    end)
    if ok then self.rurutiaAPI = api end
end

local function readableString(value)
    return K.Plain(value) and type(value) == "string" and value ~= ""
end

local function texture(value)
    if K.Plain(value) and (type(value) == "number" or type(value) == "string") then return tonumber(value) or value end
    return fallbackIcon
end

local function formatTime(seconds, minutes)
    if minutes or seconds >= 60 then
        local whole = math.ceil(seconds)
        return ("%d:%02d"):format(math.floor(whole / 60), whole % 60)
    end
    if seconds < 10 then return ("%.1f"):format(seconds) end
    return tostring(math.ceil(seconds))
end

local function countdownRow(kind, remaining, total)
    local db = K.db.dbmCountdown
    local resting = kind == "break"
    return {
        title = resting and L["休息倒计时"] or L["开怪倒计时"],
        color = resting and db.breakColor or db.pullColor,
        icon = resting and breakIcon or pullIcon,
        remaining = remaining, total = total, isBreak = resting,
    }
end

local function timerColor(record)
    -- The source texture carries DBM's current tint, including its changes over time.
    local frame = record.bar.frame
    local name = frame and frame:GetName()
    local bar = readableString(name) and _G[name .. "Bar"]
    local fill = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
    if fill and fill.GetVertexColor then
        local red, green, blue = fill:GetVertexColor()
        local r, g, b = K.Number(red), K.Number(green), K.Number(blue)
        if r and g and b then return { r, g, b, 1 } end
    end

    local dbt = _G.DBT
    if dbt and dbt.GetColorForType then
        local red, green, blue = dbt:GetColorForType(record.colorType)
        local r, g, b = K.Number(red), K.Number(green), K.Number(blue)
        if r and g and b then return { r, g, b, 1 } end
    end
    return fallbackColor
end

-- Forever's Bars plugin publishes the running CandyBar after applying its style.
-- Read it directly so pause, resume, extensions and emphasis follow the source.
function Enhancement:ReadBigWigsTimers(timers)
    local countdown
    for bar, record in pairs(self.bigWigsBars) do
        if not bar.running then
            self.bigWigsBars[bar] = nil
        else
            local remaining, total = K.Number(bar:GetRemainingTime()), K.Number(bar.totalDuration)
            if remaining and total and total > 0 and remaining >= 0 then
                if record.kind then
                    if remaining > 0 then countdown = countdownRow(record.kind, remaining, total) end
                else
                    local color = fallbackColor
                    local fill = bar.candyBarBar
                    if fill and fill.GetStatusBarColor then
                        local r, g, b = fill:GetStatusBarColor()
                        if K.Number(r) and K.Number(g) and K.Number(b) then color = { r, g, b, 1 } end
                    end
                    timers[#timers + 1] = {
                        id = record.id, title = record.title, icon = record.icon, color = color,
                        remaining = remaining, earliest = remaining, total = total,
                        paused = bar.paused == true, source = bar,
                    }
                end
            end
        end
    end
    return countdown
end

function Enhancement:ReadDBMTimers(timers)
    local dbt = _G.DBT
    if not dbt or not dbt.GetBar then return end
    local rest
    for id, record in pairs(self.timers) do
        local bar = dbt:GetBar(id)
        if not bar or bar ~= record.bar or bar.dead or not K.Plain(bar.isSecret) or bar.isSecret then
            self.timers[id] = nil
        else
            local remaining, total = K.Number(bar.timer), K.Number(bar.totalTime)
            if remaining and total and total > 0 and (remaining > 0 or bar.keep) then
                remaining = math.max(0, remaining)
                local variance = dbt.Options and dbt.Options.VarianceEnabled2 and K.Number(bar.varianceDuration, 0) or 0
                local earliest = math.max(0, remaining - math.max(variance, 0))
                if record.kind == "break" then
                    if remaining > 0 then rest = countdownRow("break", remaining, total) end
                else
                    timers[#timers + 1] = {
                        id = id, title = record.title, icon = record.icon, color = timerColor(record),
                        total = total, remaining = remaining, earliest = earliest,
                        faded = K.Plain(bar.fade) and bar.fade == true,
                        paused = K.Plain(bar.paused) and bar.paused == true, source = bar.frame,
                    }
                end
            end
        end
    end
    return rest
end

function Enhancement:ReadTimers()
    local timers = {}
    local rest = self:ReadDBMTimers(timers)
    local bigWigsCountdown = self:ReadBigWigsTimers(timers)
    table.sort(timers, function(a, b)
        if a.earliest == b.earliest then return a.id < b.id end
        return a.earliest < b.earliest
    end)
    return timers, bigWigsCountdown or rest
end

local function plainTitle(title)
    return (title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", ""))
end

local function timelineTitle(row)
    if row.paused then return L["暂停"] end
    local title = plainTitle(row.title):match("^%s*(.-)%s*$")
    if title:find("|[TAH]") then return title end
    local characters = 0
    for position in title:gmatch("()[^\128-\191]") do
        characters = characters + 1
        if characters > 20 then return title:sub(1, position - 1) .. ".." end
    end
    return title
end

local function timelineTime(seconds)
    if seconds <= 0 then return "" end
    if seconds < 3 then return ("%.1f"):format(seconds) end
    return tostring(math.floor(seconds))
end

local function barsLayout(key, rows)
    local db = K.db[key]
    local full = key == "dbmFullTimers"
    local width, height = K.Clamp(db.width, 140, 550), K.Clamp(db.height, 16, 42)
    local size, gap = K.Clamp(db.fontSize, 10, 26), K.Clamp(db.spacing or 0, 0, 18)
    local growth = db.growth or "DOWN"
    local horizontal = growth == "LEFT" or growth == "RIGHT"
    local model = { items = {}, width = width, height = height }
    local limit = 1
    if full then
        local screenWidth, screenHeight = K.Movers:ScreenSize()
        local fit = horizontal and (screenWidth - 16 + gap) / (width + gap)
            or (screenHeight - 16 + gap) / (height + gap)
        limit = math.max(1, math.floor(math.min(K.Clamp(db.limit, 1, 16), fit)))
    end
    local count = math.min(#rows, limit)
    for i = 1, count do
        local row = rows[i]
        local position = growth == "LEFT" and count - i or i - 1
        local fraction = K.Clamp(row.remaining / row.total, 0, 1)
        model.items[i] = {
            x = horizontal and position * (width + gap) or 0,
            y = horizontal and 0 or position * (height + gap),
            width = width, height = height, barColor = row.color,
            fill = db.fillElapsed and 1 - fraction or fraction,
            icon = row.icon, text = full and plainTitle(row.title) or row.title, size = size,
            full = full, showBorder = full and db.showBorder == true, faded = row.faded, source = row.source,
            time = (row.paused and "Ⅱ " or "") .. formatTime(row.remaining, row.isBreak),
        }
    end
    if count > 1 then
        if horizontal then
            model.width = count * (width + gap) - gap
        else
            -- Keep the selected timers and arrange the actual filled lengths from top to bottom.
            table.sort(model.items, function(a, b)
                if a.fill == b.fill then return a.y < b.y end
                return a.fill < b.fill
            end)
            for i, item in ipairs(model.items) do
                item.y = (i - 1) * (height + gap)
            end
            model.height = count * (height + gap) - gap
        end
    end
    return model
end

local function timelineWaitingWindow()
    local db = K.db.dbmFullTimers
    return db.alwaysShowAbove and math.huge or K.Clamp(db.aboveSeconds, 0, 120)
end

local function timelineLayout(rows, selected)
    local db = K.db.dbmTimeline
    local travel, size = K.Clamp(db.length, 100, 450), K.Clamp(db.size, 18, 60)
    local window = K.Clamp(db.window, 2, 40)
    local fontSize = K.Clamp(db.fontSize, 10, 26)
    local nameSide = db.nameSide == "RIGHT" and "RIGHT" or "LEFT"
    local nameGap = K.Clamp(db.nameGap, 0, 40)
    local step = size + 2
    local model = { items = {}, width = size + 199, height = travel + size }
    local count = 0
    local limit = math.floor(travel / step) + 1
    for _, row in ipairs(rows) do
        if row.earliest > window or count == limit then break end
        count = count + 1
    end
    local distance, waitingCount = -step, 0
    local waitingWindow = timelineWaitingWindow()
    local waitingLimit = math.floor(K.Clamp(K.db.dbmFullTimers.limit, 1, 16))
    local waitingStep = math.max(size, fontSize) + 3
    local waitingY = -waitingStep - math.max(0, 15 - size / 2)
    for i, row in ipairs(rows) do
        local waiting = i > count
        local y
        if waiting then
            if waitingWindow == 0 or row.earliest > waitingWindow or waitingCount >= waitingLimit then break end
            -- Keep the next timer closest to the rail as the queue grows upward.
            y = waitingY - waitingCount * waitingStep
            waitingCount = waitingCount + 1
        else
            local ideal = math.min(travel * row.earliest / window, travel - (count - i) * step)
            distance = math.max(ideal, distance + step)
            y = travel - distance
            if selected and row.id then selected[row.id] = true end
        end
        model.items[#model.items + 1] = {
            x = 0, y = y, width = size, height = size, timeline = true, waiting = waiting,
            icon = row.icon, text = timelineTitle(row),
            time = waiting and row.earliest >= 60 and formatTime(row.earliest) or timelineTime(row.earliest),
            nameSide = nameSide, nameGap = nameGap,
            size = fontSize, timeSize = row.earliest <= 10 and fontSize - 1 or fontSize,
            urgent = not waiting and row.earliest < 6, faded = row.faded, source = row.source,
        }
    end
    if #model.items > 0 then
        table.insert(model.items, 1, {
            x = size / 2 - 1, y = size / 2 - 15, width = 2, height = travel + 15, rail = true,
        })
    end
    return model
end

local function layout(view, rows, selected)
    if view.key == "dbmTimeline" then return timelineLayout(rows, selected) end
    return barsLayout(view.key, rows)
end

local function samples(view, now, finish)
    if view.key == "dbmCountdown" then
        local previewLeft = finish and finish - now or 6.8
        local resting = previewLeft < 4
        return { countdownRow(resting and "break" or "pull", resting and 130 + previewLeft or previewLeft, resting and 300 or 10) }
    end
    local sweep = finish and math.max(0, finish - now) or 6.4
    local window = K.Clamp(K.db.dbmTimeline.window, 2, 40)
    local rows = {
        { title = L["烈焰吐息"], icon = 135826, color = { .85, .35, .23, 1 }, remaining = sweep * .3, total = 20 },
        { title = L["震荡波"], icon = 136025, color = { .29, .60, .91, 1 }, remaining = sweep * .72, total = 28 },
        { title = L["召唤援军"], icon = 132278, color = { .64, .46, .84, 1 }, remaining = sweep + 13, total = 38 },
    }
    for _, row in ipairs(rows) do row.earliest = row.remaining end
    if view.key == "dbmTimeline" then
        rows[1].earliest, rows[2].earliest = window * sweep / 8 * .34, window * (.45 + sweep / 16)
        local waitingWindow = timelineWaitingWindow()
        if waitingWindow > window then
            local previewElapsed = finish and 8 - sweep or 0
            rows[3].earliest = math.max(0, window + math.min(4, (waitingWindow - window) / 2) - previewElapsed)
        end
        table.sort(rows, function(a, b) return a.earliest < b.earliest end)
    end
    return rows
end

function Enhancement:Create()
    if views[1].frame then return end
    for _, view in ipairs(views) do
        local key = view.key
        local frame = CreateFrame("Frame", "KzzRaidToolbox" .. view.module, UIParent)
        frame:SetFrameStrata("MEDIUM")
        frame:EnableMouse(false)
        frame:Hide()
        view.frame, view.rows = frame, {}
        view.drag = K.Movers:Create(frame, view, function() return K.db[key] end,
            view.title, "KzzRaidToolbox" .. view.module .. "Mover", function() return K:CanConfigure() end)
        view.drag:Position()
    end
end

local function drawRail(row)
    local clear, shade = CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, .58)
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local left = side == "LEFT"
        local edge = left and "RIGHT" or "LEFT"
        local shadow = row:CreateTexture(nil, "BACKGROUND")
        shadow:SetTexture(K.media.solid)
        shadow:SetPoint("TOP" .. edge, row, "TOP")
        shadow:SetPoint("BOTTOM" .. edge, row, "BOTTOM")
        shadow:SetWidth(4)
        shadow:SetGradient("HORIZONTAL", left and clear or shade, left and shade or clear)
    end
    local line = row:CreateTexture(nil, "ARTWORK")
    line:SetAllPoints(row)
    line:SetColorTexture(1, 1, 1, 1)
    line:SetBlendMode("ADD")
end

local function startTimelineGlow(row)
    if row.waiting then return end
    row.glow:Show()
    row.glowAnimation:Play()
end

local function stopTimelineGlow(row)
    row.glowAnimation:Stop()
    row.glow:Hide()
end

local function makeRow(parent, item)
    local row = CreateFrame("Frame", nil, parent, item.full and "BackdropTemplate" or nil)
    row:SetFrameLevel(parent:GetFrameLevel() + (item.rail and 1 or 2))
    row:Hide()
    if item.rail then
        drawRail(row)
        return row
    end

    local content = row
    if item.timeline then
        row.glow, row.glowAnimation = K.EdgeGlow:CreateReady(row)
        row.glow:Hide()
        row:SetScript("OnShow", startTimelineGlow)
        row:SetScript("OnHide", stopTimelineGlow)
    else
        if item.full then
            row:SetBackdrop(fullPanel)
            row:SetBackdropColor(unpack(fullBackground))
            row.track = CreateFrame("Frame", nil, row)
            row.fill = row.track:CreateTexture(nil, "BACKGROUND")
            row.fill:SetTexture(K.media.solid)
            row.fill:SetBlendMode("BLEND")
            row.fill:SetPoint("TOPLEFT", row.track, "TOPLEFT")
            row.fill:SetPoint("BOTTOMLEFT", row.track, "BOTTOMLEFT")
        else
            row.track = CreateFrame("StatusBar", nil, row)
            row.track:SetMinMaxValues(0, 1)
            row.track:SetStatusBarTexture(K.media.solid)
            local background = row.track:CreateTexture(nil, "BACKGROUND")
            background:SetAllPoints(row.track)
            background:SetColorTexture(.015, .02, .03, .82)
        end
        content = row.track
    end

    row.icon = content:CreateTexture(nil, "ARTWORK")
    row.icon:SetTexCoord(.075, .925, .075, .925)
    row.name = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.time = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetWordWrap(false)
    row.time:SetWordWrap(false)

    if item.timeline then
        row.icon:SetAllPoints(row)
        row.name:SetTextColor(1, 1, 1, 1)
        row.time:SetPoint("CENTER", row.icon, "CENTER")
        row.time:SetJustifyH("CENTER")
        row.name:SetShadowOffset(0, 0)
        row.time:SetShadowOffset(0, 0)
    else
        row.name:SetJustifyH("LEFT")
        row.time:SetJustifyH("RIGHT")
        row.time:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        if item.full then
            for _, label in ipairs({ row.name, row.time }) do
                label:SetTextColor(unpack(fullText))
                label:SetShadowColor(unpack(fullShadow))
                label:SetShadowOffset(1, -1)
            end
        end
    end
    return row
end

local function applyRowFonts(row, item, font)
    if row.font == font and row.fontSize == item.size and row.timeSize == item.timeSize then return end
    row.font, row.fontSize, row.timeSize = font, item.size, item.timeSize
    if not item.timeline then
        row.name:SetFont(font, item.size, "OUTLINE")
        row.time:SetFont(font, item.size, "OUTLINE")
        return
    end

    local media = LibStub and LibStub("LibSharedMedia-3.0", true)
    local default = media and media:Fetch("font", "默认", true) or STANDARD_TEXT_FONT or font
    row.name:SetFont(default, item.size, "OUTLINE")
    local ok, accepted = pcall(row.time.SetFont, row.time, timelineNumberFont, item.timeSize, "OUTLINE")
    if not ok or accepted == false then
        local fallback = media and media:Fetch("font", "Rurutia", true) or default
        row.time:SetFont(fallback, item.timeSize, "OUTLINE")
    end
end

local function paintRows(parent, rows, model)
    local font = GameFontNormal:GetFont()
    for index, item in ipairs(model.items) do
        local row = rows[index]
        if not row then row = makeRow(parent, item); rows[index] = row end
        if row.x ~= item.x or row.y ~= item.y then
            row.x, row.y = item.x, item.y
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", parent, "TOPLEFT", item.x, -item.y)
        end
        local geometryChanged = row.width ~= item.width or row.height ~= item.height
        if geometryChanged then
            row.width, row.height = item.width, item.height
            row:SetSize(row.width, row.height)
            if row.glow then row.glow:SetScale(row.height / K.EdgeGlow.canvasSize) end
        end
        if not item.rail then
            if row.track then
                local inset = item.showBorder and fullPanel.edgeSize or 0
                local iconSize = item.height - 2 * inset
                local iconOffset = item.icon and inset + iconSize + 1 or inset
                if geometryChanged or row.fontSize ~= item.size or row.iconOffset ~= iconOffset or row.inset ~= inset then
                    row.iconOffset, row.inset = iconOffset, inset
                    if item.full then
                        row:SetBackdropBorderColor(fullBorder[1], fullBorder[2], fullBorder[3],
                            item.showBorder and fullBorder[4] or 0)
                    end
                    row.track:SetPoint("TOPLEFT", row, "TOPLEFT", iconOffset, -inset)
                    row.track:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -inset, inset)
                    row.icon:SetSize(iconSize, iconSize)
                    row.icon:SetPoint("LEFT", row, "LEFT", inset, 0)
                    local timeWidth = item.size * 4.3
                    row.name:SetPoint("LEFT", row, "LEFT", iconOffset + 4, 0)
                    row.name:SetWidth(math.max(10, item.width - iconOffset - timeWidth - 9))
                    row.time:SetWidth(timeWidth)
                end
                local color = item.barColor
                if row.fill then
                    local fillWidth = (item.width - iconOffset - inset) * item.fill
                    row.fill:SetWidth(math.max(.01, fillWidth))
                    row.fill:SetVertexColor(color[1], color[2], color[3], fullFillOpacity)
                    row.fill:SetShown(fillWidth > 0)
                else
                    row.track:SetStatusBarColor(unpack(color))
                    row.track:SetValue(item.fill)
                end
            else
                if row.nameSide ~= item.nameSide or row.nameGap ~= item.nameGap then
                    row.nameSide, row.nameGap = item.nameSide, item.nameGap
                    local right = item.nameSide == "RIGHT"
                    row.name:ClearAllPoints()
                    row.name:SetPoint(right and "LEFT" or "RIGHT", row.icon, item.nameSide,
                        right and item.nameGap or -item.nameGap, 0)
                end
                if row.waiting ~= item.waiting then
                    row.waiting = item.waiting
                    if row.waiting then stopTimelineGlow(row)
                    elseif row:IsShown() then startTimelineGlow(row) end
                end
                row.time:SetTextColor(1, item.urgent and 0 or 1, 0, 1)
            end
            applyRowFonts(row, item, font)
            row:SetAlpha(item.faded and .66 or 1)
            row.icon:SetTexture(item.icon)
            row.icon:SetShown(item.icon ~= nil)
            row.name:SetText(item.text)
            row.time:SetText(item.time)
        end
        row:Show()
    end
    for index = #model.items + 1, #rows do rows[index]:Hide() end
end

local function paintView(view, model, unlocked, reanchor)
    local frame = view.frame
    if view.width ~= model.width or view.height ~= model.height then
        view.width, view.height = model.width, model.height
        frame:SetSize(view.width, view.height)
    end
    if reanchor then view.drag:Position() end
    paintRows(frame, view.rows, model)
    frame:SetShown(#model.items > 0)
    view.drag:Update(unlocked)
end

local function canMask(frame)
    return frame and (not frame.IsProtected or not frame:IsProtected())
end

function Enhancement:RestoreSourceBar(frame)
    local state = self.hiddenBars[frame]
    if not state then return end
    self.hiddenBars[frame] = nil
    frame:SetAlpha(state.alpha)
    if frame.EnableMouse then frame:EnableMouse(state.mouse) end
end

function Enhancement:SyncSourceBars(wanted)
    for frame in pairs(self.hiddenBars) do
        if not wanted[frame] then self:RestoreSourceBar(frame) end
    end
    for frame in pairs(wanted) do
        if not self.hiddenBars[frame] and canMask(frame) then
            local state = { alpha = K.Number(frame:GetAlpha(), 1), mouse = frame.IsMouseEnabled and frame:IsMouseEnabled() or false }
            self.hiddenBars[frame] = state
            if not hookedBars[frame] then
                hooksecurefunc(frame, "SetAlpha", function(owner, alpha)
                    local masked = self.hiddenBars[owner]
                    if not masked or masked.changing or self:TimelineSuppressed() then return end
                    masked.alpha = K.Number(alpha, masked.alpha)
                    masked.changing = true
                    owner:SetAlpha(0)
                    masked.changing = false
                end)
                if frame.EnableMouse then
                    hooksecurefunc(frame, "EnableMouse", function(owner, enabled)
                        local masked = self.hiddenBars[owner]
                        if not masked or masked.changing or self:TimelineSuppressed() then return end
                        if K.Plain(enabled) then masked.mouse = enabled == true end
                        masked.changing = true
                        owner:EnableMouse(false)
                        masked.changing = false
                    end)
                end
                hookedBars[frame] = true
            end
            state.changing = true
            frame:SetAlpha(0)
            if frame.EnableMouse then frame:EnableMouse(false) end
            state.changing = false
        end
    end
end

function Enhancement:SyncNativeBar(party)
    local tracker = _G.TimerTracker
    local match
    if party and tracker and tracker.timerList then
        for _, timer in pairs(tracker.timerList) do
            local ending = K.Number(timer.endTime)
            if K.Plain(timer.type) and timer.type == playerCountdown and ending
                and math.abs(ending - party.finish) < 1.5 and canMask(timer.bar) then
                match = timer.bar
                self.hiddenNative[match] = timer
                if not hookedNative[match] then
                    match:HookScript("OnShow", function(frame)
                        local source = self.hiddenNative[frame]
                        if source and K.Plain(source.type) and source.type == playerCountdown then frame:Hide() end
                    end)
                    hookedNative[match] = true
                end
                if match:IsShown() then match:Hide() end
                break
            end
        end
    end
    for bar, timer in pairs(self.hiddenNative) do
        if bar ~= match then
            self.hiddenNative[bar] = nil
            if canMask(bar) and K.Plain(timer.barShowing) and timer.barShowing == true then bar:Show() end
        end
    end
end

function Enhancement:HideNativePullNumbers(timer, ...)
    local db = K.db.dbmCountdown
    local party = self.party
    if not (db.enabled and db.hidePullNumbers and K.db.dbmEnhancement.enabled and not K.Movers.editing
        and party and party.kind == "pull") then return end
    if not canMask(timer) or not K.Plain(timer.type) or timer.type ~= playerCountdown
        or not K.Plain(timer.anchorCenter) or not timer.anchorCenter then return end
    local ending = K.Number(timer.endTime)
    if not ending or math.abs(ending - party.finish) >= 1.5 or party.finish <= GetTime() then return end

    -- Use the native empty glyph coordinates. The next animation repaints its own digits.
    for index = 1, select("#", ...) do
        local digit = select(index, ...)
        if canMask(digit) then
            digit:SetTexCoord(0, 0, 0, 0)
            if canMask(digit.glow) then digit.glow:SetTexCoord(0, 0, 0, 0) end
        end
    end
end

function Enhancement:Refresh(reanchor)
    self:Create()
    local now = GetTime()
    local suppressedTimeline = self:TimelineSuppressed()
    local compatibilityChanged = self.rurutiaActive ~= suppressedTimeline
    self.rurutiaActive = suppressedTimeline
    local live = K.db.dbmEnhancement.enabled and not K.Movers.editing
    local enabledCountdown = live and K.db.dbmCountdown.enabled
    local enabledTimeline = live and K.db.dbmTimeline.enabled and not suppressedTimeline
    local enabledFull = live and K.db.dbmFullTimers.enabled
    if self.party and self.party.finish <= now then self.party = nil end
    local party = enabledCountdown and self.party or nil
    local timers, addonCountdown = self:ReadTimers()
    local countdown = party and countdownRow(party.kind, party.finish - now, party.total) or (enabledCountdown and addonCountdown)
    local selected = {}
    local timeline = layout(views[2], enabledTimeline and timers or {}, selected)
    local full = {}
    if enabledFull then
        for _, row in ipairs(timers) do
            if not K.db.dbmFullTimers.hideOnTimeline or not selected[row.id] then full[#full + 1] = row end
        end
    end
    local models = { layout(views[1], countdown and { countdown } or {}), timeline, layout(views[3], full) }
    local wanted = {}
    -- RTL controls native DBM and BigWigs bar visibility while its timeline is enabled.
    -- Sharing the alpha/mouse hooks would cause each addon to save the other's masked state.
    if live and K.db.dbmEnhancement.hideDBM and not suppressedTimeline then
        -- The full timer view keeps overflow in its ordered queue until a row is available.
        local covered = enabledFull and timers or timeline.items
        for _, timer in ipairs(covered) do
            if timer.source then wanted[timer.source] = true end
        end
    end
    for index, view in ipairs(views) do
        local db = K.db[view.key]
        local suppressed = view.key == "dbmTimeline" and suppressedTimeline
        local finish = self.previews[view.key]
        if finish and (finish <= now or suppressed) then self.previews[view.key] = nil; finish = nil end
        local unlocked = not suppressed and not db.locked and K:CanConfigure() and not K.Movers.editing
        local model = models[index]
        local previewing = not suppressed and not K.Movers.editing and (finish or unlocked)
        if #model.items == 0 and previewing then model = layout(view, samples(view, now, finish)) end
        local strata = previewing and "FULLSCREEN_DIALOG" or "MEDIUM"
        if view.strata ~= strata then
            view.strata = strata
            view.frame:SetFrameStrata(strata)
            view.drag.overlay:SetFrameStrata(previewing and "FULLSCREEN_DIALOG" or "HIGH")
        end
        paintView(view, model, unlocked, reanchor)
    end
    self:SyncSourceBars(wanted)
    self:SyncNativeBar(K.db.dbmCountdown.hideNative and party)
    local watchingTimers = (enabledTimeline or enabledFull or enabledCountdown) and (next(self.timers) or next(self.bigWigsBars))
    local updating = (enabledCountdown and self.party) or watchingTimers or next(self.previews)
    self.control:SetScript("OnUpdate", updating and self.update or nil)
    if compatibilityChanged then
        local editor = K.Movers.editing and K.Movers.entries.dbmTimeline
        if editor then
            editor.model = K.Movers:SampleModel(editor.def)
            K.Movers:UpdateEntry(editor)
        end
        K:Signal("SETTINGS")
    end
end

function Enhancement:ReadNative(remaining, duration, sender)
    remaining = K.Number(remaining)
    if not remaining then return end
    if remaining <= 0 then self.party = nil; self:Refresh(); return end
    local total = math.max(K.Number(duration, remaining), remaining)
    local now = GetTime()
    local kind = total >= 60 and "break" or "pull"
    local pending = self.pending
    if pending and pending.seconds == total and now - pending.start < 4
        and (not sender or sender == pending.sender) then
        kind = pending.kind
        self.pending = nil
    elseif self.party and self.party.total == total and math.abs(self.party.finish - now - remaining) < 1 then
        kind = self.party.kind
    end
    self.party = { finish = now + remaining, total = total, kind = kind }
    self:Refresh()
end

function Enhancement:StartCountdown(kind)
    if not C_PartyInfo or not C_PartyInfo.DoCountdown then
        K:Print(L["当前客户端无法发起原生组队倒计时。"])
        return
    end
    local db = K.db.dbmCountdown
    local seconds = 0
    if kind == "pull" then seconds = math.floor(K.Clamp(db.pullSeconds, 1, 60))
    elseif kind == "break" then seconds = math.floor(K.Clamp(db.breakMinutes, 1, 60)) * 60 end
    local guid = UnitGUID("player")
    self.pending = seconds > 0 and { kind = kind, seconds = seconds, sender = K.Plain(guid) and guid or nil, start = GetTime() } or nil
    local ok, result = pcall(C_PartyInfo.DoCountdown, seconds)
    if not ok or not K.Plain(result) or result == false then
        self.pending = nil
        K:Print(seconds == 0 and L["未能取消原生倒计时，请检查队伍权限。"] or L["未能发起原生倒计时，请检查队伍权限和战斗状态。"])
    end
end

local function autoRoleEnabled()
    local db = K.db and K.db.dbmEnhancement
    return db and db.enabled and db.autoRole
end

local function canSetRole()
    if type(UnitSetRole) ~= "function" or not IsInGroup() or InCombatLockdown() or (IsFalling and IsFalling()) then
        return false
    end
    if not IsPartyLFG or not IsPartyLFG() then return true end
    local _, _, difficulty = GetInstanceInfo()
    return K.Plain(difficulty) and (difficulty == 14 or difficulty == 15)
end

local function readTalentID(getter, ...)
    if type(getter) ~= "function" then return end
    local ok, value = pcall(getter, ...)
    local id = ok and K.Number(value, 0) or 0
    if id > 0 then return id end
end

function Enhancement:TryAutoRole()
    if not autoRoleEnabled() or InCombatLockdown() then return end
    local canAssign = canSetRole()
    if not self.roleTalentPending and (self.roleApplied or not canAssign) then return end

    local specs = C_SpecializationInfo
    local group = readTalentID(specs and specs.GetActiveSpecGroup) or readTalentID(GetActiveTalentGroup)
    local config = readTalentID(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    local groupConfig = group and readTalentID(specs and specs.GetCombatConfigIDForSpecGroup, group)
    -- Group and config notifications can arrive separately during a switch.
    if groupConfig and config and groupConfig ~= config then return end

    local stats = K.CharacterStats
    if not stats then return end
    stats:Refresh(true)
    local profile = stats:GetProfile()
    if not profile or not profile.class or not profile.autoMode then return end

    local tree = K.Number(profile.tree)
    local talent = self.roleTalent or {}
    if (group and talent.group and group ~= talent.group)
        or (config and talent.config and config ~= talent.config)
        or (tree and talent.tree and tree ~= talent.tree) then
        self.roleApplied = nil
    end
    talent.group, talent.config, talent.tree = group or talent.group, config or talent.config, tree or talent.tree
    self.roleTalent = talent
    self.roleTalentPending = nil
    if self.roleApplied or not canAssign then return end

    local role = profile.autoMode == "heal" and "HEALER" or "DAMAGER"
    self.roleApplied = true
    local current = UnitGroupRolesAssigned("player")
    if K.Plain(current) and current == role then return end
    local ok, result = pcall(UnitSetRole, "player", role)
    if not ok or (K.Plain(result) and result == false) then
        K:Print(L["游戏当前无法自动设置队伍职责，可手动选择。"])
    end
end

function Enhancement:QueueAutoRole(talentChanged)
    if not autoRoleEnabled() then
        self.roleApplied, self.roleTalent, self.roleTalentPending = nil, nil, nil
        K:CancelAfter("dbm-auto-role")
        return
    end
    if talentChanged then self.roleTalentPending = true end
    if not (self.roleWorldReady or (IsLoggedIn and IsLoggedIn())) or InCombatLockdown() then return end
    if not self.roleTalentPending and (self.roleApplied or not canSetRole()) then return end
    K:After("dbm-auto-role", .2, function() self:TryAutoRole() end)
end

function Enhancement:BindAutoRole(dbm)
    if not dbm or self.roleDBM == dbm or type(dbm.RoleCheck) ~= "function" then return end
    local check = dbm.RoleCheck
    self.roleDBM = dbm
    dbm.RoleCheck = function(owner, ...)
        local options = owner.Options
        if not autoRoleEnabled() or not options or not options.AutoSetRole then
            return check(owner, ...)
        end
        -- Preserve the saved DBM preference while blocking this automatic assignment.
        local old = options.AutoSetRole
        options.AutoSetRole = false
        local ok, result = pcall(check, owner, ...)
        options.AutoSetRole = old
        if not ok then error(result, 0) end
        return result
    end
end

function Enhancement:BindBigWigs()
    local loader = _G.BigWigsLoader
    if not loader or not loader.RegisterMessage then return end
    -- BigWigs_Plugins loads on demand. Release the frame before CandyBar recycles it.
    if not self.candyBound and _G.LibStub then
        local candy = LibStub("LibCandyBar-3.0", true)
        if candy and candy.RegisterCallback then
            candy.RegisterCallback(self, "LibCandyBar_Stop", function(_, bar)
                if not self.bigWigsBars[bar] then return end
                self.bigWigsBars[bar] = nil
                self:RestoreSourceBar(bar)
                self:Refresh()
            end)
            self.candyBound = true
        end
    end
    if self.bigWigsBound then return end
    self.bigWigsBound = true
    loader.RegisterMessage(self, "BigWigs_BarCreated", function(_, _, bar, module, _, title, duration, icon)
        if not bar or not bar.GetRemainingTime or not readableString(title) or not K.Number(duration) then return end
        local name = module and module.moduleName
        local kind = name == "Pull" and "pull" or name == "Break" and "break" or nil
        self.bigWigsSerial = self.bigWigsSerial + 1
        self.bigWigsBars[bar] = {
            id = "BigWigs:" .. self.bigWigsSerial, title = title, icon = texture(icon), kind = kind,
        }
        self:Refresh()
    end)
end

function Enhancement:BindDBM()
    local dbm, dbt = _G.DBM, _G.DBT
    self:BindAutoRole(dbm)
    if self.dbm or not dbm or not dbm.RegisterCallback or not dbt or not dbt.GetBar then return end
    self.dbm = dbm
    local function timerBegan(_, id, title, _, icon, kind, _, colorType, ...)
        if not readableString(id) or not K.Plain(kind) or kind == "pull" or kind == "pizzatimer" then return end
        if not readableString(title) and kind ~= "break" then return end
        local barID = id
        local bar = dbt:GetBar(barID)
        if kind == "extratimer" then
            local enabled = select(11, ...) -- IsBarEnabled follows the variance fields.
            if not K.Plain(enabled) or enabled == false then return end
            if not bar then
                -- DBM's queue and respawn callbacks can use a different ID from their DBT bar.
                barID = title
                bar = dbt:GetBar(barID)
            end
        end
        if not bar or bar.dummy or not K.Plain(bar.isSecret) or bar.isSecret then return end
        self.timers[barID] = {
            bar = bar, callbackID = id, title = title, icon = texture(icon),
            kind = kind, colorType = K.Number(colorType, 0),
        }
        self:Refresh()
    end
    dbm:RegisterCallback("DBM_TimerBegin", timerBegan)
    dbm:RegisterCallback("DBM_TimerStart", timerBegan)
    dbm:RegisterCallback("DBM_TimerStop", function(_, id)
        if not readableString(id) then return end
        if self.timers[id] then
            self.timers[id] = nil
            self:Refresh()
            return
        end
        for _, record in pairs(self.timers) do
            if record.callbackID == id then
                -- DBM removes the matching bar by name before emitting the shared stop ID.
                self:Refresh()
                return
            end
        end
    end)
    dbm:RegisterCallback("DBM_TimerUpdateName", function(_, id, title)
        if readableString(id) and self.timers[id] and readableString(title) then self.timers[id].title = title end
    end)
    dbm:RegisterCallback("DBM_TimerUpdateIcon", function(_, id, icon)
        if readableString(id) and self.timers[id] then self.timers[id].icon = texture(icon) end
    end)

    -- A queue may already be ready when the callback is installed.
    local options = dbm.Options
    if options and options.ShowQueuePop and not options.DontShowEventTimers and GetBattlefieldStatus then
        for slot = 1, 2 do
            local status, title = GetBattlefieldStatus(slot)
            if K.Plain(status) and status == "confirm" and readableString(title) and dbt:GetBar(title) then
                local faction = UnitFactionGroup("player")
                local icon = K.Plain(faction) and faction == "Alliance" and 132486 or 132485
                timerBegan(nil, "DBMBFSTimer", title, nil, icon, "extratimer")
            end
        end
    end
end

function Enhancement:Preview(key)
    if key == "dbmTimeline" and self:TimelineSuppressed() then return end
    self.previews[key] = GetTime() + 8
    self:Refresh()
end

function Enhancement:Init()
    local timeline = K.db.dbmTimeline
    if timeline.direction ~= nil then
        if timeline.size == 34 then timeline.size = K.defaults.dbmTimeline.size end
        if timeline.fontSize == 13 then timeline.fontSize = K.defaults.dbmTimeline.fontSize end
        timeline.direction = nil
    end
    self.control = CreateFrame("Frame")
    local elapsed = 0
    self.update = function(_, delta)
        elapsed = elapsed + delta
        if elapsed < .04 then return end
        elapsed = 0
        self:Refresh()
    end
    self:Create()
    self:BindRurutiaTimeline()
    self:BindDBM()
    self:BindBigWigs()
    if type(StartTimer_SetTexNumbers) == "function" then
        hooksecurefunc("StartTimer_SetTexNumbers", function(timer, ...)
            self:HideNativePullNumbers(timer, ...)
        end)
    end
    K:On("ADDON_LOADED", self, function(_, name)
        if name == "BigWigs" or name == "BigWigs_Plugins" then
            self:BindBigWigs()
        elseif name == "DBM-Core" then
            self:BindDBM()
        elseif name == "Rurutia_Timeline" then
            self:BindRurutiaTimeline()
            self:Refresh(true)
        end
    end)
    K:On("PLAYER_ENTERING_WORLD", self, function()
        self.roleWorldReady = true
        self:QueueAutoRole()
        self:BindRurutiaTimeline()
        self:Refresh()
    end)
    for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_STOPPED_MOVING" }) do
        K:On(event, self, function() self:QueueAutoRole() end)
    end
    for _, event in ipairs({ "ACTIVE_TALENT_GROUP_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED",
        "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
        K:On(event, self, function() self:QueueAutoRole(true) end)
    end
    K:On("PLAYER_SPECIALIZATION_CHANGED", self, function(_, unit)
        if K.Plain(unit) and (not unit or unit == "player") then self:QueueAutoRole(true) end
    end)
    K:On("START_PLAYER_COUNTDOWN", self, function(_, sender, remaining, duration)
        self:ReadNative(remaining, duration, K.Plain(sender) and sender or nil)
    end)
    K:On("START_TIMER", self, function(_, kind, remaining, duration)
        if K.Plain(kind) and kind == playerCountdown then self:ReadNative(remaining, duration) end
    end)
    K:On("CANCEL_PLAYER_COUNTDOWN", self, function()
        self.party, self.pending = nil, nil
        self:Refresh()
    end)
    K:On("STOP_TIMER_OF_TYPE", self, function(_, kind)
        if K.Plain(kind) and kind == playerCountdown then self.party = nil; self:Refresh() end
    end)
    K:On("PLAYER_REGEN_DISABLED", self, function() self:Refresh() end)
    K:On("PLAYER_REGEN_ENABLED", self, function()
        self:QueueAutoRole()
        self:Refresh()
    end)
    K:Subscribe("UI_EDITOR", self, function() self:Refresh() end)
end

for _, view in ipairs(views) do
    K[view.module] = view
    table.insert(K.Movers.definitions, { key = view.key, title = view.title, module = view.module, parent = "dbmEnhancement" })
    function view:Create() Enhancement:Create() end
    function view:EditorModel()
        if self.key == "dbmTimeline" and Enhancement:TimelineSuppressed() then return layout(self, {}) end
        return layout(self, samples(self, GetTime()))
    end
    function view:DrawEditor(entry, bounds)
        entry.samples = entry.samples or {}
        paintRows(entry.content, entry.samples, entry.model)
        local movers = K.Movers
        for index, item in ipairs(entry.model.items) do
            local x, y, width, height = item.x, item.y, item.width, item.height
            local margin = item.rail and 3 or 0
            movers:IncludePreviewRect(bounds, x - margin, y, width + 2 * margin, height)
            if not item.rail then
                local row = entry.samples[index]
                local nameW, nameH = movers:PreviewTextSize(row.name, item.text, item.size)
                local timeW, timeH = movers:PreviewTextSize(row.time, item.time, item.timeSize or item.size)
                if item.timeline then
                    local nameX = item.nameSide == "RIGHT" and x + width + item.nameGap or x - item.nameGap - nameW
                    movers:IncludePreviewRect(bounds, nameX, y + (height - nameH) / 2, nameW, nameH)
                    movers:IncludePreviewRect(bounds, x + (width - timeW) / 2, y + (height - timeH) / 2, timeW, timeH)
                else
                    local textHeight = math.max(nameH, timeH)
                    movers:IncludePreviewRect(bounds, x, y + (height - textHeight) / 2, width, textHeight)
                end
            end
        end
    end
    function view:ResetPosition()
        local db, defaults = K.db[self.key], K.defaults[self.key]
        db.point, db.relative, db.x, db.y = defaults.point, defaults.relative, defaults.x, defaults.y
        Enhancement:Refresh(true)
    end
end

K:RegisterModule("DBMEnhancement", function() Enhancement:Init() end, function()
    Enhancement:BindRurutiaTimeline()
    Enhancement:BindDBM()
    Enhancement:BindBigWigs()
    Enhancement:QueueAutoRole()
    Enhancement:Refresh(true)
end)
