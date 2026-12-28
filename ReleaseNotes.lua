local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.86
2026-12-28

• 爆发监控在消耗品图标右下角显示背包数量，爆发药图标和数量随当前天赋切换。
• 地精工兵炸药单独计数。另一格显示背包中数量最多的其他炸弹及其数量，全部用完后显示致密炸药图标和 0。
• 磨刀石与药剂的「图标排序」可逐项设置「显示」和「背包有货才显示」，补充缺货和战斗中的显示说明。
• Buff 团队框架会提示是否已避让 EUI 的缺失增益提示。
• 战士通用药剂默认勾选有限无敌药水。副本材料药剂清单和拍卖行补货从 60 级起启用。
• 目标 Debuff 监控和条件装备提醒新增侧栏总开关。移除敌对玩家监控，保留怪物输出和减伤监控。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.86
December 28, 2026

• Burst Monitor shows bag counts in the bottom-right corner of consumable icons. The potion icon and count follow the active spec.
• Goblin Sapper Charges have a separate count. The other slot shows the most plentiful remaining explosive and its count. Empty bags show Dense Dynamite with a count of zero.
• Each row in Icon Order now has Show and Only if in bags controls. The settings explain stock and combat behavior.
• Group buff settings indicate when KZZ pauses its icons to avoid duplicate missing buff reminders from EUI Raid Frames.
• Warriors have Limited Invulnerability Potion selected by default under General Potions. The supply checklist and auction shopping list now require level 60.
• Added sidebar switches for Target Debuffs and Conditional Gear Alerts. Removed enemy player tracking. NPC damage and mitigation tracking remain available.]=],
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
