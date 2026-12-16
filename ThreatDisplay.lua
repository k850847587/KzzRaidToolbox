local _,K=...
local L = K.L
local M={units={},memberUnits={}}
K.ThreatDisplay=M
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e=pcall(fn,...);if ok then return a,b,c,d,e end
end
local function number(v)
    if K.Plain(v) and type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end
end
local function flag(v)
    if K.Plain(v) and type(v)=="boolean" then return v end
end
function M:Limits(kind)
    local defaults=K.defaults.threat[kind.."Thresholds"]
    local limits=K.db.threat[kind.."Thresholds"]
    local ceiling=kind=="big" and 99 or 50000
    local a=math.floor(K.Clamp(number(limits[1]) or defaults[1],1,ceiling-2))
    local b=math.floor(K.Clamp(number(limits[2]) or defaults[2],a+1,ceiling-1))
    local c=math.floor(K.Clamp(number(limits[3]) or defaults[3],b+1,ceiling))
    return a,b,c
end
function M:SetThreshold(kind,index,value)
    local limits={self:Limits(kind)}
    local ceiling=kind=="big" and 99 or 50000
    limits[index]=math.floor(K.Clamp(value,index==1 and 1 or limits[index-1]+1,
        index==3 and ceiling or limits[index+1]-1))
    K.db.threat[kind.."Thresholds"]=limits;self:Render()
end
function M:Color(kind,value)
    local a,b,c=self:Limits(kind)
    local band
    if kind=="big" then band=value<=a and 1 or value<=b and 2 or value<=c and 3 or 4
    else value=math.abs(value);band=value<a and 1 or value<b and 2 or value<c and 3 or 4 end
    local color=K.db.threat[kind.."Colors"][band] or K.defaults.threat[kind.."Colors"][band]
    return K.Clamp(color[1],0,1),K.Clamp(color[2],0,1),K.Clamp(color[3],0,1),K.Clamp(color[4] or 1,0,1)
end
function M:FormatGap(value)
    local sign=value<=0 and "-" or "+";local amount=math.abs(value)
    if amount>=1000 then return sign..string.format("%.1fk",amount/1000) end
    -- Keep sub-thousand values in integers, including 999.x near the boundary.
    return sign..math.floor(amount)
