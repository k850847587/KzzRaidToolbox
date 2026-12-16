local _,K=...
local L = K.L
local R=K.BurstRules
if not R then return end
local M={targets={},states={},alerts={},rows={}}
K.CooldownAlerts=M
M.definitions={
    {key="trinket13",name=L["饰品1"],slot=13},
    {key="trinket14",name=L["饰品2"],slot=14},
    {key="burstPotion",name=R.potion.name,icon=R.potion.icon,potion=true},
    {key="racial",name=L["种族技能"],racial=true},
}
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d=pcall(fn,...);if ok then return a,b,c,d end
end
local function number(v)
    if K.Plain(v) and type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end
end
local function id(v)
    v=number(v);return v and v>0 and v==math.floor(v) and v or nil
end
local function flag(v)
    if not K.Plain(v) then return end
    if v==true or v==1 then return true elseif v==false or v==0 then return false end
end
local function text(v)
    if K.Plain(v) and type(v)=="string" and v~="" then return v end
end
function M:ItemName(itemID,fallback)
    return text(call(C_Item and C_Item.GetItemNameByID,itemID))
        or text(call(C_Item and C_Item.GetItemInfo or GetItemInfo,itemID)) or fallback
end
function M:Target(def)
    if def.potion then
        local items=R:PotionItems()
        if #items>0 then return {itemIDs=items,name=def.name,icon=def.icon} end
        return
    end
    if def.racial then return R:KnownRacial() end
    local itemID=id(call(GetInventoryItemID,"player",def.slot))
    if not itemID then return end
    local _,spellID=call(C_Item and C_Item.GetItemSpell or GetItemSpell,itemID)
    if not id(spellID) then return end -- Passive equipment has no ready notification.
    local icon=call(GetInventoryItemTexture,"player",def.slot)
        or call(C_Item and C_Item.GetItemIconByID or GetItemIcon,itemID)
    if not K.Plain(icon) or (type(icon)~="number" and type(icon)~="string") then icon=nil end
    return {itemID=itemID,slot=def.slot,name=self:ItemName(itemID,def.name),icon=icon or def.icon or 133440}
end
function M:SyncItems()
    local selected=K.db.cooldownAlerts.selected
    for _,def in ipairs(self.definitions) do
        local target=selected[def.key] and self:Target(def) or nil
        local old=self.targets[def.key]
        if not target or not old or target.itemID~=old.itemID or target.spellID~=old.spellID then
            self.states[def.key]=nil;self.alerts[def.key]=nil
            if def.racial then self.spellRead=nil;self:ClearSpellClock() end
        end
        self.targets[def.key]=target
    end
end
function M:ReadCooldown(target,now)
    if target.itemIDs then return R:ReadPotionCooldown(target.itemIDs,now) end
    local start,duration,enabled
    if target.slot then start,duration,enabled=call(GetInventoryItemCooldown,"player",target.slot) end
    local function valid() return number(start) and number(duration) and flag(enabled)~=nil end
    if not valid() then start,duration,enabled=call(C_Item and C_Item.GetItemCooldown,target.itemID) end
    if not valid() then start,duration,enabled=call(C_Container and C_Container.GetItemCooldown or GetItemCooldown,target.itemID) end
    start,duration,enabled=number(start),number(duration),flag(enabled)
    if not start or not duration or start<0 or duration<0 or enabled==nil then return end
    return start,duration,enabled
end
function M:Notify(key,target)
    self.alerts[key]={name=target.name,icon=target.icon or 133440,expires=GetTime()+4}
end
function M:ClearSpellClock()
    local clock=self.spellClock
    if not clock then return end
    self.spellClockArmed=nil
    clock:Hide();clock:SetCooldown(0,0)
end
function M:WatchSpell(cd)
    if not cd then return end
    if cd.cooling==false or cd.deadline then self:ClearSpellClock();return end
    if not cd.timer then return end
    local clock=self.spellClock
    if not clock then
        clock=CreateFrame("Cooldown",nil,UIParent,"CooldownFrameTemplate")
        clock:SetSize(1,1);clock:SetPoint("CENTER",UIParent,"CENTER");clock:SetAlpha(0)
        clock:EnableMouse(false);clock:SetHideCountdownNumbers(true)
        clock:SetScript("OnCooldownDone",function()
            -- This callback only asks the client to confirm readiness again.
            if M.active and M.spellClockArmed then M.spellClockArmed=nil;M:Queue() end
        end)
        clock:Hide();self.spellClock=clock
    end
    if clock.SetCooldownFromDurationObject then
        self.spellClockArmed=nil
        clock:SetCooldownFromDurationObject(cd.timer,true);clock:Show()
        self.spellClockArmed=true
    end
