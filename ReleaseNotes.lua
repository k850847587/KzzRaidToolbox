local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.84
2026-12-28

• 设置菜单按增益与准备、战斗监控、辅助功能分组。分组标题、功能名称和页签去掉边框，当前选中项用底色和色条标记。
• 10 个模块的开关移到左侧名称右边。点击电源图标直接开关，亮色表示开启，灰色表示关闭。点击名称查看设置。
• 条件装备提醒、目标 Debuff 监控和便捷性设置保留各自的独立开关。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.84
December 28, 2026

• Settings are grouped under Buffs & Prep, Combat Tracking and Tools. Headings, navigation rows and tabs are borderless. A tinted background and accent line mark the selection.
• Ten modules now have a power button beside their name. Click the icon to toggle a module or its name to open settings. Accent color means on and gray means off.
• Conditional Gear Alerts, Target Debuffs and Utilities retain their individual controls.]=],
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
