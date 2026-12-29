local _,K=...
local L = K.L
local M={buttons={},info={},counts={},states={},list={},wanted={}}
K.Consumables=M
local R=K.ConsumableRules
local foodBuffDelay=10
local foodSpells={}
for _,def in pairs(R.buffItems) do
    if def.eatSpellID then foodSpells[def.eatSpellID]=true end
end
local talentEvents={SPELLS_CHANGED=true,PLAYER_TALENT_UPDATE=true,PLAYER_SPECIALIZATION_CHANGED=true,
    ACTIVE_TALENT_GROUP_CHANGED=true,ACTIVE_COMBAT_CONFIG_CHANGED=true,TRAIT_CONFIG_UPDATED=true,CHARACTER_POINTS_CHANGED=true}
-- Fixed cyan/lilac distinguish main/off hand and primary/secondary choices.
local tooltipColors={"|cff79d9eb","|cffc5a3eb"}
local tooltipIndent="　　" -- two full-width glyphs, matching the 左：/右： labels
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g=pcall(fn,...);if ok then return a,b,c,d,e,f,g end
end
local function number(v) if K.Plain(v) and type(v)=="number" and v==v and v>=0 and v<math.huge then return v end end
local function text(v) if K.Plain(v) and type(v)=="string" and v~="" then return v end end
local function combat()
    if InCombatLockdown() then return true end
    local value=call(UnitAffectingCombat,"player")
    return not K.Plain(value) or value==true
end
function M:TalentProfile()
    if not self.talentProfile and not combat() and K.CharacterStats then
        local stats=K.CharacterStats
        stats:Refresh(true)
        local profile=stats:GetProfile()
        local class=profile.class
        if not class then
            local _,token=call(UnitClass,"player")
            class=text(token)
        end
        self.talentProfile={class=class,tree=profile.tree,autoMode=profile.autoMode,bear=K.TalentIdentity:ForProfile(profile)=="DRUID:bear"}
    end
    return self.talentProfile
end

function M:ScopeMode()
    if K.PlayerIsDead() then return "idle" end
    if K.Travel and K.Travel.blocked then return "idle" end
    local db=K.db.consumables
    local area,name=K:MonitorArea()
    if not area or db.areas[area]~=true then return "idle" end
    if not db.potions and not db.weapons then return "idle" end
    local plan=db.weapons and R:WeaponButtonPlan(self:TalentProfile())
    local mode=not db.potions and plan and plan.spells and "imbue" or "active"
    return mode,area,name,db.weapons,plan
end

function M:CombatVisibility(preview)
    if not self.guard or InCombatLockdown() then return end
    local show=K.db.consumables.showInCombat and not preview and not K.Movers.editing
    local rule=show and "[@player,dead] hide; show" or "[combat][@player,dead] hide; show"
    if self.visibilityRule~=rule then
        RegisterStateDriver(self.guard,"visibility",rule)
        self.visibilityRule=rule
    end
end

function M:Create()
    if InCombatLockdown() then return end
    if self.frame then
        if K.Movers.editing then for _,b in pairs(self.buttons) do self:Actions(b,{},true) end end
        return
    end
    -- Secure visibility and all item bindings are prepared before combat.
    -- Never rebind, reparent or move a protected button while locked down.
    self.guard=CreateFrame("Frame","KzzRaidToolboxConsumableGuard",UIParent,"SecureHandlerStateTemplate")
    self.guard:SetAllPoints(UIParent)
    self:CombatVisibility(true)
    self.frame=CreateFrame("Frame","KzzRaidToolboxConsumables",self.guard)
    self.frame:SetFrameStrata("MEDIUM");self.frame:Hide()
    self.drag=K.Movers:Create(self.frame,self,function() return K.db.consumables end,
        L["磨刀石与药剂"],"KzzRaidToolboxConsumablesMover",function() return not combat() end)
