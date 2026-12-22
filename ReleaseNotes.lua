local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.75
2026-12-22

• 升级后首次登录显示本版更新日志，简中和英文客户端分别显示对应版本。
• 插件列表归入 KZZ 分类，并显示打本工具箱图标。
• 条件装备提醒显示物品图标。匹配群系或首领时提示换上背包装备，条件不再满足时提示换下已装备的装备。
• 点击实际装备提醒后静默 5 分钟，期间切目标或换区也不会重新弹出。
• UI 编辑支持方向键微调，关闭的功能不显示预览。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.75
December 22, 2026

• Show this version's release notes once on the first login after an upgrade, in English or Simplified Chinese.
• List the addon under KZZ and display the Raid Toolbox icon.
• Conditional gear alerts show item icons. They suggest bag gear for matching biomes or bosses and suggest removing equipped gear when the bonus is no longer applicable.
• Dismissing a live gear alert mutes it for five minutes, including after changing targets or areas.
• Use arrow keys to nudge the selected UI element. Disabled features are hidden from the editor.]=],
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