end
function M:Refresh()
    if not self.active then return end
    local now=GetTime();local due
    for key,target in pairs(self.targets) do
        local state=self.states[key]
        if not state then state={};self.states[key]=state end
        local cooling,deadline
        if target.spellID then
            local cd=self.spellRead or R:ReadSpellCooldown(target.spellID)
            self:WatchSpell(cd)
            if cd then cooling,deadline=cd.cooling,cd.deadline end
        else
            local start,duration,enabled=self:ReadCooldown(target,now)
            if start~=nil and enabled then
                if start>0 and start+duration>now then
                    if duration>1.5 then cooling=true;deadline=start+duration
                    elseif state.cooling and state.deadline and state.deadline<=now then cooling=false end
                else cooling=false end
            end
        end
        if cooling==true then
            state.cooling=true;state.deadline=deadline or state.deadline
            self.alerts[key]=nil
        elseif cooling==false then
            if state.cooling then self:Notify(key,target) end
            state.cooling=false;state.deadline=nil
        end
        -- A short timer or unreadable status cannot announce a ready item.
        if state.cooling and state.deadline and state.deadline>now then
            due=math.min(due or state.deadline,state.deadline)
        end
    end
    self.spellRead=nil
    K:CancelAfter("cooldown-alerts-due")
    if due then K:After("cooldown-alerts-due",math.max(.05,due-now+.05),function() M:Refresh() end) end
    self:Render()
end
function M:Queue(sync)
    if not self.active then return end
    self.syncPending=self.syncPending or sync
    if self.queued then return end
    self.queued=true
    K:After("cooldown-alerts-refresh",.08,function()
        M.queued=false
        if not M.active then return end
        if M.syncPending then M:SyncItems();M.syncPending=false end
        M:Refresh()
    end)
end
function M:Color()
    local db=K.db.cooldownAlerts
    if db.colorMode=="WHITE" then return 1,1,1,1 end
    if db.colorMode=="CUSTOM" then
        local c=db.color
        return K.Clamp(c[1],0,1),K.Clamp(c[2],0,1),K.Clamp(c[3],0,1),K.Clamp(c[4] or 1,0,1)
    end
    return 1,.82,0,1
end
function M:Create()
    if self.frame then return end
    local frame=CreateFrame("Frame","KzzRaidToolboxCooldownAlerts",UIParent)
    frame:SetFrameStrata("HIGH");frame:EnableMouse(false);frame:Hide();self.frame=frame
    self.measure=frame:CreateFontString(nil,"ARTWORK","GameFontNormal");self.measure:Hide()
    self.drag=K.Movers:Create(frame,self,function() return K.db.cooldownAlerts end,
        L["冷却就绪提示"],"KzzRaidToolboxCooldownAlertsMover",function() return not InCombatLockdown() end)
end
local function alertRow(parent,rows,index)
    local row=rows[index]
    if row then return row end
    row=CreateFrame("Frame",nil,parent);row:EnableMouse(false)
    row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetTexCoord(.075,.925,.075,.925)
    row.icon:SetPoint("LEFT",row,"LEFT",0,0)
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
    row.label:SetJustifyH("LEFT");row.label:SetWordWrap(false)
    rows[index]=row
    return row
end
function M:Layout(entries)
    self:Create()
    local size=math.floor(K.Clamp(K.db.cooldownAlerts.fontSize,12,60)+.5)
    local path=text(GameFontNormal:GetFont()) or STANDARD_TEXT_FONT
    local iconSize=math.floor(size*1.3+.5)
    self.measure:SetFont(path,size,"OUTLINE")
    local model={items={},width=1,height=0,iconSize=iconSize,font=path,size=size,color={self:Color()}}
    for i,entry in ipairs(entries) do
        local caption=entry.text or (entry.name..L[" 已就绪"])
        local icon=entry.icon
        self.measure:SetText(caption)
        local nameWidth,nameHeight=K.Movers:PreviewTextSize(self.measure,caption,size)
        local y=model.height+(i>1 and 8 or 0)
        local width=(icon and iconSize+8 or 0)+nameWidth
        local height=math.max(icon and iconSize or 0,nameHeight)
        model.items[i]={text=caption,icon=icon,width=width,height=height,y=y}
        model.width=math.max(model.width,width)
        model.height=y+height
    end
    model.height=math.max(1,model.height)
    return model
end
local function paintRows(parent,rows,model)
    for i,item in ipairs(model.items) do
        local row=alertRow(parent,rows,i)
        row:SetSize(item.width,item.height)
        row:ClearAllPoints();row:SetPoint("TOP",parent,"TOP",0,-item.y)
        row.icon:SetShown(item.icon~=nil)
        row.label:ClearAllPoints()
        if item.icon then
            row.icon:SetTexture(item.icon);row.icon:SetSize(model.iconSize,model.iconSize)
            row.label:SetPoint("LEFT",row.icon,"RIGHT",8,0)
        else
            row.label:SetPoint("LEFT",row,"LEFT",0,0)
        end
        row.label:SetFont(model.font,model.size,"OUTLINE");row.label:SetTextColor(unpack(model.color))
        row.label:SetText(item.text)
        row:Show()
    end
    for i=#model.items+1,#rows do rows[i]:Hide() end
