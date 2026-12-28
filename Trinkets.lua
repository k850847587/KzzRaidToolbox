local _,K=...
local L = K.L
local M={buttons={}}
K.Trinkets=M
local slots={13,14}
local procs=K.EnchantProcs
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d=pcall(fn,...);if ok then return a,b,c,d end
end
local function number(v)
    if K.Plain(v) and type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end
end
local function flag(v)
    if not K.Plain(v) then return nil end
    if type(v)=="boolean" then return v end
    if v==1 then return true elseif v==0 then return false end
end
local function itemID(slot)
    local id=number(call(GetInventoryItemID,"player",slot))
    return id and id>0 and id==math.floor(id) and id or nil
end
function M:Create()
    if self.frame then return end
    local frame=CreateFrame("Frame","KzzRaidToolboxTrinkets",UIParent)
    frame:SetFrameStrata("MEDIUM");frame:Hide();self.frame=frame
    if frame.SetFlattensRenderLayers and frame.SetIsFrameBuffer then
        local layer=CreateFrame("Frame",nil,frame)
        layer:SetAllPoints(frame)
        layer:SetFrameLevel(frame:GetFrameLevel()+4)
        layer:EnableMouse(false)
        layer:SetFlattensRenderLayers(true)
        layer:SetIsFrameBuffer(true)
        self.cooldownLayer=layer
    end
    self.drag=K.Movers:Create(frame,self,function() return K.db.trinkets end,
        L["饰品监控"],"KzzRaidToolboxTrinketsMover",function() return not InCombatLockdown() end)
end
function M:CreateCooldown(b)
    local owner=b
    if self.cooldownLayer then
        -- Only the grey icon, the cooldown and native proc art share this buffer.
        owner=CreateFrame("Frame",nil,self.cooldownLayer)
        owner:SetAllPoints(b);owner:EnableMouse(false)
        owner:SetShown(b:IsShown())
        b.cooldownVisual=owner
        b.cooldownTexture=owner:CreateTexture(nil,"ARTWORK")
        b.cooldownTexture:SetAllPoints(owner)
        b.cooldownTexture:SetTexCoord(.075,.925,.075,.925)
        b.cooldownTexture:SetDesaturated(true);b.cooldownTexture:Hide()
        b:HookScript("OnShow",function(button) owner:SetShown(button:GetAlpha()>0) end)
        b:HookScript("OnHide",function() owner:Hide() end)
    end
    b.cooldown=CreateFrame("Cooldown",nil,owner,"CooldownFrameTemplate")
    b.cooldown:SetAllPoints(owner);b.cooldown:SetHideCountdownNumbers(false)
    b.cooldown:SetDrawEdge(false);b.cooldown:SetDrawBling(false)
end
function M:SetIcon(b,icon)
    b.texture:SetTexture(icon)
    if b.cooldownTexture then b.cooldownTexture:SetTexture(icon) end
end
local function showCooldownArt(b,show)
    if b.cooldownTexture then b.cooldownTexture:SetShown(show)
    else b.texture:SetDesaturated(show) end
end
function M:Button(slot)
    if self.buttons[slot] then return self.buttons[slot] end
    local b=CreateFrame("Button",nil,self.frame,"SecureActionButtonTemplate");b.slot=slot;b:Hide()
    b:EnableMouse(true)
    b:RegisterForClicks("LeftButtonUp","LeftButtonDown","RightButtonUp")
    b:SetAttribute("type1","item")
    b:SetAttribute("item1",tostring(slot))
    b.texture=b:CreateTexture(nil,"ARTWORK");b.texture:SetAllPoints(b);b.texture:SetTexCoord(.075,.925,.075,.925)
    self:CreateCooldown(b)
    b.cooldown:SetScript("OnCooldownDone",function() if M.active then M:Queue() end end)
    b.readyGlow,b.readyPulse=K.EdgeGlow:CreateReady(b.cooldownVisual or b);b.readyGlow:Hide()
    b:HookScript("OnHide",function() M:SetReady(b,false) end)
    b:SetScript("OnEnter",function(owner)
        local swap=K.TrinketSwap
        if swap then swap:OpenPicker(owner) end
    end)
    self.buttons[slot]=b
    if K.TrinketSwap then K.TrinketSwap:AttachMonitor(b) end
    return b
