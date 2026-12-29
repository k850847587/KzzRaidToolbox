local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.94
2026-12-29

• 拍卖行顶部中间偏右新增「副本药剂采购清单」按钮，点击展开或收起。为副本手册预留位置，遇到其他按钮时自动寻找空位。
• 窗口改名为「KZZ副本药剂采购清单」，移除标题下的职业和天赋文字。
• 「只看缺货」右侧新增天赋选择框，每次打开默认显示当前天赋。可按另一套天赋的清单查价和填量，无需切换角色天赋。猫德和熊德分别识别，背包和待领取数量共用。
• 在「副本材料药剂清单 → 显示设置」调整采购清单行高，默认 39，范围 26–60。图标、文字、间距与窗口同步缩放。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.94
December 29, 2026

• Open or close Raid Supplies from the Auction House title bar, just right of center. The button reserves space for the dungeon guide and looks for an open spot around nearby controls.
• Renamed the panel to KZZ Raid Supplies and removed the class and spec subtitle.
• The dropdown beside Missing only starts on your active build. Shop for your other build without changing talents. Cat and bear use separate checklists with shared bag and pending mail counts.
• Adjust shopping list row height in Raid Supplies > Display. The entire panel scales with the row height, from 26 to 60 with a default of 39.]=],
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
