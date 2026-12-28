local _,K=...
local L = K.L
local F={rows={},entries={},aliases={},dirty={},frameHooks=setmetatable({},{__mode="k"}),
    unitAttributes=setmetatable({},{__mode="k"})}
K.FrameBuffs=F
local B=K.TeamBuffs
local definitions={}
for _,def in ipairs(B.auraDefinitions) do definitions[def.key]=def end
local markIDs={}
for _,id in ipairs(definitions.mark.ids) do markIDs[id]=true end
local providers={DRUID={"mark"},MAGE={"intellect"},PRIEST={"fortitude","spirit"}}
local events={"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","GROUP_ROSTER_UPDATE","ADDON_LOADED","ADDON_RESTRICTION_STATE_CHANGED",
    "DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","CVAR_UPDATE","PLAYER_ROLES_ASSIGNED","ROLE_CHANGED_INFORM"}
local frameEvents={"FRAME_UNIT_ADDED","FRAME_UNIT_UPDATE","FRAME_UNIT_REMOVED"}
local frameOptions={ignorePlayerFrame=true,ignoreTargetFrame=true,ignoreTargettargetFrame=true,
    ignoreFocusFrame=true,ignoreBossFrame=true,ignorePartyTargetFrame=true,
    ignorePartyFrame=false,ignoreRaidFrame=false,returnAll=false}
local function word(value) return K.Plain(value) and type(value)=="string" and value~="" and value or nil end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...);if ok then return a,b end
end
local function suspended()
    if InCombatLockdown() then return true end
    if K.Travel and K.Travel.blocked then return true end
    local value=call(UnitAffectingCombat,"player")
    return not K.Plain(value) or value==true
end
local function yes(value) return K.Plain(value) and value==true end
local function visible(frame)
    if not K.Plain(frame) or (type(frame)~="table" and type(frame)~="userdata") then return false end
    return yes(call(frame.IsVisible or frame.IsShown,frame))
