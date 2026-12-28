local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.90
2026-12-28

• 图腾增益中，战士自己隐藏战斗怒吼，猎人自己隐藏强击光环。队里有同职业队友时也适用。
• 萨满继续按天赋监控图腾。增强监控大地之力、风怒和法力之泉，队伍或团队有两名及以上萨满时再加风之优雅。元素和恢复只监控法力之泉。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.90
December 28, 2026

• Totem Buffs hides Battle Shout for warriors and Trueshot Aura for hunters, even with another player of the same class in the group.
• Shaman totems still follow your spec. Enhancement tracks Strength of Earth, Windfury and Mana Spring, adding Grace of Air with two or more shamans in the party or raid. Elemental and Restoration track Mana Spring only.]=],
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
