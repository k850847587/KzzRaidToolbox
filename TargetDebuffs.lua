local _,K=...
local L = K.L
local P={}
local function instance(key,category,label,frameName,timerKey)
    return setmetatable({buttons={},key=key,category=category,label=label,frameName=frameName,timerKey=timerKey},{__index=P})
end
local D=instance("targetDebuffs","output",L["目标 Debuff · 输出"],"KzzRaidToolboxTargetDebuffs","target-debuff-preview")
local R=instance("targetDebuffMitigation","mitigation",L["目标 Debuff · 减伤"],"KzzRaidToolboxTargetMitigation","target-mitigation-preview")
D.mitigation=R
K.TargetDebuffs,K.TargetDebuffMitigation=D,R
local instances={D,R}
local watcher={}
-- Actual target aura IDs, including the Forever replacement for Curse of Elements.
P.definitions={
    {key="armor",category="physical",providers={"WARRIOR","ROGUE"},name=L["破甲（战士／盗贼）"],icon="Ability_Warrior_Sunder",variants={
        {key="sunder",ids={7386,7405,8380,11596,11597},stacks=true},
        {key="expose",ids={8647,8649,8650,11197,11198}}}},
    {key="faerie",category="physical",providers={"DRUID"},name=L["精灵之火"],icon="Spell_Nature_FaerieFire",variants={
        {key="faerie",ids={770,778,9749,9907}}}},
    {key="recklessness",category="physical",providers={"WARLOCK"},name=L["鲁莽诅咒"],icon="Spell_Shadow_UnholyStrength",variants={
        {key="recklessness",ids={704,7658,7659,11717}}}},
    {key="elements",category="magic",providers={"WARLOCK"},name=L["元素诅咒"],icon="Spell_Shadow_ChillTouch",variants={
        {key="elements",ids={440892,1311676,1311677,1311680}}}},
    {key="demoralizing",category="mitigation",providers={"DRUID","WARRIOR","PALADIN","WARLOCK"},name=L["挫志（熊／战士／辩护／虚弱）"],icon="Ability_Druid_DemoralizingRoar",variants={
        {key="demoralizing",ids={99,1735,9490,9747,9898,1160,6190,11554,11555,11556,440667,
            702,1108,6205,7646,11707,11708}}}},
    {key="thunderClap",category="mitigation",providers={"WARRIOR"},name=L["雷霆一击"],icon="Spell_Nature_ThunderClap",variants={
        {key="thunderClap",ids={6343,8198,8204,8205,11580,11581}}}},
    {key="mortal",category="mitigation",providers={"WARRIOR","ROGUE"},name=L["致死效果"],icon="Ability_Warrior_SavageBlow",variants={
        {key="mortalStrike",ids={12294,21551,21552,21553}},
        {key="woundPoison",ids={13218,13222,13223,13224}}}},
    {key="wisdom",category="mitigation",providers={"PALADIN"},name=L["智慧审判"],icon="Spell_Holy_RighteousnessAura",variants={
        {key="wisdom",ids={20186,20354,20355}}}},
    {key="light",category="mitigation",providers={"PALADIN"},name=L["圣光审判"],icon="Spell_Holy_HealingAura",variants={
        {key="light",ids={20185,20344,20345,20346}}}},
}
function P:Config() return K.db[self.key] end
function P:Enabled() return K.db.targetDebuffs.enabled end
function R:Enabled() return D:Enabled() and self:Config().enabled end
local function migrate()
    local db,mitigation=K.db.targetDebuffs,K.db.targetDebuffMitigation
    if db.splitGrowthVersion==1 then return end
    for _,key in ipairs({"point","relative","x","y","growth"}) do mitigation[key]=db[key] end
    if db.growth=="UP" or db.growth=="DOWN" then
        mitigation.x=K.Number(db.x,0)+K.Number(db.size,31)+K.Number(db.spacing,3)
    else
        mitigation.y=K.Number(db.y,0)-K.Number(db.size,31)-K.Number(db.spacing,3)
    end
    db.splitGrowthVersion=1
