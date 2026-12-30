local _,K=...
local L = K.L
local R={}
K.BurstRules=R

-- Player spell and applied aura share the ID in Forever 1.60.1.71139.
R.racials={
    {spellID=1259799,name=L["艾露恩之光"],icon=136057},
    {spellID=1259813,name=L["我知道了！"],icon=4226119},
    {spellID=1259812,name=L["我知道了！"],icon=4226119},
    {spellID=1259817,name=L["我知道了！"],icon=4226119},
    {spellID=1259821,name=L["我知道了！"],icon=4226119},
    {spellID=1259823,name=L["我知道了！"],icon=4226119},
    {spellID=20572,name=L["血性狂暴"],icon=135726},
    {spellID=20554,name=L["狂暴"],icon=135727},
}
R.potion={name=L["爆发药"],icon=134821}
R.sapper={id=10646,icon="Interface\\Icons\\spell_fire_selfdestruct"}
R.bomb={icon="Interface\\Icons\\inv_misc_bomb_06"}
local commonBombs={18641,10562,15993} -- Dense Dynamite, Hi-Explosive Bomb, Thorium Grenade.

local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g end
end
local function number(value)
    if K.Plain(value) and type(value)=="number" then return K.Number(value) end
end
local function flag(value)
    if not K.Plain(value) then return end
    if value==true or value==1 then return true end
    if value==false or value==0 then return false end
end

function R:KnownRacial()
    local known=C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    for _,def in ipairs(self.racials) do
        if flag(call(known,def.spellID))==true then return def end
    end
end

function R:BagCount(itemID)
    local countItem=C_Item and C_Item.GetItemCount or GetItemCount
    return number(call(countItem,itemID,false,false,false,false)) or 0
end

function R:HasItem(itemID)
    return self:BagCount(itemID)>0
end

function R:ItemIcon(itemID,fallback)
    local icon=call(C_Item and C_Item.GetItemIconByID or GetItemIcon,itemID)
    if K.Plain(icon) and (type(icon)=="number" or type(icon)=="string") then return icon end
    return fallback or 134400
end

function R:ThistleTea(profile)
    if not profile then return end
    if profile.class~="ROGUE" and (profile.class~="DRUID" or K.TalentIdentity:ForProfile(profile)~="DRUID:cat") then return end
    local tea=K.PreparationRules.thistleTea
    local level=number(call(UnitLevel,"player"))
    if not level or level>=tea.level then return tea end
end

