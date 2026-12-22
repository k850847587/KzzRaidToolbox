local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.76
2026-12-22

• 条件装备提醒仅在选中敌对的问号等级或 63 级首领时检查。清空目标或切到普通目标时收起旧提醒。
• 同时出现换上与换下建议时，以空行分隔两组。点击收起仍静默 5 分钟。
• 队伍有萨满且在副本战斗中时，图腾监控显示所有已勾选项。有增益时彩色，缺少时褪色发光，两种状态都显示简称。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.76
December 22, 2026

• Conditional gear checks require a hostile skull-level or level 63 boss target. Clearing your target or switching to a regular enemy closes the alert.
• A blank line separates equip and remove suggestions when both are present. Dismissing the alert still mutes it for five minutes.
• Totem Tracking shows all selected totems during instance combat with a shaman in the group. Icons stay labeled and are in color with the buff or gray and glowing without it.]=],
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
