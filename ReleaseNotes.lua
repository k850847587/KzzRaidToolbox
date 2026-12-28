local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.93
2026-12-29

• 修复拍卖行购买药剂、食物后，采购清单仍显示原数量的问题。按最终确认的数量记录，交易成功后立即刷新清单和鼠标提示。
• 同一笔成交的系统消息和拍卖行通知合并计数。分批购买按实际成交数量累计，取消和失败的订单不计入待取。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.93
December 29, 2026

• Fixed shopping list counts staying unchanged after Auction House purchases. The list and tooltip now refresh on a successful purchase using the final quantity you confirmed.
• Matched auction notifications and system messages for the same sale to avoid double counting. Separate purchases add up, while canceled and failed orders do not count toward pending mail.]=],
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
