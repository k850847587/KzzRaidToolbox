local _,K=...
local L = K.L
local R={}
K.TrinketRules=R
-- Forever: 1318944 is the on-use target mark. 1318945 is an equip dummy.
-- Data: wowsims/forever, sim/common/forever/items_trinkets.go (MIT).
R.defaults={[13965]={name=L["黑手饰物"],buffIDs={1318944},unit="target",enabled=true}}
-- Forever 1.60.1.71346 item effects and their applied spells.
-- Coverage cross-checked against RurutiaSA_Trinkets 2.3.5. Use cooldowns
-- remain native. Only verified proc category cooldowns are recorded here.
local playerBuffs={
    [11302]=10368, [11811]=1300752, [11819]=15604, [11832]=15646,
    [13164]=17275, [13966]=1287842, [13968]=1287840, [17759]=21956,
    [18370]=1302264, [18537]=1302356, [18634]=23131, [18638]=23097,
    [18639]=23132, [19024]=23506, [19288]=23684, [20036]=24389,
    [22268]=1318930, [249473]=1249119, [272437]=1291097, [272438]=1291101,
    [272439]=1291103, [272440]=1291105,
}
for itemID,spellID in pairs(playerBuffs) do
    R.defaults[itemID]={buffIDs={spellID},unit="player",enabled=true}
end
R.defaults[11810]={buffIDs={15595},unit="player",enabled=true,icd=30,icdSpellID=15594}
R.defaults[14557]={buffIDs={18946},unit="player",enabled=true,icd=60,icdSpellID=20847,playerOnly=true}
R.defaults[17774]={buffIDs={21970},unit="player",enabled=true,icd=120,icdSpellID=21969}
for itemID,rule in pairs(K.trinketRuleDefaults or {}) do R.defaults[itemID]=K.Copy(rule) end
local function id(value)
    local number=K.Number(value)
    if number and number>=1 and number<=10000000 and number==math.floor(number) then return number end
end
function R:Get(itemID)
    local custom=K.db.trinkets.rules[itemID]
    if custom~=nil then return custom.enabled~=false and custom or nil end
    return self.defaults[itemID]
end
function R:CooldownRule(itemID)
    local builtin=self.defaults[itemID]
    if builtin and builtin.icd then return builtin end
    local custom=self:Get(itemID)
    return custom and custom.icd and custom or nil
end
function R:Save(itemID,buffText,unit)
    itemID=id(itemID)
    if not itemID then return false,L["请输入有效的物品 ID。"] end
    if unit~="player" and unit~="target" then return false,L["请选择自己或目标。"] end
    local ids,seen={},{}
    for token in tostring(buffText or ""):gmatch("[^,%s，]+") do
        local value=id(token)
        if not value then return false,L["Buff ID 只接受正整数，多个 ID 用逗号分隔。"] end
        if not seen[value] then ids[#ids+1]=value;seen[value]=true end
    end
    if #ids==0 or #ids>8 then return false,L["每件饰品请输入 1～8 个 Buff ID。"] end
    local count=0;for _ in pairs(K.db.trinkets.rules) do count=count+1 end
    if count>=128 and not K.db.trinkets.rules[itemID] then return false,L["自定义规则已达到 128 条。"] end
    K.db.trinkets.rules[itemID]={buffIDs=ids,unit=unit,enabled=true}
    K:Signal("TRINKET_RULES");return true
end
function R:Remove(itemID)
    if self.defaults[itemID] then K.db.trinkets.rules[itemID]={enabled=false}
    else K.db.trinkets.rules[itemID]=nil end
    K:Signal("TRINKET_RULES")
end
function R:RestoreDefaults()
    for itemID in pairs(self.defaults) do K.db.trinkets.rules[itemID]=nil end
    K:Signal("TRINKET_RULES")
end
function R:List()
    local ids={}
    for itemID in pairs(K.db.trinkets.rules) do ids[#ids+1]=itemID end
    table.sort(ids)
    local rows={};for _,itemID in ipairs(ids) do rows[#rows+1]={itemID=itemID,rule=self:Get(itemID)} end
    return rows
end