end
function M:Stop(clearCooldowns)
    self.active=false;self.pending=false;self.queued=false;self.checkWeapons=false
    K:CancelAfter("trinkets-refresh");K:CancelAfter("trinkets-due")
    self:StopPreview()
    procs:Stop()
    local combat=InCombatLockdown()
    for _,b in pairs(self.buttons) do
        self:SetReady(b,false)
        if not combat then K.TrinketAuras:Stop(b) end
        if clearCooldowns then
            b.lastItemStart,b.lastItemDuration=nil,nil
            b.cooldown:SetCooldown(0,0)
        end
        b:Hide()
    end
    if self.drag then self.drag:Update(false) end
    if self.frame then self.frame:Hide() end
end
function M:Layout()
    local db=K.db.trinkets
    local size=math.floor(K.Clamp(db.size,16,100)+.5)
    local gap=K.Clamp(db.spacing,0,30)
    local growth=db.growth
    local horizontal=growth~="UP" and growth~="DOWN"
    local count=0
    local trackProcCooldowns=false
    for _,slot in ipairs(slots) do
        local b=self:Button(slot)
        local id=itemID(slot)
        local rule=id and K.TrinketRules:Get(id)
        local procRule=id and K.TrinketRules:CooldownRule(id)
        if b.itemID~=id or b.procRule~=procRule then b.procStart=nil end
        b.procRule=procRule
        if procRule then trackProcCooldowns=true end
        if b.itemID~=id then
            b.lastItemStart,b.lastItemDuration=nil,nil
            self:SetReady(b,false)
            self:PaintCooldown(b,0,0);b.cooldownUnknown=nil
        end
        b.itemID=id
        if id then
            local texture=call(GetInventoryItemTexture,"player",slot)
            self:SetIcon(b,K.Plain(texture) and texture or 134400)
            b:SetSize(size,size);b.readyGlow:SetScale(size/K.EdgeGlow.canvasSize)
            K.TrinketAuras:Configure(b,rule,size,true)
        else
            self:SetReady(b,false)
            K.TrinketAuras:Stop(b);b.cooldown:SetCooldown(0,0);b:Hide()
        end
    end
    if self.events then
        if trackProcCooldowns then self.events:RegisterUnitEvent("UNIT_AURA","player")
        else self.events:UnregisterEvent("UNIT_AURA") end
    end
    procs:Prepare(self.frame,size)
    for _,b in ipairs(procs:LayoutButtons(self.buttons)) do
        local distance=count*(size+gap)
        b.orderIndex=count
        b:ClearAllPoints()
        if growth=="LEFT" then b:SetPoint("RIGHT",self.frame,"RIGHT",-distance,0)
        elseif growth=="UP" then b:SetPoint("BOTTOM",self.frame,"BOTTOM",0,distance)
        elseif growth=="DOWN" then b:SetPoint("TOP",self.frame,"TOP",0,-distance)
        else b:SetPoint("LEFT",self.frame,"LEFT",distance,0) end
        b:Show();count=count+1
    end
    procs:AfterLayout(size,gap,growth)
    local extent=count>0 and count*size+math.max(0,count-1)*gap or size
    self.frame:SetSize(horizontal and extent or size,horizontal and size or extent)
    self.drag:Position();self.frame:SetShown(count>0)
    self.drag:Update(count>0 and not db.locked)
    if K.TrinketSwap then K.TrinketSwap:RefreshDisplay() end
end
function M:SetReady(b,ready)
    ready=ready==true
    if b.ready==ready then
        if ready and not b.readyPulse:IsPlaying() then
            b.readyGlow:Show();b.readyPulse:Play()
        end
        return
    end
    b.ready=ready
    if ready then b.readyGlow:Show();b.readyPulse:Play()
    else b.readyPulse:Stop();b.readyGlow:Hide() end
end
function M:IsUsable(b)
    local _,spellID=call(C_Item and C_Item.GetItemSpell or GetItemSpell,b.itemID)
    if not number(spellID) or spellID<=0 then return false end
    local usable,noMana=call(C_Item and C_Item.IsUsableItem or IsUsableItem,b.itemID)
    return flag(usable)==true and flag(noMana)==false
