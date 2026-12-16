local _,K=...
local L = K.L
local E={}
K.EquipmentMonitor=E
local rules=K.GearRules
local names={L["头部"],L["颈部"],L["肩部"],L["衬衣"],L["胸部"],L["腰部"],L["腿部"],L["脚部"],L["手腕"],L["手部"],L["戒指 1"],L["戒指 2"],L["饰品 1"],L["饰品 2"],L["背部"],L["主手"],L["副手"],L["远程"],L["战袍"]}
E.groups={
    {key="weapons",name=L["武器附魔"]},{key="ringUse",name=L["戒指主动"]},{key="ringProc",name=L["戒指被动"]},
    {key="setUse",name=L["套装部件主动"]},{key="setProc",name=L["套装被动"]},
    {key="boots",name=L["鞋子主动"]},{key="otherUse",name=L["其他部位主动"]},{key="otherProc",name=L["其他部位被动"]},
}
E.labels={[13]=L["饰品 1（上栏）"],[14]=L["饰品 2（下栏）"],[16]=L["主手武器附魔"],[17]=L["副手武器附魔"]}
E.order={13,14,16,17}
for _,group in ipairs(E.groups) do
    E.labels[group.key]=group.name
    if group.key~="weapons" then E.order[#E.order+1]=group.key end
end
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and K.Plain(v) then return v end
    return nil
end
local function nameOf(id)
    return read(C_Spell and C_Spell.GetSpellName or GetSpellInfo,id) or (L["法术 "]..id)
end
local function itemInfo(id)
    local fn=C_Item and C_Item.GetItemInfo or GetItemInfo
    if fn then
        local ok,name,_,_,_,_,_,_,_,_,icon,_,_,_,_,_,setID=pcall(fn,id)
        if ok and K.Plain(name) and name then
            return name,K.Number(icon),K.Number(setID,0)
        end
    end
    return read(C_Item and C_Item.GetItemNameByID,id),nil,0
end
local function useSpell(id,link)
    local fn=C_Item and C_Item.GetItemSpell or GetItemSpell
    if fn then
        local ok,_,value=pcall(fn,link or id)
        local spell=ok and K.Number(value)
        if not spell and link then
            ok,_,value=pcall(fn,id);spell=ok and K.Number(value)
        end
        if spell and spell>0 then return spell end
    end
end
function E:Texture(slot)
    return read(GetInventoryItemTexture,"player",slot)
end
function E:WeaponKey(slot)
    local guid
    if ItemLocation and ItemLocation.CreateFromEquipmentSlot and C_Item and C_Item.GetItemGUID then
        local loc=read(ItemLocation.CreateFromEquipmentSlot,ItemLocation,slot)
        if loc then guid=read(C_Item.GetItemGUID,loc) end
    end
    return guid or read(GetInventoryItemLink,"player",slot) or K.Number(read(GetInventoryItemID,"player",slot))
end
local function groupFor(slot,use,setID)
    if slot==11 or slot==12 then return use and "ringUse" or "ringProc" end
    if use and slot==8 then return "boots" end
    if use and setID>0 then return "setUse" end
    return use and "otherUse" or "otherProc"
end
function E:Enabled(row)
    local db=K.db.trinkets
    if row.trinket then return db.enabled and K.TrinketRules:Get(row.itemID)~=nil end
    return db.procEnabled and db.gear[row.group] and (not row.weapon or K.EnchantProcs:Enabled(row.rule))
end
-- All character slots except trinkets. The existing secure trinket buttons
-- continue to own inventory slots 13 and 14 and their own cooldown queries.
function E:Scan()
    local P=K.EnchantProcs
    local hands,waiting=P:Equipped()
    local rows,missing,worn,notes={},{},{},{}
    local function add(item,key,group,rule,description,weapon,use)
        rows[#rows+1]={key=key,group=group,rule=rule,slot=item.slot,itemID=item.id,icon=item.icon,
            weapon=weapon,use=use,identity=item.identity,sort=weapon and item.slot or group,
            name=names[item.slot].." · "..item.name,description=description}
    end
    for slot=1,19 do
        if slot~=13 and slot~=14 then
            local id=K.Number(read(GetInventoryItemID,"player",slot))
            if id and id>0 then
                local name,texture,setID=itemInfo(id)
                local link=read(GetInventoryItemLink,"player",slot)
                if not name and C_Item and C_Item.GetItemInfo then missing[id]=true end
                local hand=slot==16 or slot==17
                local item={id=id,slot=slot,name=name or (link and link:match("%[(.-)%]")) or (L["物品 "]..id),
                    identity=hand and self:WeaponKey(slot) or id,icon=self:Texture(slot) or texture or 134400}
                worn[id]=item
                local enchant=hand and P.byID[hands[slot]]
                if enchant then add(item,slot,"weapons",enchant,enchant.name,true) end
                local use=rules.uses[id]
                local spell=useSpell(id,link)
                if spell and (not use or use.spell~=spell) then use={spell=spell} end
                if use then add(item,"use"..slot,groupFor(slot,true,setID),use,L["主动 · "]..nameOf(use.spell),false,true) end
                local proc=rules.procs[id]
                if proc then add(item,"proc"..slot,groupFor(slot,false,setID),proc,L["被动 · "]..nameOf(proc.buffIDs[1])) end
            end
        end
    end
    -- A set owns one indicator per active bonus, independent of ring order.
    for _,rule in ipairs(rules.sets) do
        local first,count=nil,0
        for _,id in ipairs(rule.pieces) do
            if worn[id] then first=first or worn[id];count=count+1 end
        end
        if count>=rule.need then
            local id=rule.buffIDs[1]
            add(first,"set"..rule.id.."-"..id,"setProc",rule,rule.name.." "..rule.need..L[" 件 · "]..nameOf(id))
        elseif count>0 then
            notes[#notes+1]=rule.name.." "..count.."/"..rule.need..L[" 件"]
        end
    end
    self.missing=missing
    return rows,waiting,notes
end
function E:Detected()
    if not InCombatLockdown() then self.rows,self.waiting,self.notes=self:Scan() end
    return self.rows or {},self.notes or {}
end
-- Keep trinkets in the settings summary. Their secure buttons already
-- own these slots, so the equipment renderer only consumes Detected().
function E:Summary()
    local equipment,notes=self:Detected()
    if not InCombatLockdown() then
        local detected={}
        local trinkets=K.TrinketRules
        for slot=13,14 do
            local id=K.Number(read(GetInventoryItemID,"player",slot))
            local rule=id and (trinkets:Get(id) or trinkets.defaults[id])
            if rule then
                local name,icon=itemInfo(id)
                if not name then self.missing[id]=true end
                local effects={}
                for _,spellID in ipairs(rule.buffIDs) do effects[#effects+1]=nameOf(spellID) end
                detected[#detected+1]={
                    trinket=true,itemID=id,rule=rule,icon=self:Texture(slot) or icon or 134400,
                    name=names[slot].." · "..(name or rule.name or (L["物品 "]..id)),
                    description=(rule.unit=="target" and L["目标"] or L["自身"]).." · "..table.concat(effects,L["／"]),
                }
            end
        end
        self.detectedTrinkets=detected
    end
    local rows={}
    for _,row in ipairs(self.detectedTrinkets or {}) do rows[#rows+1]=row end
    for _,row in ipairs(equipment) do rows[#rows+1]=row end
    return rows,notes
end

function E:QueuePanel()
    local ui=K.UI
    if not ui or not ui.frame or not ui.frame:IsShown() or ui.current~="trinkets"
        or (ui.currentTab~="gear" and ui.currentTab~="icons") then return end
    K:After("equipment-panel",.18,function()
        if ui.frame:IsShown() and ui.current=="trinkets" and not InCombatLockdown() then ui:Refresh() end
    end)
end
K:RegisterModule("EquipmentMonitor",function()
    for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","PLAYER_REGEN_ENABLED","WEAPON_ENCHANT_CHANGED"}) do
        K:On(event,E,function() E:QueuePanel() end)
    end
    K:On("GET_ITEM_INFO_RECEIVED",E,function(_,id)
        if K.Plain(id) and E.missing and E.missing[id] then E:QueuePanel() end
    end)
end)
