local _, K = ...
local L = K.L
local shared=_G.KzzToolbox and _G.KzzToolbox~=K and _G.KzzToolbox.CharacterStats
if shared then K.CharacterStats=shared;return end
local D = {generation=0, dirty=true, subscribers={}, values={}, profiles={}}
K.CharacterStats = D
D.modes = {
    {key="auto",name=L["自动（天赋）"]}, {key="melee",name=L["近战"]},
    {key="ranged",name=L["远程"]}, {key="spell",name=L["法术"]}, {key="heal",name=L["治疗"]},
}
local talents = {
    WARRIOR={L["武器"],L["狂怒"],L["防护"]}, PALADIN={L["神圣"],L["防护"],L["惩戒"]},
    HUNTER={L["野兽控制"],L["射击"],L["生存"]}, ROGUE={L["刺杀"],L["战斗"],L["敏锐"]},
    PRIEST={L["戒律"],L["神圣"],L["暗影"]}, SHAMAN={L["元素"],L["增强"],L["恢复"]},
    MAGE={L["奥术"],L["火焰"],L["冰霜"]}, WARLOCK={L["痛苦"],L["恶魔学识"],L["毁灭"]},
    DRUID={L["平衡"],L["野性战斗"],L["恢复"]},
}
-- When talent points are unavailable, only a learned final-tier talent is used.
local signatures = {
    WARRIOR={{12294,21551,21552,21553},{23881,23892,23893,23894},{23922,23923,23924,23925}},
    PALADIN={{1310911,1311590,1311595},{20925,20927,20928},{1310735}},
    HUNTER={{19574},{1310687,1310785,1310786},{1310533}},
    ROGUE={{1310703},{13750},{1310721}},
    PRIEST={{10060},{401859,1240826,1240827},{15473}},
    SHAMAN={{408490,1238299,1238300},{425336},{408521,1239242,1239243}},
    MAGE={{12042},{11129},{11426,13031,13032,13033}},
    WARLOCK={{1316697},{425464},{412758,1293812,1293813}},
    DRUID={{24858},{417141},{408120,1238214,1238215}},
}
local definitions = {
    ilvl={title=L["装等"],color={.68,1,.91},format="%.1f"},
    ap={title=L["攻强"],color={1,.70,.37},format="%.0f"},
    spell={title=L["法强"],color={1,.70,.37},format="%.0f"},
    heal={title=L["治疗"],color={1,.70,.37},format="%.0f"},
    crit={title=L["暴击"],color={1,.97,0},format="%.1f%%"},
    haste={title=L["急速"],color={.56,1,.62},format="%.1f%%"},
    hit={title=L["命中"],color={.38,.94,1},format="%.1f%%"},
    expertise={title=L["精准"],color={.38,.94,1},format="%.0f"},
    arp={title=L["破甲"],color={1,.35,.38},format="%.1f%%"},
    spirit={title=L["精神"],color={.38,.94,1},format="%.0f"},
    regen={title=L["回蓝"],color={.68,1,.91},format="%.0f"},
}
local plans = {
    melee={"ilvl","ap","crit","haste","hit","expertise","arp"},
    ranged={"ilvl","ap","crit","haste","hit","arp"},
    spell={"ilvl","spell","crit","haste","hit"},
    heal={"ilvl","heal","crit","haste","hit","spirit","regen"},
}
local specEvents = {
    PLAYER_ENTERING_WORLD=true, PLAYER_TALENT_UPDATE=true, PLAYER_SPECIALIZATION_CHANGED=true,
    ACTIVE_TALENT_GROUP_CHANGED=true, ACTIVE_COMBAT_CONFIG_CHANGED=true, TRAIT_CONFIG_UPDATED=true,
    CHARACTER_POINTS_CHANGED=true, SPELLS_CHANGED=true, UPDATE_SHAPESHIFT_FORM=true,
}
local statEvents = {
    "COMBAT_RATING_UPDATE","PLAYER_DAMAGE_DONE_MODS","SPELL_POWER_CHANGED",
    "PLAYER_EQUIPMENT_CHANGED","PLAYER_LEVEL_UP","ADDON_RESTRICTION_STATE_CHANGED",
    "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","ITEM_DATA_LOAD_RESULT","GET_ITEM_INFO_RECEIVED",
}
local unitEvents = {"UNIT_STATS","UNIT_ATTACK_POWER","UNIT_RANGED_ATTACK_POWER",
    "UNIT_SPELL_HASTE","UNIT_ATTACK_SPEED","UNIT_RANGEDDAMAGE","UNIT_AURA","UNIT_LEVEL","UNIT_DISPLAYPOWER"}

local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...)
    if ok then return a,b,c,d,e end
end
local function number(value)
    if not K.Plain(value) or type(value)~="number" then return nil end
    if value~=value or value==math.huge or value==-math.huge then return nil end
    return value