end
local function cooldownNumbers(fn,...)
    local start,duration,enabled=call(fn,...)
    start,duration,enabled=number(start),number(duration),flag(enabled)
    if start and duration and start>=0 and duration>=0 and (enabled~=nil or (start>0 and duration>0)) then
        return start,duration,enabled
    end
end

local function spellCooldown(spellID)
    local info=call(C_Spell and C_Spell.GetSpellCooldown,spellID)
    if K.Plain(info) and type(info)=="table" and (not canaccesstable or canaccesstable(info)) then return info end
end

local function isGlobalCooldown(start,duration)
    if duration>1.5 then return false end
    local info=spellCooldown(29515)
    local globalStart,globalDuration=info and number(info.startTime),info and number(info.duration)
    if not globalStart or not globalDuration then return true end
    return math.abs(start-globalStart)<.05 and math.abs(duration-globalDuration)<.05
end

function M:ReadCooldown(b)
    local start,duration,enabled=cooldownNumbers(GetInventoryItemCooldown,"player",b.slot)
    if start==nil then start,duration,enabled=cooldownNumbers(C_Item and C_Item.GetItemCooldown,b.itemID) end
    if start==nil then
        start,duration,enabled=cooldownNumbers(C_Container and C_Container.GetItemCooldown or GetItemCooldown,b.itemID)
    end
    if start==nil then return end
    local remaining=start+duration-GetTime()
    if start>0 and duration>0 and remaining>0 and not isGlobalCooldown(start,duration) then
        return start,duration,remaining,enabled
    end
    return 0,0,0,enabled
end
function M:ReadProcCooldown(b)
    local rule=b.procRule
    local duration=rule and rule.icd
    if not duration then return end
    if itemID(b.slot)~=b.itemID then b.procStart=nil;return end

    local now=GetTime()
    local info=rule.icdSpellID and spellCooldown(rule.icdSpellID)
    if info then
        local start,reported=number(info.startTime),number(info.duration)
        if start and start>0 and start<=now and reported and math.abs(reported-duration)<.1
            and start+duration>now then
            b.procStart=start
            return start,duration,start+duration-now
        end
    end

    local auras=C_UnitAuras
    local aura=call(auras and auras.GetPlayerAuraBySpellID,rule.buffIDs[1])
    if K.Plain(aura) and type(aura)=="table" and (not canaccesstable or canaccesstable(aura))
        and (not rule.playerOnly or (K.Plain(aura.sourceUnit) and aura.sourceUnit=="player")) then
        local expires,life=number(aura.expirationTime),number(aura.duration)
        if expires and expires>now and life and life>0 then
            local start=expires-life
            -- Aura updates inside the same cooldown must not restart it.
            if start>0 and start<=now and (not b.procStart or start>=b.procStart+duration-.1) then
                b.procStart=start
            end
        end
    end
    local start=b.procStart
    if start and start+duration>now then return start,duration,start+duration-now end
    b.procStart=nil
end

function M:PaintCooldown(b,start,duration)
    b.cooling=duration>0
    showCooldownArt(b,b.cooling)
    b.cooldown:SetCooldown(start,duration)
end

function M:UpdateItemCooldown(b,due)
    local start,duration,remaining,enabled=self:ReadCooldown(b)
    b.cooldownUnknown=start==nil
    if start~=nil then
        b.lastItemStart,b.lastItemDuration=start,duration
    elseif b.lastItemStart and b.lastItemStart>0 then
        local cachedRemaining=b.lastItemStart+b.lastItemDuration-GetTime()
        if cachedRemaining>0 then start,duration,remaining=b.lastItemStart,b.lastItemDuration,cachedRemaining end
    end
    local procStart,procDuration,procRemaining=self:ReadProcCooldown(b)
    if procRemaining and (not remaining or procRemaining>remaining) then
        start,duration,remaining=procStart,procDuration,procRemaining
    end
    if start~=nil then
        self:PaintCooldown(b,start,duration)
        if remaining>0 then due=math.min(due or remaining,remaining) end
    else
        -- Keep the last game countdown while a new reading is restricted.
        showCooldownArt(b,true)
    end
    self:SetReady(b,InCombatLockdown() and enabled==true and remaining==0 and self:IsUsable(b))
    return due
