local _,K=...
local L = K.L
local M={}
K.CombatTimer=M
local playerFrames={"EllesmereUIUnitFrames_Player","oUF_Player","ElvUF_Player","PlayerFrame"}
local strata={LOW=true,MEDIUM=true,HIGH=true,DIALOG=true,FULLSCREEN=true,FULLSCREEN_DIALOG=true}
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b=pcall(fn,...);if ok then return a,b end
end
local function flag(value)
    if K.Plain(value) and type(value)=="boolean" then return value end
end
local function now() return K.Number(call(GetTime),0) end
function M:Format(seconds)
    seconds=math.floor(math.max(0,K.Number(seconds,0)))
    if K.db.combatTimer.format=="HMS" then
        return string.format("%02d:%02d:%02d",math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60)
    end
    return string.format("%02d:%02d",math.floor(seconds/60),seconds%60)
end
function M:GetPlayerFrame()
    for _,name in ipairs(playerFrames) do
        local frame=_G[name]
        if frame and flag(call(frame.IsShown,frame))==true then return frame end
    end
    return _G.PlayerFrame or UIParent
end
function M:Position()
    if self.moving then return end
    local db=K.db.combatTimer
    if db.anchorToPlayer then
        local target=self:GetPlayerFrame()
        if target~=self.anchorTarget or self.anchorX~=db.x or self.anchorY~=db.y then
            self.frame:ClearAllPoints()
            -- Match Rurutia Infinite's saved player-frame anchor exactly.
            self.frame:SetPoint("BOTTOMRIGHT",target,"TOPRIGHT",K.Number(db.x,-72)+3-(target==_G.PlayerFrame and 20 or 0),
                K.Number(db.y,-389)-25)
            self.anchorTarget,self.anchorX,self.anchorY=target,db.x,db.y
        end
    else
        self.anchorTarget=nil
        self.absolutePosition(self.drag)
    end
end
function M:Create()
    if self.frame then return end
    local frame=CreateFrame("Frame","KzzRaidToolboxCombatTimer",UIParent)
    frame:EnableMouse(false);frame:Hide();self.frame=frame
    self.text=frame:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    self.text:SetPoint("CENTER");self.text:SetJustifyH("CENTER");self.text:SetWordWrap(false)
    self.drag=K.Movers:Create(frame,self,function() return K.db.combatTimer end,
        L["战斗计时"],"KzzRaidToolboxCombatTimerMover",function() return K:CanConfigure() end)
    self.absolutePosition=self.drag.Position
    self.drag.Position=function() M:Position() end
    local finish=self.drag.Finish
    self.drag.Finish=function(controller)
        local moving=M.moving
        finish(controller)
        if moving and not M.moving then
            K.db.combatTimer.anchorToPlayer=false
            M.anchorTarget=nil
        end
    end
end
function M:Style()
    self:Create()
    local db=K.db.combatTimer
    local fallback=GameFontNormal:GetFont()
    local path=db.font=="GAME" and fallback or "Interface\\AddOns\\RurutiaSuite\\Media\\Fonts\\Rurutia.ttf"
    local ok,accepted=pcall(self.text.SetFont,self.text,path,K.Clamp(db.fontSize,10,60),db.bold and "THICKOUTLINE" or "OUTLINE")
    if not ok or accepted==false then
        self.text:SetFont(fallback,K.Clamp(db.fontSize,10,60),db.bold and "THICKOUTLINE" or "OUTLINE")
    end
    local color=type(db.color)=="table" and db.color or K.defaults.combatTimer.color
    self.text:SetTextColor(K.Clamp(color[1],0,1),K.Clamp(color[2],0,1),K.Clamp(color[3],0,1),K.Clamp(color[4] or 1,0,1))
    self.frame:SetFrameStrata(strata[db.strata] and db.strata or "HIGH")
    self.lastText=nil;self:Position()
end
function M:ResetRuntime()
    self.combatActive,self.encounterActive=false,false
    self.combatStart,self.combatEnd,self.encounterStart,self.encounterEnd,self.holdUntil=nil,nil,nil,nil,nil
end
function M:Clock()
    if K.db.combatTimer.bossPriority and self.encounterStart then return self.encounterStart,self.encounterEnd end
    if self.combatStart then return self.combatStart,self.combatEnd end
    return self.encounterStart,self.encounterEnd
end
function M:Hold()
    local db=K.db.combatTimer
    self.holdUntil=not db.onlyInCombat and now()+K.Clamp(db.holdSeconds,0,30) or nil
end
function M:SyncScope(reset)
    local inside,kind=call(IsInInstance)
    local inInstance=flag(inside)==true and K.Plain(kind) and (kind=="party" or kind=="raid") or false
    if reset or not inInstance or self.inInstance~=inInstance then self:ResetRuntime() end
    self.inInstance=inInstance
    if self.active and inInstance then
        local combat=flag(call(UnitAffectingCombat,"player"))
        if combat==true and not self.combatActive then
            self.combatActive=true;self.combatStart,self.combatEnd=now(),nil;self.holdUntil=nil
        elseif combat==false and self.combatActive then
            self.combatActive=false;self.combatEnd=now()
            if not self.encounterActive then self:Hold() end
        end
    end
    self:Listen()
end
function M:Suppressed()
    if not K:EllesmereActive() then return false end
    local db=_G._EDM_DB
    local settings=db and db.profile and db.profile.dm
    return settings and settings.standaloneTimer==true or false
end

