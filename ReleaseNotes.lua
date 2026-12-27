local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.82
2026-12-27

• 天赋识别与 KZZ Ellesmere 增强同步。打本清单按天赋显示猫德、熊德、奶德或鸟德。
• 清单和磨刀石与药剂使用同一套猫德、熊德判断规则，变形时沿用当前天赋。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.82
December 27, 2026

• Talent detection is aligned with KZZ Ellesmere Enhancements. The preparation list distinguishes Cat, Bear, Restoration and Balance druid builds.
• The preparation list and consumable recommendations use the same bear and cat talent checks. Shapeshifting keeps the selected build.]=],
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
