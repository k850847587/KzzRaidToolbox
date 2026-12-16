local _,K=...
local L = K.L
local R={}
K.ReagentRules=R
-- Only the highest rank in Forever's level-60 ruleset. Never downgrade for
-- character level or vendor stock; TBC/Wrath materials are not in this list.
R.classes={
    DRUID={
        {key="seed",title=L["复生材料"],itemID=17038,itemName=L["铁木种子"]},
        {key="leaf",title=L["野性赐福材料"],itemID=17026,itemName=L["野生棘根草"]},
    },
    PRIEST={{key="candle",title=L["祷言材料"],itemID=17029,itemName=L["神圣蜡烛"]}},
    PALADIN={
        {key="s_kings",title=L["强效祝福材料"],itemID=21177,itemName=L["王者印记"]},
        {key="s_divinity",title=L["神圣干涉材料"],itemID=17033,itemName=L["神圣符印"]},
    },
    MAGE={
        {key="t_rune",title=L["传送材料"],itemID=17031,itemName=L["传送符文"]},
        {key="p_rune",title=L["传送门材料"],itemID=17032,itemName=L["传送门符文"]},
        {key="a_powder",title=L["奥术光辉材料"],itemID=17020,itemName=L["魔粉"]},
    },
    WARLOCK={
        {key="d_figure",title=L["末日仪式材料"],itemID=16583,itemName=L["恶魔雕像"]},
        {key="i_stone",title=L["地狱火材料"],itemID=5565,itemName=L["地狱火石"]},
    },
    SHAMAN={{key="ankh",title=L["复生材料"],itemID=17030,itemName=L["十字章"]}},
    ROGUE={
        {key="d_poison",title=L["致命药膏"],itemID=20844,itemName=L["致命药膏 V"]},
        {key="i_poison",title=L["速效药膏"],itemID=8928,itemName=L["速效药膏 VI"]},
        {key="w_poison",title=L["致伤药膏"],itemID=10922,itemName=L["致伤药膏 IV"]},
        {key="m_poison",title=L["麻痹药膏"],itemID=9186,itemName=L["麻痹药膏 III"]},
        {key="c_poison",title=L["减速药膏"],itemID=3776,itemName=L["减速药膏 II"]},
    },
}
function R:Current()
    local _,class=UnitClass("player")
    if not K.Plain(class) or type(class)~="string" then return nil end
    return class,self.classes[class] or {}
end
function R:Amounts(class)
    local db=K.db.reagents.amounts
    if not db[class] then db[class]=K.Copy(K.defaults.reagents.amounts[class] or {}) end
    return db[class]
end
function R:Targets()
    local class,groups=self:Current()
    local targets={}
    if not class then return targets end
    local amounts=self:Amounts(class)
    for _,group in ipairs(groups) do
        local amount=math.floor(K.Clamp(amounts[group.key] or 0,0,1000))
        if amount>0 then targets[#targets+1]={id=group.itemID,name=group.itemName,amount=amount} end
    end
    return targets
end