function M:Sample()
    return not self:Suppressed() and not self.combatActive and not self.encounterActive and flag(call(InCombatLockdown))~=true
        and (not K.db.combatTimer.locked or (self.previewUntil or 0)>now())
end
function M:Render()
    K:CancelAfter("combat-timer-refresh")
    if not self.frame then return end
    if self:Suppressed() then
        self.frame:Hide()
        self.drag:Update(false)
        return
    end
    local db=K.db.combatTimer
    local current=now()
    local text,delay
    if self:Sample() then
        text=self:Format(83)
        if db.locked then delay=self.previewUntil-current end
    elseif self.active and self.inInstance then
        local start,finish=self:Clock()
        if start and (self.combatActive or self.encounterActive or (not db.onlyInCombat and (self.holdUntil or 0)>current)) then
            local elapsed=math.max(0,(finish or current)-start)
            text=self:Format(elapsed)
            if not finish then delay=math.max(.02,math.floor(elapsed)+1-elapsed+.001)
            elseif not self.combatActive and not self.encounterActive then delay=self.holdUntil-current end
        end
    end
    if text then
        if text~=self.lastText then
            self.text:SetText(text);self.lastText=text
            -- Same padding as Rurutia; preserve its BOTTOMRIGHT anchor geometry.
            self.frame:SetSize(math.max(20,self.text:GetStringWidth()+20),self.text:GetStringHeight()+20)
        end
        self:Position();self.frame:Show()
    else self.frame:Hide() end
    self.drag:Update(not db.locked and self:Sample())
    if delay and delay>0 then K:After("combat-timer-refresh",delay,function() M:Render() end) end
    if not self.active and db.locked and not self:Sample() then self:Listen() end
end
function M:Event(event)
    if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
        self:SyncScope(event=="PLAYER_ENTERING_WORLD")
    elseif event=="PLAYER_REGEN_DISABLED" then
        self.previewUntil=nil
        self:SyncScope()
        if self.active and self.inInstance then
            if not self.combatActive then self.combatStart=now() end
            if not self.encounterActive then self.encounterStart,self.encounterEnd=nil,nil end
            self.combatActive=true;self.combatEnd,self.holdUntil=nil,nil
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        if self.combatActive then
            self.combatActive=false;self.combatEnd=now()
            if not self.encounterActive then self:Hold() end
        end
    elseif event=="ENCOUNTER_START" then
        self.previewUntil=nil;self.encounterActive=true
        self.encounterStart,self.encounterEnd,self.holdUntil=now(),nil,nil
    elseif event=="ENCOUNTER_END" and self.encounterActive then
        self.encounterActive=false;self.encounterEnd=now()
        if not self.combatActive then self:Hold() end
    end
    self:Render()
end
function M:Listen()
    if not self.events then
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event) M:Event(event) end)
    end
    self.events:UnregisterAllEvents()
    local db=K.db.combatTimer
    if self.active or not db.locked or (self.previewUntil or 0)>now() then
        self.events:RegisterEvent("PLAYER_REGEN_DISABLED");self.events:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
    if self.active then
        self.events:RegisterEvent("PLAYER_ENTERING_WORLD");self.events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        if self.inInstance then
            self.events:RegisterEvent("ENCOUNTER_START");self.events:RegisterEvent("ENCOUNTER_END")
        end
    end
end
function M:Apply()
    local suppressed=self:Suppressed()
    self.suppressedByEllesmere=suppressed
    self.active=K.db.combatTimer.enabled==true and not suppressed
    if not self.active then self:ResetRuntime() end
    if suppressed then
        self.previewUntil=nil
        if self.events then self.events:UnregisterAllEvents() end
        self:Render()
        return
    end
    self:Style();self:SyncScope();self:Render()
end
function M:Preview()
    if self:Suppressed() or not K:CanConfigure() then return end
    self.previewUntil=now()+8
    self:Style();self:Listen();self:Render()
end
function M:ResetPosition()
    if not K:CanConfigure() then return end
    local db=K.db.combatTimer;local defaults=K.defaults.combatTimer
    for _,key in ipairs({"point","relative","x","y","anchorToPlayer"}) do db[key]=defaults[key] end
    self.anchorTarget=nil;self:Apply()
end
function M:SyncEllesmere()
    local modules=K:EllesmereActive() and _G.EllesmereUI._ModuleNS
    local meters=modules and modules.EllesmereUIDamageMeters
    if meters and meters~=self.hookedMeters and type(meters.ApplySATimer)=="function" and hooksecurefunc then
        hooksecurefunc(meters,"ApplySATimer",function()
            local suppressed=M:Suppressed()
            if M.suppressedByEllesmere~=suppressed then M:SyncEllesmere() end
        end)
        self.hookedMeters=meters
    end
    local suppressed=self:Suppressed()
    if self.suppressedByEllesmere~=suppressed then
        self.suppressedByEllesmere=suppressed
        if self.active~=nil or suppressed then self:Apply() end
        K:Signal("SETTINGS")
    end
end

K:RegisterModule("CombatTimer",function()
    K:On("ADDON_LOADED",M,function(_,name)
        if name=="EllesmereUI" or name=="EllesmereUIDamageMeters" then M:SyncEllesmere() end
    end)
    K:On("PLAYER_LOGIN",M,function() M:SyncEllesmere() end)
    K:On("PLAYER_ENTERING_WORLD",M,function() M:SyncEllesmere() end)
end,function() M:Apply() end)
