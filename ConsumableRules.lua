local _,K=...
local L = K.L
local R={}
K.ConsumableRules=R
R.weaponSlots={16,17}
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g end
end
-- Item -> use spell -> temporary enchant verified in Forever 1.60.1.70862.
-- Subclasses are the client SpellEquippedItems masks, not localized names.
R.sharp={[0]=true,[1]=true,[6]=true,[7]=true,[8]=true,[15]=true}
R.blunt={[4]=true,[5]=true,[10]=true,[13]=true}
R.stones={
    {ids={18262,287980},levels={[287980]=1},enchant=2506,rank=60,level=50,kind="both",name=L["元素磨刀石"],effect=L["近战暴击提高 2%"],duration=1800},
    {ids={23122},enchant=2684,rank=55,level=50,kind="both",name=L["神圣磨刀石"],effect=L["对亡灵的攻击强度提高 100"],duration=3600},
    {ids={12404},enchant=1643,rank=45,level=35,kind="sharp",name=L["致密磨刀石"],effect=L["武器伤害提高 8"],duration=1800},
    {ids={12643},enchant=1703,rank=45,level=35,kind="blunt",name=L["致密平衡石"],effect=L["武器伤害提高 8"],duration=1800},
    {ids={7964},enchant=483,rank=35,level=25,kind="sharp",name=L["坚固的磨刀石"],effect=L["武器伤害提高 6"],duration=1800},
    {ids={7965},enchant=484,rank=35,level=25,kind="blunt",name=L["坚固的平衡石"],effect=L["武器伤害提高 6"],duration=1800},
    {ids={2871},enchant=14,rank=25,level=15,kind="sharp",name=L["重磨刀石"],effect=L["武器伤害提高 4"],duration=1800},
    {ids={3241},enchant=21,rank=25,level=15,kind="blunt",name=L["重平衡石"],effect=L["武器伤害提高 4"],duration=1800},
    {ids={2863},enchant=13,rank=15,level=5,kind="sharp",name=L["粗制磨刀石"],effect=L["武器伤害提高 3"],duration=1800},
    {ids={3240},enchant=20,rank=15,level=5,kind="blunt",name=L["粗制平衡石"],effect=L["武器伤害提高 3"],duration=1800},
    {ids={2862,287978},enchant=40,rank=5,level=1,kind="sharp",name=L["劣质磨刀石"],effect=L["武器伤害提高 2"],duration=1800},
    {ids={3239},enchant=19,rank=5,level=1,kind="blunt",name=L["劣质平衡石"],effect=L["武器伤害提高 2"],duration=1800},
}
R.byEnchant={}
for _,def in ipairs(R.stones) do R.byEnchant[def.enchant]=def end

-- Forever spellbook ranks, highest first. Imbues use a separate enchant type
-- from stones, even when both are applied to the same weapon.
R.imbues={
    {name=L["风怒武器"],effect=L["近战命中有几率触发额外攻击"],duration=3600,
        spells={16362,10486,8235,8232},enchants={283,284,525,1669,7569}},
}
R.imbuesByEnchant={}
for _,def in ipairs(R.imbues) do
    for _,enchant in ipairs(def.enchants) do R.imbuesByEnchant[enchant]=def end
end
-- Forever 1.60.1.71139. Oil is Temporary; class stones and poisons are Imbue.
local function coating(enchantType, families, equipLocs)
    local byEnchant={}
    for _,family in ipairs(families) do
        for _,def in ipairs(family) do byEnchant[def.enchant]=def end
    end
    return {enchantType=enchantType,families=families,byEnchant=byEnchant,equipLocs=equipLocs}