end
function M:Button(key)
    if self.buttons[key] then return self.buttons[key] end
    local b=CreateFrame("Button",nil,self.frame,"SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp","AnyDown")
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetAllPoints(b);b.icon:SetTexCoord(.075,.925,.075,.925)
    b.time=b:CreateFontString(nil,"OVERLAY","GameFontNormal")
    -- Keep the item cooldown above the combat aura layer and separate from buff time.
    local cd=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate")
    cd:SetAllPoints(b);cd:SetFrameLevel(b:GetFrameLevel()+20)
    cd:EnableMouse(false);cd:SetHideCountdownNumbers(true)
    cd:SetDrawEdge(false);cd:SetDrawBling(false);cd:SetSwipeColor(0,0,0,.7)
    cd.noCooldownCount=true
    cd.seconds=cd:CreateFontString(nil,"OVERLAY","GameFontNormal")
    cd.seconds:SetPoint("CENTER");cd.seconds:SetTextColor(1,1,1)
    cd:Hide();b.itemCooldown=cd
    b:SetScript("OnEnter",function(owner) M.hover=owner;M:Tooltip(owner) end)
    b:SetScript("OnLeave",function() M.hover=nil;if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("PostClick",function(owner,button) M:MealClick(owner,button);M:Queue(true) end)
    b:Hide();self.buttons[key]=b;return b
end
function M:Item(id,fallback)
    self.wanted[id]=true
    local info=self.info[id] or {};self.info[id]=info
    local name=call(C_Item and C_Item.GetItemNameByID,id)
    local texture=call(C_Item and C_Item.GetItemIconByID,id)
    info.name=text(name) or info.name or fallback or (L["物品 #"]..id)
    if K.Plain(texture) and texture then info.icon=texture end
    if not text(name) and not info.requested then
        info.requested=true;call(C_Item and C_Item.RequestLoadItemDataByID,id)
    end
    return info
end
function M:Count(id)
    if self.counts[id]==nil then self.counts[id]=number(call(C_Item and C_Item.GetItemCount,id,false,false,false,false)) or 0 end
    return self.counts[id]
end
function M:WeaponRow(slot)
    local row=R:WeaponItem(slot)
    if not row then return end
    local info=self:Item(row.id,L["武器"])
    local texture=call(GetInventoryItemTexture,"player",slot)
    row.key,row.name="weapon"..slot,info.name
    row.icon=K.Plain(texture) and texture or info.icon or row.icon or 134400
    return row
end
function M:Weapons(coating)
    local rows={}
    local level=number(call(UnitLevel,"player")) or 0
    local imbue=coating and coating.spells
    local useStones=R:UsesStones(coating)
    local choices={}
    if imbue then
        choices=self:ImbueChoices(imbue)
    elseif coating then
        for _,family in ipairs(coating.families) do
            for _,def in ipairs(family) do
                local count=level>=def.level and self:Count(def.id) or 0
                local alternate=def.alternate and self:Count(def.alternate) or 0
                if count+alternate>0 then
                    choices[#choices+1]={id=count>0 and def.id or def.alternate,count=count+alternate,def=def}
                    break
                end
            end
            if #choices==2 then break end
        end
    end
    if useStones then
        for _,def in ipairs(R.stones) do for _,id in ipairs(def.ids) do self:Count(id) end end
    end
    for _,slot in ipairs(R.weaponSlots) do
        local row=self:WeaponRow(slot)
        if R:WeaponFits(coating,row) then
            if imbue then row.imbue=true else row.coating=coating end
            row.choices=useStones and R:Choices(row.kind,level,self.counts,choices[1]) or choices
            rows[#rows+1]=row
        end
    end
    return rows
end
function M:ImbueChoices(definitions)
    local choices=self.imbueChoices
    if not choices then
        choices={};self.imbueChoices=choices
        local known=C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
        for _,def in ipairs(definitions) do
            for _,id in ipairs(def.spells) do
                local learned=call(known,id)
                if K.Plain(learned) and learned==true then
                    choices[#choices+1]={id=id,def=def,spell=true}
                    break
                end
            end
        end
    end
    return choices
end
local function enchantState(list,enchantType,definitions,alternatives)
    if not enchantType then return {known=false} end
    for _,entry in ipairs(list) do
        if not K.Plain(entry) or type(entry)~="table" or not K.Plain(entry.enchantType) then
            return {known=false}
        end
        if entry.enchantType==enchantType and not K.Plain(entry.hasEnchant) then return {known=false} end
        if entry.enchantType==enchantType and entry.hasEnchant then
            if not K.Plain(entry.enchantID) or not K.Plain(entry.timeLeft) then return {known=false} end
            local def=definitions[entry.enchantID] or (alternatives and alternatives[entry.enchantID])
            if def then
                local left=number(entry.timeLeft)
                if not left then return {known=false} end
                if left==0 then
                    if def.indefinite then return {known=true,present=true,def=def,expires=0} end
                    return {known=true,present=false}
                end
                local seconds=left/1000
                return {known=true,present=true,def=def,duration=def.duration or seconds,expires=GetTime()+seconds}
            end
        end
    end
    return {known=true,present=false}
end
-- Temporary and Imbue can be active together. Show the earlier expiry once
-- both are covered, and don't demand another stone after the bag runs out.
local function combinedState(row,imbue,stone)
    local state={imbue=imbue,stone=stone}
    local hasImbue=row.choices[1] and row.choices[1].spell
    local hasStone=row.choices[hasImbue and 2 or 1]
    local needImbue=hasImbue or not (hasStone or stone.present)
    local missingImbue=needImbue and imbue.known and not imbue.present
    local missingStone=hasStone and stone.known and not stone.present
    if missingImbue or missingStone then
        state.known,state.present=true,false
        if hasImbue and hasStone and not (missingImbue and missingStone) then
            state.hint=missingStone and L.COATING_RIGHT or L.COATING_LEFT
        end
    elseif (needImbue and not imbue.known) or (hasStone and not stone.known) then
        state.known=false
    else
        local first=imbue.present and imbue or stone
        if stone.present and (first.expires==0 or stone.expires<first.expires) then first=stone end
        state.known,state.present=first.known,first.present
        state.duration,state.expires=first.duration,first.expires
    end
    return state
end
function M:WeaponState(row,bySlot)
    local enum=Enum and Enum.WeaponSlot;local types=Enum and Enum.ItemEnchantType
    if not enum or not types or not C_Item or not C_Item.GetWeaponEnchantInfo then return {known=false} end
    local list=bySlot[row.slot]
    if list==nil then
        list=call(C_Item.GetWeaponEnchantInfo,row.slot==16 and enum.MainHand or enum.OffHand)
        if not K.Plain(list) or type(list)~="table" then list=false end
        bySlot[row.slot]=list
    end
    if not list then return {known=false} end
    local coating=row.coating
    if row.imbue then
        local imbue=enchantState(list,types.Imbue,R.imbuesByEnchant)
        local stone=enchantState(list,types.Temporary,R.byEnchant)
        return combinedState(row,imbue,stone)
    elseif coating then
        return enchantState(list,types[coating.enchantType],coating.byEnchant,coating==R.hunterOil and R.byEnchant)
    end
    return enchantState(list,types.Temporary,R.byEnchant)
end
function M:PresetRows(area,name)
    local mapID
    if area=="outdoor" then
        name=text(call(GetRealZoneText))
        mapID=number(call(C_Map and C_Map.GetBestMapForUnit,"player"))
    end
    local natural=R:NaturalArea(name,mapID)
    local rows={}
    local level=number(call(UnitLevel,"player")) or 0
    local profile=self:TalentProfile()
    local defaults=R:WarriorDamageDefaults(profile)
    for _,group in ipairs(R:BuffGroups(profile,natural)) do
        local preferredID=defaults and defaults[group.key]
        local row={key="preset-"..group.key,title=group.title,group=group,choices={},variants={}}
        local boundChoices,variantIDs={},{}
        local function addVariant(id)
            local def=R.buffItems[id]
            local info=self:Item(id,def.name)
            local choice={id=id,buffID=def.buffID,name=info.name,icon=info.icon or def.icon,
                effect=def.effect,count=self:Count(id),covers=def.covers}
            row.variants[#row.variants+1]=choice;variantIDs[id]=true
            return choice
        end
        for _,id in ipairs(group.ids) do
            local def=R.buffItems[id]
            if level>=def.level then
                local choice=addVariant(id)
                if id==preferredID then row.fallback=choice end
                local choiceKey=group.choiceFamilies and group.choiceFamilies[id]
                    or group.setsRoute and def.covers or group.distinctClicks and def.buffID
                if choice.count>0 then
                    local mouse=group.mouseByItem and group.mouseByItem[id]
                    if mouse then
                        if not row.choices[mouse] then row.choices[mouse]=choice end
                    elseif #row.choices<group.buttons and (not choiceKey or not boundChoices[choiceKey]) then
                        row.choices[#row.choices+1]=choice
                        if choiceKey then boundChoices[choiceKey]=true end
                    end
                end
            end
        end
        row.fallback=row.fallback or row.variants[1]
        local first=row.choices[1] or row.choices[2] or row.fallback
        if first then
            if group.key=="flask" then
                for _,id in ipairs(R.flaskIDs) do
                    if not variantIDs[id] then addVariant(id) end
                end
            end
            row.id,row.name,row.icon=first.id,first.name,first.icon
            rows[#rows+1]=row
        end
    end
    return rows
end

local function readBuff(buffID,restricted)
    if restricted then
        local check=C_Secrets.ShouldSpellAuraBeSecret
        local hidden=call(check,buffID)
        if not K.Plain(hidden) or hidden~=false then return {known=false} end
    end
    local ok,aura=pcall(C_UnitAuras.GetPlayerAuraBySpellID,buffID)
    if not ok or not K.Plain(aura) then return {known=false} end
    if not aura then return {known=true,present=false} end
    if type(aura)~="table" then return {known=false} end
    local duration,expires=number(aura.duration),number(aura.expirationTime)
    if not duration or not expires then return {known=false} end
    return {known=true,present=true,duration=duration,expires=expires}
end

local function foodWindow(aura,now)
    if not aura.present or aura.duration<=0 or aura.expires<=now then return end
    local start=aura.expires-aura.duration
    local finish=math.min(aura.expires,start+foodBuffDelay)
    if finish>now then return start,finish end
end

local function nearUse(use,start)
    return use and math.abs(use.at-start)<=1.5
end

function M:EatingState(row)
    local now=GetTime()
    local click,cast=self.foodClick,self.foodCast
    local auras={}
    local function aura(id)
        if not id then return {known=false} end
        if not auras[id] then auras[id]=readBuff(id) end
        return auras[id]
    end
    local best,bestStart,bestClicked
    for _,choice in ipairs(row.variants) do
        local def=R.buffItems[choice.id]
        local start,finish=foodWindow(aura(def.recoverySpellID),now)
        if start then
            local prepStart,prepEnd=foodWindow(aura(def.eatSpellID),now)
            local clicked=click and click.id==choice.id and nearUse(click,start)
            local confirmed=cast and cast.spell==def.eatSpellID and nearUse(cast,start)
                or clicked and choice.count<click.count
            -- A normal food/drink can share the recovery aura. Only a matched
            -- preparation aura, confirmed cast, or consumed clicked item identifies this recipe.
            local prepared=prepStart and math.abs(prepStart-start)<=1.5
            if prepared or confirmed then
                if not best or start>bestStart or start==bestStart and clicked and not bestClicked then
                    best={known=true,present=true,eating=true,expires=prepared and math.min(finish,prepEnd) or finish,
                        duration=foodBuffDelay,variant=choice}
                    bestStart,bestClicked=start,clicked
                end
            end
        end
    end
    return best
end

function M:MealClick(button,mouse)
    local row=button.row
    if not row or not row.group or row.group.key~="food" or not self.active or self.previewUntil
        or K.Movers.editing or combat() then return end
    local index=mouse=="LeftButton" and 1 or mouse=="RightButton" and 2
    if not index then return end
    local choice=row.choices[index] or not row.group.mouseByItem and row.choices[1]
    if choice then self.foodClick={id=choice.id,count=choice.count,at=GetTime()} end
end

function M:DrugState(row)
    local restricted=false
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local secret=call(C_Secrets.ShouldAurasBeSecret)
        restricted=not K.Plain(secret) or secret~=false
    end
    if not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then return {known=false} end
    if not row.variants then return readBuff(row.buffID,restricted) end
    if row.group.key=="food" and not restricted and not combat() then
        local eating=self:EatingState(row)
        if eating then return eating end
    end
    local seen,known={},true
    local preferred=row.group and row.group.preferredAura
    local active
    for _,variant in ipairs(row.variants) do
        local id=variant.buffID
        if not seen[id] then
            seen[id]=true
            local state=readBuff(id,restricted)
            if state.present then
                local left,right=row.choices[1],row.choices[2]
                state.variant=(left and left.buffID==id and left) or (right and right.buffID==id and right) or variant
                if not preferred or id==preferred then return state end
                active=active or state
            end
            if not state.known then known=false end
        end
    end
    return active or {known=known,present=false}
end

local function weaponChoice(row,mouse)
    return row.choices[mouse] or row.choices[1]
end
local function coatingMacro(choice,slot)
    return "/use [nocombat] item:"..choice.id.."\n/use [nocombat] "..slot
end

function M:Actions(b,row,preview)
    if InCombatLockdown() then return end
    for mouse=1,2 do
        local kind,item,macro,spell,targetSlot
        if not preview then
            if row.slot then
                local choice=weaponChoice(row,mouse)
                if choice then
                    if choice.spell then
                        -- Apply a targeted spell to the equipped slot if the client requests an item target.
                        kind,spell,targetSlot="spell",choice.id,row.slot
                    else
                        kind,macro="macro",coatingMacro(choice,row.slot)
                    end
                end
            elseif row.variants then
                local choice=row.choices[mouse]
                if not choice and not row.group.mouseByItem then choice=row.choices[1] end
                if choice then kind,item="item","item:"..choice.id end
            elseif row.usable then
                kind,item="item","item:"..row.id
            end
        end
        b:SetAttribute("type"..mouse,kind)
        b:SetAttribute("item"..mouse,item)
        b:SetAttribute("unit"..mouse,row.group and row.group.elixir and kind=="item" and "player" or nil)
        b:SetAttribute("macrotext"..mouse,macro)
        b:SetAttribute("spell"..mouse,spell)
        b:SetAttribute("target-slot"..mouse,targetSlot)
    end
end
local anchors={TOPLEFT={0,1},TOP={.5,1},TOPRIGHT={1,1},LEFT={0,.5},CENTER={.5,.5},RIGHT={1,.5},
    BOTTOMLEFT={0,0},BOTTOM={.5,0},BOTTOMRIGHT={1,0}}
function M:Anchor()
    if self.moving then return end
    K.Movers:AnchorBottomLeft(self.frame,K.db.consumables)
    self.drag:Position()
end
function M:IconsPerRow()
    return math.max(4,math.floor(K.Number(K.db.consumables.maxPerRow,4)))
end
function M:IconLayout(rows)
    local db=K.db.consumables
    local size,gap=K.Clamp(db.size,16,100),K.Clamp(db.spacing,0,30)
    local maxPerRow=db.splitRows and self:IconsPerRow() or nil
    return K.Movers:IconLayout(rows,size,gap,db.growth,maxPerRow,db.rowGrowth)
end
local function eatingSeconds(state,now)
    return math.min(foodBuffDelay,math.max(0,math.ceil(state.expires-now))).."S"
end

function M:SetEatingGlow(button,on,size)
    if not on then
        if button.eatingGlow then button.eatingPulse:Stop();button.eatingGlow:Hide() end
        return
    end
    if not button.eatingGlow then
        button.eatingGlow,button.eatingPulse=K.EdgeGlow:CreateReady(button)
        button:HookScript("OnHide",function(owner) M:SetEatingGlow(owner,false) end)
    end
    if size~=button.eatingGlowSize then
        button.eatingGlowSize=size
        button.eatingGlow:SetScale(size/K.EdgeGlow.canvasSize)
    end
    button.eatingGlow:Show()
    if not button.eatingPulse:IsPlaying() then button.eatingPulse:Play() end
end

-- When Lua cannot read an aura, the client displays it above the missing
-- artwork. Allocate the container, anchors and candidate list before lockdown.
local function stopNative(b)
    if not b.nativeActive then return end
    b.nativeActive=nil
    b.auraLayer:Hide()
    call(b.auraLayer.SetEnabled,b.auraLayer,false)
end
local function prepareNative(b,row,fontSize)
    stopNative(b)
    b.nativeReady=nil
    if row.slot then return end
    local ids,order={},{}
    local function include(id)
        if id and not ids[id] then ids[id]=true;order[#order+1]=id end
    end
    if row.variants then
        for _,choice in ipairs(row.variants) do include(choice.buffID) end
    else include(row.buffID) end
    if #order==0 then return end
    local token=table.concat(order,",")
    if not M.auraFont then M.auraFont=CreateFont("KzzRaidToolboxConsumableAuraTime") end
    if M.auraFontSize~=fontSize then
        M.auraFont:SetFont(GameFontNormal:GetFont(),fontSize,"THICKOUTLINE")
        M.auraFontSize=fontSize
    end
    if b.nativeKey==token then
        b.nativeReady=b.auraLayer~=nil
        return
    end
    b.nativeKey=token
    local container
    local ok=pcall(function()
        if C_AddOns then call(C_AddOns.LoadAddOn,"Blizzard_AuraContainer") end
        container=CreateFrame("AuraContainer",nil,M.frame,"CustomAuraContainerTemplate")
        container:SetAllPoints(b)
        container:SetFrameLevel(b:GetFrameLevel()+16)
        container:EnableMouse(false)
        container:Hide();container:SetEnabled(false)
        if container.SetAuraProcessingPolicy and CustomAuraContainerAuraProcessingPolicy then
            container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
        end
        local formatter=call(K.TeamBuffs.MinuteFormatter)
        local color=NORMAL_FONT_COLOR or {r=1,g=.82,b=0}
        container:AddAuraSlot("active","HELPFUL",{
            candidateFilters={includeSpellIDs=ids},
            initializeFrame=function(aura)
                aura:SetAllPoints(container)
                aura:SetFrameLevel(container:GetFrameLevel()+1)
                aura:EnableMouse(false)
                local cover=aura:CreateTexture(nil,"BACKGROUND")
                cover:SetAllPoints(aura);cover:SetColorTexture(0,0,0,1)
                local icon=aura:CreateTexture(nil,"ARTWORK")
                icon:SetAllPoints(aura);icon:SetTexCoord(.075,.925,.075,.925)
                aura:SetIcon(icon)
                local time=aura:CreateFontString(nil,"OVERLAY","GameFontNormal")
                time:SetPoint("BOTTOM",0,2)
                time:SetFontObject(M.auraFont)
                time:SetTextColor(color.r,color.g,color.b)
                if not formatter or not pcall(aura.SetDurationText,aura,time,{textFormatter=formatter}) then
                    aura:SetDurationText(time)
                end
            end,
        })
        container:SetAuraSlotEnabled("active",true)
        container:SetUnit("player")
    end)
    if not ok and container then call(container.Hide,container) end
    b.auraLayer=ok and container or nil
    b.nativeReady=ok
end
local function useNative(b)
    if not b.nativeReady then return false end
    if b.nativeActive then return true end
    b.nativeActive=true
    local ok=pcall(function()
        b.auraLayer:SetEnabled(true)
        b.auraLayer:Show()
    end)
    if not ok then stopNative(b);b.nativeReady=false end
    return ok
end

-- Both render paths use the same desaturation, glow and duration rules.
-- Only visual regions are updated here; secure click bindings stay untouched.
local function paintState(self,b,row,state,preview)
    b.state=state
    local yellow=NORMAL_FONT_COLOR or {r=1,g=.82,b=0}
    b.time:SetTextColor(yellow.r,yellow.g,yellow.b)
    b.icon:SetTexture(state.variant and state.variant.icon or row.icon or 134400)
    local absent=state.known and not state.present
    b.icon:SetDesaturated(absent or false)
    if absent then K.ButtonGlow:Start(b) else K.ButtonGlow:Stop(b) end
    if state.eating then
        if b.binding then b.binding:SetEnabled(false) end
        b.time:SetText(eatingSeconds(state,GetTime()))
    else
        K.TeamBuffs.BindTime(self,b,state)
    end
    if preview then b.time:SetText(state.present and (row.imbue and "60M" or "30M") or "")
    elseif state.hint then b.time:SetText(state.hint)
    elseif row.missing and not row.slot and not state.present then
        b.time:SetTextColor(1,.35,.3)
        b.time:SetText(L["缺"])
    end
end

local function clearItemCooldown(cd)
    if not cd.endsAt then return end
    cd.endsAt,cd.duration,cd.remaining=nil,nil,nil
    cd:Hide();cd:Clear();cd.seconds:SetText("")
end

-- Recheck each bound item when the client reports a shared cooldown, including
-- uses from the bag or action bars. Never change secure actions during combat.
function M:UpdateCooldowns()
    K:CancelAfter("consumables-cooldown")
    if not (self.active or self.combatVisible) or self.layoutPreview or K.Movers.editing then return end
    local now,delay=GetTime()
    for _,row in ipairs(self.list) do
        local b=self.buttons[row.key]
        if b and b.row==row and not row.slot and not row.missing then
            local cd=b.itemCooldown
            local start,duration,enabled=K.BurstRules:ReadItemCooldown(row.id)
            if enabled and start>0 and duration>1.5 and start+duration>now then
                local endsAt=start+duration
                if cd.endsAt~=endsAt or cd.duration~=duration then
                    cd.endsAt,cd.duration=endsAt,duration
                    cd:SetCooldown(start,duration);cd:Show()
                end
                local left=endsAt-now
                local seconds=math.ceil(left)
                if cd.remaining~=seconds then
                    cd.remaining=seconds
                    cd.seconds:SetText(seconds.."s")
                end
                delay=math.min(delay or 1,math.max(.03,left-seconds+1+.01))
            else
                clearItemCooldown(cd)
            end
        end
    end
    if delay then K:After("consumables-cooldown",delay,function() M:UpdateCooldowns() end) end
end

function M:Render(rows,states,preview)
    if combat() then return end
    self:Create();local db=K.db.consumables
    self:CombatVisibility(preview)
    local width,height,positions,size=self:IconLayout(rows)
    if self.layoutReady then self:Anchor() end
    self.frame:SetSize(width,height);self.layoutReady=true;self:Anchor()
    local seen={};self.needsTextTimer=false;self.layoutPreview=preview
    for _,row in ipairs(rows) do
        local b=self:Button(row.key);local state=states[row.key] or {known=false};seen[row.key]=true
        b.row=row;b:SetSize(size,size);b:ClearAllPoints()
        local position=positions[row.key]
        b:SetPoint("BOTTOMLEFT",self.frame,"BOTTOMLEFT",position.x,position.y)
        local missing=not preview and not row.slot and row.missing==true and not state.present
        local timePoint=missing and "CENTER" or "BOTTOM"
        if b.timePoint~=timePoint then
            b.time:ClearAllPoints()
            b.time:SetPoint(timePoint,b,timePoint,0,missing and 0 or 2)
            b.timePoint=timePoint
        end
        b.time:SetFont(GameFontNormal:GetFont(),K.Clamp(db.fontSize,8,40),"THICKOUTLINE")
        b.itemCooldown.seconds:SetFont(GameFontNormal:GetFont(),math.min(math.floor(size*.45),K.Clamp(db.fontSize,8,40)),"THICKOUTLINE")
        if preview or K.Movers.editing or row.missing or row.slot then clearItemCooldown(b.itemCooldown) end
        self:SetEatingGlow(b,state.eating,size)
        if db.showInCombat and not preview and not K.Movers.editing then
            K.ButtonGlow:Prepare(b)
            prepareNative(b,row,K.Clamp(db.fontSize,8,40))
        else
            stopNative(b)
            b.nativeReady=nil
        end
        self:Actions(b,row,preview or K.Movers.editing)
        paintState(self,b,row,state,preview)
        b:Show()
    end
    for key,b in pairs(self.buttons) do if not seen[key] then self:Actions(b,{},true);self:StopButton(b);b:Hide() end end
    self.frame:SetShown(#rows>0);self.drag:Update(false)
    self:UpdateCooldowns()
    if self.hover then self:Tooltip(self.hover) end
end
function M:StopButton(b)
    clearItemCooldown(b.itemCooldown)
    stopNative(b)
    K.ButtonGlow:Stop(b);self:SetEatingGlow(b,false)
    if b.binding then b.binding:SetEnabled(false) end
end
function M:StopGlows()
    for _,b in pairs(self.buttons) do
        clearItemCooldown(b.itemCooldown)
        stopNative(b)
        K.ButtonGlow:Stop(b);self:SetEatingGlow(b,false)
    end
end
function M:Cancel()
    for _,key in ipairs({"refresh","due","preview","cooldown"}) do K:CancelAfter("consumables-"..key) end
    self.queued=nil
end
function M:Hide()
    if InCombatLockdown() then return end
    self:CombatVisibility(true)
    for _,b in pairs(self.buttons) do self:Actions(b,{},true);self:StopButton(b) end
    if self.frame then self.frame:Hide() end
    if self.drag then self.drag:Update(false) end
    if self.hover and GameTooltip then GameTooltip:Hide() end;self.hover=nil
end
function M:Schedule()
    K:CancelAfter("consumables-due")
    local now,due=GetTime()
    for _,state in pairs(self.states) do
        if state.known and state.present and state.expires and state.expires>now then
            local at=state.expires+.05
            if state.eating or self.needsTextTimer then
                local step=state.eating and 1 or 60
                local left=state.expires-now
                at=math.min(at,now+math.max(.05,left-(math.ceil(left/step)-1)*step+.01))
            end
            if not due or at<due then due=at end
        end
    end
    if due then K:After("consumables-due",math.max(.05,due-now),function()
        if M.combatVisible and combat() then M:CombatAuras();return end
        if not M.active or combat() then return end
        for _,state in pairs(M.states) do
            if state.present and state.expires and state.expires>0 and state.expires<=GetTime() then M:Refresh();return end
        end
        if M.needsTextTimer then
            M:Render(M.list,M.states)
        else
            local food=M.buttons["preset-food"]
            if food and food.state.eating then food.time:SetText(eatingSeconds(food.state,GetTime())) end
        end
        M:Schedule()
    end) end
end
local function hasStock(row)
    if row.choices then
        for _,choice in pairs(row.choices) do
            if choice.spell or (choice.count or 0)>0 then return true end
        end
        return false
    end
    return M:Count(row.id)>0
end

function M:Refresh()
    if not self.active or combat() then return end
    local mode,area,zone,weapons,plan=self:ScopeMode()
    if mode~=self.eventMode then self:Apply();return end
    if self.previewUntil then return end
    local rows=self.candidates
    if self.inventoryDirty or not rows then
        self.counts={};rows={}
        if weapons then
            for _,row in ipairs(self:Weapons(plan)) do rows[#rows+1]=row end
        end
        if K.db.consumables.potions then
            local presetBuffs={}
            for _,row in ipairs(self:PresetRows(area,zone)) do
                rows[#rows+1]=row
                for _,variant in ipairs(row.variants) do presetBuffs[variant.buffID]=true end
            end
            for _,entry in ipairs(R:List()) do
                if entry.setting.enabled~=false and not presetBuffs[entry.buffID] then
                    local info=self:Item(entry.id)
                    self:Count(entry.id)
                    rows[#rows+1]={key="drug"..entry.id,id=entry.id,setting=entry.setting,buffID=entry.buffID,name=info.name,icon=info.icon}
                end
            end
        end
        self.candidates=rows;self.inventoryDirty=nil
    end
    local visible,states,bySlot={},{},{}
    local coveredAttribute,fallbackCoveredAttribute
    for _,row in ipairs(rows) do
        local group=row.group
        local options=R:IconOptions(row)
        if options.enabled~=false and (not options.bagOnly or hasStock(row))
            and not (group and group.attribute and group.attribute==coveredAttribute) then
            local state=row.slot and self:WeaponState(row,bySlot) or self:DrugState(row)
            -- Crit groups are listed before their complementary attribute groups.
            if group and group.setsRoute then
                local crit=state.variant or row.choices[1]
                coveredAttribute=crit and crit.covers
                fallbackCoveredAttribute=not crit and row.fallback.covers or nil
            end
            local available,missing
            if row.choices then
                missing=not next(row.choices)
                available=not missing
            else
                missing=self:Count(row.id)==0
                if not missing then
                    local usable=call(C_Item and C_Item.IsUsableItem or IsUsableItem,row.id)
                    available=K.Plain(usable) and usable~=false
                end
            end
            row.usable,row.missing=available,missing
            local redundant=group and group.attribute and group.attribute==fallbackCoveredAttribute
            local showMissing=missing and not redundant and (not group or group.showMissing~=false)
            if row.slot or available or state.present or showMissing then
                visible[#visible+1]=row
                states[row.key]=state
            end
        end
    end
    self.list,self.states=R:SortIcons(visible),states;self:Render(self.list,states);self:Schedule()
end
function M:Queue(inventory)
    if inventory then self.inventoryDirty=true end
    if not self.active or self.previewUntil or combat() or self.queued then return end
    self.queued=true
    K:After("consumables-refresh",.15,function() M.queued=nil;M:Refresh() end)
end
function M:Watch(mode)
    if self.eventMode==mode then return end
    if not self.events then
        self.events=CreateFrame("Frame");self.events:SetScript("OnEvent",function(_,event,...) M:Event(event,...) end)
    end
    local e=self.events;e:UnregisterAllEvents();self.eventMode=mode
    if mode~="combat" and mode~="off" then
        for event in pairs(talentEvents) do pcall(e.RegisterEvent,e,event) end
    end
    if mode=="off" then return end
    if mode=="active" or mode=="combat" and self.combatVisible then
        e:RegisterEvent("BAG_UPDATE_COOLDOWN")
    end
    for _,event in ipairs({"PLAYER_REGEN_ENABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"}) do e:RegisterEvent(event) end
    if mode=="combat" then
        if self.combatVisible then
            e:RegisterUnitEvent("UNIT_AURA","player")
            e:RegisterUnitEvent("UNIT_INVENTORY_CHANGED","player")
            pcall(e.RegisterEvent,e,"WEAPON_ENCHANT_CHANGED")
            pcall(e.RegisterEvent,e,"ADDON_RESTRICTION_STATE_CHANGED")
        end
        return
    end
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA"}) do e:RegisterEvent(event) end
    if mode=="idle" then return end
    for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","WEAPON_ENCHANT_CHANGED","GET_ITEM_INFO_RECEIVED","ADDON_RESTRICTION_STATE_CHANGED"}) do
        pcall(e.RegisterEvent,e,event)
    end
    e:RegisterEvent("BAG_UPDATE_DELAYED");e:RegisterEvent("PLAYER_LEVEL_UP")
    if mode=="active" then
        e:RegisterUnitEvent("UNIT_AURA","player")
        e:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED","player")
    end
    e:RegisterUnitEvent("UNIT_INVENTORY_CHANGED","player")
end
-- Restricted aura slots are painted by the client. The underlying gray icon
-- and glow are visible only when no candidate matches the slot.
function M:CombatAuras()
    if not self.combatVisible or not combat() then return end
    self.needsTextTimer=false
    local bySlot={}
    for _,row in ipairs(self.list or {}) do
        local b=self.buttons[row.key]
        if b and b.row==row then
            local state=row.slot and self:WeaponState(row,bySlot) or self:DrugState(row)
            if not state.known and useNative(b) then
                b.state=state
                self.states[row.key]=state
                if b.binding then b.binding:SetEnabled(false) end
                b.time:SetTextColor(1,.35,.3)
                b.time:SetText(row.missing and L["缺"] or "")
                b.icon:SetTexture(row.icon or 134400)
                b.icon:SetDesaturated(true)
                K.ButtonGlow:Start(b)
            else
                stopNative(b)
                local last=b.state
                if not state.known and last and last.known and last.present and not last.eating
                    and last.expires and (last.expires==0 or last.expires>GetTime()) then
                    state=last
                end
                self.states[row.key]=state
                paintState(self,b,row,state)
            end
        end
    end
    self:Schedule()
end
function M:Event(event,unit,_,spellID)
    if event=="BAG_UPDATE_COOLDOWN" then self:UpdateCooldowns();return end
    if event=="PLAYER_REGEN_DISABLED" then
        self.foodClick,self.foodCast=nil,nil
        self:CombatPause();return
    end
    if self.eventMode=="combat" and (event=="UNIT_AURA" or event=="UNIT_INVENTORY_CHANGED"
        or event=="WEAPON_ENCHANT_CHANGED" or event=="ADDON_RESTRICTION_STATE_CHANGED") then
        if (event=="UNIT_AURA" or event=="UNIT_INVENTORY_CHANGED") and text(unit)~="player" then return end
        if self.combatVisible and not self.queued then
            self.queued=true
            K:After("consumables-refresh",.15,function() M.queued=nil;M:CombatAuras() end)
        end
        return
    end
    if event=="UNIT_SPELLCAST_SUCCEEDED" then
        if text(unit)=="player" and K.db.consumables.potions and foodSpells[number(spellID)] then
            self.foodCast={spell=spellID,at=GetTime()}
            self:Queue()
        end
        return
    end
    if talentEvents[event] then
        if event=="PLAYER_SPECIALIZATION_CHANGED" and text(unit)~="player" then return end
        self.talentProfile=nil;self.imbueChoices=nil
        self:Queue(true)
        return
    end
    if event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA"
        or event=="PLAYER_DEAD" or event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST" then
        if event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD" then
            self.talentProfile=nil;self.imbueChoices=nil
        end
        self.previewUntil=nil;self:Apply();return
    end
    if event=="GET_ITEM_INFO_RECEIVED" and (not K.Plain(unit) or not self.wanted[unit]) then return end
    if (event=="UNIT_AURA" or event=="UNIT_INVENTORY_CHANGED") and (not K.Plain(unit) or unit~="player") then return end
    self:Queue(event=="BAG_UPDATE_DELAYED" or event=="PLAYER_LEVEL_UP" or event=="PLAYER_EQUIPMENT_CHANGED" or event=="UNIT_INVENTORY_CHANGED"
        or event=="GET_ITEM_INFO_RECEIVED")
end
function M:CombatPause()
    self:Cancel()
    self.active=false
    self.combatVisible=K.db.consumables.showInCombat and self.frame and self.frame:IsShown()
        and not self.previewUntil and not K.Movers.editing and not K.PlayerIsDead() or false
    if self.combatVisible then
        self:CombatAuras()
        self:UpdateCooldowns()
        if self.hover then self:Tooltip(self.hover) end
    else
        self:StopGlows()
    end
    self.previewUntil=nil
    self:Watch("combat")
end
function M:Apply()
    if combat() and (InCombatLockdown() or not K.PlayerIsDead()) then
        self:CombatPause();return
    end
    self.combatVisible=nil
    self:Cancel();self.active=false;self.previewUntil=nil;self.inventoryDirty=true
    local enabled=K.db.consumables.enabled
    if not enabled then
        self.foodClick,self.foodCast=nil,nil
        self.talentProfile=nil;self.imbueChoices=nil;self:Hide();self:Watch("off");return
    end
    self:Create()
    local mode=self:ScopeMode()
    if mode=="idle" then
        self.foodClick,self.foodCast=nil,nil
        self.previewUntil=nil;self:Hide();self:Watch(mode);return
    end
    self.active=true;self:Watch(mode);self:Refresh()
end
function M:RefreshLayout()
    if self.previewUntil then self:Preview() else self:Refresh() end
end
function M:SetIconOrder(keys)
    if not K:CanConfigure() then return false end
    K.db.consumables.order=keys
    self:RefreshLayout()
    return true
end
function M:MoveIcon(key,step)
    if not K:CanConfigure() then return false end
    local rows=R:IconOrder()
    for index,row in ipairs(rows) do
        if row.key==key and rows[index+step] then
            rows[index],rows[index+step]=rows[index+step],row
            local keys={}
            for i,def in ipairs(rows) do keys[i]=def.key end
            return self:SetIconOrder(keys)
        end
    end
    return false
end
function M:Samples()
    local db=K.db.consumables
    local rows,hasPresets={},false
    for _,row in ipairs(self.candidates or {}) do
        local weapon=row.slot and db.weapons
        local potion=not row.slot and db.potions and (not row.variants or not self.inventoryDirty)
        if self.states[row.key] and (weapon or potion) and R:IconOptions(row).enabled~=false then
            rows[#rows+1]={key=row.key,id=row.id,slot=row.slot,imbue=row.imbue,name=row.name,icon=row.icon,choices={}}
            if row.variants then hasPresets=true end
        end
    end
    if #rows==0 and db.weapons and R:IconOptions({key="weapons"}).enabled~=false then
        local plan=R:WeaponButtonPlan(self:TalentProfile())
        rows[#rows+1]={key="weapon16",name=L["武器涂抹预览"],slot=16,imbue=plan and plan.spells~=nil,
            icon="Interface\\Icons\\INV_Staff_13",choices={}}
    end
    if db.potions and not hasPresets then
        local profile=self:TalentProfile()
        local defaults=R:WarriorDamageDefaults(profile)
        local groups=R:BuffGroups(profile,false)
        local coveredAttribute
        for _,group in ipairs(groups) do
            local id=defaults and defaults[group.key] or group.ids[1]
            local def=R.buffItems[id]
            if group.setsRoute then coveredAttribute=def.covers end
            if R:IconOptions({key="preset-"..group.key}).enabled~=false and (not group.attribute or group.attribute~=coveredAttribute) then
                rows[#rows+1]={key="preset-"..group.key,name=def.name,icon=def.icon}
            end
        end
        if #groups==0 and #self.list==0 then
            rows[#rows+1]={key="sampleDrug",name=L["药剂预览"],icon="Interface\\Icons\\INV_Potion_98"}
        end
    end
    rows=R:SortIcons(rows)
    for i,row in ipairs(rows) do row.previewPresent=i%2==1 end
    return rows
end
function M:Preview()
    if combat() or K.PlayerIsDead() or not K.db.consumables.enabled then return end
    self:Cancel();self:Create();self.previewUntil=GetTime()+10
    local rows,states=self:Samples(),{}
    for _,row in ipairs(rows) do
        local duration=row.imbue and 3600 or 1800
        states[row.key]={known=true,present=row.previewPresent,expires=GetTime()+duration,duration=duration}
    end
    self:Render(rows,states,true)
    K:After("consumables-preview",10,function() M.previewUntil=nil;M:Apply() end)
end
function M:ResetPosition()
    if combat() then return end
    for _,key in ipairs({"point","relative","x","y"}) do K.db.consumables[key]=K.defaults.consumables[key] end
    self:Apply()
end
local function showWeaponEffect(effect,label)
    if not effect or not effect.known then
        GameTooltip:AddLine(label..L["状态未知"],.7,.7,.7,true)
    elseif not effect.present then
        GameTooltip:AddLine(label..L["未生效"],1,.65,.35,true)
    else
        local minutes=math.ceil(math.max(0,effect.expires-GetTime())/60)
        GameTooltip:AddLine(label..effect.def.name..L["（剩余 "]..minutes..L[" 分钟）"],.3,1,.4,true)
    end
end
function M:Tooltip(b)
    if not b:IsShown() or not GameTooltip then return end
    local row,state=b.row,b.state;if not row then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:ClearLines()
    if self.previewUntil then GameTooltip:AddLine(row.name,1,.82,0);GameTooltip:AddLine(L["预览"],.7,.7,.7)
    elseif row.slot then
        local hand=row.slot==16 and 1 or 2
        GameTooltip:AddLine(tooltipColors[hand]..(hand==1 and L["主手："] or L["副手："])..row.name.."|r",1,1,1)
        if row.imbue then
            local wind=row.choices[1] and row.choices[1].spell
            if wind or (state and state.imbue and state.imbue.present) then
                showWeaponEffect(state and state.imbue,L["灌注："])
            else
                GameTooltip:AddLine(L["风怒武器（未学习）"],.6,.6,.6,true)
            end
            showWeaponEffect(state and state.stone,L["石头："])
        elseif state and state.def then
            GameTooltip:AddLine(L["已涂："]..tooltipColors[hand]..state.def.name.."|r",1,1,1)
            GameTooltip:AddLine("　"..tooltipIndent..state.def.effect,.3,1,.4,true)
        end
        for mouse=1,2 do
            local label=mouse==1 and L["左："] or L["右："]
            local choice=weaponChoice(row,mouse)
            if choice then
                local count=choice.count and (L["（"]..choice.count..L["）"]) or ""
                GameTooltip:AddLine(label..tooltipColors[mouse]..choice.def.name..count.."|r",1,1,1,true)
                GameTooltip:AddLine(tooltipIndent..choice.def.effect,.3,1,.4,true)
            end
        end
        if not row.choices[1] then
            local name=row.coating and row.coating.label or (row.kind=="blunt" and L["平衡石"] or L["磨刀石"])
            GameTooltip:AddLine(L["背包中没有可用的"]..name..L["。"],1,.35,.3,true)
        elseif row.imbue and row.choices[1].spell and not row.choices[2] then
            GameTooltip:AddLine(L["背包中没有可用的磨刀石或平衡石。"],.6,.6,.6,true)
        end
    elseif row.variants then
        GameTooltip:AddLine(row.title,1,.82,0)
        if state and state.variant then
            if state.eating then GameTooltip:AddLine(L["正在进食："]..state.variant.name,1,.82,0,true)
            elseif row.group.key=="flask" then
                GameTooltip:AddLine(L["当前效果 "]..state.variant.name.." · "..state.variant.effect,.3,1,.4,true)
            else GameTooltip:AddLine(L["当前效果 "]..state.variant.effect,.3,1,.4,true) end
        end
        local buttonLabels=row.group.buttonLabels
        for i=1,2 do
            local choice=row.choices[i]
            local label=i==1 and L["左："] or L["右："]
            if choice then
                if not buttonLabels and not row.choices[2] then label=L["左／右："] end
                GameTooltip:AddLine(label..tooltipColors[i]..choice.name..L["（"]..choice.count..L["）|r"],1,1,1,true)
                GameTooltip:AddLine(tooltipIndent..choice.effect,.3,1,.4,true)
            elseif buttonLabels then
                GameTooltip:AddLine(label..buttonLabels[i]..L["（无可用）"],.6,.6,.6,true)
            end
        end
        if row.missing then GameTooltip:AddLine(L["背包中没有可用的"]..row.title..L["。"],1,.35,.3,true) end
    else
        if not combat() and GameTooltip.SetItemByID then GameTooltip:SetItemByID(row.id)
        else GameTooltip:AddLine(row.name,1,.82,0) end
        GameTooltip:AddLine(L["背包："]..self:Count(row.id)..L[" 个"],1,1,1)
        if row.usable then GameTooltip:AddLine(L["左／右：使用"],.6,.85,1) end
    end
    if state and not state.known and not self.previewUntil then GameTooltip:AddLine(L["Buff 状态暂不可读。"],1,.75,.25) end
    GameTooltip:Show()
end
K:RegisterModule("Consumables",function()
    K:Subscribe("TRAVEL",M,function() M.previewUntil=nil;M:Apply() end)
end,function() M:Apply() end)
