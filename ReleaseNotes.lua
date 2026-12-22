local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.77
2026-12-22

• 图腾监控恢复「仅缺失时显示」。开启后只显示没有吃到增益的已勾选图腾，吃到增益后剩余图标自动收拢。
• 关闭该选项时显示全部已勾选图腾，队伍只有一名萨满时也一样。没有旧开关记录的存档默认全显示。
• 可在设置搜索中输入「仅缺失时显示」或「只显示没吃到的」打开图腾监控。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.77
December 22, 2026

• Restored Show missing only in Totem Tracking. It shows selected totems whose buffs are missing and closes the gaps as buffs are gained.
• Turn it off to show every selected totem, including in groups with one shaman. Profiles without a saved choice default to showing all selected totems.
• Search settings for Show missing only to open Totem Tracking.]=],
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