end
function F:Wanted(class,role)
    local list={}
    for _,key in ipairs(providers[self.class] or {}) do
        local excluded=(key=="intellect" or key=="spirit") and (not class or class=="WARRIOR" or class=="ROGUE")
            or key=="spirit" and class=="HUNTER"
        if not excluded then list[#list+1]=definitions[key] end
    end
    if self.class=="DRUID" and word(role)=="TANK" then list[#list+1]=definitions.thorns end
    return list
end

local function hideMark(icon)
    local layer=icon.markLayer
    if not layer then return end
    if layer.pulse then layer.pulse:Stop() end
    layer:Hide()
    if layer.markEnabled and pcall(layer.container.SetEnabled,layer.container,false) then layer.markEnabled=false end
end
function F:HideRow(row)
    for _,icon in pairs(row.icons) do hideMark(icon);K.ButtonGlow:Stop(icon);icon:Hide() end
    row:Hide()
end
function F:HideAll()
    for _,row in pairs(self.rows) do self:HideRow(row) end
end
function F:UnbindLibrary()
    local lib=self.library
    if lib and lib.UnregisterAllCallbacks then pcall(lib.UnregisterAllCallbacks,self) end
    self.library=nil
end
function F:BindLibrary()
    if self.paused or suspended() then return end
    local lib=call(LibStub and LibStub.GetLibrary,LibStub,"LibGetFrame-1.0",true)
    if not K.Plain(lib) or type(lib)~="table" or type(lib.GetUnitFrame)~="function" then lib=nil end
    if self.library==lib then return end
    self:UnbindLibrary();self.library=lib
    if lib and lib.RegisterCallback then
        for _,event in ipairs(frameEvents) do
            pcall(lib.RegisterCallback,self,event,function(_,frame) F:FrameChanged(frame) end)
        end
    end
end
function F:FrameUnit(frame)
    for _=1,3 do
        if not K.Plain(frame) or (type(frame)~="table" and type(frame)~="userdata") then return nil end
        -- A secure group button can be reassigned before oUF's cached .unit
        -- field catches up. Read the current public attribute first.
        local raw=call(frame.GetAttribute,frame,"unit")
        if not K.Plain(raw) then return nil,true,frame end
        if raw~=nil then
            local unit=word(raw)
            if not unit then return nil,true,frame end
            self.unitAttributes[frame]=true;return unit,false,frame
        end
        -- An explicitly cleared unit must not revive a cached old occupant.
        if self.unitAttributes[frame] then return nil,true,frame end
        raw=frame.unit
        if not K.Plain(raw) then return nil,true,frame end
        if raw==nil then raw=frame.__unit end
        if not K.Plain(raw) then return nil,true,frame end
        local unit=word(raw)
        if unit then return unit,false,frame end
        frame=call(frame.GetParent,frame)
    end
end
function F:FrameChanged(frame,unitChanged)
    if not self.active or self.paused or not self.grouped then return end
    if suspended() then self:Pause();return end
    if not K.Plain(frame) or (type(frame)~="table" and type(frame)~="userdata") then return end
    -- LibGetFrame also reports nameplates and unrelated frames. Only group
    -- buttons we use, or newly available group buttons, can change this layout.
    local watched=self.frameHooks[frame]
    local unit=self:FrameUnit(frame)
    if not watched and (not unit or not self.aliases[unit] or self:IsPersonalFrame(frame)) then return end
    if unitChanged then self.unitAttributes[frame]=true end
    local affected,changed=false,false
    for _,entry in pairs(self.entries) do
        if entry.frame==frame or entry.owner==frame then
            affected=true
            -- Repeated OnShow / same-unit attributes are common in unit frame
            -- updates. Keep the icon and its animation when binding is valid.
            if not self:Matches(entry.frame,entry,true) then
                local row=self.rows[entry.unit]
                if row then self:HideRow(row) end
                entry.frame=nil;entry.owner=nil;changed=true
            end
        end
    end
    if affected and not changed then return end
    if not affected and not (unit and self.aliases[unit]) then return end
    self.retries=0;K:CancelAfter("frame-buffs-layout");self:Queue(nil,true)
end
function F:WatchFrame(frame)
    if not K.Plain(frame) or (type(frame)~="table" and type(frame)~="userdata")
        or self.frameHooks[frame] or type(frame.HookScript)~="function" then return end
    self.frameHooks[frame]=true
    -- Post-script observers only: never replace handlers, set secure attributes
    -- or move group buttons. Closed/paused observers return without data reads.
    pcall(frame.HookScript,frame,"OnAttributeChanged",function(owner,attribute)
        if not F.active or F.paused or not F.grouped then return end
        if K.Plain(attribute) and attribute=="unit" then F:FrameChanged(owner,true) end
    end)
    pcall(frame.HookScript,frame,"OnShow",function(owner) F:FrameChanged(owner) end)
    pcall(frame.HookScript,frame,"OnHide",function(owner) F:FrameChanged(owner) end)
end
function F:Matches(frame,entry,trusted)
    if not visible(frame) then return false end
    local unit,secret=self:FrameUnit(frame)
    if secret then return false end
    if unit==entry.unit then return true end
    if unit then return entry.guid~=nil and word(call(UnitGUID,unit))==entry.guid end
    return trusted and entry.guid~=nil or false
end
function F:IsPersonalFrame(frame)
    for _=1,4 do
        if not K.Plain(frame) or (type(frame)~="table" and type(frame)~="userdata") then return false end
        local name=word(call(frame.GetName,frame))
        if frame==PlayerFrame or frame==_G.oUF_Player or name=="PlayerFrame" or name=="oUF_Player"
            or name=="oUF_PlayerPlate" then return true end
        frame=call(frame.GetParent,frame)
    end
    return false
end
local function visitGroupFrames(raid,add)
    local function header(name,limit)
        local parent=_G[name]
        if not visible(parent) or type(parent.GetChildren)~="function" then return end
        local ok,children=pcall(function() return {parent:GetChildren()} end)
        if ok then for i=1,math.min(limit,#children) do add(children[i]) end end
    end
    -- Known group headers also cover unnamed/reordered secure children.
    -- Never enumerate UIParent or fall back to the standalone player frame.
    local function partyFrames()
        header("oUF_Party",8)
        for i=1,5 do add(_G["oUF_PartyUnitButton"..i]) end
        for i=1,5 do
            add(_G["CompactPartyFrameMember"..i])
            add(PartyFrame and PartyFrame["MemberFrame"..i])
            add(_G["PartyMemberFrame"..i])
        end
    end
    local function raidFrames()
        header("oUF_Raid",48)
        for group=1,8 do header("oUF_Raid"..group,8) end
        for group=1,8 do for member=1,5 do add(_G["oUF_Raid"..group.."UnitButton"..member]) end end
        for i=1,40 do add(_G["oUF_RaidUnitButton"..i]) end
        for i=1,40 do add(_G["CompactRaidFrame"..i]) end
        for group=1,8 do for member=1,5 do add(_G["CompactRaidGroup"..group.."Member"..member]) end end
    end
    if raid then raidFrames();partyFrames() else partyFrames();raidFrames() end
end
function F:CollectFrames(raid)
    local candidates,seen={},{}
    local function add(frame)
        if K.Plain(frame) and frame~=nil and not seen[frame] and visible(frame) then seen[frame]=true;candidates[#candidates+1]=frame end
    end
    visitGroupFrames(raid,add)
    self.nativeUnits={};self.nativeGUIDs={}
    for _,frame in ipairs(candidates) do
        local unit,_,owner=self:FrameUnit(frame)
        if unit then
            self:WatchFrame(frame)
            if owner and owner~=frame then self:WatchFrame(owner) end
            local guid=word(call(UnitGUID,unit))
            if not self.nativeUnits[unit] then self.nativeUnits[unit]=frame end
            if guid and not self.nativeGUIDs[guid] then self.nativeGUIDs[guid]=frame end
        end
    end
end
function F:FindFrame(entry)
    local frame=self.nativeUnits[entry.unit] or self.nativeGUIDs[entry.guid]
    if self:Matches(frame,entry,false) then return frame end
    if self.library then
        frame=call(self.library.GetUnitFrame,entry.unit,frameOptions)
        if not self:IsPersonalFrame(frame) and self:Matches(frame,entry,true) then return frame end
    end
end
function F:BindFrame(entry,frame)
    entry.frame=frame;entry.owner=nil
    if not frame then return end
    local _,_,owner=self:FrameUnit(frame)
    entry.owner=owner or frame
    self:WatchFrame(frame)
    if owner and owner~=frame then self:WatchFrame(owner) end
end
function F:BuildRoster()
    if self.paused or suspended() then return end
    local previous=self.entries
    self.entries={};self.aliases={};self.dirty={};self.rosterDirty=false
    self.allDirty=true;self.waitingFrames=false
    local inside,kind=call(IsInInstance)
    local battleground=yes(inside) and word(kind)=="pvp"
    self.battleground=battleground
    local instanceCategory=battleground and LE_PARTY_CATEGORY_INSTANCE
    local category=instanceCategory and yes(call(IsInGroup,instanceCategory)) and instanceCategory or nil
    if not category and not yes(call(IsInGroup)) then
        self:HideAll();self.grouped=false;self:UnbindLibrary();self.nativeUnits={};self.nativeGUIDs={};self:Listen();return
    end
    self.grouped=true;self:BindLibrary()
    local count=math.floor(K.Clamp(call(GetNumGroupMembers,category),0,40))
    local raid=yes(call(IsInRaid,category))
    self:CollectFrames(raid)
    local ownGUID=word(call(UnitGUID,"player"))
    local function add(unit)
        local guid=word(call(UnitGUID,unit));local _,class=call(UnitClass,unit);class=word(class)
        -- A visible battleground group slot can be usable even while identity is restricted.
        if (not guid or not class) and not (battleground and yes(call(UnitExists,unit))) then return end
        local role=self.class=="DRUID" and word(call(UnitGroupRolesAssigned,unit)) or nil
        local list=self:Wanted(class,role)
        if #list==0 then return end
        local old=previous[unit]
        -- Rebuild token-only rows on roster changes instead of inheriting the old occupant.
        local entry=guid and old and old.guid==guid and old or {unit=unit,guid=guid}
        entry.class=class;entry.wanted=list
        local frame=self:FindFrame(entry)
        if old~=entry or entry.frame~=frame then
            local row=self.rows[unit];if row then self:HideRow(row) end
        end
        self:BindFrame(entry,frame)
        if not entry.frame then self.waitingFrames=true end
        self.entries[unit]=entry;self.aliases[unit]=entry
        if (ownGUID and guid==ownGUID) or (battleground and not guid and yes(call(UnitIsUnit,unit,"player"))) then
            self.aliases.player=entry
        end
    end
    if raid then for i=1,count do add("raid"..i) end
    else add("player");for i=1,math.min(4,math.max(0,count-1)) do add("party"..i) end end
    for unit in pairs(previous) do
        if not self.entries[unit] and self.rows[unit] then self:HideRow(self.rows[unit]) end
    end
    if not B.lookupsReady then B:PrepareLookups() end
    self:Listen()
end
function F:CreateRow(unit)
    local row=self.rows[unit]
    if row then return row end
    -- Independent, mouse-transparent overlay: never alter the healing button.
    row=CreateFrame("Frame",nil,UIParent);row:EnableMouse(false);row.icons={};row:Hide()
    self.rows[unit]=row
    return row
end
function F:ShowMarkFallback(icon,unit)
    if icon.markLayer==false or not icon.SetIsFrameBuffer or not icon.SetFlattensRenderLayers then return false end
    if self.markTemplateLoaded==nil then
        self.markTemplateLoaded=yes(call(C_AddOns and C_AddOns.LoadAddOn,"Blizzard_AuraContainer"))
    end
    if not self.markTemplateLoaded then return false end
    local layer=icon.markLayer
    if not layer then
        layer=CreateFrame("Frame",nil,icon);layer:Hide();layer:EnableMouse(false)
        layer:SetAllPoints(icon)
        local ok=pcall(function()
            -- Only the client draws the matching aura. Its transparent pixels
            -- clear the reminder on this isolated surface when the buff is present.
            layer:SetFlattensRenderLayers(true);layer:SetIsFrameBuffer(true)
            local texture=layer:CreateTexture(nil,"ARTWORK");texture:SetAllPoints(icon)
            texture:SetTexture("Interface\\Icons\\"..definitions.mark.icon);texture:SetTexCoord(.075,.925,.075,.925)
            layer.glow,layer.pulse=K.ButtonGlow:CreateNative(layer)
            local container=CreateFrame("AuraContainer",nil,layer,"CustomAuraContainerTemplate")
            layer.container=container
            container:EnableMouse(false);container:SetAllPoints(layer);container:SetFrameLevel(layer.glow:GetFrameLevel()+2)
            container:SetEnabled(false)
            container:AddAuraSlot("mark","HELPFUL",{candidateFilters={includeSpellIDs=markIDs},
                initializeFrame=function(button)
                    button:EnableMouse(false);button:SetAllPoints(container)
                    local clear=button:CreateTexture(nil,"OVERLAY");clear:SetAllPoints(button)
                    clear:SetColorTexture(0,0,0,0);clear:SetBlendMode("DISABLE")
                end})
        end)
        icon.markLayer=ok and layer or false
        if not ok then return false end
    end
    if layer.unit~=unit then
        if not pcall(layer.container.SetUnit,layer.container,unit) then hideMark(icon);return false end
        layer.unit=unit
    end
    if not layer.markEnabled then
        if not pcall(layer.container.SetEnabled,layer.container,true) then return false end
        layer.markEnabled=true
    end
    layer.glow:SetScale(icon:GetWidth()/K.EdgeGlow.canvasSize)
    layer:Show()
    if not layer.pulse:IsPlaying() then layer.pulse:Play() end
    return true
end
function F:Paint(entry,missing,nativeMark)
    if self.paused or suspended() then self:Pause();return end
    local row=self.rows[entry.unit]
    if #missing==0 or not self:Matches(entry.frame,entry,true) then
        if row then self:HideRow(row) end
        return
    end
    row=row or self:CreateRow(entry.unit)
    local size=math.floor(K.Clamp(K.db.frameBuffs.size,10,60)+.5)
    local shown=0
    row:ClearAllPoints();row:SetPoint("CENTER",entry.frame,"CENTER",0,0)
    local strata=word(call(entry.frame.GetFrameStrata,entry.frame)) or "MEDIUM"
    row:SetFrameStrata(strata);row:SetFrameLevel(K.Number(call(entry.frame.GetFrameLevel,entry.frame),1)+10)
    for _,def in ipairs(missing) do
        local index=shown+1
        local icon=row.icons[index]
        if not icon then
            icon=CreateFrame("Frame",nil,row);icon:EnableMouse(false)
            icon.texture=icon:CreateTexture(nil,"ARTWORK");icon.texture:SetAllPoints(icon)
            icon.texture:SetTexCoord(.075,.925,.075,.925)
            row.icons[index]=icon
        end
        local fallback=nativeMark and def.key=="mark"
        icon:SetSize(size,size)
        if not fallback or self:ShowMarkFallback(icon,entry.unit) then
            icon.key=def.key;icon:ClearAllPoints()
            icon:SetPoint("LEFT",row,"LEFT",(index-1)*(size+2),0)
            if fallback then
                icon.texture:Hide();K.ButtonGlow:Stop(icon)
            else
                hideMark(icon);icon.texture:Show()
                icon.texture:SetTexture("Interface\\Icons\\"..def.icon)
            end
            icon:Show();shown=index
            if not fallback then K.ButtonGlow:Start(icon) end
        end
    end
    for i=shown+1,#row.icons do
        local icon=row.icons[i];hideMark(icon);K.ButtonGlow:Stop(icon);icon:Hide()
    end
    if shown>0 then row:SetSize(shown*(size+2)-2,size) end
    row:SetShown(shown>0)
end
function F:UpdateUnit(entry)
    if self.paused or suspended() then self:Pause();return end
    local row=self.rows[entry.unit]
    local valid
    if entry.guid then valid=word(call(UnitGUID,entry.unit))==entry.guid
    else valid=yes(call(UnitExists,entry.unit)) end
    if not valid then
        if row then self:HideRow(row) end
        self:Queue(nil,true);return
    end
    local dead=call(UnitIsDeadOrGhost,entry.unit)
    if not K.Plain(dead) or dead~=false or not yes(call(UnitIsConnected,entry.unit)) or not yes(call(UnitIsVisible,entry.unit)) then
        if row then self:HideRow(row) end
        return
    end
    if not self:Matches(entry.frame,entry,true) then
        if row then self:HideRow(row) end
        if entry.frame then self:FrameChanged(entry.owner or entry.frame) end
        self.waitingFrames=true;return
    end
    local states=not self.previewUntil and B:ReadUnitAuras(entry.unit,entry.wanted,false) or nil
    local missing={}
    local nativeMark=false
    for _,def in ipairs(entry.wanted) do
        local state=states and states[def.key]
        if self.previewUntil or state and state.known and not state.present then missing[#missing+1]=def
        elseif self.battleground and def.key=="mark" and not (state and state.known) then
            nativeMark=true;missing[#missing+1]=def
        end
    end
    self:Paint(entry,missing,nativeMark)
end
function F:Schedule()
    if self.queued or self.paused or not self.active then return end
    self.queued=true;K:After("frame-buffs-refresh",.15,function() F:Begin() end)
end
function F:Queue(unit,roster)
    if not self.active then return end
    if self.paused or suspended() then self:Pause();return end
    if roster then self.rosterDirty=true;self.allDirty=true
    elseif unit then
        unit=word(unit);local entry=unit and self.aliases[unit]
        if not entry then return end
        self.dirty[entry.unit]=true
    else self.allDirty=true end
    self:Schedule()
end
function F:Begin()
    self.queued=false
    if not self.active then return end
    if self.paused or suspended() then self:Pause();return end
    if self.busy then return end
    if self.rosterDirty then self:BuildRoster() end
    self.work={}
    for unit,entry in pairs(self.entries) do
        if self.allDirty or self.dirty[unit] then self.work[#self.work+1]=entry end
    end
    self.dirty={};self.allDirty=false;self.cursor=1;self.busy=true;self:Batch()
end
function F:Batch()
    if not self.active or self.paused or suspended() then self:Pause();return end
    for _=1,4 do
        local entry=self.work and self.work[self.cursor]
        if not entry then break end
        self.cursor=self.cursor+1;self:UpdateUnit(entry)
    end
    if self.work and self.cursor<=#self.work then K:After("frame-buffs-batch",.01,function() F:Batch() end)
    else
        self.work=nil;self.busy=false
        if self.rosterDirty or self.allDirty or next(self.dirty) then self:Schedule() end
        if self.waitingFrames and (self.retries or 0)<3 then
            self.retries=(self.retries or 0)+1
            K:After("frame-buffs-layout",self.retries*.4,function() F:Queue(nil,true) end)
        end
    end
end
function F:Listen()
    local mode=not self.active and "off" or self.paused and "paused" or self.grouped and "group" or "idle"
    if mode==self.eventMode then return end
    if not self.events then
        if mode=="off" then return end
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,unit) F:Event(event,unit) end)
    end
    self.events:UnregisterAllEvents();self.eventMode=mode
    if mode=="off" then return end
    self.events:RegisterEvent("PLAYER_REGEN_ENABLED")
    if mode=="paused" then return end
    self.events:RegisterEvent("PLAYER_REGEN_DISABLED")
    for _,event in ipairs(events) do pcall(self.events.RegisterEvent,self.events,event) end
    if mode=="group" then
        for _,event in ipairs({"UNIT_AURA","UNIT_CONNECTION","UNIT_FLAGS"}) do self.events:RegisterEvent(event) end
    end
end
function F:CancelWork()
    for _,key in ipairs({"refresh","batch","layout","preview"}) do K:CancelAfter("frame-buffs-"..key) end
    self.queued=false;self.busy=false;self.work=nil;self.dirty={};self.allDirty=false;self.previewUntil=nil
end
function F:Pause()
    self.paused=true;self.rosterDirty=true;self:CancelWork();self:HideAll();self:UnbindLibrary();self:Listen()
end
function F:Event(event,unit)
    if event~="PLAYER_REGEN_ENABLED" and suspended() then self:Pause();return end
    if event=="PLAYER_REGEN_DISABLED" then self:Pause()
    elseif event=="PLAYER_REGEN_ENABLED" then self:Apply()
    elseif event=="UNIT_AURA" or event=="UNIT_CONNECTION" or event=="UNIT_FLAGS" then
        if not self.previewUntil then self:Queue(unit) end
    elseif event=="CVAR_UPDATE" then
        local name=word(unit)
        if name and (name:lower():find("raid",1,true) or name:lower():find("party",1,true)) then
            self.retries=0;self:Queue(nil,true)
        end
    else self.retries=0;self:Queue(nil,true) end
end
-- EUI can customize party indicators independently from the raid profile.
function F:AvoidEUI()
    local frames=_G.EllesmereUIRaidFrames
    local profile=K:EllesmereActive() and frames and frames.db and frames.db.profile
    if not profile then return false end
    local sync=profile.partySyncSections
    if profile.showMissingBuffs~=false then return true end
    return sync and sync.indicators==false and profile.party_showMissingBuffs==true or false
end
function F:SyncEUI()
    if self.avoiding~=self:AvoidEUI() then
        self:Apply()
        K:Signal("SETTINGS")
    end
end
function F:Apply()
    local frames=_G.EllesmereUIRaidFrames
    if frames and not self.euiHooked and type(frames.UpdateAllFrames)=="function" then
        self.euiHooked=true
        hooksecurefunc(frames,"UpdateAllFrames",function()
            K:After("frame-buffs-eui",.1,function() F:SyncEUI() end)
        end)
    end
    self.avoiding=self:AvoidEUI()
    local preview=self.previewUntil
    self:CancelWork()
    if self.avoiding or not K.db.frameBuffs.enabled then
        self:HideAll();self.active=false;self.paused=false;self:UnbindLibrary();self:Listen();return
    end
    self.active=true
    if suspended() then self:Pause();return end
    self.paused=false
    local _,class=call(UnitClass,"player");self.class=word(class)
    if not providers[self.class] then self:HideAll();self.active=false;self:UnbindLibrary();self:Listen();return end
    self.retries=0;self.rosterDirty=true;self:BuildRoster();self:Listen();self:Schedule()
    if preview and preview>GetTime() and self.grouped then
        self.previewUntil=preview
        K:After("frame-buffs-preview",preview-GetTime(),function() F.previewUntil=nil;F:Queue() end)
    end
end
function F:Preview()
    if self:AvoidEUI() or suspended() then return end
    if not K.db.frameBuffs.enabled then K:Print(L["请先启用 Buff 团队框架。"]);return end
    self:Apply()
    if not self.active or not self.grouped then K:Print(L["请在队伍／团队框架可见时预览。"]);return end
    self.previewUntil=GetTime()+10;self:Queue()
    K:After("frame-buffs-preview",10,function() F.previewUntil=nil;F:Queue() end)
end
K:RegisterModule("FrameBuffs",function()
    K:Subscribe("TRAVEL",F,function() F:Apply() end)
    K:On("ADDON_LOADED",F,function(_,name)
        if name=="EllesmereUIRaidFrames" then F:Apply();K:Signal("SETTINGS") end
    end)
end,function() F:Apply() end)

do
    local Focus={owned=setmetatable({},{__mode="k"}),known=setmetatable({},{__mode="k"})}
    K.FrameFocus=Focus
    local attribute="shift-type1"
    local worldBinding,worldButtonName="SHIFT-BUTTON1","KzzRaidToolboxMouseoverFocus"
    local singleUnits={player=true,pet=true,target=true,targettarget=true,focus=true,focustarget=true}
    local nativeFrames={"PlayerFrame","PetFrame","TargetFrame","TargetFrameToT","TargetFrameToTButton",
        "FocusFrame","FocusFrameToT"}

    local function isUnitButton(frame)
        return K.Plain(frame) and (type(frame)=="table" or type(frame)=="userdata")
            and yes(call(frame.IsObjectType,frame,"Button")) and not yes(call(frame.IsForbidden,frame))
            and yes(call(frame.IsProtected,frame))
    end

    local function modified(frame,name)
        return call(SecureButton_GetModifiedAttribute,frame,name,"LeftButton","shift-","1")
    end

    local function hasValue(value)
        return not K.Plain(value) or value~=nil
    end

    local function installedFocus(frame)
        local value=frame:GetAttribute(attribute)
        return not yes(frame.focuser) and K.Plain(value) and value=="focus"
    end

    local function nativeBindingInUse()
        local profile=call(C_ClickBindings and C_ClickBindings.GetProfileInfo)
        if not K.Plain(profile) or type(profile)~="table" then return false end
        for _,binding in ipairs(profile) do
            local modifiers=K.Number(binding.modifiers)
            -- Left Shift, right Shift and the normalized Shift mask.
            if word(binding.button)=="LeftButton" and (modifiers==1 or modifiers==2 or modifiers==3) then
                return true
            end
        end
        return false
    end

    function Focus:Bind(frame)
        if not isUnitButton(frame) then return end
        if self.owned[frame] and installedFocus(frame) then return end
        self.owned[frame]=nil
        local unit=word(frame:GetAttribute("unit")) or word(modified(frame,"unit"))
        if not unit or not (singleUnits[unit] or unit:match("^party%d+$") or unit:match("^party%d+target$")
            or unit:match("^raid%d+$") or unit:match("^partypet%d+$") or unit:match("^raidpet%d+$")
            or unit:match("^boss%d+$") or unit:match("^arena%d+$")) then return end
        if yes(frame.focuser) or hasValue(frame:GetAttribute(attribute))
            or hasValue(frame:GetAttribute("shift-type*")) or hasValue(frame:GetAttribute("modifiers")) then return end
        -- Leave existing secure click casts and reaction-dependent buttons in control.
        local action=modified(frame,"type")
        if not K.Plain(action) or (action~=nil and action~="target") or hasValue(modified(frame,"helpbutton"))
            or hasValue(modified(frame,"harmbutton")) or hasValue(modified(frame,"downbutton")) then return end
        frame:SetAttribute(attribute,"focus")
        self.owned[frame]=true
    end

    function Focus:ApplyWorldBinding(enabled)
        if not enabled then
            if self.worldBound then
                ClearOverrideBindings(self.worldButton)
                self.worldBound=false
            end
            return
        end
        if not self.worldButton then
            local button=CreateFrame("Button",worldButtonName,UIParent,"SecureActionButtonTemplate")
            button:RegisterForClicks("LeftButtonUp","LeftButtonDown")
            button:SetAttribute("type1","macro")
            button:SetAttribute("macrotext1","/focus [@mouseover,exists]\n/clearfocus [@mouseover,noexists]")
            self.worldButton=button
        end
        if not self.worldBound or GetBindingAction(worldBinding,true)~="CLICK "..worldButtonName..":LeftButton" then
            SetOverrideBindingClick(self.worldButton,true,worldBinding,worldButtonName,"LeftButton")
            self.worldBound=true
        end
    end

    function Focus:Apply()
        if InCombatLockdown() then return end
        local enabled=K.db.frameFocus.enabled
        self:ApplyWorldBinding(enabled)
        if not enabled or nativeBindingInUse() then
            for frame in pairs(self.owned) do
                if isUnitButton(frame) and installedFocus(frame) then frame:SetAttribute(attribute,nil) end
                self.owned[frame]=nil
            end
            return
        end

        local seen={}
        local function add(frame)
            if not K.Plain(frame) or frame==nil or seen[frame] then return end
            seen[frame]=true
            self:Bind(frame)
        end
        for _,name in ipairs(nativeFrames) do add(_G[name]) end
        for i=1,5 do add(_G["Boss"..i.."TargetFrame"]);add(_G["ArenaEnemyFrame"..i]) end
        visitGroupFrames(IsInRaid(),add)
        -- NDui/oUF and other click-cast-compatible frames register here.
        if type(ClickCastFrames)=="table" then for frame in pairs(ClickCastFrames) do add(frame) end end
        for frame in pairs(self.known) do add(frame) end
    end

    local function queueFocus()
        if not K.db.frameFocus.enabled and not Focus.worldBound and not next(Focus.owned) then return end
        K:After("quick-focus",0,function() Focus:Apply() end)
    end

    K:RegisterModule("FrameFocus",function()
        -- Native compact frames may be created after login or recycled for a new unit.
        -- Apply after the caller has finished setting up its own bindings.
        if type(SecureUnitButton_OnLoad)=="function" then
            hooksecurefunc("SecureUnitButton_OnLoad",function(frame)
                if not isUnitButton(frame) then return end
                Focus.known[frame]=true
                queueFocus()
            end)
        end
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","ADDON_LOADED",
            "PLAYER_REGEN_ENABLED","UPDATE_BINDINGS","ACTIVE_TALENT_GROUP_CHANGED","PLAYER_SPECIALIZATION_CHANGED"}) do
            K:On(event,Focus,queueFocus)
        end
        if C_ClickBindings then
            for _,method in ipairs({"SetProfileByInfo","ResetCurrentProfile"}) do
                if type(C_ClickBindings[method])=="function" then hooksecurefunc(C_ClickBindings,method,queueFocus) end
            end
        end
    end,function() Focus:Apply() end)
end