end
local spellstoneSlots={INVTYPE_WEAPON=true,INVTYPE_2HWEAPON=true,INVTYPE_WEAPONMAINHAND=true}
local oilSlots={INVTYPE_WEAPON=true,INVTYPE_2HWEAPON=true,INVTYPE_WEAPONMAINHAND=true,INVTYPE_WEAPONOFFHAND=true}
local wizardOils={
    {id=20749,enchant=2628,level=45,duration=1800,name=L["卓越巫师之油"],effect=L["法术伤害和治疗提高最多 36 点，法术暴击提高 1%"]},
    {id=20750,enchant=2627,level=40,duration=1800,name=L["巫师之油"],effect=L["法术伤害提高最多 24 点"]},
    {id=20746,alternate=287979,enchant=2626,level=30,duration=1800,name=L["次级巫师之油"],effect=L["法术伤害提高最多 16 点"]},
    {id=20744,enchant=2623,level=5,duration=1800,name=L["初级巫师之油"],effect=L["法术伤害提高最多 8 点"]},
}
local manaOils={
    {id=20748,enchant=2629,level=45,duration=1800,name=L["卓越法力之油"],effect=L["每 5 秒恢复 15 点法力，治疗提高最多 30 点"]},
    {id=20747,enchant=2625,level=40,duration=1800,name=L["次级法力之油"],effect=L["每 5 秒恢复 8 点法力"]},
    {id=20745,enchant=2624,level=20,duration=1800,name=L["初级法力之油"],effect=L["每 5 秒恢复 4 点法力"]},
}
local spellstones={
    {id=13603,enchant=8061,level=0,indefinite=true,name=L["特效法术石"],effect=L["法术急速提高 2%，暗影法术伤害提高最多 21 点"]},
    {id=13602,enchant=8060,level=0,indefinite=true,name=L["强效法术石"],effect=L["提高法术急速和暗影法术伤害"]},
    {id=5522,enchant=8059,level=0,indefinite=true,name=L["法术石"],effect=L["提高法术急速和暗影法术伤害"]},
}
local firestones={
    {id=13701,enchant=1825,level=0,indefinite=true,name=L["特效火焰石"],effect=L["法术暴击提高 2%，火焰法术伤害提高最多 21 点"]},
    {id=13700,enchant=1824,level=0,indefinite=true,name=L["强效火焰石"],effect=L["提高法术暴击和火焰法术伤害"]},
    {id=13699,enchant=1823,level=0,indefinite=true,name=L["火焰石"],effect=L["提高法术暴击和火焰法术伤害"]},
    {id=1254,enchant=1803,level=0,indefinite=true,name=L["次级火焰石"],effect=L["提高法术暴击和火焰法术伤害"]},
}
-- Keep bag-driven alternatives separate from the preparation checklist.
R.oils={
    spell=coating("Temporary",{{wizardOils[1]}},oilSlots),
    heal=coating("Temporary",{{manaOils[1]}},oilSlots),
}
R.classCoatings={
    SHAMAN={spells=R.imbues},
    WARLOCK=coating("Imbue",{{spellstones[1]},{firestones[1]}},spellstoneSlots),
    ROGUE=coating("Imbue",{
        {
            {id=8928,enchant=625,level=60,duration=1800,name=L["速效毒药 VI"],effect=L["20% 几率立即造成 76–100 点自然伤害"]},
            {id=8927,enchant=624,level=52,duration=1800,name=L["速效毒药 V"],effect=L["20% 几率立即造成 62–80 点自然伤害"]},
            {id=8926,enchant=623,level=44,duration=1800,name=L["速效毒药 IV"],effect=L["20% 几率立即造成 45–57 点自然伤害"]},
            {id=6950,enchant=325,level=36,duration=1800,name=L["速效毒药 III"],effect=L["20% 几率立即造成 29–37 点自然伤害"]},
            {id=6949,enchant=324,level=28,duration=1800,name=L["速效毒药 II"],effect=L["20% 几率立即造成 20–26 点自然伤害"]},
            {id=6947,enchant=323,level=20,duration=1800,name=L["速效毒药"],effect=L["20% 几率立即造成 13–17 点自然伤害"]},
        },
        {
            {id=20844,enchant=2630,level=60,duration=1800,name=L["致命毒药 V"],effect=L["30% 几率在 12 秒内造成 92 点自然伤害，最多 5 层"]},
            {id=8985,enchant=627,level=54,duration=1800,name=L["致命毒药 IV"],effect=L["30% 几率在 12 秒内造成 72 点自然伤害，最多 5 层"]},
            {id=8984,enchant=626,level=46,duration=1800,name=L["致命毒药 III"],effect=L["30% 几率在 12 秒内造成 56 点自然伤害，最多 5 层"]},
            {id=2893,enchant=8,level=38,duration=1800,name=L["致命毒药 II"],effect=L["30% 几率在 12 秒内造成 36 点自然伤害，最多 5 层"]},
            {id=2892,enchant=7,level=30,duration=1800,name=L["致命毒药"],effect=L["30% 几率在 12 秒内造成 24 点自然伤害，最多 5 层"]},
        },
    }),
}
function R:WeaponKind(subclass)
    if not K.Plain(subclass) then return end
    if self.sharp[subclass] then return "sharp" end
    if self.blunt[subclass] then return "blunt" end