end
function M:Samples()
    local entries={}
    local selected=K.db.cooldownAlerts.selected
    for _,def in ipairs(self.definitions) do
        if selected[def.key] then
            local racial=def.racial and self.targets.racial
            entries[#entries+1]={name=racial and racial.name or def.name,
                icon=racial and racial.icon or def.icon or (def.racial and R.racials[1].icon)
                    or (def.slot and K.Movers:TrinketIcon(def.slot)) or 133440}
        end
    end
    return entries
end
function M:EditorModel()
    local entries=self:Samples()
    if #entries>0 then return self:Layout(entries) end
    local model=self:Layout({{text=L["未选择预览项目"]}})
    model.color={.65,.7,.76,1}
    return model
end
function M:DrawEditor(entry,bounds)
    entry.samples=entry.samples or {}
    paintRows(entry.content,entry.samples,entry.model)
    K.Movers:IncludePreviewRect(bounds,0,0,entry.model.width,entry.model.height)
end
function M:Render()
    self:Create()
    local db=K.db.cooldownAlerts;local now=GetTime();local entries={};local nextExpiry
    for _,def in ipairs(self.definitions) do
        local entry=self.alerts[def.key]
        if entry and entry.expires<=now then self.alerts[def.key]=nil;entry=nil end
        if entry then entries[#entries+1]=entry;nextExpiry=math.min(nextExpiry or entry.expires,entry.expires) end
    end
    K:CancelAfter("cooldown-alerts-expire")
    if nextExpiry then K:After("cooldown-alerts-expire",math.max(.05,nextExpiry-now),function() M:Render() end) end
    local unlocked=not db.locked and not InCombatLockdown()
    if #entries==0 and (unlocked or (self.previewUntil and self.previewUntil>now)) then
        entries=self:Samples()
    end
    local model=self:Layout(entries)
    self.frame:SetSize(model.width,model.height)
    paintRows(self.frame,self.rows,model)
    self.drag:Position();self.frame:SetShown(#entries>0);self.drag:Update(unlocked and #entries>0)
end
function M:Preview()
    if InCombatLockdown() then return end
    self.previewUntil=GetTime()+5;self:Render()
    K:After("cooldown-alerts-preview",5,function() M.previewUntil=nil;M:Render() end)
end
function M:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do K.db.cooldownAlerts[key]=K.defaults.cooldownAlerts[key] end
    self:Render()
end
function M:Listen(active)
    if not self.events then
        if not active then return end
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,slot)
            if event=="PLAYER_EQUIPMENT_CHANGED" then
                if not K.Plain(slot) or (slot~=13 and slot~=14) then return end
                -- Invalidate immediately so an old item's due timer cannot
                -- announce it in the debounce window after it is unequipped.
                M:SyncItems();M:Queue()
            elseif event=="BAG_UPDATE_DELAYED" or event=="SPELLS_CHANGED" or event=="PLAYER_LEVEL_UP" then
                M:SyncItems();M:Queue()
            elseif event=="SPELL_UPDATE_COOLDOWN" then
                local racial=M.targets.racial
                if racial then M.spellRead=R:ReadSpellCooldown(racial.spellID,true) end
                M:Queue()
            elseif event=="PLAYER_ENTERING_WORLD" then
                M.states={};M.alerts={};M.spellRead=nil;M:ClearSpellClock();M:SyncItems();M:Queue()
            elseif event=="GET_ITEM_INFO_RECEIVED" then M:Queue(true)
            elseif event=="PLAYER_REGEN_DISABLED" then
                M.previewUntil=nil;K:CancelAfter("cooldown-alerts-preview");M:Render();M:Queue()
            elseif event=="PLAYER_REGEN_ENABLED" then M:Render();M:Queue(true)
            else M:Queue() end
        end)
    end
    self.events:UnregisterAllEvents()
    if active then
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","BAG_UPDATE_DELAYED",
            "SPELL_UPDATE_COOLDOWN","BAG_UPDATE_COOLDOWN","GET_ITEM_INFO_RECEIVED",
            "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","SPELLS_CHANGED","PLAYER_LEVEL_UP"}) do self.events:RegisterEvent(event) end
    end
end
function M:Apply()
    local active=K.db.cooldownAlerts.enabled==true
    if not active then
        self.states={};self.targets={};self.alerts={};self.previewUntil=nil
        self.queued=false;self.syncPending=false;self.spellRead=nil;self:ClearSpellClock()
        for _,key in ipairs({"refresh","due","expire","preview"}) do K:CancelAfter("cooldown-alerts-"..key) end
    end
    self.active=active;self:Listen(active)
    if active then self:SyncItems();self:Refresh() else self:Render() end
end
K:RegisterModule("CooldownAlerts",nil,function() M:Apply() end)
