local _,K=...
local L = K.L
local T={}
local Row={};Row.__index=Row
K.Totems=T
-- These are the recipient buffs, not the summon/cast spells or Windfury Weapon.
-- Forever source: wowsims/forever sim/shaman/spell_data_auto_gen.go.
T.definitions={
    {key="earth",name=L["大地之力图腾"],shortName=L.TOTEM_SHORT_EARTH,icon="Spell_Nature_EarthBindTotem",ids={8076,8162,8163,10441,25362}},
    {key="agility",name=L["风之优雅图腾"],shortName=L.TOTEM_SHORT_GRACE,icon="Spell_Nature_InvisibilityTotem",ids={8836,10626,25360}},
    {key="windfury",name=L["风怒图腾"],shortName=L.TOTEM_SHORT_WINDFURY,icon="Spell_Nature_Windfury",ids={8515,10609,10612}},
    {key="mana",name=L["法力之泉图腾"],shortName=L.TOTEM_SHORT_MANA,icon="Spell_Nature_ManaRegenTotem",ids={5677,10491,10493,10494}},
    {key="shout",name=L["战斗怒吼"],shortName=L.TOTEM_SHORT_SHOUT,icon="Ability_Warrior_BattleShout",ids={6673,5242,6192,11549,11550,11551,25289}},
    {key="trueshot",name=L["强击光环"],shortName=L.TOTEM_SHORT_TRUESHOT,icon="Ability_TrueShot",ids={19506,20905,20906}},
}
local coordinates={TOPLEFT={0,1},TOP={.5,1},TOPRIGHT={1,1},LEFT={0,.5},CENTER={.5,.5},RIGHT={1,.5},
    BOTTOMLEFT={0,0},BOTTOM={.5,0},BOTTOMRIGHT={1,0}}
local layoutTemplate="DisableUntrustedLayoutScriptsTemplate"
local sides={
    RIGHT={near="TOPLEFT",far="TOPRIGHT",bottomNear="BOTTOMLEFT",bottomFar="BOTTOMRIGHT",sign=1},
    LEFT={near="TOPRIGHT",far="TOPLEFT",bottomNear="BOTTOMRIGHT",bottomFar="BOTTOMLEFT",sign=-1},
}
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f=pcall(fn,...);if ok then return a,b,c,d,e,f end
end
local function yes(value) return K.Plain(value) and value==true end
local function showGlow(frame,animation,show)
    if not frame then return end
    frame:SetShown(show)
    if show then
        if not animation:IsPlaying() then animation:Play() end
    else
        animation:Stop()
    end
end
function T:UsesMana()
    local _,class=call(UnitClass,"player")
    return K.Plain(class) and class~="WARRIOR" and class~="ROGUE"
end
local function physicalTotems()
    local mode=K.CharacterStats:GetProfile().autoMode
    return mode=="melee" or mode=="ranged"
