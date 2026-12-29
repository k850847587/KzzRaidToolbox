local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.95
2026-12-30

• 打开拍卖行自动展开采购清单。点击物品搜索并填入缺少的数量，核价后手动购买。
• 魂能之力、魂能之击分别按 1:1 采购寒水魂晶、霜槌魂精。两项自动交任务可独立开关，按住 Shift 暂停。
• 治疗清单和消耗品提醒新增邪恶冰沙、强效牧师药剂。各职业预设移除智力药剂。
• 使用药剂后，共享冷却的图标显示冷却动画和白色剩余秒数。
• 队里只有一名骑士时，治疗优先监控和密语请求智慧祝福。
• 图腾增益中的战斗怒吼和强击光环仅对物理天赋显示。两个编辑器均预览全部 6 个图标。
• 目标减伤效果可逐项开关和排序。修复奶德、鸟德缺少精灵之火提醒的问题。
• 启用 EUI 后可直接进入 EUI 编辑。两种编辑模式都隐藏已关闭或已避让的项目，编辑框贴合图标，使用半透明红底。EUI 中的工具箱标题带前缀，可换行。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.95
December 30, 2026

• The shopping list opens with the Auction House. Click an item to search and fill in the shortage, then review the price and confirm the purchase.
• Shop for Winterfall E'ko for Juju Power and Frostmaul E'ko for Juju Might at 1:1. Toggle each automatic turn-in separately. Hold Shift to pause.
• Added Wicked Smoothie and Greater Cleric's Elixir to healer checklists and reminders. Removed intellect elixirs from class presets.
• Items on a shared cooldown now show a cooldown swipe and white seconds remaining.
• With one paladin, healers track and request Blessing of Wisdom by whisper.
• Only physical builds see Battle Shout and Trueshot Aura reminders. Both layout editors preview all six group buff icons.
• Toggle and reorder individual mitigation debuffs. Restored the Faerie Fire reminder for Balance and Restoration druids.
• Open EUI Unlock Mode directly with EllesmereUI enabled. Both editors hide disabled and suppressed modules and fit translucent red overlays to icon bounds. Toolbox labels in EUI have a prefix and wrap as needed.]=],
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