function R:PotionItems(includeMissing,preferred)
    local items={}
    local _,class=call(UnitClass,"player")
    local rageUser=K.Plain(class) and (class=="WARRIOR" or class=="DRUID")
    local level=number(call(UnitLevel,"player"))
    for _,def in ipairs(K.PreparationRules.burstPotionItems) do
        if (not def.rageOnly or rageUser) and (not level or level>=def.level) and (includeMissing or self:HasItem(def.id)) then
            items[#items+1]=def.id
            if preferred and def.id==preferred.id then preferred=nil end
        end
    end
    if preferred and (not level or level>=preferred.level) and (includeMissing or self:HasItem(preferred.id)) then
        items[#items+1]=preferred.id
    end
    return items
end

function R:BombItems()
    local items,seen={}, {[self.sapper.id]=true}
    for _,id in ipairs(commonBombs) do
        seen[id]=true
        items[#items+1]=id
    end
    local container=C_Container
    if not container or not container.GetContainerNumSlots or not container.GetContainerItemID then return items end
    local getInfo=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    local lastBag=NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag=0,lastBag do
        local slots=number(call(container.GetContainerNumSlots,bag)) or 0
        for slot=1,slots do
            local id=number(call(container.GetContainerItemID,bag,slot))
            if id and id>0 and not seen[id] then
                seen[id]=true
                local _,_,_,_,_,class,subclass=call(getInfo,id)
                if number(class)==7 and number(subclass)==2 then -- Trade Goods / Explosives
                    items[#items+1]=id
                end
            end
        end
    end
    return items
end

-- Runes have their own cooldown group, separate from potions and tea.
R.runes={12662,20520} -- Demonic Rune first, then Dark Rune.
function R:RuneDisplay()
    for _,id in ipairs(self.runes) do
        local count=self:BagCount(id)
        if count>0 then return self:ItemIcon(id),count,id end
    end
    return self:ItemIcon(self.runes[2]),0,self.runes[2]
end

function R:BombDisplay(items)
    local best,count=commonBombs[1],0
    for _,id in ipairs(items) do
        if id~=self.sapper.id then
            local stock=self:BagCount(id)
            if stock>count then best,count=id,stock end
        end
    end
    return self:ItemIcon(best,self.bomb.icon),count
end

function R:ReadItemCooldown(itemID)
    local start,duration,enabled=call(C_Item and C_Item.GetItemCooldown,itemID)
    start,duration,enabled=number(start),number(duration),flag(enabled)
    if start==nil or duration==nil or enabled==nil then
        start,duration,enabled=call(C_Container and C_Container.GetItemCooldown or GetItemCooldown,itemID)
        start,duration,enabled=number(start),number(duration),flag(enabled)
    end
    if start and start>=0 and duration and duration>=0 then return start,duration,enabled end
end

-- Prefer a running item cooldown over the global cooldown or a ready item.
function R:ReadItemGroupCooldown(items,now)
    local ready,bestStart,bestDuration,shortStart,shortDuration
    local bestEnd=now
    for _,itemID in ipairs(items) do
        local start,duration,enabled=self:ReadItemCooldown(itemID)
        if enabled then
            ready=true
            if start>0 and start+duration>now then
                if duration>1.5 then
                    if start+duration>bestEnd then
                        bestEnd=start+duration;bestStart,bestDuration=start,duration
                    end
                else
                    shortStart,shortDuration=start,duration
                end
            end
        end
    end
    if bestStart then return bestStart,bestDuration,true end
    if shortStart then return shortStart,shortDuration,true end
    if ready then return 0,0,true end
end

R.ReadPotionCooldown=R.ReadItemGroupCooldown

function R:ReadSpellCooldown(spellID,fromCooldownEvent)
    local info=call(C_Spell and C_Spell.GetSpellCooldown,spellID)
    if not K.Plain(info) or type(info)~="table" or flag(info.isEnabled)~=true then return end
    local active=flag(info.isActive)
    if active==false then return {cooling=false} end

    local cd={}
    local timer=call(C_Spell.GetSpellCooldownDuration,spellID,true)
    if K.Plain(timer) and timer then
        cd.timer=timer
        cd.zero=call(timer.IsZero,timer)
        local zero=flag(cd.zero)
        local remaining=number(call(timer.GetRemainingDuration,timer))
        if zero==true or (remaining and remaining<=0) then
            cd.cooling=false
        elseif remaining then
            cd.cooling=true;cd.deadline=GetTime()+remaining
        elseif zero==false then
            cd.cooling=true
        end
    end

    local start,duration=number(info.startTime),number(info.duration)
    if start and start>=0 and duration and duration>=0 then
        local rate=number(info.modRate)
        if not rate or rate<=0 then rate=1 end
        local deadline=start+duration/rate
        cd.start,cd.duration,cd.rate=start,duration,rate
        if cd.cooling==nil then cd.cooling=start>0 and duration>1.5 and deadline>GetTime() end
        if cd.cooling and not cd.deadline and duration>1.5 and deadline>GetTime() then cd.deadline=deadline end
    end

    -- isOnGCD is only authoritative inside SPELL_UPDATE_COOLDOWN.
    if cd.cooling==nil and active==true and fromCooldownEvent then
        local gcd=flag(info.isOnGCD)
        if gcd~=nil then cd.cooling=not gcd end
    end
    return cd
end