end

function M:RefreshCooldowns()
    if not self.active then return end
    local due
    for _,b in pairs(self.buttons) do
        if b.itemID then due=self:UpdateItemCooldown(b,due) end
    end
    due=procs:RefreshUses(due)
    K:CancelAfter("trinkets-due")
    if due then K:After("trinkets-due",math.max(.1,due+.05),function() M:RefreshCooldowns() end) end
end
function M:Queue(layout)
    if not self.active then return end
    self.pending=self.pending or layout
    if self.queued then return end
    self.queued=true
    K:After("trinkets-refresh",.08,function()
        M.queued=false
        if not M.active then return end
        if M.checkWeapons then
            M.checkWeapons=false
            if procs:CheckEquipment() then M.pending=true end
        end
        if M.pending and not InCombatLockdown() then M:Layout();M.pending=false end
        M:RefreshCooldowns()
    end)
end
function M:Listen(mode)
    if self.listening==mode then return end
    self.listening=mode
    if not self.events then
        if mode=="off" then return end
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,slot)
            if event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
                M:Apply()
            elseif event=="PLAYER_REGEN_DISABLED" then
                M:StopPreview();if M.drag then M.drag:Update(false) end;M:RefreshCooldowns()
            elseif event=="PLAYER_TARGET_CHANGED" then
                if M.active then
                    for _,b in pairs(M.buttons) do K.TrinketAuras:RefreshTarget(b) end
                    for _,b in pairs(procs.active) do K.TrinketAuras:RefreshTarget(b) end
                end
            elseif event=="PLAYER_EQUIPMENT_CHANGED" and K.Plain(slot) then
                local button=M.buttons[slot]
                if button then button.procStart=nil end
                if slot==16 or slot==17 then M.checkWeapons=true end
                if slot==13 or slot==14 or K.db.trinkets.procEnabled then M:Queue(true) end
            elseif event=="GET_ITEM_INFO_RECEIVED" and K.Plain(slot)
                and K.EquipmentMonitor.missing and K.EquipmentMonitor.missing[slot] then
                M:Queue(true)
            elseif event=="WEAPON_ENCHANT_CHANGED" or event=="UNIT_INVENTORY_CHANGED"
                or (event=="GET_ITEM_INFO_RECEIVED" and procs.waiting) then
                if K.db.trinkets.procEnabled then M.checkWeapons=true;M:Queue() end
            elseif event=="PLAYER_EQUIPMENT_CHANGED" then
                return
            else M:Queue() end
        end)
    end
    self.events:UnregisterAllEvents()
    if mode=="off" then return end
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED"}) do
        self.events:RegisterEvent(event)
    end
    if mode=="active" then
        for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","PLAYER_TARGET_CHANGED","SPELL_UPDATE_COOLDOWN","BAG_UPDATE_COOLDOWN",
            "ACTIONBAR_UPDATE_USABLE","GET_ITEM_INFO_RECEIVED"}) do
            self.events:RegisterEvent(event)
        end
        pcall(self.events.RegisterEvent,self.events,"WEAPON_ENCHANT_CHANGED")
        self.events:RegisterUnitEvent("UNIT_INVENTORY_CHANGED","player")
    end
end
function M:Apply()
    local paused=K:SuppressionReason("trinkets")
    self.paused=paused
    if InCombatLockdown() then
        if paused then
            self.active=false
            if self.frame then self.frame:Hide() end
            self:StopPreview()
        end
        self.pending=true
        self:Listen(self.active and "active" or "idle")
        return
    end
    if self.drag and self.moving then self.drag:Finish() end
    local db=K.db.trinkets
    if paused then
        self:Stop(true)
        self:Listen("off")
        return
    end
    if not db.enabled or db.areas[K:MonitorArea()]~=true then
        self:Stop(not db.enabled)
        self:Listen(db.enabled and "idle" or "off")
        return
    end
    self:Listen("active")
    self.active=true;self:Create();self:Layout();self.pending=false;self:RefreshCooldowns()
    if self.preview and self.preview:IsShown() then self:LayoutPreview() end
