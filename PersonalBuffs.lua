local _,K=...
local L = K.L
local M={buttons={},knownAuras={}}
K.PersonalBuffs=M

local iconPath="Interface\\Icons\\"
local demonSkin={ids={696,687},name=L["恶魔皮肤"],icon="Spell_Shadow_RagingScream"}
local demonArmor={ids={11735,11734,11733,1086,706},name=L["魔甲术"],icon="Spell_Shadow_RagingScream"}
local iceArmor={ids={10220,10219,7320,7302},name=L["冰甲术"],icon="Spell_Frost_FrostArmor02"}
local mageArmor={ids={22783,22782,6117},name=L["法师护甲"],icon="Spell_MageArmor"}
local intellect={ids={10157,10156,1461,1460,1459,23028},name=L["奥术智慧"],icon="Spell_Holy_MagicalSentry"}
local sacrifice={ids={18788},name=L["恶魔牺牲"],icon="Spell_Shadow_PsychicScream"}
local righteousFury={ids={25780},name=L["正义之怒"],icon="Spell_Holy_SealOfFury"}
local classes={
    PALADIN={extra=righteousFury,key="righteousFury",auras=righteousFury.ids},
    MAGE={pvp=iceArmor,pve=mageArmor,extra=intellect,key="intellect",auras=intellect.ids},
    WARLOCK={pvp=demonSkin,pve=demonArmor,extra=sacrifice,key="sacrifice",auras={18789,18790,18791,18792}},
}

local spellEvents={SPELLS_CHANGED=true,PLAYER_TALENT_UPDATE=true,ACTIVE_TALENT_GROUP_CHANGED=true,
    ACTIVE_COMBAT_CONFIG_CHANGED=true,PLAYER_SPECIALIZATION_CHANGED=true,TRAIT_CONFIG_UPDATED=true,
    CHARACTER_POINTS_CHANGED=true,PLAYER_ENTERING_WORLD=true}

local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok and K.Plain(value) then return value end
end

local function playerClass()
    local _,class=UnitClass("player")
    if K.Plain(class) then return classes[class] end
end

local function battleground()
    local inside,kind=IsInInstance()
    return K.Plain(inside) and K.Plain(kind) and inside==true and kind=="pvp"
end

local function learned(spell)
    if not spell then return end
    local book=C_SpellBook and C_SpellBook.IsSpellKnown
    local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    for _,id in ipairs(spell.ids) do
        local known=read(book,id,bank)
        if known==nil then known=read(IsPlayerSpell or IsSpellKnown,id) end
        if known==true then return id end
    end
end

local function auraLookup()
    local api=C_UnitAuras
    if api and type(api.GetPlayerAuraBySpellID)=="function" then return api.GetPlayerAuraBySpellID end
    if api and type(api.GetUnitAuraBySpellID)=="function" then
        return function(id) return api.GetUnitAuraBySpellID("player",id) end
    end
end

local function hasAura(lookup,ids,restricted)
    if not lookup then return end
    local isSecret=C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    local unknown=false
    for _,id in ipairs(ids) do
        local ok,aura=pcall(lookup,id)
        if not ok or not K.Plain(aura) then
            unknown=true
        elseif type(aura)=="table" then
            return true
        elseif aura~=nil or (restricted and read(isSecret,id)~=false) then
            unknown=true
        end
    end
    if not unknown then return false end
end

function M:AuraState(key,lookup,ids,restricted)
    local state=hasAura(lookup,ids,restricted)
    if state~=nil then
        self.knownAuras[key]=state
    elseif restricted or InCombatLockdown() then
        state=self.knownAuras[key]
    end
    return state
end

local function row(key,spell,id)
    local api=C_Spell
    local name=read(api and api.GetSpellName,id)
    local texture=read(api and api.GetSpellTexture or GetSpellTexture,id)
    return {key=key,name=type(name)=="string" and name~="" and name or spell.name,
        icon=texture or iconPath..spell.icon,desaturated=true,glow=true}
