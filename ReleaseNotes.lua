local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.87
2026-12-28

• 爆发监控中，治疗天赋的药水位改为特效法力药水（大蓝），右下角显示背包数量。
• 治疗天赋、猫德和猎人新增独立符文图标，单独显示数量和冷却。
• 优先显示恶魔符文，用完自动切换为黑暗符文。两种都没有时显示黑暗符文和 0。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.87
December 28, 2026

• Burst Monitor now shows Major Mana Potion and its bag count for healing specs.
• Healers, feral cats and hunters gain a separate rune icon with its own count and cooldown.
• Demonic Rune takes priority. When it runs out, the icon switches to Dark Rune. If neither is in your bags, Dark Rune shows zero.]=],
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