end
local function display(value)
    if not K.Plain(value) then return value end
    return number(value)
end
local function add(a,b,c)
    a,b,c=number(a),number(b),number(c)
    if a==nil or b==nil or c==nil then return nil end
    return number(a+b+c)
end
local function bestTree(points)
    local tree,highest
    for i=1,3 do
        local spent=number(points[i])
        if spent and spent>0 and (not highest or spent>highest) then tree,highest=i,spent end
    end
    return tree
end
function D:TalentTree()
    local api=C_SpecializationInfo
    local count=number(call(api and api.GetNumTalentTabs or GetNumTalentTabs))
    if count and count>=3 then
        local points={}
        for i=1,3 do
            local a,b,c,_,e=call(api and api.GetTalentTabInfo or GetTalentTabInfo,i)
            if K.Plain(a) and type(a)=="table" then points[i]=number(a.pointsSpent)
            elseif K.Plain(a) and type(a)=="string" then points[i]=number(c)
            else points[i]=number(e) end
        end
        local tree=bestTree(points)
        if tree then return tree end
    end
    -- Forever exposes all three classic trees as bands of columns in one Traits tree.
    local configID=number(call(C_ClassTalents and C_ClassTalents.GetActiveConfigID))
    local info=configID and call(C_Traits and C_Traits.GetConfigInfo,configID)
    local treeID=K.Plain(info) and type(info)=="table" and K.Plain(info.treeIDs)
        and type(info.treeIDs)=="table" and number(info.treeIDs[1])
    local nodes=treeID and call(C_Traits and C_Traits.GetTreeNodes,treeID)
    if K.Plain(nodes) and type(nodes)=="table" then
        local columns,positions={},{}
        for _,id in ipairs(nodes) do
            id=number(id)
            local node=id and call(C_Traits.GetNodeInfo,configID,id)
            local x=K.Plain(node) and type(node)=="table" and number(node.posX)
            local ranks=K.Plain(node) and type(node)=="table" and number(node.ranksPurchased)
            if x and ranks then
                if columns[x]==nil then columns[x]=0;positions[#positions+1]=x end
                columns[x]=columns[x]+ranks
            end
        end
        table.sort(positions)
        local step
        for i=2,#positions do
            local gap=positions[i]-positions[i-1]
            if not step or gap<step then step=gap end
        end
        if step and step>0 then
            local points,index={},1
            for i,x in ipairs(positions) do
                if i>1 and x-positions[i-1]>step*2 then index=index+1 end
                points[index]=(points[index] or 0)+columns[x]
            end
            if index==3 then
                local tree=bestTree(points)
                if tree then return tree end
            end
        end
    end
    local known=C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    for tree,spells in ipairs(signatures[self.class] or {}) do
        for _,id in ipairs(spells) do
            local value=call(known,id)
            if K.Plain(value) and value==true then return tree end
        end
    end
end
function D:Detect()
    local className,class=call(UnitClass,"player")
    self.class=K.Plain(class) and type(class)=="string" and class or nil
    self.className=K.Plain(className) and type(className)=="string" and className or L["未知职业"]
    self.tree=self:TalentTree()
    local c,t=self.class,self.tree
    local mode="spell"
    if c=="WARRIOR" or c=="ROGUE" or c=="DEATHKNIGHT" then mode="melee"
    elseif c=="HUNTER" then mode=t==3 and "melee" or "ranged"
    elseif c=="PALADIN" then mode=t==1 and "heal" or "melee"
    elseif c=="SHAMAN" then mode=t==2 and "melee" or t==3 and "heal" or "spell"
    elseif c=="PRIEST" then mode=(t==1 or t==2) and "heal" or "spell"
    elseif c=="DRUID" then
        local power=number(call(UnitPowerType,"player"))
        mode=t==2 and "melee" or t==3 and "heal" or (not t and (power==1 or power==3)) and "melee" or "spell"
    end
    self.autoMode=mode
    self.mode=mode
    self.school=c=="MAGE" and (t==2 and 3 or t==3 and 5 or 7)
        or c=="WARLOCK" and (t==3 and 3 or 6)
        or c=="PRIEST" and (t==3 and 6 or 2)
        or c=="PALADIN" and 2 or c=="DRUID" and (t==3 and 4 or 7) or 4
    self.dirty=false
end
function D:GetProfile(mode)
    if self.dirty then self:Detect();self.profiles={};self.values={} end
    mode=plans[mode] and mode or self.autoMode
    if not self.profiles[mode] then
        self.profiles[mode]={class=self.class,className=self.className,tree=self.tree,
            mode=mode,school=self.school,autoMode=self.autoMode}
    end
    return self.profiles[mode]
end
function D:Summary(profile)
    profile=profile or self:GetProfile()
    local label=talents[profile.class] and talents[profile.class][profile.tree] or L["天赋未识别"]
    local modeName=profile.mode
    for _,mode in ipairs(self.modes) do if mode.key==profile.mode then modeName=mode.name end end
    return L["当前："]..profile.className.." · "..label..L["　显示："]..modeName
end
function D:ReadCurrent(key,profile)
    if key=="ilvl" then
        local fn=C_PaperDollInfo and C_PaperDollInfo.GetAverageItemLevel or GetAverageItemLevel
        local _,equipped=call(fn)
        return display(equipped)
    elseif key=="ap" then
        local fn=profile.mode=="ranged" and UnitRangedAttackPower or UnitAttackPower
        return add(call(fn,"player"))
    elseif key=="spell" then return display(call(GetSpellBonusDamage,profile.school))
    elseif key=="heal" then return display(call(GetSpellBonusHealing))
    elseif key=="crit" then
        if profile.mode=="melee" then return display(call(GetCritChance))
        elseif profile.mode=="ranged" then return display(call(GetRangedCritChance))
        else
            local value=call(GetSpellCritChance,profile.school)
            if K.Plain(value) and value==nil then value=call(GetSpellCritChance) end
            return display(value)
        end
    elseif key=="haste" then
        if profile.mode=="melee" then return display(call(GetMeleeHaste))
        elseif profile.mode=="ranged" then
            local haste,ammo=call(GetRangedHaste)
            if K.Plain(ammo) and (ammo==nil or ammo==0) then return display(haste) end
            return add(haste,ammo,0)
        else return display(call(UnitSpellHaste,"player")) end
    elseif key=="hit" then
        local spell=profile.mode=="spell" or profile.mode=="heal"
        local id=spell and 8 or profile.mode=="ranged" and 7 or 6
        local fn=spell and GetSpellHitModifier or profile.mode=="ranged" and (GetRangedHitModifier or GetHitModifier) or GetHitModifier
        local bonus=call(GetCombatRatingBonus,id)
        local modifier=call(fn)
        if not GetCombatRatingBonus then return display(modifier) end
        return add(bonus,modifier,0)
    elseif key=="expertise" then return display(call(GetExpertise))
    elseif key=="arp" then return display(call(GetArmorPenetration))
    elseif key=="spirit" then
        local _,effective=call(UnitStat,"player",5)
        return display(effective)
    elseif key=="regen" then
        local _,combat=call(GetManaRegen)
        combat=number(combat)
        return combat and number(combat*5)
    end
end

-- Shared metadata and event source. Display preferences belong to consumers.
D.definitions,D.plans=definitions,plans
D.groups={common={"ilvl","crit","haste","hit"},melee={"ap","expertise","arp"},
    spell={"spell","heal","spirit","regen"}}
function D:Read(key,profile)
    profile=type(profile)=="table" and profile or self:GetProfile(profile)
    if not next(self.subscribers) then return self:ReadCurrent(key,profile) end
    local values=self.values[profile]
    if not values then values={};self.values[profile]=values end
    if not values[key] then values[key]={value=self:ReadCurrent(key,profile)} end
    return values[key].value
end
function D:Refresh(talentsChanged)
    self.values={}
    if talentsChanged then self.dirty=true end
    for _,callback in pairs(self.subscribers) do callback() end
end
function D:Event(event,unit)
    if not next(self.subscribers) then return end
    if event:sub(1,5)=="UNIT_" and (not K.Plain(unit) or unit~="player") then return end
    if specEvents[event] then self.dirty=true end
    if self.pending then return end
    self.pending=true
    local generation=self.generation
    C_Timer.After(.15,function()
        if D.generation~=generation then return end
        D.pending=false;D:Refresh()
    end)
end
function D:Subscribe(owner,callback)
    self.subscribers[owner]=callback
    if self.registered then return end
    if not self.frame then
        self.frame=CreateFrame("Frame")
        self.frame:SetScript("OnEvent",function(_,event,unit) D:Event(event,unit) end)
    end
    self.dirty=true;self.values={};self.profiles={}
    for event in pairs(specEvents) do pcall(self.frame.RegisterEvent,self.frame,event) end
    for _,event in ipairs(statEvents) do pcall(self.frame.RegisterEvent,self.frame,event) end
    for _,event in ipairs(unitEvents) do pcall(self.frame.RegisterUnitEvent,self.frame,event,"player") end
    self.registered=true
end
function D:Unsubscribe(owner)
    self.subscribers[owner]=nil
    if next(self.subscribers) then return end
    self.generation=self.generation+1;self.pending=false
    self.values={};self.profiles={};self.dirty=true
    if self.frame then self.frame:UnregisterAllEvents() end
    self.registered=false
end