end

function M:Reminders()
    local rules=self.rules
    if not rules then return {} end
    local fury=rules==classes.PALADIN
    if not self.spells or (self.spellsDirty and not InCombatLockdown()) then
        self.spells={pve=learned(rules.pve),pvp=learned(rules.pvp),extra=learned(rules.extra)}
        self.spellsDirty=nil
        if fury then self.protection=K.CharacterStats:GetProfile().tree==2 end
    end
    local db=K.db.personalBuffs
    local lookup=auraLookup()
    local restriction=C_Secrets and C_Secrets.ShouldAurasBeSecret
    local restricted=restriction and read(restriction)~=false
    local rows={}
    if db.armor and rules.pve then
        local hasPvE=self:AuraState("pve",lookup,rules.pve.ids,restricted)
        local hasPvP=self:AuraState("pvp",lookup,rules.pvp.ids,restricted)
        local preferred,alternate="pve","pvp"
        if battleground() then preferred,alternate=alternate,preferred end
        if not self.spells[preferred] then preferred=alternate end
        local id=self.spells[preferred]
        if id and hasPvE==false and hasPvP==false then
            rows[#rows+1]=row("armor",rules[preferred],id)
        end
    end
    if db[rules.key] and self.spells.extra and (not fury or self.protection) then
        local missing=self:AuraState(rules.key,lookup,rules.auras,restricted)==false
        if missing then
            local area=fury and K:MonitorArea()
            if not fury or ((area=="party" or area=="raid") and InCombatLockdown()) then
                rows[#rows+1]=row(rules.key,rules.extra,self.spells.extra)
            end
        end
    end
    return rows
end

function M:Samples()
    local rules=playerClass() or classes.MAGE
    if not rules.pve then return {row(rules.key,rules.extra,rules.extra.ids[1])} end
    local armor=battleground() and rules.pvp or rules.pve
    return {row("armor",armor,armor.ids[1]),row(rules.key,rules.extra,rules.extra.ids[1])}
end

function M:IconLayout(rows)
    local db=K.db.personalBuffs
    local size=math.floor(K.Clamp(db.size,16,100)+.5)
    local gap=math.floor(K.Clamp(db.spacing,0,30)+.5)
    return K.Movers:IconLayout(rows,size,gap,db.growth)
end

function M:EditorModel()
    local rows=self:Samples()
    local width,height,positions,size=self:IconLayout(rows)
    for _,item in ipairs(rows) do
        local position=positions[item.key]
        item.x,item.y=position.x,height-size-position.y
        item.width,item.height=size,size
    end
    return {kind="icons",items=rows,width=width,height=height}
end

function M:Create()
    if self.frame then return end
    local frame=CreateFrame("Frame","KzzRaidToolboxPersonalBuffs",UIParent)
    frame:SetFrameStrata("MEDIUM")
    frame:Hide()
    self.frame=frame
    self.drag=K.Movers:Create(frame,self,function() return K.db.personalBuffs end,
        L["个人 Buff 监控"],"KzzRaidToolboxPersonalBuffsMover",function() return not InCombatLockdown() end)
end

function M:Icon(key)
    local button=self.buttons[key]
    if button then return button end
    button=CreateFrame("Frame",nil,self.frame)
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon:SetAllPoints(button)
    button.icon:SetTexCoord(.075,.925,.075,.925)
    button.icon:SetDesaturated(true)
    if button.SetMouseMotionEnabled and button.SetMouseClickEnabled then
        button:SetMouseMotionEnabled(true)
        button:SetMouseClickEnabled(false)
        local function hideTooltip(owner)
            if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
        end
        button:SetScript("OnEnter",function(owner)
            local data=owner.data
            if not data then return end
            GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
            GameTooltip:SetText(data.name)
            local hint=data.key=="sacrifice" and L["缺少恶魔牺牲增益，记得吃宝宝。"] or L["缺少增益，记得补上。"]
            GameTooltip:AddLine(hint,1,1,1,true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave",hideTooltip)
        button:SetScript("OnHide",hideTooltip)
    end
    self.buttons[key]=button
    return button
end

function M:Hide()
    if not self.frame then return end
    self.drag:Update(false)
    self.frame:Hide()
end

function M:Render(rows)
    if #rows==0 then self:Hide();return end
    self:Create()
    local strata=self.preview and "DIALOG" or "MEDIUM"
    if self.frame:GetFrameStrata()~=strata then self.frame:SetFrameStrata(strata) end
    local width,height,positions,size=self:IconLayout(rows)
    for _,data in ipairs(rows) do
        local button=self:Icon(data.key)
        local pos=positions[data.key]
        button.data=data
        button:SetSize(size,size)
        button:ClearAllPoints()
        button:SetPoint("BOTTOMLEFT",self.frame,"BOTTOMLEFT",pos.x,pos.y)
        button.icon:SetTexture(data.icon)
        button:Show()
    end
    for key,button in pairs(self.buttons) do
        if not positions[key] then button:Hide() end
    end
    self.frame:SetSize(width,height)
    self.drag:Position()
    self.frame:Show()
    self.drag:Update(not K.db.personalBuffs.locked)
    for _,data in ipairs(rows) do K.ButtonGlow:Start(self.buttons[data.key]) end
end

function M:Refresh()
    if K.Movers.editing then self:Hide();return end
    if self.preview then self:Render(self:Samples());return end
    if not K.db.personalBuffs.showInCombat and InCombatLockdown() then self:Hide();return end
    if not self.rules or read(UnitIsDeadOrGhost,"player")==true then self:Hide();return end
    self:Render(self:Reminders())
end

function M:Queue()
    if self.queued then return end
    self.queued=true
    K:After("personal-buffs-refresh",.12,function()
        self.queued=nil
        self:Refresh()
    end)
end

function M:StopPreview()
    self.preview=nil
    K:CancelAfter("personal-buffs-preview")
end

function M:Preview()
    if not K:CanConfigure() or K.Movers.editing then return end
    self.preview=true
    self:Refresh()
    self.frame:Raise()
    K:After("personal-buffs-preview",10,function()
        self:StopPreview()
        self:Refresh()
    end)
end

function M:Watch(enabled)
    if enabled==self.watching then return end
    self.watching=enabled
    if not enabled then
        if self.events then self.events:UnregisterAllEvents() end
        K:CancelAfter("personal-buffs-refresh")
        self.queued=nil
        return
    end
    if not self.events then
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,unit)
            if event=="PLAYER_SPECIALIZATION_CHANGED" and (not K.Plain(unit) or unit~="player") then return end
            if spellEvents[event] then self.spellsDirty=true end
            if event=="PLAYER_DEAD" then self.knownAuras={} end
            if event=="PLAYER_REGEN_DISABLED" then self:StopPreview() end
            self:Queue()
        end)
    end
    self.events:RegisterUnitEvent("UNIT_AURA","player")
    for event in pairs(spellEvents) do pcall(self.events.RegisterEvent,self.events,event) end
    for _,event in ipairs({"ZONE_CHANGED_NEW_AREA","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST",
        "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","ADDON_RESTRICTION_STATE_CHANGED"}) do
        pcall(self.events.RegisterEvent,self.events,event)
    end
end

function M:Apply()
    local rules=K.db.personalBuffs.enabled and playerClass() or nil
    if rules~=self.rules then
        self.spells,self.knownAuras=nil,{}
        self.rules=rules
    end
    self.spellsDirty=true
    if not rules then self:StopPreview() end
    self:Watch(self.rules~=nil)
    self:Refresh()
end

function M:ResetPosition()
    local db,defaults=K.db.personalBuffs,K.defaults.personalBuffs
    for _,key in ipairs({"point","relative","x","y"}) do db[key]=defaults[key] end
    self:Refresh()
end

K:RegisterModule("PersonalBuffs",nil,function() M:Apply() end)

