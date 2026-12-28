local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.92
2026-12-29

• 修复部分拍卖成交漏记的问题。新增系统竞标成功消息识别，与成交事件去重。打开邮箱时可根据买家交易凭证补记遗漏的物品。
• 采购清单的数量统一靠右显示，移除单独的缺口数字和「已买」文字。背包有 10 件、目标 20 件时显示 10/20，另有 5 件待取时显示 10(+5)/20。
• 打开拍卖行时取消 Auctionator 购物清单的新增和更新提示，保留点击搜索与数量填写。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.92
December 29, 2026

• Fixed missing purchases by recognizing auction win messages and matching them against purchase events. Opening the mailbox can recover purchases from buyer invoices.
• Shopping list rows now end with a single counter. With 10 in your bags and a target of 20, the counter reads 10/20. With 5 more awaiting collection, it reads 10(+5)/20.
• Removed the prompts to create or update Auctionator shopping lists when opening the Auction House. Click-to-search and quantity filling remain available.]=],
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
