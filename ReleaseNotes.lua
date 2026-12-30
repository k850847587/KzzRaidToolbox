local _,K=...
local M={}
K.ReleaseNotes=M

-- Keep the two delivery logs identical to these in-game entries.
M.notes={
    zhCN=[=[KZZ 打本工具箱 1.12.96
2026-12-31

• 爆发监控新增「点击使用药水、符文和茶」开关。开启后左键使用，鼠标移入显示白色边框。
• 蓟叶茶仅对盗贼和猫德显示。德鲁伊按天赋判断，切换形态不影响提醒。
• 首领计时支持 BigWigs 技能条。启用露露轻量时间轴时仅暂停 KZZ 竖向时间轴，关闭后恢复。
• 图腾增益移除强击光环，两个编辑器改为预览 4 个图腾和战斗怒吼。
• 拍卖行按每组 3 个计算寒水魂晶和霜槌魂精的兑换需求，再扣除背包和待领取的魂晶。已有 1 个时，补齐一组只买 2 个。]=],
    enUS=[=[KZZ Raid Toolbox 1.12.96
December 31, 2026

• Enable click-to-use in Burst Monitor to left-click potions, runes and tea. A white border highlights clickable icons on hover.
• Only rogues and Feral cat druids see Thistle Tea. Druid detection follows talents regardless of form.
• Boss timers now support BigWigs bars. Rurutia Timeline pauses only the KZZ vertical timeline. Disabling Rurutia restores your timeline settings.
• Removed Trueshot Aura from Totem Buffs. Both layout editors now preview four totems and Battle Shout.
• Auction House shopping now calculates Winterfall and Frostmaul E'ko in sets of three, then subtracts crystals in your bags and pending delivery. If you have one, it fills in two to complete a set.]=],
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
