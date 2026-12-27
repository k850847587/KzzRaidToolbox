local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.83
2026-12-27

• 磨刀石与药剂开启「战斗中显示」后，药剂、合剂和食物的增益计时可在战斗中更新。增益生效时显示原色和剩余时间，缺少时图标褪色发光。
• 战斗中同步刷新武器涂抹状态。读取受限时优先由游戏显示药剂增益，无法使用原生显示时保留上次已确认且未到期的计时。
• 战斗中保留进战前的图标位置和左右键绑定。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.83
December 27, 2026

• With Show in combat enabled, elixirs, flasks and food now update their buff timers in combat. Active buffs show their remaining time in full color. Missing buffs are desaturated and glow.
• Weapon coatings also refresh in combat. Restricted consumable auras use the native display when available, with the last confirmed timer as a fallback until expiry.
• Icon positions and left and right click bindings stay fixed during combat.]=],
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
