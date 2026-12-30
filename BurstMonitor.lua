local _,K=...
local L = K.L
local R=K.BurstRules
if not R then return end
local M={buttons={},items={},itemEnds={},bombItems={},lastBombItems={}}
K.BurstMonitor=M

function M:Create()
    if self.frame then return end
    local frame=CreateFrame("Frame","KzzRaidToolboxBurstMonitor",UIParent)
    frame:SetFrameStrata("MEDIUM");frame:Hide();self.frame=frame
    self.drag=K.Movers:Create(frame,self,function() return K.db.burstMonitor end,
        L["爆发监控"],"KzzRaidToolboxBurstMover",function() return not InCombatLockdown() end)
end

-- Keep the hover border above the cooldown swipe without intercepting clicks.
local function addHoverBorder(button,overlay)
    local border=CreateFrame("Frame",nil,overlay,"BackdropTemplate")
    border:SetAllPoints(button)
    border:SetBackdrop({edgeFile=K.media.solid,edgeSize=2})
    border:SetBackdropBorderColor(1,1,1,1)
    border:EnableMouse(false)
    border:Hide()
    button.hoverBorder=border
    button:HookScript("OnEnter",function() border:Show() end)
    button:HookScript("OnLeave",function() border:Hide() end)
    button:HookScript("OnHide",function() border:Hide() end)
end

function M:Button(key)
    if self.buttons[key] then return self.buttons[key] end
    local preview=key:find("^preview%-")~=nil
    local parent=preview and self.previewFrame or self.frame
    local usable=key=="potion" or key=="rune" or key=="thistleTea"
    local button
    if usable then
        button=CreateFrame("Button",nil,parent,"SecureActionButtonTemplate")
        button:RegisterForClicks("LeftButtonDown","LeftButtonUp")
        button:SetHighlightTexture(K.media.solid,"ADD")
        button:GetHighlightTexture():SetVertexColor(1,1,1,.24)
        button:SetPushedTexture(K.media.solid)
        button:GetPushedTexture():SetVertexColor(0,0,0,.32)
    else
        button=CreateFrame("Frame",nil,parent)
    end
    button:EnableMouse(false);button:Hide();button.key=key
    button.texture=button:CreateTexture(nil,"ARTWORK")
    button.texture:SetAllPoints(button);button.texture:SetTexCoord(.075,.925,.075,.925)
    local cd=CreateFrame("Cooldown",nil,button,"CooldownFrameTemplate")
    cd:SetAllPoints(button);cd:SetHideCountdownNumbers(false);cd:SetDrawEdge(false);cd:SetDrawBling(false)
    cd:EnableMouse(false)
    if not preview then
        cd:SetScript("OnCooldownDone",function() if M.active and not M.painting and button:IsShown() then M:Queue() end end)
    end
    button.cooldown=cd
    -- Keep stock visible when the cooldown widget hides at zero.
    local overlay=CreateFrame("Frame",nil,button)
    overlay:SetAllPoints(button);overlay:SetFrameLevel(cd:GetFrameLevel()+1)
    overlay:EnableMouse(false)
    if usable then addHoverBorder(button,overlay) end
    local count=overlay:CreateFontString(nil,"OVERLAY","GameFontNormal")
    count:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-1,1)
    count:SetJustifyH("RIGHT");count:SetTextColor(1,1,1)
    button.count=count
    self.buttons[key]=button
    return button
end

-- Secure actions are configured before combat. Cooldown and stock can still
-- change during lockdown, but bindings and their protected anchors cannot.
local function bindItem(button,id)
    if not K.db.burstMonitor.clickToUse or K.Movers.editing then id=nil end
    local macro
    if id and button.key=="rune" and id==R.runes[1] and R:HasItem(R.runes[2]) then
        -- Both runes share a cooldown. Keep the second stack usable if the first
        -- runs out during a fight, in the same priority order as RuneDisplay.
        macro="/use item:"..R.runes[1].."\n/use item:"..R.runes[2]
    end
    if button.itemID==id and button.itemMacro==macro then return end
    button.itemID,button.itemMacro=id,macro
    button:SetAttribute("type1",macro and "macro" or id and "item" or nil)
    button:SetAttribute("item1",not macro and id and "item:"..id or nil)
    button:SetAttribute("macrotext1",macro)
    if not id then button.hoverBorder:Hide() end
    button:EnableMouse(id~=nil)
end

function M:IconLayout(rows)
    local db=K.db.burstMonitor
    local size=math.floor(K.Clamp(db.size,16,100)+.5)
    return K.Movers:IconLayout(rows,size,K.Clamp(db.spacing,0,30),db.growth)