end
function R:WeaponItem(slot)
    local id=call(GetInventoryItemID,"player",slot)
    if not K.Plain(id) or type(id)~="number" or id<=0 or id==math.huge or id~=math.floor(id) then return end
    local _,_,_,equipLoc,icon,class,subclass=call(C_Item and C_Item.GetItemInfoInstant,id)
    local kind=K.Plain(class) and class==2 and self:WeaponKind(subclass)
    if not kind then return end
    return {id=id,slot=slot,kind=kind,
        equipLoc=K.Plain(equipLoc) and type(equipLoc)=="string" and equipLoc or nil,
        icon=K.Plain(icon) and icon or nil}
end
function R:WeaponOil(profile)
    if profile.class=="HUNTER" then
        if profile.tree~=3 then return self.oils.heal end
        return
    end
    if profile.class=="SHAMAN" and profile.tree==2 then return end
    return self.oils[profile.autoMode or profile.mode]
end
function R:WeaponPlan(profile)
    if not profile or not profile.class then return end
    if profile.class=="SHAMAN" and profile.tree~=2 then return self:WeaponOil(profile) end
    return self.classCoatings[profile.class] or self:WeaponOil(profile)
end
-- One usable rank per family. Pure oil users can choose two ranks, while a
-- hunter reserves only the first position for the highest available mana oil.
local function oilButtons(ranks)
    local families={}
    for i,def in ipairs(ranks) do families[i]={def} end
    return coating("Temporary",families,oilSlots)
end
R.hunterOil=coating("Temporary",{manaOils},oilSlots)
local buttonPlans={
    [R.oils.heal]=oilButtons(manaOils),
    [R.oils.spell]=oilButtons(wizardOils),
    [R.classCoatings.WARLOCK]=coating("Imbue",{spellstones,firestones},spellstoneSlots),
}
R.hunterOil.label=L["法力油或石头"]
R.classCoatings.ROGUE.label=L["毒药"]
buttonPlans[R.oils.heal].label=L["法力油"]
buttonPlans[R.oils.spell].label=L["巫师油"]
buttonPlans[R.classCoatings.WARLOCK].label=L["法术石或火焰石"]
function R:WeaponButtonPlan(profile)
    if profile and profile.class=="HUNTER" then return self.hunterOil end
    local plan=self:WeaponPlan(profile)
    return buttonPlans[plan] or plan
end
function R:UsesStones(plan)
    return not plan or plan.spells~=nil or plan==self.hunterOil
end
function R:WeaponFits(plan,weapon)
    return weapon and (not plan or not plan.equipLocs or plan.equipLocs[weapon.equipLoc])
end