end
function M:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do K.db.trinkets[key]=K.defaults.trinkets[key] end
    self:Apply()
end
function M:StopPreview()
    K:CancelAfter("trinkets-preview")
    K:CancelAfter("trinkets-preview-phase")
    K:CancelAfter("trinkets-preview-proc")
    if self.preview then
        local p=self.preview
        p.pulse:Stop();p.procPulse:Stop();p.glow:Hide();p.procGlow:Hide()
        p.cooldown:SetCooldown(0,0);p:Hide()
    end
    if not K.db.trinkets.enabled and not self.active then self:Listen("off") end
end
function M:LayoutPreview()
    local p=self.preview;local size=math.floor(K.Clamp(K.db.trinkets.size,16,100)+.5)
    p:SetSize(size,size);p.glow:SetScale(size/K.EdgeGlow.canvasSize)
    p.procGlow:SetScale(size/K.EdgeGlow.canvasSize)
    self.drag:Position(p)
end
function M:Preview(enchant)
    if K:SuppressionReason("trinkets") or InCombatLockdown() then return end
    self:Create();self:StopPreview()
    if not self.preview then
        local p=CreateFrame("Frame",nil,UIParent);self.preview=p
        p:SetFrameStrata("HIGH");p.texture=p:CreateTexture(nil,"ARTWORK");p.texture:SetAllPoints(p)
        p.texture:SetTexCoord(.075,.925,.075,.925)
        p.cooldown=CreateFrame("Cooldown",nil,p,"CooldownFrameTemplate");p.cooldown:SetAllPoints(p)
        p.cooldown:SetHideCountdownNumbers(false);p.cooldown:SetDrawBling(false)
        p.glow,p.pulse=K.EdgeGlow:CreateReady(p)
        p.procGlow,p.procPulse=K.ButtonGlow:CreateNative(p)
        p.procGlow:Hide()
    end
    local p=self.preview
    self:LayoutPreview()
    p.texture:SetTexture(enchant and (K.EquipmentMonitor:Texture(16) or K.EquipmentMonitor:Texture(17) or 135274)
        or call(GetInventoryItemTexture,"player",13) or 133440)
    p.texture:SetDesaturated(false);p.cooldown:SetCooldown(0,0)
    p:Show()
    p.glow:SetShown(not enchant)
    if not enchant then p.pulse:Play() end
    local procAt=GetTime()+1.5
    K:After("trinkets-preview-proc",1.5,function()
        p.pulse:Stop();p.glow:Hide()
        p.procGlow:Show();p.procPulse:Play()
        p.cooldown:SetDrawSwipe(false)
        p.cooldown:SetCooldown(procAt,2.5)
    end)
    if not self.active then self:Listen("idle") end
    K:After("trinkets-preview-phase",4,function()
        p.procPulse:Stop();p.procGlow:Hide()
        p.texture:SetDesaturated(true)
        p.cooldown:SetDrawSwipe(true)
        p.cooldown:SetCooldown(procAt+2.5,4)
    end)
    K:After("trinkets-preview",8,function() M:StopPreview() end)
end
-- The external module has a live switch but no public change event.
local function watchTrinkets()
    if not K.ready then K:After("trinkets-provider",1,watchTrinkets);return end
    if M.paused~=K:SuppressionReason("trinkets") then
        M:Apply()
        if K.Movers.editing then K.Movers:SyncEntries() end
        if K.UI.frame and K.UI.frame:IsShown() then K.UI:Refresh() end
    end
    K:After("trinkets-provider",1,watchTrinkets)
end
K:RegisterModule("Trinkets",function()
    local function startWatch() K:After("trinkets-provider",1,watchTrinkets) end
    if K:IsLoaded("RurutiaSA_Trinkets") then startWatch() end
    K:On("ADDON_LOADED",M,function(_,name)
        if name=="RurutiaSA_Trinkets" then startWatch() end
    end)
    K:Subscribe("TRINKET_RULES",M,function() M:Queue(true) end)
end,function() M:Apply() end)