end
local coordinates={TOPLEFT={0,1},TOP={.5,1},TOPRIGHT={1,1},LEFT={0,.5},CENTER={.5,.5},RIGHT={1,.5},
    BOTTOMLEFT={0,0},BOTTOM={.5,0},BOTTOMRIGHT={1,0}}
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...);if ok and K.Plain(value) then return value end
end
local function font(parent,anchor)
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    label:SetFont(GameFontNormal:GetFont(),14,"THICKOUTLINE");label:SetTextColor(1,1,1)
    label:SetJustifyH("RIGHT")
    label:SetPoint("TOPRIGHT",anchor or parent,"TOPRIGHT",2,-1)
    return label
end
local function seconds(parent)
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    local yellow=NORMAL_FONT_COLOR or {r=1,g=.82,b=0}
    label:SetFont(GameFontNormal:GetFont(),14,"THICKOUTLINE");label:SetTextColor(yellow.r,yellow.g,yellow.b)
    label:SetPoint("CENTER",parent,"CENTER",0,0);label:SetText("")
    return label
end
function P:SecondsBinding()
    if self.secondsBinding then return self.secondsBinding end
    local formatter=C_StringUtil.CreateNumericRuleFormatter()
    formatter:SetBreakpoints({{threshold=0,format="%d",step=1,rounding=Enum.NumericRuleFormatRounding.Up}})
    local yellow=NORMAL_FONT_COLOR or {r=1,g=.82,b=0}
    local color=CreateColor(yellow.r,yellow.g,yellow.b,1)
    local curve=C_CurveUtil.CreateColorCurve();curve:AddPoint(0,color);curve:AddPoint(1,color)
    local binding=C_DurationUtil.CreateDurationTextBinding()
    binding:SetFormatter(formatter);binding:SetTextColorCurve(curve,Enum.DurationTextBindingProperty.RemainingDuration)
    binding:SetZeroDurationText("");binding:SetExpiredText("");binding:SetUpdateInterval(.1)
    self.secondsBinding=binding;return binding
end
function P:Previewing()
    return not self.inCombat and (not self:Config().locked or self.previewUntil~=nil)
end
function D:RefreshProviders()
    local classes,unknown={},false
    local function add(unit)
        local ok,_,class=pcall(UnitClass,unit)
        if ok and K.Plain(class) and type(class)=="string" then classes[class]=true;return class
        else unknown=true end
    end
    -- Self is always eligible, even solo or while raid tokens are being assigned.
    self.playerClass=add("player")
    local raid=call(IsInRaid)
    local count=call(GetNumGroupMembers)
    if type(raid)~="boolean" or type(count)~="number" then unknown=true
    else
        count=math.floor(K.Clamp(count,0,40))
        if raid then for i=1,count do add("raid"..i) end
        else for i=1,math.min(4,math.max(0,count-1)) do add("party"..i) end end
    end
    local changed=not self.providers or self.providerUnknown~=unknown
    for class in pairs(classes) do if not self.providers or not self.providers[class] then changed=true end end
    for class in pairs(self.providers or {}) do if not classes[class] then changed=true end end
    self.providers,self.providerUnknown,self.providersDirty=classes,unknown,nil
    return changed
end
function D:HasProvider(def)
    -- An unreadable roster is not evidence that a class left the group.
    if not self.providers or self.providerUnknown then return true end
    for _,class in ipairs(def.providers) do if self.providers[class] then return true end end
    return false