end

function M:Layout(visible,previewing)
    local db=K.db.burstMonitor
    local width,height,positions,size=self:IconLayout(visible)
    local frame=previewing and self.previewFrame or self.frame
    frame:SetSize(width,height)
    self.drag:Position(frame)

    local shown={}
    for _,button in ipairs(visible) do
        local position=positions[button.key]
        if button.countSize~=size then
            button.count:SetFont(GameFontNormal:GetFont(),K.Clamp(math.floor(size*.34),9,18),"THICKOUTLINE")
            button.countSize=size
        end
        button:SetSize(size,size);button:ClearAllPoints()
        button:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",position.x,position.y)
        button:Show();shown[button]=true
    end
    for _,button in pairs(self.buttons) do
        if button:GetParent()==frame and not shown[button] then button:Hide() end
    end
    frame:SetShown(#visible>0)
    self.drag:Update(#visible>0 and not self.previewing and not db.locked)
end

local function paintSpell(button,cd)
    if not cd then
        button.texture:SetDesaturated(true)
        return
    end
    if cd.cooling==false then
        button.cooldown:SetCooldown(0,0);button.texture:SetDesaturated(false)
        return
    end
    if cd.timer and button.cooldown.SetCooldownFromDurationObject then
        button.cooldown:SetCooldownFromDurationObject(cd.timer,true)
    elseif cd.start and cd.duration then
        button.cooldown:SetCooldown(cd.start,cd.duration,cd.rate)
    end
    if cd.cooling==nil and cd.timer and C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
        and button.texture.SetDesaturation then
        local ok=pcall(function()
            button.texture:SetDesaturation(C_CurveUtil.EvaluateColorValueFromBoolean(cd.zero,0,1))
        end)
        if ok then return end
    end
    button.texture:SetDesaturated(true)
end

function M:Sync()
    local combat=InCombatLockdown()
    if not combat then
        local racial=R:KnownRacial()
        if self.racial~=racial then
            self.spellRead=nil
            local button=self.buttons.racial
            if button then
                button.cooldown:SetCooldown(0,0)
                K.TrinketAuras:Stop(button)
            end
        end
        self.racial=racial
        local profile=K.CharacterStats:GetProfile()
        self.potion,self.showRune=K.PreparationRules:MonitorConsumables(profile)
        self.thistleTea=R:ThistleTea(profile)
        self.items=R:PotionItems(true,self.potion)
        self.engineering=K:EngineeringRank()>=200
    end
    if self.showRune then
        self.runeIcon,self.runeCount,self.runeID=R:RuneDisplay()
    else
        self.itemEnds.rune=nil
    end
    self.potionIcon=self.potion and R:ItemIcon(self.potion.id,R.potion.icon) or R.potion.icon
    self.potionCount=self.potion and R:BagCount(self.potion.id) or 0
    if #self.items==0 then self.itemEnds.potion=nil end
    self.teaCount=self.thistleTea and R:BagCount(self.thistleTea.id)
    if not self.thistleTea then self.itemEnds.thistleTea=nil end
    if not combat then
        if #self.items>0 then bindItem(self:Button("potion"),self.potion and self.potion.id) end
        if self.showRune then bindItem(self:Button("rune"),self.runeID) end
        if self.thistleTea then bindItem(self:Button("thistleTea"),self.thistleTea.id) end
    end
    if not self.engineering then
        self.bombItems,self.lastBombItems={},{}
        self.itemEnds.sapper,self.itemEnds.bomb=nil,nil
        return
    end
    self.bombItems=R:BombItems()
    self.bombIcon,self.bombCount=R:BombDisplay(self.bombItems)
    self.sapperCount=R:BagCount(R.sapper.id)
    local tracked,seen={},{}
    for _,id in ipairs(self.bombItems) do tracked[#tracked+1]=id;seen[id]=true end
    -- An unusual explosive can leave the bag while its observed cooldown is still running.
    for _,id in ipairs(self.lastBombItems) do
        if not seen[id] then tracked[#tracked+1]=id end
    end
    self.lastBombItems=tracked
end

function M:PaintItem(key,icon,start,duration,now,count)
    local cooling=start and start>0 and duration>1.5 and start+duration>now
    local ends=self.itemEnds[key]
    if cooling then ends=start+duration
    elseif ends and ends<=now then ends=nil end
    self.itemEnds[key]=ends

    local button=self:Button(key)
    button.texture:SetTexture(icon)
    button.count:SetText(count or 0)
    if cooling then button.cooldown:SetCooldown(start,duration)
    elseif not ends then button.cooldown:SetCooldown(0,0) end
    button.texture:SetDesaturated(ends~=nil or start==nil)
    return button
end

function M:Refresh()
    if not self.active then return end
    self.painting=true
    local visible={}
    local racial=self.racial
    local now=GetTime()
    local due
    if racial then
        local button=self:Button("racial")
        button.texture:SetTexture(racial.icon)
        if not InCombatLockdown() then K.TrinketAuras:Configure(button,
            {unit="player",buffIDs={racial.spellID}},K.db.burstMonitor.size) end
        local cd=self.spellRead or R:ReadSpellCooldown(racial.spellID)
        paintSpell(button,cd)
        due=cd and cd.deadline
        visible[#visible+1]=button
    end
    self.spellRead=nil

    if #self.items>0 then
        local start,duration=R:ReadPotionCooldown(self.items,now)
        visible[#visible+1]=self:PaintItem("potion",self.potionIcon,start,duration,now,self.potionCount)
    end

    if self.showRune then
        local start,duration=R:ReadItemGroupCooldown(R.runes,now)
        visible[#visible+1]=self:PaintItem("rune",self.runeIcon,start,duration,now,self.runeCount)
    end

    local tea=self.thistleTea
    if tea then
        local start,duration,enabled=R:ReadItemCooldown(tea.id)
        if not enabled then start,duration=nil,nil end
        visible[#visible+1]=self:PaintItem("thistleTea",R:ItemIcon(tea.id),start,duration,now,self.teaCount)
    end

    if self.engineering then
        local start,duration,enabled=R:ReadItemCooldown(R.sapper.id)
        if not enabled then start,duration=nil,nil end
        visible[#visible+1]=self:PaintItem("sapper",R.sapper.icon,start,duration,now,self.sapperCount)

        local bombStart,bombDuration=R:ReadItemGroupCooldown(self.lastBombItems,now)
        local bombEnds=self.itemEnds.bomb
        -- A spent explosive can stop reporting its longer cooldown while another still reports a shorter one.
        if bombStart and bombEnds and bombEnds>now and bombStart+bombDuration<bombEnds then
            bombStart,bombDuration=nil,nil
        end
        visible[#visible+1]=self:PaintItem("bomb",self.bombIcon,bombStart,bombDuration,now,self.bombCount)
        if not self.itemEnds.bomb then self.lastBombItems=self.bombItems end
    end

    for _,ends in pairs(self.itemEnds) do due=math.min(due or ends,ends) end

    K:CancelAfter("burst-monitor-due")
    if due and due>now then K:After("burst-monitor-due",due-now+.05,function() M:Refresh() end) end
    if not InCombatLockdown() then self:Layout(visible,false) end
    self.painting=false
end

function M:Queue(sync)
    if not self.active then return end
    self.pending=self.pending or sync
    if self.queued then return end
    self.queued=true
    K:After("burst-monitor-refresh",.08,function()
        M.queued=false
        if not M.active then return end
        if M.pending then M:Sync();M.pending=false end
        M:Refresh()
    end)
end

function M:Samples()
    local profile=K.CharacterStats:GetProfile()
    local potion,showRune=K.PreparationRules:MonitorConsumables(profile)
    local samples={{key="racial",icon=(self.racial or R.racials[1]).icon},
        {key="potion",icon=potion and R:ItemIcon(potion.id,R.potion.icon) or R.potion.icon,count=potion and R:BagCount(potion.id) or 0,text="42",desaturated=true}}
    if showRune then
        local icon,count=R:RuneDisplay()
        samples[#samples+1]={key="rune",icon=icon,count=count,text="42",desaturated=true}
    end
    local tea=R:ThistleTea(profile)
    if tea then
        samples[#samples+1]={key="thistleTea",icon=R:ItemIcon(tea.id),count=R:BagCount(tea.id),text="42",desaturated=true}
    end
    if K:EngineeringRank()>=200 then
        local icon,count=R:BombDisplay(R:BombItems())
        samples[#samples+1]={key="sapper",icon=R.sapper.icon,count=R:BagCount(R.sapper.id),text="42",desaturated=true}
        samples[#samples+1]={key="bomb",icon=icon,count=count,text="42",desaturated=true}
    end
    return samples
end

function M:StopPreview()
    local preview=self.previewing
    if not preview then return end
    K:CancelAfter("burst-monitor-preview")
    if not self.active then self:Listen(K.db.burstMonitor.enabled and "idle" or "off") end
    self.previewing=nil
    self.previewFrame:Hide()
    for _,button in ipairs(preview) do button.cooldown:SetCooldown(0,0);button:Hide() end
end

function M:RefreshLayout()
    if InCombatLockdown() then return end
    self:Apply()
    if self.previewing then self:Layout(self.previewing,true) end
end

function M:Preview()
    if InCombatLockdown() then return end
    self:Create()
    -- Leave the live buttons armed beneath an inert preview. Entering combat
    -- only needs to hide the sample layer, never to show a protected button.
    if not self.previewFrame then
        self.previewFrame=CreateFrame("Frame",nil,UIParent)
        self.previewFrame:SetFrameStrata("HIGH")
        self.previewFrame:EnableMouse(true)
    end
    local visible={}
    for _,sample in ipairs(self:Samples()) do
        local button=self:Button("preview-"..sample.key)
        button.texture:SetTexture(sample.icon);button.texture:SetDesaturated(sample.desaturated==true)
        button.count:SetText(sample.count or "")
        if sample.desaturated then button.cooldown:SetCooldown(GetTime(),42) end
        visible[#visible+1]=button
    end
    self.previewing=visible;self:Listen(self.active and "active" or "idle")
    self:Layout(visible,true)
    K:After("burst-monitor-preview",8,function()
        M:StopPreview()
        if M.active then M:Refresh() end
    end)
end

function M:Listen(mode)
    if self.listening==mode then return end
    self.listening=mode
    if not self.events then
        if mode=="off" then return end
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event)
            if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" or event=="PLAYER_REGEN_ENABLED" then
                M:Apply()
            elseif event=="PLAYER_REGEN_DISABLED" then
                M:StopPreview();if M.drag then M.drag:Update(false) end
                if M.active then M:Refresh() end
            elseif event=="SPELL_UPDATE_COOLDOWN" then
                if M.racial then M.spellRead=R:ReadSpellCooldown(M.racial.spellID,true) end
                M:Queue()
            elseif event=="BAG_UPDATE_COOLDOWN" then M:Queue()
            else M:Queue(true) end
        end)
    end
    self.events:UnregisterAllEvents()
    if mode=="off" then return end
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED"}) do
        self.events:RegisterEvent(event)
    end
    if mode=="active" then
        for _,event in ipairs({"PLAYER_TALENT_UPDATE","ACTIVE_TALENT_GROUP_CHANGED","PLAYER_SPECIALIZATION_CHANGED",
            "CHARACTER_POINTS_CHANGED","TRAIT_CONFIG_UPDATED","ACTIVE_COMBAT_CONFIG_CHANGED"}) do
            pcall(self.events.RegisterEvent,self.events,event)
        end
        for _,event in ipairs({"SPELLS_CHANGED","PLAYER_LEVEL_UP","SKILL_LINES_CHANGED","BAG_UPDATE_DELAYED",
            "SPELL_UPDATE_COOLDOWN","BAG_UPDATE_COOLDOWN"}) do
            self.events:RegisterEvent(event)
        end
    end
end

function M:Apply()
    local db=K.db.burstMonitor
    if InCombatLockdown() then
        -- Reloading or crossing a zone boundary may happen in combat.
        if not self.active and db.enabled then self:Listen("idle") end
        return
    end
    self.active=db.enabled==true and db.areas[K:MonitorArea()]==true
    self:Listen(self.active and "active" or (db.enabled and "idle" or "off"))
    if self.active then self:Create();self:Sync();self:Refresh();return end
    self.pending,self.queued,self.spellRead=nil,nil,nil
    if not db.enabled then
        self.items,self.itemEnds={},{}
        self.bombItems,self.lastBombItems,self.engineering={},{},nil
    end
    for _,key in ipairs({"refresh","due"}) do K:CancelAfter("burst-monitor-"..key) end
    self:StopPreview()
    for _,button in pairs(self.buttons) do
        K.TrinketAuras:Stop(button)
        if not db.enabled then button.cooldown:SetCooldown(0,0) end
        button:Hide()
    end
    if self.frame then self.drag:Update(false);self.frame:Hide() end
end

function M:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do K.db.burstMonitor[key]=K.defaults.burstMonitor[key] end
    if self.drag and not InCombatLockdown() then self.drag:Position() end
end

-- Both editors fade the real frame without hiding it. Disarm invisible buttons
-- until the editor closes and reapplies the modules.
K:Subscribe("UI_EDITOR",M,function()
    if not K.Movers.editing or InCombatLockdown() then return end
    for _,button in pairs(M.buttons) do
        if button.itemID then bindItem(button,nil) end
    end
end)

K:RegisterModule("BurstMonitor",nil,function() M:Apply() end)
