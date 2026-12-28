local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.88
2026-12-28

• 「图腾监控」改名为「图腾增益」。副本战斗中，队伍或团队有战士时显示战斗怒吼，有猎人时显示强击光环。两项沿用图腾图标样式。
• 「目标 Debuff 监控」移至「增益与准备」。减伤栏加入雷霆一击和致死效果，致死打击与致伤毒药共用一个位置。
• 加载 BigWigs 时自动暂停 DBM 增强。露露饰品监控开启时，自动暂停工具箱的饰品监控。设置页会显示原因，并保留原开关设置。
• 移除条件装备提醒及其位置设置。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.88
December 28, 2026

• Totems is now Totem Buffs. In instance combat, Battle Shout appears with a warrior in the party or raid and Trueshot Aura with a hunter. Both use the existing totem icon style.
• Target Debuffs moved to Buffs & Prep. The mitigation row now tracks Thunder Clap and healing reduction. Mortal Strike and Wound Poison share one slot.
• DBM enhancements pause while BigWigs is loaded. The trinket monitor pauses while the Rurutia trinket module is enabled. Settings show the reason and retain your previous switches.
• Removed Conditional Gear Alerts and the associated layout controls.]=],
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