end
function T:Selection(single,shamans,warrior,hunter)
    local list={}
    local _,class=call(UnitClass,"player")
    if K.Plain(class) then
        if class=="WARRIOR" then warrior=false end
        if class=="HUNTER" then hunter=false end
    end
    local mana=self:UsesMana()
    local physical=physicalTotems()
    for _,def in ipairs(self.definitions) do
        local key=def.key
        if physical and (key=="shout" and warrior~=false or key=="trueshot" and hunter~=false)
            or shamans~=0 and ((key=="mana" and mana) or (physical and key=="agility" and not single)
                or (physical and (key=="earth" or key=="windfury"))) then
            list[#list+1]=def
        end
    end
    return list
end
function T:GrowthKey()
    return K.db.totems.missingOnly and "missingGrowth" or "growth"
end
function T:Growth()
    local direction=K.db.totems[self:GrowthKey()]
    return direction=="LEFT" and "LEFT" or "RIGHT"
end
function T:IconLayout(rows)
    local db=K.db.totems
    local size=math.floor(K.Clamp(db.size,16,100)+.5)
    local gap=K.Clamp(db.spacing,0,30)
    local width,height,positions=K.Movers:IconLayout(rows,size,gap,self:Growth())
    return width,height,positions,size,gap
end
function T:ScanScope()
    self.eligible=false
    self.shamanCount=0
    self.warrior,self.hunter=false,false
    local inside,kind=call(IsInInstance)
    if not yes(inside) or not K.Plain(kind) or (kind~="party" and kind~="raid") or not yes(call(IsInGroup)) then return end
    local count=math.floor(K.Clamp(call(GetNumGroupMembers),0,40))
    local raid=yes(call(IsInRaid))
    -- Count roster slots across all subgroups, regardless of connection or life state.
    for i=1,count do
        local class
        if raid then
            local _,_,_,_,_,token=call(GetRaidRosterInfo,i)
            if K.Plain(token) and type(token)=="string" then class=token end
        end
        if not class then
            local unit=raid and "raid"..i or (i==1 and "player" or "party"..(i-1))
            local _,token=call(UnitClass,unit)
            if K.Plain(token) then class=token end
        end
        if class=="SHAMAN" then self.shamanCount=math.min(2,self.shamanCount+1)
        elseif class=="WARRIOR" then self.warrior=true
        elseif class=="HUNTER" then self.hunter=true end
    end
    self.eligible=self.shamanCount>0 or self.physical and (self.warrior or self.hunter)
end
local function createRow(parent)
    local frame=CreateFrame("Frame",nil,parent)
    frame:Hide()
    return setmetatable({frame=frame,buttons={},tracking={}},Row)
end
function T:Create()
    if self.frame then return end
    local frame=CreateFrame("Frame","KzzRaidToolboxTotems",UIParent);self.frame=frame
    frame:SetFrameStrata("MEDIUM");frame:Hide()
    self.rows={}
    self.drag=K.Movers:Create(frame,self,function() return K.db.totems end,L["图腾增益"],"KzzRaidToolboxTotemsMover",
        function() return not self.inCombat and not InCombatLockdown() end)
end
function T:LabelSize(size)
    return math.floor(K.Clamp(size*.36,7,16)+.5)
end
-- Native aura regions belong to the client. Resize both labels through one font.
local labelFont=CreateFont("KzzRaidToolboxTotemLabelFont")
local function createLabel(parent,def)
    local label=parent:CreateFontString(nil,"OVERLAY")
    label:SetFontObject(labelFont)
    label:SetPoint("BOTTOM",parent,"BOTTOM",0,1)
    label:SetTextColor(.98,.98,.98);label:SetText(def.shortName)
    return label
end
function Row:Button(def)
    local b=self.buttons[def.key]
    if b then return b end
    local clip=CreateFrame("Frame",nil,self.frame,layoutTemplate)
    clip:EnableMouse(false);clip:SetClipsChildren(true)
    b=CreateFrame("Button",nil,clip,layoutTemplate);b:EnableMouse(true);b:Hide();b.key=def.key
    b.clip=clip
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetAllPoints(b)
    b.icon:SetTexture("Interface\\Icons\\"..def.icon);b.icon:SetTexCoord(.075,.925,.075,.925);b.icon:SetDesaturated(true)
    -- The clip keeps the halo in its own cell, where the native aura covers it on gain.
    b.glow,b.animation=K.ButtonGlow:CreateNative(b)
    b.glow:Hide()
    b.preview=CreateFrame("Frame",nil,b);b.preview:SetAllPoints(b);b.preview:SetFrameLevel(b:GetFrameLevel()+24)
    local background=b.preview:CreateTexture(nil,"BACKGROUND");background:SetAllPoints(b.preview);background:SetColorTexture(0,0,0,1)
    b.preview.icon=b.preview:CreateTexture(nil,"ARTWORK");b.preview.icon:SetAllPoints(b.preview)
    b.preview.icon:SetTexture("Interface\\Icons\\"..def.icon);b.preview.icon:SetTexCoord(.075,.925,.075,.925);b.preview:Hide()
    if def.shortName then
        local labelLayer=CreateFrame("Frame",nil,b)
        labelLayer:SetAllPoints(b);labelLayer:EnableMouse(false)
        labelLayer:SetFrameLevel(b:GetFrameLevel()+26)
        b.label=createLabel(labelLayer,def)
    end
    b:SetScript("OnEnter",function(owner)
        GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:AddLine(def.name,1,1,1);GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    self.buttons[def.key]=b;return b
end
local function createAuraContainer(parent,compact)
    local template="CustomAuraContainerTemplate"
    if compact then template=template..", "..layoutTemplate end
    local container=CreateFrame("AuraContainer",nil,parent,template)
    container:EnableMouse(false)
    container:SetEnabled(false)
    if container.SetAuraProcessingPolicy and CustomAuraContainerAuraProcessingPolicy then
        container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    end
    container:SetUnit("player")
    return container
end
local function auraCandidates(def)
    local ids={}
    for _,id in ipairs(def.ids) do ids[id]=true end
    return {includeSpellIDs=ids}
end
function Row:Track(container,active)
    if (self.tracking[container]==true)==active then return true end
    local ok,err=pcall(container.SetEnabled,container,active)
    -- A failed enable can leave a partial registration for Hide to release.
    if ok or active then self.tracking[container]=active or nil end
    if not ok then self.nativeError=K.Text(err) end
    return ok
end
function Row:TrackAuras(active)
    local ready=true
    if self.container and not self:Track(self.container,active and not self.missingOnly) then ready=false end
    for _,b in pairs(self.buttons) do
        if b.presence and not self:Track(b.presence,active and self.missingOnly and b.selected) then ready=false end
    end
    return ready
end
function Row:Prepare(def,b)
    local container=self.container
    if container and self.nativeSlots[def.key]~=nil then return true end
    local ok,err=pcall(function()
        if not container then
            container=createAuraContainer(self.frame)
            container:SetAllPoints(self.frame);container:SetFrameLevel(self.frame:GetFrameLevel()+16)
            self.container,self.nativeSlots=container,{}
        end
        container:AddAuraSlot(def.key,"HELPFUL",{candidateFilters=auraCandidates(def),initializeFrame=function(aura)
            -- The client owns these regions after the initializer returns.
            aura:SetAllPoints(b);aura:EnableMouse(false);aura:SetFrameLevel(container:GetFrameLevel()+1)
            local background=aura:CreateTexture(nil,"BACKGROUND")
            background:SetAllPoints(aura);background:SetColorTexture(0,0,0,1)
            local texture=aura:CreateTexture(nil,"ARTWORK")
            texture:SetAllPoints(aura)
            texture:SetTexture("Interface\\Icons\\"..def.icon)
            texture:SetTexCoord(.075,.925,.075,.925)
            if def.shortName then createLabel(aura,def) end
        end})
        self.nativeSlots[def.key]=true
    end)
    if not ok then self.nativeError=K.Text(err) end
    return ok
end
function Row:PlaceMissing(def,b,previous,side,size,step)
    local width,height=step+1,size+1
    local presence=b.presence
    -- The native group grows from 1x1 on a match. That closes the clip
    -- and leaves the next icon immediately after the last missing buff.
    if not presence then
        presence=createAuraContainer(self.frame,true)
        presence:SetSize(1,1)
        presence:SetPoint(side.far,previous,side.near,side.sign*width,0)
        presence:AddAuraGroup("present","HELPFUL",{
            candidateFilters=auraCandidates(def),maxFrameCount=1,
            layout={elementWidth=width,elementHeight=height},
            initializeFrame=function(slot) slot:EnableMouse(false) end,
        })
        b.presence=presence
    else
        if b.presenceWidth~=width or b.presenceHeight~=height then
            presence:SetAuraGroupLayout("present",{elementWidth=width,elementHeight=height})
        end
        presence:ClearAllPoints()
        presence:SetPoint(side.far,previous,side.near,side.sign*width,0)
    end
    b.presenceWidth,b.presenceHeight=width,height
    b.clip:SetPoint(side.near,presence,side.bottomFar,-side.sign*width,1)
    b.clip:SetPoint(side.bottomFar,previous,side.near,side.sign*size,-size)
    return presence
end
function T:Anchor()
    if self.moving then return end
    local db=K.db.totems;local old=coordinates[db.point] or coordinates.CENTER
    local point=(old[2]==0 and "BOTTOM" or old[2]==1 and "TOP" or "")..(self:Growth()=="LEFT" and "RIGHT" or "LEFT")
    if point~=db.point then
        local new=coordinates[point]
        db.x=K.Number(db.x,0)+(new[1]-old[1])*self.frame:GetWidth()
        db.y=K.Number(db.y,0)+(new[2]-old[2])*self.frame:GetHeight();db.point=point
    end
    self.drag:Position()
end
local function placeFixed(clip,frame,x,size)
    clip:SetPoint("TOPLEFT",frame,"TOPLEFT",x,0)
    clip:SetPoint("BOTTOMRIGHT",frame,"TOPLEFT",x+size,-size)
end
function Row:Layout(list)
    self:Hide()
    self.list=list
    self.missingOnly=K.db.totems.missingOnly==true
    local width,height,positions,size,gap=T:IconLayout(list)
    labelFont:SetFont(GameFontNormal:GetFont(),T:LabelSize(size),"OUTLINE")
    local frame=self.frame
    local side=sides[T:Growth()]
    frame:ClearAllPoints()
    frame:SetSize(width,height)
    frame:SetPoint(side.near,frame:GetParent(),side.near)
    self.ready=true;self.nativeError=nil

    local previous=frame
    for _,b in pairs(self.buttons) do b.selected=false end
    for _,def in ipairs(self.list) do
        local b=self:Button(def);b.selected=true
        b:SetSize(size,size);b:ClearAllPoints();b:SetPoint(side.bottomNear,b.clip,side.bottomNear)
        b.clip:ClearAllPoints()
        b.glow:SetScale(size/K.EdgeGlow.canvasSize)
        b:EnableMouse(not self.missingOnly)
        if self.missingOnly then
            if self.ready then
                local ok,result=pcall(self.PlaceMissing,self,def,b,previous,side,size,size+gap)
                if ok then previous=result else self.ready=false;self.nativeError=K.Text(result) end
            end
        else
            placeFixed(b.clip,frame,positions[def.key].x,size)
            if not self:Prepare(def,b) then self.ready=false end
        end
        b:Show()
    end
    if self.missingOnly and not self.ready then
        -- Keep the manual positioning preview usable even if native filtering failed.
        for _,def in ipairs(self.list) do
            local clip=self.buttons[def.key].clip
            clip:ClearAllPoints()
            placeFixed(clip,frame,positions[def.key].x,size)
        end
    end
    for _,b in pairs(self.buttons) do
        if not b.selected then
            showGlow(b.glow,b.animation,false)
            b:Hide()
        end
    end
    if not self.container then return end
    for key,enabled in pairs(self.nativeSlots) do
        local show=self.ready and not self.missingOnly and self.buttons[key].selected
        if show~=enabled then
            local ok,err=pcall(self.container.SetAuraSlotEnabled,self.container,key,show)
            if not ok then
                self.ready=false;self.nativeError=K.Text(err)
                break
            end
            self.nativeSlots[key]=show
        end
    end
end
function T:Layout()
    self:Create()
    local list=self:Selection()
    local width,height=self:IconLayout(list)
    if self.layoutReady then self:Anchor() end
    self.frame:SetSize(width,height);self.layoutReady=true;self:Anchor()
    if #list>0 and (not self.row or not self.row.container) and not InCombatLockdown() and C_AddOns and C_AddOns.LoadAddOn then
        pcall(C_AddOns.LoadAddOn,"Blizzard_AuraContainer")
    end
    -- Prepare the native aura layouts before combat. A roster change in combat
    -- selects a row without changing a protected aura container's contents.
    local prepared={}
    self:Hide()
    self.pool=self.pool or {}
    for n=0,2 do
        for bits=0,3 do
            local key=n*4+bits
            local set=self:Selection(n==1,n,bits%2==1,bits>=2)
            local ids={}
            for _,def in ipairs(set) do ids[#ids+1]=def.key end
            local signature=table.concat(ids,",")
            if not prepared[signature] then
                local row=self.pool[signature] or createRow(self.frame)
                self.pool[signature]=row
                row:Layout(set)
                prepared[signature]=row
            end
            self.rows[key]=prepared[signature]
        end
    end
    self.row=self.rows[11]
end
function Row:Hide()
    self:TrackAuras(false)
    for _,b in pairs(self.buttons) do
        showGlow(b.glow,b.animation,false)
        b.preview:Hide()
    end
    self.frame:Hide()
end
function T:Hide()
    if self.currentRow then self.currentRow:Hide();self.currentRow=nil end
    if self.drag then self.drag:Update(false) end
    if self.frame then self.frame:Hide() end
end
function Row:Display(preview)
    if not self:TrackAuras(not preview) then return false end
    for i,def in ipairs(self.list) do
        local b=self.buttons[def.key]
        local previewPresent=preview and not self.missingOnly and i%2==1
        b.preview:SetShown(previewPresent)
        showGlow(b.glow,b.animation,not previewPresent)
    end
    self.frame:Show()
    return true
end
function T:Display()
    if not self.active then self:Hide();return end
    local preview=not self.inCombat and (not K.db.totems.locked or self.previewUntil~=nil)
    local key=self.shamanCount*4+(self.warrior and 1 or 0)+(self.hunter and 2 or 0)
    local row=preview and self.row or self.rows[key]
    if self.currentRow and self.currentRow~=row then self.currentRow:Hide() end
    self.currentRow=row
    local show=preview or self.inCombat and self.eligible and row and row.ready
    if not show or not row or not row.list or #row.list==0 then self:Hide();return end
    if not row:Display(preview) then self:Hide();return end
    self.frame:Show();self.drag:Update(preview and not K.db.totems.locked)
end
function T:Listen(active)
    if self.listening==active then return end
    self.listening=active
    if not self.events then
        if not active then return end
        self.events=CreateFrame("Frame");self.events:SetScript("OnEvent",function(_,event) T:Event(event) end)
    end
    self.events:UnregisterAllEvents()
    if active then for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","GROUP_ROSTER_UPDATE",
        "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do self.events:RegisterEvent(event) end end
end
function T:Event(event)
    if event=="PLAYER_REGEN_DISABLED" then
        self.inCombat=true;self.previewUntil=nil;K:CancelAfter("totems-preview");self:ScanScope();self:Display()
    elseif event=="PLAYER_REGEN_ENABLED" then
        self.inCombat=false;self:Hide();self:Apply()
    else
        K:After("totems-scope",.1,function()
            if T.active then T:ScanScope();T:Display() end
        end)
    end
end
local function onProfile()
    if T.active and not InCombatLockdown() and T.physical~=physicalTotems() then T:Apply() end
end
function T:Apply()
    K:CancelAfter("totems-scope")
    self.active=K.db.totems.enabled
    self.inCombat=InCombatLockdown() and true or false
    if not self.active then
        K.CharacterStats:Unsubscribe(self)
        self.previewUntil=nil;K:CancelAfter("totems-preview");self:Hide();self:Listen(false);return
    end
    K.CharacterStats:Subscribe(self,onProfile)
    self.physical=physicalTotems()
    self:Listen(true);self:Layout();self:ScanScope();self:Display()
end
function T:Preview()
    if InCombatLockdown() then return end
    if not K.db.totems.enabled then K:Print(L["请先启用图腾增益。"]);return end
    self:Apply();self.previewUntil=GetTime()+10;self:Display()
    K:After("totems-preview",10,function() T.previewUntil=nil;T:Display() end)
end
function T:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do K.db.totems[key]=K.defaults.totems[key] end
    self:Apply()
end
K:RegisterModule("Totems",nil,function() T:Apply() end)