function R:Choices(kind,level,counts,preferred)
    local rows={preferred}
    for _,def in ipairs(self.stones) do
        if def.kind==kind or def.kind=="both" then
            local count,id=0
            for _,itemID in ipairs(def.ids) do
                local n=counts[itemID] or 0
                if n>0 and level>=(def.levels and def.levels[itemID] or def.level) then count=count+n;id=id or itemID end
            end
            if id then
                rows[#rows+1]={id=id,count=count,def=def}
                if #rows==2 then break end
            end
        end
    end
    return rows
end
-- Forever 1.60.1.71139 item effects and the buffs applied after eating.
R.buffItems={
    [250341]={buffID=1250948,level=55,name=L["强效魔血药剂"],effect=L["每 5 秒恢复 20 点法力"],icon="Interface\\Icons\\inv_potion_168"},
    [20007]={buffID=24363,level=40,name=L["魔血药剂"],effect=L["每 5 秒恢复 12 点法力"],icon="Interface\\Icons\\inv_potion_137"},
    [13512]={buffID=17628,level=50,name=L["超级能量合剂"],effect=L["法术伤害提高最多 150 点"],icon="Interface\\Icons\\inv_potion_41"},
    [13511]={buffID=17627,level=50,name=L["精炼智慧合剂"],effect=L["法力值上限提高 2000 点"],icon="Interface\\Icons\\inv_potion_97"},
    [13510]={buffID=17626,level=50,name=L["泰坦合剂"],effect=L["生命值上限提高 1200 点"],icon="Interface\\Icons\\inv_potion_62"},
    [13513]={buffID=17629,level=50,name=L["多重抗性合剂"],effect=L["所有法术抗性提高 25 点"],icon=134828},
    [13506]={buffID=17624,level=50,name=L["石化合剂"],effect=L["1 分钟内免疫攻击和法术，无法移动、攻击或施法"],icon=134806},
    [274273]={buffID=1293740,level=55,name=L["自然精准合剂"],effect=L["耐力提高 30 点。海加尔山、海加尔峰和深穴内"]..L["额外提高 2% 命中几率"],icon=463902},
    [274274]={buffID=1293741,level=55,name=L["自然侵攻合剂"],effect=L["耐力提高 30 点，海加尔山、海加尔峰和深穴内另加 2% 暴击"],icon="Interface\\Icons\\inv_potionc_1"},
    [274275]={buffID=1293742,level=55,name=L["自然精确合剂"],effect=L["耐力提高 30 点。海加尔山、海加尔峰和深穴内"]..L["攻击被躲闪或招架的几率额外降低 2%"],icon=463900},
    [274276]={buffID=1293743,level=55,name=L["自然迅捷合剂"],effect=L["耐力提高 30 点。海加尔山、海加尔峰和深穴内"]..L["额外提高 2% 急速"],icon=463901},
    [13928]={eatSpellID=1249522,recoverySpellID=1131,buffID=1249523,level=35,name=L["烤鱿鱼"],effect=L["暴击几率提高 1%"],icon="Interface\\Icons\\inv_misc_fish_13"},
    [13933]={eatSpellID=1249516,recoverySpellID=1131,buffID=1249520,level=45,name=L["炖龙虾"],effect=L["法术伤害提高 28 点"],icon="Interface\\Icons\\inv_drink_17"},
    [250072]={eatSpellID=1248399,recoverySpellID=1131,buffID=1248420,level=45,name=L["迅击肉排"],effect=L["敏捷提高 20 点"],icon="Interface\\Icons\\inv_misc_food_49"},
    [250069]={eatSpellID=1248399,recoverySpellID=1131,buffID=1248420,level=45,name=L["黑椒侧腹肉"],effect=L["敏捷提高 20 点"],icon="Interface\\Icons\\inv_misc_food_meat_cooked_06"},
    [20452]={eatSpellID=1248401,recoverySpellID=1131,buffID=1248422,level=45,name=L["沙漠肉丸子"],effect=L["力量提高 20 点"],icon="Interface\\Icons\\inv_misc_food_64"},
    [250071]={eatSpellID=1248401,recoverySpellID=1131,buffID=1248422,level=45,name=L["冒热气的雄鹿排"],effect=L["力量提高 20 点"],icon="Interface\\Icons\\inv_misc_food_meat_cooked_01"},
    [250070]={eatSpellID=1248401,recoverySpellID=1131,buffID=1248422,level=45,name=L["熊肉普切塔"],effect=L["力量提高 20 点"],icon="Interface\\Icons\\inv_misc_food_legion_fighterchow"},
    [249870]={eatSpellID=1249925,recoverySpellID=1137,buffID=1249927,level=45,name=L["先知茶"],effect=L["治疗强度提高 44 点"],icon="Interface\\Icons\\inv_drink_15"},
    [21023]={eatSpellID=25660,recoverySpellID=25660,buffID=25661,level=45,name=L["迪尔格的超美味奇美拉肉片"],effect=L["耐力提高 25 点"],icon="Interface\\Icons\\inv_misc_food_65"},
    [250081]={eatSpellID=1248398,recoverySpellID=1131,buffID=1248406,level=45,name=L["蛤蜊扁面条"],effect=L["耐力提高 20 点"],icon="Interface\\Icons\\inv_misc_bowl_01"},
    [250068]={eatSpellID=1248398,recoverySpellID=1131,buffID=1248406,level=45,name=L["美味海龟肉汤"],effect=L["耐力提高 20 点"],icon="Interface\\Icons\\inv_misc_food_cooked_braisedturtle"},
    [12217]={buffID=15852,level=25,name=L["龙息红椒"],effect=L["近战命中有几率喷吐火焰，持续 10 分钟"],icon="Interface\\Icons\\inv_drink_17"},
    [12820]={buffID=17038,level=45,name=L["冬泉火酒"],effect=L["近战攻击强度提高 35，体型增大"],icon="Interface\\Icons\\inv_potion_92"},
    [246948]={buffID=17038,level=45,name=L["提纯火酒"],effect=L["近战攻击强度提高 35，体型增大"],icon="Interface\\Icons\\inv_potion_92"},
    [12460]={buffID=16329,level=0,name=L["魂能之击"],effect=L["攻击强度提高 40"],icon="Interface\\Icons\\inv_misc_monsterscales_07"},
    [13452]={buffID=17538,level=46,name=L["猫鼬药剂"],effect=L["敏捷提高 25，暴击提高 2%"],icon="Interface\\Icons\\inv_potion_32",covers="agility"},
    [250351]={buffID=1250986,level=55,name=L["灰熊药剂"],effect=L["力量提高 25，暴击提高 2%"],icon="Interface\\Icons\\inv_potion_160",covers="strength"},
    [9206]={buffID=11405,level=48,name=L["强效力量药剂"],effect=L["力量提高 25"],icon="Interface\\Icons\\inv_potion_59"},
    [12451]={buffID=16323,level=0,name=L["魂能之力"],effect=L["力量提高 30"],icon="Interface\\Icons\\inv_misc_monsterscales_11"},
    [250350]={buffID=1250985,level=55,name=L["凶猛药剂"],effect=L["力量和敏捷各提高 18"],icon="Interface\\Icons\\inv_potion_161"},
    [13453]={buffID=17537,level=45,name=L["蛮力药剂"],effect=L["力量和耐力各提高 18"],icon="Interface\\Icons\\inv_potion_40"},
    [250349]={buffID=1250984,level=45,name=L["力量药剂"],effect=L["力量提高 10"],icon="Interface\\Icons\\inv_potion_58"},
    [9187]={buffID=11334,level=38,name=L["强效敏捷药剂"],effect=L["敏捷提高 25"],icon="Interface\\Icons\\inv_potion_94"},
    [250328]={buffID=1250918,level=55,name=L["狡诈药剂"],effect=L["敏捷和智力各提高 25"],icon="Interface\\Icons\\inv_potion_166"},
    [8949]={buffID=11328,level=27,name=L["敏捷药剂"],effect=L["敏捷提高 15"],icon="Interface\\Icons\\inv_potion_93"},
    [250338]={buffID=1250941,level=55,name=L["先知药剂"],effect=L["精神提高 25，暴击提高 2%"],icon="Interface\\Icons\\inv_potion_165",covers="spirit"},
    [250348]={buffID=1250981,level=55,name=L["巨鲸药剂"],effect=L["精神提高 25，暴击提高 2%"],icon="Interface\\Icons\\inv_potion_163",covers="spirit"},
    [250337]={buffID=1250940,level=55,name=L["夜枭药剂"],effect=L["智力提高 25，暴击提高 2%"],icon="Interface\\Icons\\inv_potion_164",covers="intellect"},
    [9179]={buffID=11396,level=37,name=L["强效聪颖药剂"],effect=L["智力提高 25"],icon="Interface\\Icons\\inv_potion_10"},
    [250354]={buffID=1250989,level=45,name=L["智力药剂"],effect=L["智力提高 10"],icon="Interface\\Icons\\inv_potion_44"},
    [250347]={buffID=1250979,level=55,name=L["强效精神药剂"],effect=L["精神提高 18"],icon="Interface\\Icons\\inv_potion_116"},
    [250346]={buffID=1250978,level=45,name=L["精神药剂"],effect=L["精神提高 10"],icon="Interface\\Icons\\inv_potion_115"},
    [13454]={buffID=17539,level=47,name=L["强效奥法药剂"],effect=L["法术伤害提高最多 35 点"],icon="Interface\\Icons\\inv_potion_109"},
    [20079]={buffID=24382,level=55,name=L["赞扎之魂"],effect=L["精神和耐力各提高 50"],icon="Interface\\Icons\\inv_potion_30"},
    [8410]={buffID=10667,level=0,name=L["土狼兴奋剂"],effect=L["力量提高 25"],icon="Interface\\Icons\\inv_stone_15"},
    [8412]={buffID=10669,level=0,name=L["厚甲蝎药粉"],effect=L["敏捷提高 25"],icon="Interface\\Icons\\inv_misc_dust_02"},
    [8411]={buffID=10668,level=0,name=L["肺片鸡尾酒"],effect=L["耐力提高 25"],icon="Interface\\Icons\\inv_drink_12"},
    [8423]={buffID=10692,level=0,name=L["脑皮层混合饮料"],effect=L["智力提高 25"],icon="Interface\\Icons\\inv_potion_32"},
    [8424]={buffID=10693,level=0,name=L["砂囊口香糖"],effect=L["精神提高 25"],icon="Interface\\Icons\\inv_misc_food_30"},
    [250329]={buffID=1250920,level=55,name=L["密集阵药剂"],effect=L["生命上限提高 400，护甲提高 500"],icon="Interface\\Icons\\trade_alchemy_dpotion_a25"},
    [13445]={buffID=11348,level=43,name=L["强效防御药剂"],effect=L["护甲提高 450"],icon="Interface\\Icons\\inv_potion_66"},
}

-- All flask auras are tracked across classes, specs and zones.
R.flaskIDs={13510,13511,13512,13513,13506,274273,274274,274275,274276}

R.primalBite={nodeID=104956,spellID=407995}
R.shiftingPower={nodeID=113563,spellID=1322605}
local function talentPurchased(config,talent)
    local node=config and call(C_Traits and C_Traits.GetNodeInfo,config,talent.nodeID)
    local ranks=K.Plain(node) and type(node)=="table" and node.ranksPurchased
    if K.Plain(ranks) and type(ranks)=="number" and ranks==ranks and ranks>=0 and ranks<math.huge then
        return ranks>0
    end
    local known=C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    local value=call(known,talent.spellID)
    return K.Plain(value) and value==true
end
function R:IsBear(class,tree)
    if class~="DRUID" or tree~=2 then return false end
    local config=call(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    if not K.Plain(config) or type(config)~="number" or config~=config or config<0 or config==math.huge then config=nil end
    return talentPurchased(config,self.primalBite) and not talentPurchased(config,self.shiftingPower)
end

local naturalZones={
    ["Mount Hyjal"]=true,["Hyjal Summit"]=true,["Barrow Deeps"]=true,["The Barrow Deeps"]=true,
    ["海加尔山"]=true,["海加尔峰"]=true,["深穴"]=true,["海加爾山"]=true,["海加爾峰"]=true,
}
function R:NaturalArea(name,uiMapID)
    return uiMapID==2482 or naturalZones[name]==true
end

local manaBuff={key="mp5",title=L["五回"],ids={250341,20007},buttons=1}
local natureFlaskFamilies={[274274]="physical",[13510]="physical",[13511]="mana"}
local flasks={
    spell={key="flask",title=L["合剂"],ids={13512},buttons=1},
    heal={key="flask",title=L["合剂"],ids={13511},buttons=1},
    physical={key="flask",title=L["合剂"],ids={13510},buttons=1},
    nature={key="flask",title=L["合剂"],ids={274274,13510},buttons=1},
    catHunter={key="flask",title=L["合剂"],ids={13511,13510},buttons=2,checklistDefault=13510},
    hunterNature={key="flask",title=L["合剂"],ids={13511,13510,274274},buttons=2,checklistDefault=13510,
        choiceFamilies=natureFlaskFamilies},
    catNature={key="flask",title=L["合剂"],ids={274274,13511,13510},buttons=2,checklistDefault=274274,
        choiceFamilies=natureFlaskFamilies},
    enhancement={key="flask",title=L["合剂"],ids={13512,13511},buttons=2,checklistDefault=13512},
}
local foods={
    spell={key="food",title=L["食物"],ids={13928,13933},buttons=2},
    agility={key="food",title=L["食物"],ids={250072,250069},buttons=2},
    strength={key="food",title=L["食物"],ids={20452,250071,250070},buttons=2},
    heal={key="food",title=L["食物"],ids={249870},buttons=2},
    tank={key="food",title=L["食物"],ids={21023,250081,250068},buttons=2},
}

local function tankFood(left,label)
    local ids,mouseByItem={},{}
    for mouse,group in ipairs({left,foods.tank}) do
        for _,id in ipairs(group.ids) do ids[#ids+1]=id;mouseByItem[id]=mouse end
    end
    return {key="food",title=L["食物"],ids=ids,buttons=2,mouseByItem=mouseByItem,
        buttonLabels={label,L["耐力烹饪"]}}
end
local bearFood=tankFood(foods.agility,L["敏捷烹饪"])
local warriorTankFood=tankFood(foods.strength,L["力量烹饪"])

local physicalElixirs={
    {key="attackPower",title=L["攻强药剂"],ids={12820,246948,12460},buttons=2,elixir=true,
        checklistDefault=12820,preferredAura=16329,distinctClicks=true},
    {key="crit",title=L["暴击药剂"],ids={13452,250351},buttons=2,elixir=true,setsRoute=true},
    {key="strength",title=L["力量药剂"],ids={9206,12451,250350,13453,250349},buttons=2,elixir=true,
        attribute="strength",preferredAura=16323},
    {key="agility",title=L["敏捷药剂"],ids={9187,250328,8949},buttons=2,elixir=true,attribute="agility"},
}
local spellPower={key="spellPower",title=L["法伤药剂"],ids={13454},buttons=1,elixir=true,checklistDefault=13454}
local chili={key="chili",title=L["龙息红椒"],ids={12217},buttons=1,showMissing=false}
local magicElixirs={
    {key="crit",title=L["暴击药剂"],ids={250338,250348,250337},buttons=2,elixir=true,setsRoute=true},
    {key="intellect",title=L["智力药剂"],ids={9179,250354},buttons=2,elixir=true,attribute="intellect"},
    {key="spirit",title=L["精神药剂"],ids={250347,250346},buttons=2,elixir=true,attribute="spirit"},
}
local zanza={key="zanza",title=L["赞扎与诅咒之地"],ids={20079,8410,8412,8411,8423,8424},buttons=2,
    elixir=true,preparationAmount=1,showMissing=false}
local defense={key="defense",title=L["防御药剂"],ids={250329,13445},buttons=2,elixir=true,preferredAura=1250920}
local warriorDamageDefaults={food=20452,attackPower=12820,crit=13452,strength=9206,zanza=8410,agility=false}

function R:WarriorDamageDefaults(profile)
    if profile and profile.class=="WARRIOR" and (profile.tree==1 or profile.tree==2) then
        return warriorDamageDefaults
    end
end

function R:IsTank(profile)
    local class,tree=profile.class,profile.tree
    return profile.bear==true or (class=="PALADIN" and tree==2) or (class=="WARRIOR" and tree==3)
end

function R:BuffGroups(profile,natural,forChecklist)
    local class=profile and profile.class
    if not class then return {} end
    local tree,mode=profile.tree,profile.autoMode or profile.mode
    local bear=profile.bear==true
    local tank=self:IsTank(profile)
    local enhancement=class=="SHAMAN" and tree==2
    local groups={}
    if class~="WARRIOR" and class~="ROGUE" and not bear then
        groups[#groups+1]=manaBuff
    end
    local flask,food
    if tank then
        flask=flasks.physical
        food=bear and bearFood or class=="WARRIOR" and warriorTankFood or foods.tank
    elseif mode=="heal" then
        flask,food=flasks.heal,foods.heal
    elseif mode=="spell" then
        flask,food=flasks.spell,foods.spell
    elseif mode=="melee" or mode=="ranged" then
        flask=natural and flasks.nature or flasks.physical
        if class=="DRUID" and tree==2 then
            flask=natural and flasks.catNature or flasks.catHunter
            food=foods.agility
        elseif class=="HUNTER" then
            flask=natural and flasks.hunterNature or flasks.catHunter
            food=foods.agility
        elseif class=="ROGUE" then
            food=foods.agility
        elseif enhancement then
            flask,food=flasks.enhancement,foods.strength
        elseif (class=="PALADIN" and tree==3) or self:WarriorDamageDefaults(profile) then
            food=foods.strength
        end
    end
    if flask then groups[#groups+1]=flask end
    if food then groups[#groups+1]=food end
    -- Chili has its own general checklist entry and does not replace normal food.
    if not forChecklist and (tank or mode=="melee") then groups[#groups+1]=chili end
    if tank or mode=="melee" or mode=="ranged" then
        if enhancement then groups[#groups+1]=spellPower end
        for _,group in ipairs(physicalElixirs) do groups[#groups+1]=group end
    elseif mode=="spell" or mode=="heal" then
        if mode=="spell" then groups[#groups+1]=spellPower end
        for _,group in ipairs(magicElixirs) do groups[#groups+1]=group end
    end
    groups[#groups+1]=defense
    groups[#groups+1]=zanza
    return groups
end

local function id(value)
    if not K.Plain(value) then return end
    if type(value)=="string" then value=tonumber(value:match("^%s*(%d+)%s*$")) end
    if type(value)=="number" and value==value and value>0 and value<=2147483647 and value==math.floor(value) then return value end
end
function R:List()
    local out,seen={},{}
    for _,entry in ipairs(K.db.consumables.custom) do
        if type(entry)=="table" then
            local item,buff=id(entry.itemID),id(entry.buffID)
            if item and buff and not seen[item] then
                seen[item]=true;out[#out+1]={id=item,buffID=buff,setting=entry}
            end
        end
    end
    return out
end
local manaIcon={key="preset-"..manaBuff.key,title=manaBuff.title}
local weaponIcon={key="weapons",title=L["武器涂抹"]}
local defaultIcons={weaponIcon}
local weaponKeys={weapon16=true,weapon17=true,imbue16=true}
local function orderKey(key)
    return weaponKeys[key] and weaponIcon.key or key
end
do
    local titleByKey={}
    local function addGroup(group)
        if titleByKey[group.key] then return end
        titleByKey[group.key]=group.title
        defaultIcons[#defaultIcons+1]={key="preset-"..group.key,title=group.title}
    end
    addGroup(flasks.physical);addGroup(foods.spell);addGroup(chili);addGroup(spellPower)
    for _,group in ipairs(physicalElixirs) do addGroup(group) end
    for _,group in ipairs(magicElixirs) do addGroup(group) end
    addGroup(defense);addGroup(zanza)
end

function R:SortIcons(rows)
    local pending,sorted={},{}
    for _,row in ipairs(rows) do
        local key=orderKey(row.key)
        local group=pending[key]
        if not group then group={};pending[key]=group end
        group[#group+1]=row
    end
    local function take(key)
        local group=pending[key]
        if not group then return end
        for _,row in ipairs(group) do sorted[#sorted+1]=row end
        pending[key]=nil
    end
    for _,key in ipairs(K.db.consumables.order) do
        if type(key)=="string" then take(orderKey(key)) end
    end
    -- Newly added rows go before a mana icon that is still at the end.
    local last=sorted[#sorted]
    if last and last.key==manaIcon.key then pending[manaIcon.key]={table.remove(sorted)} end
    for _,row in ipairs(rows) do if row.key~=manaIcon.key then take(orderKey(row.key)) end end
    take(manaIcon.key)
    return sorted
end

function R:IconOrder()
    local rows={unpack(defaultIcons)}
    for _,entry in ipairs(self:List()) do
        rows[#rows+1]={key="drug"..entry.id,id=entry.id,title=L["物品 #"]..entry.id}
    end
    rows[#rows+1]=manaIcon
    return self:SortIcons(rows)
end

function R:Save(rawItem,rawBuff)
    if not K:CanConfigure() then return false,L["请脱战后修改。"] end
    local item,buff=id(rawItem),id(rawBuff)
    if not item then return false,L["物品 ID 请输入正整数。"] end
    if not buff then return false,L["Buff ID 请输入正整数。"] end
    for _,entry in ipairs(self:List()) do if entry.id==item then
        entry.setting.buffID=buff;return true
    end end
    K.db.consumables.custom[#K.db.consumables.custom+1]={itemID=item,buffID=buff,enabled=true}
    return true
end
function R:Remove(itemID)
    if not K:CanConfigure() then return false end
    for i,entry in ipairs(K.db.consumables.custom) do
        if type(entry)=="table" and entry.itemID==itemID then
            table.remove(K.db.consumables.custom,i);return true
        end
    end
    return false
end
