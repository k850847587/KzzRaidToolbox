local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.80
2026-12-27

• 图腾监控按整个团队或五人队伍名单统计萨满，跨小队计算。死亡、复活和上下线不改变监控项目。
• 副本战斗中，没有萨满时隐藏，1 名监控大地之力、风怒和法力之泉，2 名及以上再监控风之优雅。
• 战士、盗贼不监控法力之泉。法系、治疗天赋不监控风怒和大地之力。切换天赋后自动更新。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.80
December 27, 2026

• Totem tracking now counts shamans across the entire raid or party roster. Death, resurrection and connection changes no longer affect the selection.
• In dungeon and raid combat, the tracker hides with no shamans. One shaman enables Strength of Earth, Windfury and Mana Spring. Two or more add Grace of Air.
• Warriors and rogues skip Mana Spring. Caster and healer builds skip Windfury and Strength of Earth. Changing talents updates the selection automatically.]=],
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
