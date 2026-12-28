local _,K=...
local L = K.L
local R={}
K.PreparationRules=R

local function splitColumns(entries,requested)
    local rows,weights,header={},{[0]=0}
    for _,entry in ipairs(entries) do
        if entry.type=="section" then
            header=entry
        else
            local i=#rows+1
            local startsGroup=header and (i==1 or rows[i-1].header~=header)
            rows[i]={entry=entry,header=header}
            weights[i]=weights[i-1]+1+(startsGroup and 1 or 0)
        end
    end
    local count=math.min(#rows,requested)
    local columns,first={},1
    local function continues(i)
        return rows[i] and rows[i].header and rows[i-1] and rows[i].header==rows[i-1].header
    end
    for column=1,count do
        local remaining=count-column
        local last=#rows
        if remaining>0 then
            local best=math.huge
            local leading=continues(first) and 1 or 0
            for cut=first,#rows-remaining do
                local split=continues(cut+1)
                local height=weights[cut]-weights[first-1]+leading
                local tail=weights[#rows]-weights[cut]+(split and 1 or 0)
                -- Favor a category boundary when its columns are nearly as balanced.
                local cost=math.abs(height-tail/remaining)+(split and 2 or 0)
                if cost<best then best,last=cost,cut end
            end
        end
        local group,previous={}
        for i=first,last do
            local row=rows[i]
            if row.header and row.header~=previous then group[#group+1]=row.header end
            group[#group+1]=row.entry
            previous=row.header
        end
        columns[column]=group;first=last+1
    end
    return columns
end

local headingColor={1,.82,0,1}
local noteColor={.65,.7,.76,1}
local itemColor={.95,.96,.98,1}
local stockedColor={.45,1,.5,1}
local missingColor={1,.35,.4,1}
function R:ColumnMode(db)
    return math.floor(K.Clamp(db.columns,1,3))
end

function R:Layout(entries,db,measure,maxWidth)
    local mode=self:ColumnMode(db)
    local columns=splitColumns(entries,mode)
    local defaultGap=K.defaults.preparation.columnGap
    local columnGap=mode==2 and K.Clamp(K.Number(db.columnGap,defaultGap),0,80) or defaultGap
    local countGap=K.Clamp(db.countGap,0,60)
    local function build(fs)
        local model={kind="text",items={},width=80,height=20}
        local columnWidth=80
        for column,rows in ipairs(columns) do
            local y=0
            for i,entry in ipairs(rows) do
                local heading,item=entry.type=="section",entry.type=="item"
                local size=heading and fs+2 or fs
                local indent=heading and 12 or 24
                if heading and i>1 then y=y+4 end
                local count,countColor
                if item then
                    count=(entry.count or "—").." / "..entry.amount
                    local shortage=entry.count and entry.amount-entry.count
                    local yellowLimit=entry.amount<=5 and 2 or 5
                    if not shortage then countColor=noteColor
                    elseif shortage<=0 then countColor=stockedColor
                    elseif entry.count>0 and shortage<=yellowLimit then countColor=headingColor
                    else countColor=missingColor end
                end
                local nameWidth=measure(entry.text,size)
                local width=nameWidth+(item and fs+7+countGap+measure(count,fs) or 0)
                local row={text=entry.text,size=size,icon=entry.icon,count=count,countColor=countColor,
                    color=heading and headingColor or (item and itemColor or noteColor),
                    column=column,indent=indent,y=y,nameWidth=nameWidth,width=width,height=size+7,countGap=countGap}
                model.items[#model.items+1]=row
                columnWidth=math.max(columnWidth,indent+width+10)
                y=y+row.height
            end
            model.height=math.max(model.height,y)
        end
        for _,item in ipairs(model.items) do
            item.columnX=(item.column-1)*(columnWidth+columnGap)
            item.x=item.columnX+item.indent
        end
        model.columnWidth=columnWidth
        model.width=math.max(80,#columns*(columnWidth+columnGap)-columnGap)
        return model
    end
    local fs=K.Clamp(db.fontSize,10,28)
    local model=build(fs)
    while maxWidth and model.width>maxWidth and fs>10 do
        fs=math.max(10,math.min(fs-1,math.floor(fs*maxWidth/model.width)))
        model=build(fs)
    end
    return model
end
R.classes={{value="ANY",label="全部职业"},{value="DRUID",label="德鲁伊"},{value="HUNTER",label="猎人"},
    {value="MAGE",label="法师"},{value="PALADIN",label="圣骑士"},{value="PRIEST",label="牧师"},
    {value="ROGUE",label="盗贼"},{value="SHAMAN",label="萨满祭司"},{value="WARLOCK",label="术士"},
    {value="WARRIOR",label="战士"}}
-- Labels match CharacterStats; detection reuses its cached profile, not a new scan.
R.treeNames={
    DRUID={"平衡","野性战斗","恢复"},HUNTER={"野兽控制","射击","生存"},MAGE={"奥术","火焰","冰霜"},
    PALADIN={"神圣","防护","惩戒"},PRIEST={"戒律","神圣","暗影"},ROGUE={"刺杀","战斗","敏锐"},
    SHAMAN={"元素","增强","恢复"},WARLOCK={"痛苦","恶魔学识","毁灭"},WARRIOR={"武器","狂怒","防护"},
}
-- Keep the original suffixes to find shopping lists created by earlier versions.
R.legacyLabels={}
local function listLabel(key)
    local name=L[key]
    R.legacyLabels[name]=key
    return name
end
for _,class in ipairs(R.classes) do class.label=listLabel(class.label) end
for _,trees in pairs(R.treeNames) do
    for i,key in ipairs(trees) do trees[i]=listLabel(key) end
end
listLabel("熊德");listLabel("猫德")
R.materialAmounts={seed=20,leaf=100,candle=100,s_kings=100,s_divinity=10,t_rune=10,p_rune=30,
    a_powder=100,d_figure=10,i_stone=20,ankh=10,d_poison=20,i_poison=20,w_poison=0,m_poison=0,c_poison=0}
function R:MaterialDefs(class)
    local rows={}
    for _,def in ipairs(K.ReagentRules.classes[class] or {}) do
        -- The ranked instant and deadly poisons now appear under consumables.
        if def.key~="d_poison" and def.key~="i_poison" then
            rows[#rows+1]={id=def.itemID,name=def.itemName,kind=def.title,vendor=true,amount=self.materialAmounts[def.key] or 0}
        end
    end
    if class=="WARLOCK" then rows[#rows+1]={id=6265,name=L["灵魂碎片"],kind=L["施法材料"],amount=20} end
    return rows
end
local function monitoredItem(id,def,kind,amount,recommended,previousAmount)
    return {id=id,name=def.name,kind=kind,amount=amount,note=def.effect,monitored=true,recommended=recommended,
        previousAmount=previousAmount}
end
local checklistStones={[12404]=true,[12643]=true}
function R:WeaponDrugs(profile,level,weapons)
    local rows={}
    local C=K.ConsumableRules
    local oil=C:WeaponOil(profile)
    local plan=oil or C:WeaponPlan(profile)
    local useStones=C:UsesStones(C:WeaponButtonPlan(profile))
    local kinds={}
    for _,weapon in ipairs(weapons) do
        if C:WeaponFits(plan,weapon) then kinds[weapon.kind]=true end
    end
    if not next(kinds) then return rows end
    if plan and not plan.spells then
        local amount=profile.class=="ROGUE" and 20 or 1
        for _,family in ipairs(plan.families) do
            local highest=true
            for _,def in ipairs(family) do
                if level>=def.level then
                    local row=monitoredItem(def.id,def,L["武器涂抹"],amount,highest)
                    row.autoCoating=oil~=nil and highest
                    rows[#rows+1]=row
                    highest=false
                end
            end
        end
    end
    if useStones then
        local regularStones=not plan or plan.spells
        local amount=plan and plan.spells and 20 or 40
        for _,def in ipairs(C.stones) do
            local id=def.ids[1]
            local elemental=id==18262
            if (elemental or regularStones and checklistStones[id])
                and (def.kind=="both" or kinds[def.kind]) and level>=def.level then
                local recommended=not plan and not elemental
                local row=monitoredItem(id,def,L["武器涂抹"],amount,recommended,recommended and 5 or nil)
                row.autoCoating=recommended
                if #def.ids>1 then row.ids=def.ids end
                rows[#rows+1]=row
            end
        end
    end
    return rows
end

local hitAndHaste={274273,274276}
local regionalFlasks={
    melee={274273,274275,274276},
    ranged=hitAndHaste,spell=hitAndHaste,
    heal={274276},
    tank={274273,274275},
}

local invulnerability={id=3387,name=L["有限无敌药水"],kind=L["通用药剂"],level=45,amount=5,note=L["免疫物理攻击 6 秒"]}
local generalPotions={
    invulnerability,
    {id=5634,name=L["自由行动药剂"],kind=L["通用药剂"],level=20,amount=5,note=L["免疫昏迷和移动限制 30 秒"]},
    {id=12217,name=L["龙息红椒"],kind=L["通用药剂"],level=25,amount=20,note=L["近战命中有几率喷吐火焰，持续 10 分钟"]},
}
local warriorInvulnerability=K.Copy(invulnerability)
warriorInvulnerability.settingKey="warrior"
warriorInvulnerability.recommended=true
function R:GeneralDefs(level,profile)
    local rows={}
    for _,def in ipairs(generalPotions) do
        if not level or level>=def.level then
            if def==invulnerability and profile and profile.class=="WARRIOR" then def=warriorInvulnerability end
            rows[#rows+1]=def
        end
    end
    return rows
end

local burstKind,restoreKind=L["爆发药剂"],L["恢复道具"]
local manaPotion={id=13444,name=L["特效法力药水"],kind=burstKind,level=49,amount=20,recommended=true,previousAmount=10,
    previousChecked={physical=false}}
local healthPotion={id=13446,name=L["特效治疗药水"],kind=burstKind,level=45,amount=20,previousAmount=5,previousChecked=true}
local vigorPotion={id=18253,name=L["特效活力药水"],kind=burstKind,level=50,amount=20}
local ragePotion={id=13442,name=L["强效怒气药水"],kind=burstKind,level=46,amount=40,recommended=true,
    rageOnly=true,note=L["仅战士和德鲁伊可用，恢复怒气并提高力量"]}
local burstPotions={
    physical={id=250943,name=L["特效狂乱药水"],kind=burstKind,level=55,amount=40,recommended=true,previousAmount=10},
    caster={id=250937,name=L["特效法术爆破药水"],kind=burstKind,level=55,amount=40,recommended=true,previousAmount=10},
    heal={id=250949,name=L["特效修补药水"],kind=burstKind,level=55,amount=40,recommended=true,previousAmount=10},
}
R.burstPotionItems={ragePotion,burstPotions.physical,burstPotions.caster,burstPotions.heal}
local stoneShield={id=13455,name=L["强效石盾药水"],kind=burstKind,level=46,amount=5}
local healthstone={id=9421,ids={9421,19012,19013},name=L["特效治疗石"],kind=restoreKind,level=48,amount=1,
    note=L["合计三种特效治疗石"]}
local manaRunes={
    {id=20520,name=L["黑暗符文"],kind=restoreKind,amount=20},
    {id=12662,name=L["恶魔符文"],kind=restoreKind,amount=20},
}
R.thistleTea={id=7676,name=L["蓟叶茶"],kind=restoreKind,level=5,amount=20,recommended=true,note=L["恢复能量"]}
local slaying={
    {id=9224,name=L["屠魔药水"],kind=L["屠魔与屠兽"],level=40,amount=40,note=L["提高对恶魔的攻击强度"]},
    {id=250955,name=L["屠兽药水"],kind=L["屠魔与屠兽"],level=40,amount=40,note=L["提高对野兽的攻击强度"]},
}
-- Feral forms change the displayed resource without removing the class mana pool.
local manaClasses={DRUID=true,HUNTER=true,MAGE=true,PALADIN=true,PRIEST=true,SHAMAN=true,WARLOCK=true}
local sapper={id=10646,name=L["地精工兵炸药"],kind=L["工程"],amount=5,note=L["使用需要工程学 205"]}
function R:BurstPotion(profile,role)
    if not profile then return end
    local class=profile.class
    if class=="WARRIOR" or (class=="DRUID" and profile.tree==2) then return ragePotion end
    if K.ConsumableRules:IsTank(profile) then return burstPotions.physical end
    return burstPotions[role or self:Role(profile)]
end

function R:MonitorConsumables(profile)
    if not profile then return end
    local role=self:Role(profile)
    if role=="heal" then return manaPotion,true end
    local rune=profile.class=="HUNTER" or (profile.class=="DRUID" and profile.tree==2
        and K.TalentIdentity:ForProfile(profile)=="DRUID:cat")
    return self:BurstPotion(profile,role),rune
end

function R:DrugDefs(profile,role,level,weapons,engineering)
    local rows,seen={},{}
    local class=profile and profile.class
    if not class or not role then return rows end
    local function add(def)
        if seen[def.id] or level<(def.level or 0) then return end
        rows[#rows+1]=def;seen[def.id]=true
    end
    local C=K.ConsumableRules
    if not C then return rows end
    local tank=C:IsTank(profile)
    local feral=class=="DRUID" and profile.tree==2
    local warriorDefaults=C:WarriorDamageDefaults(profile)
    -- Keep regional alternatives available while preparing in town.
    for _,group in ipairs(C:BuffGroups(profile,true,true)) do
        local warriorChoice=warriorDefaults and warriorDefaults[group.key]
        local flask=group.key=="flask"
        local amount=group.preparationAmount or (flask and 5 or 40)
        local previousAmount=not group.preparationAmount and (flask and 1 or 5) or nil
        local primary=group.checklistDefault or (flask and group.ids[#group.ids])
        local recommendedByMouse={}
        for _,itemID in ipairs(group.ids) do
            local def=C.buffItems[itemID]
            if level>=def.level then
                if not group.elixir and not primary then primary=itemID end
                local recommended=itemID==primary
                local mouse=group.mouseByItem and group.mouseByItem[itemID]
                if mouse then
                    recommended=not recommendedByMouse[mouse]
                    recommendedByMouse[mouse]=true
                end
                local entry=monitoredItem(itemID,def,group.title,amount,recommended,previousAmount)
                if warriorChoice~=nil then
                    entry.recommended=itemID==warriorChoice
                    entry.settingKey="warriorDamage"
                end
                add(entry)
            end
        end
        if flask then
            local wisdom=C.buffItems[13511]
            if (class=="HUNTER" or (feral and not tank)) and level>=wisdom.level then
                add(monitoredItem(13511,wisdom,group.title,amount,false,previousAmount))
            end
            local mode=tank and "tank" or profile.autoMode or profile.mode
            for _,itemID in ipairs(regionalFlasks[mode] or {}) do
                local def=C.buffItems[itemID]
                add({id=itemID,name=def.name,kind=group.title,level=def.level,amount=amount,
                    previousAmount=previousAmount,note=def.effect})
            end
        end
    end
    for _,def in ipairs(self:WeaponDrugs(profile,level,weapons)) do add(def) end
    if manaClasses[class] then add(manaPotion) end
    add(healthPotion);add(vigorPotion)
    local burst=self:BurstPotion(profile,role)
    if burst then add(burst) end
    if tank then add(stoneShield) end
    add(healthstone)
    if manaClasses[class] then
        for _,def in ipairs(manaRunes) do
            if tank then
                def=K.Copy(def)
                def.settingKey="tank"
            end
            add(def)
        end
    end
    if class=="ROGUE" or feral then add(self.thistleTea) end
    for _,def in ipairs(slaying) do add(def) end
    if engineering then add(sapper) end
    return rows
end

function R:Role(profile)
    local class,mode,tree=profile.class,profile.autoMode or profile.mode,profile.tree
    if class=="WARRIOR" or class=="ROGUE" or class=="HUNTER" then return "physical" end
    if class=="MAGE" or class=="WARLOCK" then return "caster" end
    if not tree then return nil end
    if mode=="melee" or mode=="ranged" then return "physical" end
    if mode=="heal" then return "heal" end
    if mode=="spell" then return "caster" end
end

local function isEnhancement(profile)
    return profile and profile.class=="SHAMAN" and profile.tree==2
end
function R:PotionKey(profile,role)
    if profile and role=="physical" then
        if isEnhancement(profile) then return "enhancement" end
        if profile.class=="DRUID" and profile.tree==2 and not profile.bear then return "cat" end
    end
    return role
end
function R:GeneralKey(profile)
    return isEnhancement(profile) and "enhancement" or "ANY"
end

function R:DefaultAmount(kind,def)
    if (kind=="potions" or kind=="general") and not def.recommended then return end
    return def.amount
end
function R:Setting(kind,key,def)
    key=def.settingKey or key
    local root=K.db.preparation[kind]
    if not root[key] then root[key]={} end
    local saved=root[key][def.id]
    if type(saved)~="table" then
        local amount=self:DefaultAmount(kind,def)
        local rogue=def.kind==L["毒药"] and K.db.preparation.materials.ROGUE
        local old=rogue and rogue[def.id]
        if type(old)=="table" then
            saved={enabled=old.enabled,amount=old.amount,monitorAdded=true}
        else
            saved={enabled=amount~=nil and amount>0,amount=amount or math.max(1,def.amount or 5)}
            if def.monitored then saved.monitorAdded=true end
        end
        root[key][def.id]=saved
    elseif def.recommended and def.monitored and not saved.monitorAdded then
        -- Add existing recommended items to the new checklist once, retaining the preset quantity.
        saved.enabled=true;saved.monitorAdded=true
    end
    if kind=="potions" and def.previousAmount and saved.defaultAmount~=def.amount then
        if saved.amount==(saved.defaultAmount or def.previousAmount) then
            saved.amount=def.amount
            local previousChecked=def.previousChecked
            if type(previousChecked)=="table" then previousChecked=previousChecked[key] end
            if saved.defaultAmount==nil and previousChecked~=nil and saved.enabled==previousChecked then
                saved.enabled=def.recommended==true
            end
        end
        saved.defaultAmount=def.amount
    end
    if def.autoCoating and not saved.coatingDefaultApplied then
        -- Apply the new coating defaults once, preserving later checkbox edits.
        saved.enabled=true;saved.coatingDefaultApplied=true
    end
    return saved
end
local function integer(value,lo,hi)
    if not K.Plain(value) then return end
    if type(value)=="string" then
        value=value:match("^%s*(%d+)%s*$");value=value and tonumber(value)
    end
    if type(value)=="number" and value==value and value>=lo and value<=hi and value==math.floor(value) then return value end
end
function R:ClassName(class)
    for _,choice in ipairs(self.classes) do if choice.value==class then return choice.label end end
    return L["全部职业"]
end
function R:Trees(class)
    local out={{value=0,label=L["全部天赋"]}}
    for i,name in ipairs(self.treeNames[class] or {}) do out[#out+1]={value=i,label=name} end
    return out
end
function R:CustomList()
    local out={}
    for _,entry in ipairs(K.db.preparation.custom) do
        if type(entry)=="table" then
            local id=integer(entry.id,1,2147483647)
            local class=entry.class or "ANY";local tree=integer(entry.tree or 0,0,3)
            if id and K.Plain(class) and type(class)=="string" and (class=="ANY" or self.treeNames[class]) and tree then
                out[#out+1]={id=id,name=L["物品 #"]..id,class=class,tree=class=="ANY" and 0 or tree,setting=entry}
            end
        end
    end
    return out
end
function R:CustomDefs(profile)
    local out,chosen={},{}
    for _,def in ipairs(self:CustomList()) do
        if def.class=="ANY" or (profile and def.class==profile.class and (def.tree==0 or def.tree==profile.tree)) then
            local rank=def.class=="ANY" and 0 or def.tree==0 and 1 or 2
            local previous=chosen[def.id]
            if not previous then out[#out+1]=def;chosen[def.id]={index=#out,rank=rank}
            elseif rank>previous.rank then out[previous.index]=def;previous.rank=rank end
        end
    end
    return out
end
function R:SaveCustom(rawID,rawAmount,class,rawTree,enabled,editing)
    if not K:CanConfigure() then return false,L["请脱战后修改。"] end
    local id=integer(rawID,1,2147483647);local amount=integer(rawAmount,0,99999)
    if not id then return false,L["物品 ID 请输入正整数。"] end
    if not amount then return false,L["数量请输入 0～99999 的整数。"] end
    class=class or "ANY"
    if not K.Plain(class) or type(class)~="string" or (class~="ANY" and not self.treeNames[class]) then return false,L["请选择有效职业。"] end
    local tree=class=="ANY" and 0 or integer(rawTree,0,3)
    if not tree then return false,L["请选择有效天赋。"] end
    local found,exists
    for _,def in ipairs(self:CustomList()) do
        if def.setting==editing then exists=true end
        if def.id==id and def.class==class and def.tree==tree then found=def.setting end
    end
    if editing and not exists then return false,L["这条记录已被删除，请重新添加。"] end
    if editing and found and found~=editing then return false,L["已有相同物品、职业与天赋的记录。"] end
    local entry=editing or found
    if not entry then entry={};K.db.preparation.custom[#K.db.preparation.custom+1]=entry end
    entry.id,entry.amount,entry.class,entry.tree,entry.enabled=id,amount,class,tree,enabled==true
    return true,entry
end
function R:RemoveCustom(entry)
    if not K:CanConfigure() then return false end
    for i,current in ipairs(K.db.preparation.custom) do
        if current==entry then table.remove(K.db.preparation.custom,i);return true end
    end
    return false
end
