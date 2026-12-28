local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.91
2026-12-29

• 拍卖行旁新增「KZZ 采购清单」，按当前职业和天赋读取已勾选的药剂、食物、武器涂抹和自定义物品，可切换「只看缺货」。
• 点击物品直接搜索。按数量出售的商品会自动填入缺口，在售不足时按在售数量填写，核对价格后手动购买。
• 成交后在物品名下显示「已买」和待取信数量。分批购买会累加，取信入包后扣减，按角色保存。已买够但还没取信的项目仍可见。
• 在「副本材料药剂清单 → 显示设置」可关闭采购清单。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.91
December 29, 2026

• Added a shopping list beside the Auction House. It follows your current class and spec, including selected consumables, food, weapon coatings and custom items. Switch on Missing only to focus on restocking.
• Click an item to search. For commodities, the native quantity field uses the shortfall capped at available stock. Review the price and confirm the purchase yourself.
• The list shows how many units you bought and still need to collect. Purchases accumulate per character and decrease as you collect your mail. Items awaiting collection stay visible even when fully covered.
• Toggle the panel under Raid Supplies > Display Settings.]=],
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
