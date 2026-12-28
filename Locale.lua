local _,K=...
local locale=GetLocale()
K.locale=(locale=="zhCN" or locale=="zhTW") and locale or "enUS"
K.auraNameIndex=K.locale=="zhCN" and 1 or K.locale=="zhTW" and 2 or 3
K.L=setmetatable({
    COATING_LEFT="左",
    COATING_RIGHT="右",
    ENCHANT_RECOVERY="恢复",
    SET_THE_ELEMENTS="元素",
    TOTEM_SHORT_MANA="回蓝",
    TOTEM_SHORT_WINDFURY="风怒",
    TOTEM_SHORT_GRACE="优雅",
    TOTEM_SHORT_SHOUT="怒吼",
    TOTEM_SHORT_TRUESHOT="强击",
    TOTEM_SHORT_EARTH="大地",
    RESTORE_RULE="恢复"
},{__index=function(_,key) return key end})
