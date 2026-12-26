local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.78
2026-12-26

• 战斗计时设置显示 EUI 独立计时的开启状态和工具箱是否已避让。
• 条件装备提醒只检查敌对的 63 级或问号等级怪物。选中亡灵时提醒换上背包中的黎明之印或黎明符文，选中其他类型时提醒换下已佩戴的这两件饰品。
• 区域加成跟随 EUI 当前位置。设置中显示 EUI 相关开关状态，缺少依赖时置灰。点击任一装备提醒可静默两类提醒 5 分钟，/reload 可提前恢复。
• 图腾监控只统计小队内在线且存活的萨满。1 名时只看风怒，2 名及以上增加大地之力、风之优雅和法力之泉。战士和盗贼跳过法力之泉。移除手动选择和排序。
• 团队 Buff、个人 Buff、磨刀石与药剂分别新增战斗中显示开关。战斗中可手动请求 Buff，自动请求留到脱战后。药剂按钮保留进战前的左右键设置。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.78
December 26, 2026

• Combat Timer now shows whether the EUI standalone timer is enabled and whether the toolbox has stepped aside.
• Target reminders check hostile level 63 or skull-level creatures. Against Undead, the reminder suggests equipping Seal of the Dawn or Rune of the Dawn from your bags. Against other creature types it suggests removing either trinket if equipped.
• Biome reminders use EUI's current location. The settings show both required EUI switches and disable unavailable controls. Click either gear reminder to mute both for five minutes. Use /reload to reset early.
• Totem Tracking counts only living, online shamans in your subgroup. One shows Windfury only. Two or more add Strength of Earth, Grace of Air and Mana Spring. Warriors and rogues skip Mana Spring. Manual selection and ordering have been removed.
• Team Buffs, Personal Buffs and Stones & Elixirs each have a Show in combat option. Click to request a buff in combat. Automatic requests wait until combat ends. Consumables retain their pre-combat left and right click bindings.]=],
}

local function newer(current,previous)
    local a,b,c=current:match("^(%d+)%.(%d+)%.(%d+)$")
    local x,y,z=previous:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a or not x then return current~=previous end
    a,b,c,x,y,z=tonumber(a),tonumber(b),tonumber(c),tonumber(x),tonumber(y),tonumber(z)
    if a~=x then return a>x end
    if b~=y then return b>y end
    return c>z
end

function M:OnLogin()
    local previous=K.db.lastReleaseNotesVersion
    if type(previous)=="string" and not newer(K.version,previous) then return end
    if not K.existingProfile then
        K.db.lastReleaseNotesVersion=K.version
        return
    end
    local notes=K.locale=="enUS" and self.notes.enUS or self.notes.zhCN
    if K.UI and K.UI:ShowReleaseNotes(notes) then K.db.lastReleaseNotesVersion=K.version end
end