end
function M:BuildRoster()
    self.units={"pet"};self.memberUnits={};self.rosterKnown=true;self.rosterDirty=false
    local raid=flag(call(IsInRaid))
    if raid==nil then self.rosterKnown=false;return end
    local n=number(call(raid and GetNumGroupMembers or GetNumSubgroupMembers))
    local max=raid and 40 or 4
    if not n or n<0 or n>max or n~=math.floor(n) then self.rosterKnown=false;return end
    for i=1,n do
        local unit=(raid and "raid" or "party")..i
        local own=false
        if raid then own=flag(call(UnitIsUnit,unit,"player")) end
        if raid and own==nil then self.rosterKnown=false
        elseif not own then
            self.units[#self.units+1]=unit;self.memberUnits[unit]=true
            self.units[#self.units+1]=(raid and "raidpet" or "partypet")..i
        end
    end
end
function M:UpdateInstance()
    local inside,kind=call(IsInInstance)
    self.inInstance=flag(inside)==true and K.Plain(kind) and (kind=="party" or kind=="raid")
end
function M:Scope()
    return self.active and self.inInstance and InCombatLockdown()
end
function M:ReadTarget()
    if not self:Scope() then return end
    if flag(call(UnitExists,"target"))~=true or flag(call(UnitCanAttack,"player","target"))~=true
        or flag(call(UnitIsDeadOrGhost,"target"))~=false then return end
    local ok,tanking,_,percent,_,value=pcall(UnitDetailedThreatSituation,"player","target")
    if not ok then return end
    tanking,percent,value=flag(tanking),number(percent),number(value)
    if tanking==nil or not percent or not value or percent<0 or value<=0 then return end
    if tanking then percent=100 end -- Same Forever correction as TC2; raw may otherwise be capped/stale.
    percent=math.min(100,percent)
    if percent<=K.Clamp(K.db.threat.minPercent,0,100) then return end
    if self.rosterDirty then self:BuildRoster() end
    local other,known=nil,self.rosterKnown
    for _,unit in ipairs(self.units) do
        local exists=flag(call(UnitExists,unit))
        if exists then
            local read,_,_,_,_,raw=pcall(UnitDetailedThreatSituation,unit,"target")
            if not read or not K.Plain(raw) then known=false
            elseif raw~=nil then
                raw=number(raw)
                if not raw or raw<0 then known=false
                elseif raw>0 then other=math.max(other or raw,raw) end
            end
        elseif exists==nil or self.memberUnits[unit] then known=false end
    end
    -- Forever values already use 1 damage = 1 threat (TC2 does not divide by 100).
    -- Largest other minus own yields +deficit to first or -lead over second,
    -- without sorting, GUID/name access, range guesses or 110%/130% multipliers.
    return {percent=percent,gap=known and other and other-value or nil}
end
function M:Refresh()
    if not self.active then return end
    if self:Scope() then self.lastRead=GetTime();self.data=self:ReadTarget() else self.data=nil end
    self:Render()
end
function M:Queue()
    if self.queued or not self:Scope() then return end
    self.queued=true
    local delay=math.max(.01,(self.lastRead or 0)+.2-GetTime())
    K:After("threat-refresh",delay,function() M.queued=false;M:Refresh() end)
end
function M:Create()
    if self.frame then return end
    local f=CreateFrame("Frame","KzzRaidToolboxThreat",UIParent)
    -- Keep both numbers above unit-frame backgrounds and their child panels.
    f:SetFrameStrata("HIGH");f:SetFrameLevel(150);f:EnableMouse(false);f:Hide();self.frame=f
    self.big=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    self.big:SetPoint("TOP",f,"TOP",0,0);self.big:SetJustifyH("CENTER");self.big:SetWordWrap(false)
    self.small=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    self.small:SetJustifyH("CENTER");self.small:SetWordWrap(false)
    self.drag=K.Movers:Create(f,self,function() return K.db.threat end,
        L["仇恨显示"],"KzzRaidToolboxThreatMover",function() return not InCombatLockdown() end)
end
function M:Style()
    self:Create()
    local path=GameFontNormal:GetFont()
    if LibStub then
        local ok,lsm=pcall(function() return LibStub("LibSharedMedia-3.0",true) end)
        if ok and lsm then
            local font=call(lsm.Fetch,lsm,"font","YYY-power",true)
            if K.Plain(font) and type(font)=="string" and font~="" then path=font end
        end
    end
    local db=K.db.threat
    self.big:SetFont(path,K.Clamp(db.bigSize,12,100),"THICKOUTLINE")
    self.small:SetFont(path,K.Clamp(db.smallSize,8,60),"OUTLINE")
    self.small:ClearAllPoints()
    self.small:SetPoint("TOP",self.big,"BOTTOM",0,-K.Clamp(db.spacing,-5,5))
end
function M:Render()
    self:Create()
    local unlocked=not K.db.threat.locked and not InCombatLockdown()
    local sample=not InCombatLockdown() and (self.preview or (unlocked and {percent=85,gap=1200})) or nil
    local data=sample or (self:Scope() and self.data)
    if not data then
        self.big:SetText("");self.small:SetText("");self.small:Hide();self.drag:Update(false);self.frame:Hide();return
    end
    self.big:SetText(math.floor(data.percent));self.big:SetTextColor(self:Color("big",data.percent))
    local hasGap=data.gap~=nil
    self.small:SetShown(hasGap)
    if hasGap then self.small:SetText(self:FormatGap(data.gap));self.small:SetTextColor(self:Color("small",data.gap))
    else self.small:SetText("") end
    local width=math.max(self.big:GetStringWidth(),self.small:GetStringWidth(),40)
    local height=K.Clamp(K.db.threat.bigSize,12,100)+K.Clamp(K.db.threat.smallSize,8,60)
        +K.Clamp(K.db.threat.spacing,-5,5)+8
    self.frame:SetSize(width+12,height);self.drag:Position();self.frame:Show();self.drag:Update(unlocked)
end
function M:StopPreview()
    self.preview=nil
    for i=1,4 do K:CancelAfter("threat-preview-"..i) end
end
function M:Preview()
    if InCombatLockdown() then return end
    self:StopPreview();self:Style();self.preview={percent=65,gap=2400};self:Listen(self.active);self:Render()
    local samples={{percent=85,gap=850},{percent=95,gap=350},{percent=100,gap=-4600}}
    for i,sample in ipairs(samples) do
        K:After("threat-preview-"..i,i*2,function() M.preview=sample;M:Render() end)
    end
    K:After("threat-preview-4",8,function() M.preview=nil;M:Listen(M.active);M:Render() end)
end
function M:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do K.db.threat[key]=K.defaults.threat[key] end
    self:Render()
end
function M:SyncScope()
    local scoped=self:Scope() and true or false
    if scoped~=self.listeningScope then
        K:CancelAfter("threat-refresh");self.queued=false;self.data=nil;self.rosterDirty=true
        self:Listen(self.active);self:Render()
    end
end
function M:Listen(active)
    local preview=self.preview~=nil or not K.db.threat.locked
    if not self.events then
        if not active and not preview then return end
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,unit)
            if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
                K:CancelAfter("threat-refresh");M.queued=false;M.data=nil;M.rosterDirty=true
                M:UpdateInstance();M:Listen(M.active);M:Render();M:Queue();return
            end
            if event=="UNIT_THREAT_LIST_UPDATE" and (not K.Plain(unit) or unit~="target") then return end
            if event=="UNIT_THREAT_SITUATION_UPDATE" and (not K.Plain(unit) or unit~="player") then return end
            if event=="UNIT_FLAGS" and (not K.Plain(unit) or (unit~="target" and unit~="player")) then return end
            if event=="UNIT_HEALTH" and (not K.Plain(unit) or unit~="target") then return end
            if event=="UNIT_HEALTH" or (event=="UNIT_FLAGS" and unit=="player") then
                M:SyncScope();M:Queue();return
            end
            if event=="GROUP_ROSTER_UPDATE" or event=="UNIT_PET" then M.rosterDirty=true;M:Queue();return end
            if event=="PLAYER_REGEN_DISABLED" then
                M:StopPreview();M.rosterDirty=true;M:UpdateInstance();M:Listen(M.active);M:Render()
            end
            if event=="PLAYER_REGEN_ENABLED" then
                K:CancelAfter("threat-refresh");M.queued=false;M.data=nil;M:Listen(M.active);M:Render();return
            end
            if event=="PLAYER_TARGET_CHANGED" then
                K:CancelAfter("threat-refresh");M.queued=false;M.data=nil;M:SyncScope();M:Render()
            end
            M:Queue()
        end)
    end
    self.events:UnregisterAllEvents()
    self.listeningScope=active and self:Scope() and true or false
    if active then
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA",
            "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do self.events:RegisterEvent(event) end
        if self.inInstance then
            -- Reload can precede the restored combat flag without another
            -- REGEN_DISABLED. Public unit events wake the same scoped queue;
            -- no health values, polling or out-of-combat threat reads.
            self.events:RegisterEvent("PLAYER_TARGET_CHANGED")
            self.events:RegisterUnitEvent("UNIT_HEALTH","target")
            self.events:RegisterUnitEvent("UNIT_FLAGS","player")
        end
        if self:Scope() then
            for _,event in ipairs({"GROUP_ROSTER_UPDATE","UNIT_PET"}) do self.events:RegisterEvent(event) end
            self.events:RegisterUnitEvent("UNIT_THREAT_LIST_UPDATE","target")
            self.events:RegisterUnitEvent("UNIT_THREAT_SITUATION_UPDATE","player")
            self.events:RegisterUnitEvent("UNIT_FLAGS","player","target")
        end
    elseif preview then
        self.events:RegisterEvent("PLAYER_REGEN_DISABLED");self.events:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end
function M:Apply()
    self:Style();local active=K.db.threat.enabled==true
    self.active=active;self.rosterDirty=true;self:UpdateInstance()
    if not active then
        K:CancelAfter("threat-refresh");self.queued=false;self.data=nil;self:StopPreview();self:Render()
    elseif InCombatLockdown() then self:Queue() else self.data=nil;self:Render() end
    self:Listen(active)
end
K:RegisterModule("ThreatDisplay",nil,function() M:Apply() end)