end
function R:IconOrder()
    local rows,available={},{}
    for _,def in ipairs(self.definitions) do
        if def.category==self.category then available[def.key]=def end
    end
    -- Append new effects in their original order when loading an older profile.
    for _,key in ipairs(self:Config().order) do
        if available[key] then
            rows[#rows+1]=available[key]
            available[key]=nil
        end
    end
    for _,def in ipairs(self.definitions) do
        if available[def.key] then rows[#rows+1]=def end
    end
    return rows
end
function R:MoveIcon(index,step)
    local rows=self:IconOrder()
    local dest=index+step
    if not rows[index] or not rows[dest] then return end
    rows[index],rows[dest]=rows[dest],rows[index]
    local order={}
    for i,def in ipairs(rows) do order[i]=def.key end
    self:Config().order=order
    self:Apply()
end
function R:Selection(preview)
    if preview==nil then preview=self:Previewing() end
    local list,hidden={},self:Config().hidden
    for _,def in ipairs(self:IconOrder()) do
        if not hidden[def.key] and (preview or D:HasProvider(def)) then
            list[#list+1]=def
        end
    end
    return list
end
function D:Selection(preview)
    local list={}
    if preview==nil then preview=self:Previewing() end
    local mode=D.outputMode
    if not mode then
        local cached=K.CharacterStats and K.CharacterStats.autoMode
        mode=(cached=="spell" or cached=="heal") and "magic" or "physical"
    end
    local showAll=self:Config().showAll
    for _,def in ipairs(self.definitions) do
        if showAll and (def.category=="physical" or def.category=="magic")
            or def.key=="faerie" and self.playerClass=="DRUID"
            or def.category==mode and (preview or D:HasProvider(def)) then
            list[#list+1]=def
        end
    end
    return list
end
function D:RefreshProfile(force)
    local stats=K.CharacterStats
    if not stats or type(stats.GetProfile)~="function" then return end
    if force and type(stats.Refresh)=="function" then stats:Refresh(true) end
    local profile=call(stats.GetProfile,stats)
    local mode=type(profile)=="table" and call(function() return profile.autoMode or profile.mode end)
    if mode=="melee" or mode=="ranged" then self.outputMode="physical"
    elseif mode=="spell" or mode=="heal" then self.outputMode="magic" end
end
local function livingTarget()
    return call(UnitExists,"target")==true and call(UnitIsDeadOrGhost,"target")==false
end
function P:RefreshTarget()
    local canShow=self.inCombat or not K.db.targetDebuffs.combatOnly
    self.eligible=canShow and livingTarget() and call(UnitCanAttack,"player","target")==true
        and call(UnitIsPlayer,"target")==false
end
function P:Create()
    -- A solo class can have no icons. Load the template out of combat anyway,
    -- so joining a group during combat can immediately add its supported slots.
    if not self.templatesLoaded and C_AddOns and C_AddOns.LoadAddOn and not InCombatLockdown() then
        local ok,loaded=pcall(C_AddOns.LoadAddOn,"Blizzard_AuraContainer")
        self.templatesLoaded=ok and loaded==true
    end
    if self.frame then return end
    local frame=CreateFrame("Frame",self.frameName,UIParent);self.frame=frame
    frame:SetFrameStrata("MEDIUM");frame:Hide()
    self.nativeHost=CreateFrame("Frame",nil,frame);self.nativeHost:SetAllPoints(frame);self.nativeHost:EnableMouse(false)
    self.drag=K.Movers:Create(frame,self,function() return self:Config() end,self.label,
        self.frameName.."Mover",function() return not self.inCombat and not InCombatLockdown() end)
end
function P:Button(def)
    local b=self.buttons[def.key];if b then return b end
    b=CreateFrame("Button",nil,self.frame);b:EnableMouse(true);b:Hide()
    b.nativeReady={};b.nativeFrames={}
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetAllPoints(b)
    b.icon:SetTexture("Interface\\Icons\\"..def.icon);b.icon:SetTexCoord(.075,.925,.075,.925);b.icon:SetDesaturated(true)
    b.glow,b.animation=K.EdgeGlow:CreateReady(b)
    b.preview=CreateFrame("Frame",nil,b);b.preview:EnableMouse(false)
    b.preview:SetAllPoints(b);b.preview:SetFrameLevel(b:GetFrameLevel()+24)
    local cover=b.preview:CreateTexture(nil,"BACKGROUND");cover:SetAllPoints(b.preview);cover:SetColorTexture(0,0,0,1)
    b.preview.icon=b.preview:CreateTexture(nil,"ARTWORK");b.preview.icon:SetAllPoints(b.preview)
    b.preview.icon:SetTexture("Interface\\Icons\\"..def.icon);b.preview.icon:SetTexCoord(.075,.925,.075,.925)
    b.preview.seconds=seconds(b.preview);b.preview.seconds:SetText(def.key=="faerie" and "40" or "30")
    if def.key=="armor" then b.preview.count=font(b.preview,b);b.preview.count:SetText("5") end
    b.preview:Hide()
    b:SetScript("OnEnter",function(owner)
        GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:AddLine(def.name,1,1,1);GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    self.buttons[def.key]=b;return b
end
local function createAuraContainer(parent)
    local container=CreateFrame("AuraContainer",nil,parent,"CustomAuraContainerTemplate")
    container:SetEnabled(false);container:EnableMouse(false)
    if container.SetAuraProcessingPolicy and CustomAuraContainerAuraProcessingPolicy then
        container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    end
    return container
end
local function iconTexture(frame)
    local icon=frame:CreateTexture(nil,"ARTWORK")
    icon:SetAllPoints(frame);icon:SetTexCoord(.075,.925,.075,.925)
    return icon
end
function P:DecorateAura(aura)
    aura:EnableMouse(false);aura:SetIcon(iconTexture(aura))
    -- The native frame owns its duration and updates this font string.
    aura:SetDurationText(seconds(aura),{binding=self:SecondsBinding()})
end
function P:Prepare(def,b)
    local ok,err=pcall(function()
        local container=self.container
        if not container then
            container=createAuraContainer(self.nativeHost);self.container=container
            container:SetAllPoints(self.nativeHost);container:SetFrameLevel(self.frame:GetFrameLevel()+16)
        end
        for index,variant in ipairs(def.variants) do if not b.nativeReady[variant.key] then
            local ids={};for _,id in ipairs(variant.ids) do ids[id]=true end
            container:AddAuraSlot(variant.key,"HARMFUL",{candidateFilters={includeSpellIDs=ids},initializeFrame=function(aura)
                -- Anchors follow the ordinary icon button. Font scaling comes
                -- from its ordinary ancestor, so the adopted aura is never
                -- touched again when its geometry becomes combat-restricted.
                aura:SetAllPoints(b);aura:SetFrameLevel(container:GetFrameLevel()+index)
                -- Each present native frame fully covers the gray icon and its
                -- inner glow. Sunder/Expose share the same visual position.
                local cover=aura:CreateTexture(nil,"BACKGROUND");cover:SetAllPoints(aura);cover:SetColorTexture(0,0,0,1)
                self:DecorateAura(aura)
                if variant.stacks then
                    if not self.stackFormatter then
                        self.stackFormatter=C_StringUtil.CreateNumericRuleFormatter()
                        self.stackFormatter:SetBreakpoints({{threshold=0,format="%d",min=1,step=1}})
                    end
                    aura:SetApplicationCount(font(aura,b),{formatter=self.stackFormatter})
                end
                b.nativeFrames[variant.key]=aura
            end})
            b.nativeReady[variant.key]=true
        end end
        if not self.unitReady then container:SetUnit("target");self.unitReady=true end
    end)
    b.nativeError=not ok and K.Text(err) or nil
    if not ok and self.container then pcall(self.container.SetEnabled,self.container,false) end
    return ok
end
function P:Anchor()
    if self.moving then return end
    local db=self:Config();local old=coordinates[db.point] or coordinates.CENTER
    local vertical=db.growth=="UP" or db.growth=="DOWN"
    local point
    if vertical then
        point=(db.growth=="UP" and "BOTTOM" or "TOP")..(old[1]==0 and "LEFT" or old[1]==1 and "RIGHT" or "")
    else
        point=(old[2]==0 and "BOTTOM" or old[2]==1 and "TOP" or "")..(db.growth=="LEFT" and "RIGHT" or "LEFT")
    end
    if point~=db.point then
        local new=coordinates[point]
        db.x=K.Number(db.x,0)+(new[1]-old[1])*self.frame:GetWidth()
        db.y=K.Number(db.y,0)+(new[2]-old[2])*self.frame:GetHeight();db.point=point
    end
    self.drag:Position()
end
function P:Layout()
    self:Create();self.previewLayout=self:Previewing();self.list=self:Selection(self.previewLayout)
    local db=self:Config();local common=K.db.targetDebuffs
    local size=math.floor(K.Clamp(common.size,16,100)+.5);local gap=K.Clamp(common.spacing,0,30)
    local vertical=db.growth=="UP" or db.growth=="DOWN"
    local textScale=K.Clamp(common.fontSize,8,40)/14
    self.nativeHost:SetScale(textScale)
    if self.layoutReady then self:Anchor() end
    local length=math.max(size,#self.list*(size+gap)-gap)
    self.frame:SetSize(vertical and size or length,vertical and length or size);self.layoutReady=true;self:Anchor()
    self.ready=true;local selected={}
    for i,def in ipairs(self.list) do
        local b=self:Button(def);selected[def.key]=true;b:SetSize(size,size);b:ClearAllPoints()
        local point=vertical and (db.growth=="UP" and "BOTTOM" or "TOP") or (db.growth=="LEFT" and "RIGHT" or "LEFT")
        local offset=(i-1)*(size+gap)
        b:SetPoint(point,self.frame,point,vertical and 0 or (db.growth=="LEFT" and -offset or offset),
            vertical and (db.growth=="UP" and offset or -offset) or 0)
        b.glow:SetScale(size/K.EdgeGlow.canvasSize);b.preview:SetScale(textScale)
        if not self:Prepare(def,b) then self.ready=false end
        for _,variant in ipairs(def.variants) do if b.nativeReady[variant.key] then
            self.container:SetAuraSlotEnabled(variant.key,true)
        end end
        b:Show()
    end
    for _,def in ipairs(self.definitions) do
        local b=self.buttons[def.key]
        if b and not selected[def.key] then
            for _,variant in ipairs(def.variants) do if b.nativeReady[variant.key] then
                self.container:SetAuraSlotEnabled(variant.key,false)
            end end
            b.animation:Stop();b:Hide()
        end
    end
end
function P:Hide()
    if self.container and self.nativeEnabled then pcall(self.container.SetEnabled,self.container,false) end
    self.nativeEnabled=false
    for _,b in pairs(self.buttons) do b.animation:Stop();b.preview:Hide() end
    if self.drag then self.drag:Update(false) end
    if self.frame then self.frame:Hide() end
end
function P:Display(refreshAuras)
    if not self.active then self:Hide();return end
    local preview=self:Previewing()
    if self.previewLayout~=preview then self:Layout() end
    if not (preview or self.eligible and self.ready) or #self.list==0 then self:Hide();return end
    local native=not preview
    if self.container then
        if self.nativeEnabled~=native then
            self.container:SetEnabled(native)
        elseif native and refreshAuras then
            call(self.container.UpdateAllAuras,self.container)
        end
    end
    self.nativeEnabled=native
    for i,def in ipairs(self.list) do
        local b=self.buttons[def.key];b.preview:SetShown(preview and i<=2)
        if not b.animation:IsPlaying() then b.animation:Play() end
    end
    self.frame:Show();self.drag:Update(preview and not self:Config().locked)
end
local function refreshTargetDisplays()
    for _,owner in ipairs(instances) do
        if owner.listening then
            owner:RefreshTarget()
            owner:Display(true)
        end
    end
end
local profileEvents={PLAYER_TALENT_UPDATE=true,ACTIVE_TALENT_GROUP_CHANGED=true,
    PLAYER_SPECIALIZATION_CHANGED=true,TRAIT_CONFIG_UPDATED=true,ACTIVE_COMBAT_CONFIG_CHANGED=true}
function P:Listen(active)
    self.listening=active
    local wanted=D.listening or R.listening or false
    if watcher.active==wanted then self.events=watcher.frame;return end
    watcher.active=wanted
    if not watcher.frame then
        if not wanted then return end
        watcher.frame=CreateFrame("Frame")
        watcher.frame:SetScript("OnEvent",function(_,event,unit)
            if event=="PLAYER_TARGET_CHANGED" then
                -- The unit token stays "target" when the selected unit changes.
                refreshTargetDisplays()
                if call(UnitExists,"target")==false then
                    K:CancelAfter("target-debuff-refresh")
                else
                    -- Target data can arrive after the target-change event.
                    K:After("target-debuff-refresh",.05,refreshTargetDisplays)
                end
                return
            end
            if event=="GROUP_ROSTER_UPDATE" then
                D.providersDirty=true
                if not K.db.targetDebuffs.enabled then return end
                if not D.providersQueued then
                    D.providersQueued=true
                    K:After("target-providers",.1,function()
                        D.providersQueued=nil
                        if K.db.targetDebuffs.enabled and D:RefreshProviders() then D:ApplyAll() end
                    end)
                end
                return
            end
            if profileEvents[event] then
                if not K.db.targetDebuffs.enabled then return end
                if event=="PLAYER_SPECIALIZATION_CHANGED" and (not K.Plain(unit) or unit~=nil and unit~="player") then return end
                D.profilePending=true
                if not InCombatLockdown() and not D.profileQueued then
                    D.profileQueued=true
                    K:After("target-profile",.15,function()
                        D.profileQueued=nil
                        if K.db.targetDebuffs.enabled and not InCombatLockdown() then
                            D:RefreshProfile(true);D.profilePending=nil;D:ApplyAll()
                        end
                    end)
                end
                return
            end
            if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" or event=="PLAYER_REGEN_ENABLED" then
                if event~="PLAYER_REGEN_ENABLED" then K:CancelAfter("target-debuff-refresh") end
                K:CancelAfter("target-profile");D.profileQueued=nil
                K:CancelAfter("target-providers");D.providersQueued=nil
                if event=="PLAYER_ENTERING_WORLD" then D.providersDirty=true end
                if K.db.targetDebuffs.enabled and (event=="PLAYER_ENTERING_WORLD" or D.profilePending) then
                    D:RefreshProfile(true);D.profilePending=nil
                end
                D:ApplyAll();return
            end
            if event=="PLAYER_REGEN_DISABLED" then K:CancelAfter("target-profile");D.profileQueued=nil end
            for _,owner in ipairs(instances) do if owner.listening then owner:Event(event,unit) end end
        end)
    end
    for _,owner in ipairs(instances) do owner.events=watcher.frame end
    local events=watcher.frame;events:UnregisterAllEvents()
    if wanted then
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_TARGET_CHANGED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","GROUP_ROSTER_UPDATE"}) do
            events:RegisterEvent(event)
        end
        for event in pairs(profileEvents) do pcall(events.RegisterEvent,events,event) end
        for _,event in ipairs({"UNIT_FACTION","UNIT_FLAGS","UNIT_NAME_UPDATE"}) do events:RegisterUnitEvent(event,"target") end
    else
        K:CancelAfter("target-debuff-refresh")
        K:CancelAfter("target-profile");D.profileQueued=nil
        K:CancelAfter("target-providers");D.providersQueued=nil;D.providersDirty=true
    end
end
function P:Event(event,unit)
    if (event=="UNIT_FACTION" or event=="UNIT_FLAGS" or event=="UNIT_NAME_UPDATE") and (not K.Plain(unit) or unit~="target") then return end
    if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" then self:Apply();return end
    if event=="PLAYER_REGEN_DISABLED" then
        self.inCombat=true;self.previewUntil=nil;K:CancelAfter(self.timerKey)
    end
    self:RefreshTarget();self:Display()
end
function P:Apply()
    migrate()
    self.active=self:Enabled();self.inCombat=InCombatLockdown() and true or false
    if not self.active then
        self.previewUntil=nil;K:CancelAfter(self.timerKey);self:Hide();self:Listen(false);return
    end
    self:Listen(true);self:Layout();self:RefreshTarget();self:Display()
end
local function refreshDisplays()
    for _,owner in ipairs(instances) do if owner.active then owner:Display() end end
end
function P:Preview()
    if InCombatLockdown() or not self:Enabled() then return end
    self:Apply();self.previewUntil=GetTime()+10;refreshDisplays()
    K:After(self.timerKey,10,function() self.previewUntil=nil;refreshDisplays() end)
end
function P:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do self:Config()[key]=K.defaults[self.key][key] end
    self:Apply()
end
function D:ApplyAll()
    migrate()
    local enabled=K.db.targetDebuffs.enabled
    if enabled and (not self.wasEnabled or not self.providers or self.providersDirty) then self:RefreshProviders() end
    if enabled and (not self.wasEnabled or not self.outputMode
        or self.profilePending and not self.profileQueued and not InCombatLockdown()) then
        self:RefreshProfile(not self.wasEnabled or self.profilePending);self.profilePending=nil
    end
    self.wasEnabled=enabled
    for _,owner in ipairs(instances) do owner:Apply() end
end
function D:PreviewAll()
    if InCombatLockdown() then return end
    for _,owner in ipairs(instances) do owner.previewUntil=nil;K:CancelAfter(owner.timerKey) end
    if D:Enabled() then
        D:Preview();R:Preview()
    else K:Print(L["请先启用目标 Debuff 监控。"]) end
end
function D:ResetAll()
    D:ResetPosition();R:ResetPosition()
end
K:RegisterModule("TargetDebuffs",nil,function() D:ApplyAll() end)
