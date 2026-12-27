-- Keep TalentIdentity.lua identical in KzzRaidToolbox and KzzEUIEnhance.
-- Each addon has its own namespace so either can load on its own.
local _, addon = ...
local K=addon.engine or addon
if not K.Plain then return end
local L=addon.L
local T={}
addon.TalentIdentity=T
local talents = {
    WARRIOR={L["武器"],L["狂怒"],L["防护"]}, PALADIN={L["神圣"],L["防护"],L["惩戒"]},
    HUNTER={L["野兽控制"],L["射击"],L["生存"]}, ROGUE={L["刺杀"],L["战斗"],L["敏锐"]},
    PRIEST={L["戒律"],L["神圣"],L["暗影"]}, SHAMAN={L["元素"],L["增强"],L["恢复"]},
    MAGE={L["奥术"],L["火焰"],L["冰霜"]}, WARLOCK={L["痛苦"],L["恶魔学识"],L["毁灭"]},
    DRUID={L["平衡"],L["野性战斗"],L["恢复"]},
}
T.names=talents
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
local function bestTree(points)
    local tree,highest
    for i=1,3 do
        local spent=number(points[i])
        if spent and spent>0 and (not highest or spent>highest) then tree,highest=i,spent end
    end
    return tree
end
function T:TalentTree(class)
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
    for tree,spells in ipairs(signatures[class] or {}) do
        for _,id in ipairs(spells) do
            local value=call(known,id)
            if K.Plain(value) and value==true then return tree end
        end
    end
end
local primalBite={nodeID=104956,spellID=407995}
local shiftingPower={nodeID=113563,spellID=1322605}
local function talentPurchased(config,talent,inspect)
    local node=config and call(C_Traits and C_Traits.GetNodeInfo,config,talent.nodeID)
    local ranks=K.Plain(node) and type(node)=="table" and node.ranksPurchased
    if K.Plain(ranks) and type(ranks)=="number" and ranks==ranks and ranks>=0 and ranks<math.huge then
        return ranks>0
    end
    if inspect then return nil end
    local known=C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    local value=call(known,talent.spellID)
    if K.Plain(value) and type(value)=="boolean" then return value end
end
local function feral(config,inspect)
    local bite=talentPurchased(config,primalBite,inspect)
    local shift=talentPurchased(config,shiftingPower,inspect)
    if bite==true and shift==false then return "bear",L["熊德"] end
    if bite==false or shift==true then return "cat",L["猫德"] end
    return "feral",L["野性战斗"]
end

-- Stable storage keys do not depend on client language, form or talent slot.
function T:Identify(class,tree,config,inspect)
    local names=talents[class]
    if not names or not names[tree] then return end
    local key,name=tostring(tree),names[tree]
    if class=="DRUID" then
        if tree==1 then key,name="balance",L["鸟德"]
        elseif tree==3 then key,name="restoration",L["奶德"]
        else
            if not inspect and not config then
                config=number(call(C_ClassTalents and C_ClassTalents.GetActiveConfigID))
            end
            key,name=feral(config,inspect)
        end
    end
    -- Wait for the feral nodes before writing a saved stat selection.
    if key=="feral" then return nil,name end
    return class..":"..key,name
end
function T:ForProfile(profile)
    if not profile then return end
    if profile.specKey then return profile.specKey,profile.specName end
    return self:Identify(profile.class,profile.tree)
end
