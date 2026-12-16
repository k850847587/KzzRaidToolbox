local _,K=...
local A={}
local secondsFormatter
K.TrinketAuras=A
function A:EnsureLoaded()
    if self.loaded then return true end
    if C_AddOns and C_AddOns.LoadAddOn and not InCombatLockdown() then pcall(C_AddOns.LoadAddOn,"Blizzard_AuraContainer") end
    return true
end
local function bindDuration(aura)
    if not aura.SetDurationText then return end

    local time=aura:CreateFontString(nil,"OVERLAY","GameFontNormal")
    time:SetPoint("CENTER",aura,"CENTER")
    time:SetFont(GameFontNormal:GetFont(),18,"THICKOUTLINE")
    time:SetTextColor(1,.82,0)
    if not secondsFormatter and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
        and Enum and Enum.NumericRuleFormatRounding then
        secondsFormatter=C_StringUtil.CreateNumericRuleFormatter()
        secondsFormatter:SetBreakpoints({{threshold=0,format="%d",step=1,rounding=Enum.NumericRuleFormatRounding.Up}})
    end
    aura:SetDurationText(time,{textFormatter=secondsFormatter})
end

local function styleProc(aura,showDuration,replaceCooldown)
    if replaceCooldown then
        -- On the proc's native show/hide path, clear the grey icon and CD
        -- pixels in this cell. The color icon sits behind the buffer.
        local clear=aura:CreateTexture(nil,"BACKGROUND",nil,-8)
        clear:SetAllPoints(aura)
        clear:SetColorTexture(0,0,0,0)
        clear:SetBlendMode("DISABLE")
    end
    if showDuration then bindDuration(aura) end
    local _,pulse=K.ButtonGlow:CreateNative(aura)
    aura:AddAuraShownAnimation(pulse)
end

function A:Configure(button,rule,size,showDuration)
    if not rule then
        self:Stop(button)
        return true
    end
    self:EnsureLoaded()
    local canvasSize=K.EdgeGlow.canvasSize
    local scale=K.Clamp(size or K.db.trinkets.size,16,100)/canvasSize
    local filter=rule.unit=="target" and "HARMFUL|PLAYER" or (rule.playerOnly and "HELPFUL|PLAYER" or "HELPFUL")
    local signature=filter..":"..table.concat(rule.buffIDs,",")
    local container=button.auraContainer
    if container and button.auraSignature==signature then
        container:SetScale(scale)
        return true
    end

    local ids={}
    for _,spellID in ipairs(rule.buffIDs) do ids[spellID]=true end
    local candidateFilters={includeSpellIDs=ids}
    local ok,err=pcall(function()
        if not container then
            local parent=button.cooldownVisual or button
            container=CreateFrame("AuraContainer",nil,parent,"CustomAuraContainerTemplate")
            container:SetPoint("CENTER",button,"CENTER")
            container:EnableMouse(false)
            container:SetFrameLevel(parent:GetFrameLevel()+8)
            if container.SetAuraProcessingPolicy and CustomAuraContainerAuraProcessingPolicy then
                container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
            end
            button.auraContainer=container
        end
        container:SetEnabled(false)
        container:SetScale(scale)
        if button.auraSlotReady then
            container:SetAuraSlotFilterString("Proc",filter)
            container:SetAuraSlotCandidateFilters("Proc",candidateFilters)
        else
            container:AddAuraSlot("Proc",filter,{candidateFilters=candidateFilters,initializeFrame=function(aura)
                aura:SetSize(canvasSize,canvasSize)
                aura:SetPoint("CENTER",container,"CENTER")
                aura:EnableMouse(false)
                aura:SetFrameLevel(container:GetFrameLevel()+1)
                styleProc(aura,showDuration,button.cooldownVisual~=nil)
            end})
            button.auraSlotReady=true
        end
        container:SetUnit(rule.unit)
        container:SetEnabled(true)
        container:Show()
    end)
    if not ok then
        self:Stop(button)
        button.auraError=K.Text(err)
        return false
    end
    self.loaded=true
    button.auraSignature=signature
    button.auraUnit=rule.unit
    button.auraError=nil
    return true
end
-- A native group, unlike two single slots with the same filter, consumes a
-- given aura instance only once. Used when individual times are restricted.
function A:ConfigurePair(layer,rule,size,distance,growth)
    self:EnsureLoaded()
    local canvas=K.EdgeGlow.canvasSize
    local vertical=growth=="UP" or growth=="DOWN"
    local corner=growth=="LEFT" and "TOPRIGHT" or growth=="UP" and "BOTTOMLEFT" or "TOPLEFT"
    local ids={}
    for _,id in ipairs(rule.buffIDs) do ids[id]=true end
    local filter=rule.unit=="target" and "HARMFUL|PLAYER" or "HELPFUL"
    local layout={elementWidth=canvas,elementHeight=canvas,elementSpacing=distance*canvas/size-canvas}
    local c=layer.container
    if not c then
        c=CreateFrame("AuraContainer",nil,layer,"CustomAuraContainerTemplate")
        layer.container=c;c:EnableMouse(false);c:SetFrameLevel(layer:GetFrameLevel()+8)
    end
    c:SetEnabled(false);c:ClearAllPoints();c:SetPoint(corner,layer,corner);c:SetScale(size/canvas)
    c:SetFlowLayoutAxis(vertical and AnchorUtil.FlowLayoutAxis.Vertical or AnchorUtil.FlowLayoutAxis.Horizontal)
    c:SetFlowLayoutAnchorPoint(corner)
    c:SetFlowLayoutGrowthDirection(growth=="LEFT" and AnchorUtil.FlowDirection.Left or AnchorUtil.FlowDirection.Right,
        growth=="UP" and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down)
    c:SetFlowLayoutPadding(0,0,0,0)
    if not layer.ready then
        c:AddAuraGroup("Weapons",filter,{maxFrameCount=2,layout=layout,candidateFilters={includeSpellIDs=ids},
            sortMethod=AuraContainerSortMethod and AuraContainerSortMethod.AuraInstanceIDOnly,
            initializeFrame=function(aura)
                aura:SetSize(canvas,canvas);aura:EnableMouse(false)
                aura:SetFrameLevel(c:GetFrameLevel()+1)
                styleProc(aura,true,layer.replacesCooldown)
            end})
        layer.ready=true
    else
        c:SetAuraGroupFilterString("Weapons",filter)
        c:SetAuraGroupCandidateFilters("Weapons",{includeSpellIDs=ids})
        c:SetAuraGroupLayout("Weapons",layout)
    end
    c:SetUnit(rule.unit);c:SetEnabled(true);c:Show()
end
function A:RefreshTarget(button)
    if button.auraUnit=="target" then
        -- The unit token is unchanged when the player selects another target.
        button.auraContainer:UpdateAllAuras()
    end
end
function A:Stop(button)
    local container=button.auraContainer
    if container then
        pcall(container.SetEnabled,container,false)
        pcall(container.Hide,container)
    end
    button.auraSignature=nil
    button.auraUnit=nil
end
