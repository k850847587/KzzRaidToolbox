local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.97
2027-01-01

• 团队增益监控：左键请求补增益，发送前重新核对接收人和聊天权限。发言受限时可右键打开密语或队伍请求，按 Ctrl+C 复制后弹窗自动关闭，再粘贴到聊天框发送。
• 复制窗口与增益栏左侧对齐，显示在上方约两个图标处，减少对消耗品图标的遮挡。
• 战场中只有一名骑士时，所有职业和天赋都优先请求王者祝福。战场外沿用原规则。
• 副本药剂采购清单固定在拍卖行右侧，跟随拍卖行窗口移动。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.97
January 1, 2027

• Left-click a team buff to request it. The addon checks the recipient and chat permissions before sending. If chat is restricted, right-click for a whisper or group command. Ctrl+C copies it and closes the popup. Paste it into chat to send.
• The copy popup now sits about two icons above the left edge of the buff row to keep consumables visible.
• With one paladin in a battleground, every class and spec requests Blessing of Kings. Other instances keep their usual priorities.
• The consumables shopping list stays on the right side of the Auction House and moves with it.]=],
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
