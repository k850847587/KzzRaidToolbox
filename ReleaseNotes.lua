local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.79
2026-12-26

• 区域加成提醒直接读取 EUI 区域信息。关闭「当前位置」和「生物群系装备」仍可检查身上和背包里的装备。
• 设置页显示 EUI 区域识别状态。亡灵饰品提醒独立判断目标类型、等级和饰品位置。
• 修正进战时萨满状态暂时不可读导致风怒提醒消失的问题。确认死亡或离线的萨满仍会排除。
• 磨刀石与药剂恢复战斗中鼠标提示。无法读取增益时保留图标，清空倒计时和缺失发光，移除问号。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.79
December 26, 2026

• Area bonus reminders now read the current biome directly from EUI. Both Show Current Biome and Biome Gear can be hidden while the toolbox checks equipped items and bags.
• Settings show whether EUI biome detection is available. Dawn trinket alerts work independently using the target's type and level and the trinkets in your bags or equipment.
• Fixed Windfury reminders disappearing when a shaman's status becomes unavailable on pull. Confirmed dead and offline shamans remain excluded.
• Restored combat tooltips for sharpening stones and consumables. Unreadable buffs keep their icons without a question mark, stale timer or missing-buff glow.]=],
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
