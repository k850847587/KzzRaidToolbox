-- Classic action-button artwork from Blizzard, as used by LibCustomGlow.
-- See Licenses/LibCustomGlow-1.0.txt.
local _, K = ...
local G = {}
K.ButtonGlow = G

local function sizeOverlay(frame, width, height)
    frame:SetSize(width, height)
    -- The sprites include transparent padding. Keep their bright edge aligned
    -- with the icon, and clip the artwork at the edge of the configured cell.
    frame.halo:SetSize(width * 1.4, height * 1.4)
    frame.texture:SetSize(width * 1.2, height * 1.2)
end

local function createOverlay(owner, level, native)
    local frame = CreateFrame("Frame", nil, owner)
    frame:SetPoint("CENTER", owner, "CENTER")
    frame:SetFrameLevel(owner:GetFrameLevel() + level)
    frame:SetClipsChildren(true)
    frame:EnableMouse(false)

    -- Put both padded sprites on an actual child of the clipping frame.
    local artwork = CreateFrame("Frame", nil, frame)
    artwork:SetAllPoints(frame)
    artwork:EnableMouse(false)
    local halo = artwork:CreateTexture(nil, "ARTWORK")
    halo:SetPoint("CENTER", frame, "CENTER")
    halo:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
    halo:SetTexCoord(.0078125, .5078125, .27734375, .52734375)
    frame.halo = halo

    local ants = artwork:CreateTexture(nil, "OVERLAY")
    ants:SetPoint("CENTER", frame, "CENTER")
    ants:SetTexture("Interface\\SpellActivationOverlay\\IconAlertAnts")
    frame.texture = ants

    -- An AuraContainer registers animation groups belonging to its aura.
    -- Plain buttons play the same loop on the decorative overlay.
    local group = (native and owner or frame):CreateAnimationGroup()
    group:SetLooping("REPEAT")
    local flip = group:CreateAnimation("FlipBook")
    assert(flip:SetTarget(ants), "Cannot bind classic action-button glow")
    flip:SetOrder(1)
    flip:SetDuration(.30)
    flip:SetFlipBookRows(5)
    flip:SetFlipBookColumns(5)
    flip:SetFlipBookFrames(22)
    flip:SetFlipBookFrameWidth(48)
    flip:SetFlipBookFrameHeight(48)
    return frame, group
end

function G:CreateNative(owner)
    local frame, group = createOverlay(owner, 2, true)
    local size = K.EdgeGlow.canvasSize
    sizeOverlay(frame, size, size)
    return frame, group
end

function G:Prepare(owner)
    local frame = owner.kzzButtonGlow
    if not frame then
        local group
        frame, group = createOverlay(owner, 8, false)
        frame:Hide()
        owner.kzzButtonGlow = frame
        frame.pulse = group
        owner:HookScript("OnHide", function() G:Stop(owner) end)
    end
    local width, height = owner:GetWidth(), owner:GetHeight()
    if frame.iconWidth ~= width or frame.iconHeight ~= height then
        sizeOverlay(frame, width, height)
        frame.iconWidth, frame.iconHeight = width, height
    end
    return frame
end

function G:Start(owner)
    local frame=self:Prepare(owner)
    if not frame.active then
        frame.active = true
        frame:Show()
        frame.pulse:Play()
    end
end

function G:Stop(owner)
    local frame = owner.kzzButtonGlow
    if frame and frame.active then
        frame.active = false
        frame.pulse:Stop()
        frame:Hide()
    end
end
