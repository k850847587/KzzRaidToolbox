local _,K=...
local L = K.L
local M={rows={},info={},tracked={},profileDirty=true}
K.Preparation=M
local HEADER_INSET, HEADER_ICON_GAP = 12, 10
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g,h,i,j=pcall(fn,...);if ok then return a,b,c,d,e,f,g,h,i,j end
end
local function number(v)
    if K.Plain(v) and type(v)=="number" and v==v and v>=0 and v~=math.huge then return v end
end
function M:Context()
    if InCombatLockdown() then return self.profile,self.role end
    if self.profileDirty or not self.profile then
        K.CharacterStats:Refresh(true)
        local p=K.CharacterStats:GetProfile()
        self.profile={class=K.Plain(p.class) and p.class or nil,className=K.Text(p.className,L["未知职业"]),
            tree=number(p.tree),mode=K.Plain(p.mode) and p.mode or nil,autoMode=K.Plain(p.autoMode) and p.autoMode or nil}
        local specKey,specName=K.TalentIdentity:ForProfile(p)
        self.profile.bear=specKey=="DRUID:bear"
        self.profile.specName=specName
        self.profileDirty=false
        self.drugDefs=nil
        self.needsReagents=K.Reagents:NeedsReagents()
    end
    self.role=K.PreparationRules:Role(self.profile)
    return self.profile,self.role
end
function M:TalentName(profile)
    if not profile then return end
    if profile.specName then return profile.specName end
    local trees=K.PreparationRules.treeNames[profile.class]
    return trees and trees[profile.tree]
end
function M:Describe()
    local profile,role=self:Context()
    if not profile then return L["当前角色待识别"] end
    local names={physical=L["物理"],caster=L["法系"],heal=L["治疗"]}
    return profile.className.." · "..(self:TalentName(profile) or names[role] or L["天赋待识别"])
end
function K:EngineeringRank()
    local info=call(C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID,202)
    if K.Plain(info) and type(info)=="table" and (not canaccesstable or canaccesstable(info))
        and K.Plain(info.isHeader) and not info.isHeader then
        local rank=number(info.rank)
        if rank and rank>0 then return rank end
    end
    local first,second=call(GetProfessions)
    for _,index in pairs({first,second}) do
        if number(index) then
            local _,_,rank,_,_,_,skillLine=call(GetProfessionInfo,index)
            if number(skillLine)==202 then return number(rank) or 0 end
        end
    end
    return 0
end
local function buildDrugs(profile,role)
    local level=number(call(UnitLevel,"player")) or 0
    local weapons,C={},K.ConsumableRules
    if C then
        for _,slot in ipairs(C.weaponSlots) do
            local weapon=C:WeaponItem(slot)
            if weapon then weapons[#weapons+1]=weapon end
        end
    end
    return K.PreparationRules:DrugDefs(profile,role,level,weapons,K:EngineeringRank()>0)
end
function M:DrugDefs()
    local profile,role=self:Context()
    if not profile or not profile.class or not role then return {} end
    if not self.drugDefs and not InCombatLockdown() then
        self.drugDefs=buildDrugs(profile,role)
    end
    return self.drugDefs or {}
end
function M:GeneralDefs(profile)
    return K.PreparationRules:GeneralDefs(number(call(UnitLevel,"player")) or 0,profile)
end
local capitals={
    ["奥格瑞玛"]=true,["幽暗城"]=true,["雷霆崖"]=true,["暴风城"]=true,["铁炉堡"]=true,["达纳苏斯"]=true,
    ["奧格瑪"]=true,["暴風城"]=true,["鐵爐堡"]=true,["達納蘇斯"]=true,
    ["Orgrimmar"]=true,["Undercity"]=true,["Thunder Bluff"]=true,["Stormwind City"]=true,
    ["Stormwind"]=true,["Ironforge"]=true,["Darnassus"]=true,
}
function M:Scope()
    if not self.active or InCombatLockdown() then return false end
    local level=number(call(UnitLevel,"player"))
    if not level or level<60 then return false end
    local zone=call(GetRealZoneText)
    if not K.Plain(zone) then return false end
    if type(zone)~="string" or zone=="" then zone=call(GetZoneText) end
    return K.Plain(zone) and type(zone)=="string" and capitals[zone]==true
end
function M:Item(def)
    local data=self.info[def.id]
    if data then return data end
    if InCombatLockdown() then return {name=def.name,icon=134400,ready=false} end
    local name,_,_,_,_,_,_,_,_,icon=call(C_Item and C_Item.GetItemInfo or GetItemInfo,def.id)
    local ready=K.Plain(name) and type(name)=="string" and name~=""
    if not ready then name=def.name end
    if not K.Plain(icon) or (type(icon)~="number" and type(icon)~="string") then
        icon=call(C_Item and C_Item.GetItemIconByID or GetItemIcon,def.id)
    end
    if not K.Plain(icon) or (type(icon)~="number" and type(icon)~="string") then icon=134400 end
    data={name=name,icon=icon,ready=ready};self.info[def.id]=data;return data
end
local function stock(id,counts)
    if counts[id]==nil then
        counts[id]=number(call(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false)) or false
    end
    return counts[id] or nil
end
function M:StockCount(def,counts)
    if not def.ids then return stock(def.id,counts) end
    local total=0
    for _,id in ipairs(def.ids) do
        local count=stock(id,counts)
        if count==nil then return end
        total=total+count
    end
    return total
end
-- The auction panel buys exchange materials. The regular checklist counts finished items.
local exchanges={
    [12451]={material=12431,name=L["寒水魂晶"],quest=4802,option="autoWinterfall"},
    [12460]={material=12436,name=L["霜槌魂精"],quest=4806,option="autoFrostmaul"},
}
local byQuest={}
for _,exchange in pairs(exchanges) do byQuest[exchange.quest]=exchange end

function M:Entries(preview,auctionTargets,shoppingProfile)
    local profile,role
    if auctionTargets and shoppingProfile then
        profile=shoppingProfile;role=K.PreparationRules:Role(profile)
    else profile,role=self:Context() end
    local entries={}
    local R=K.PreparationRules
    if not auctionTargets then self.tracked={} end
    local counts={}
    local function section(title)
        if not auctionTargets then entries[#entries+1]={type="section",text=title} end
    end
    local function note(value)
        if not auctionTargets then entries[#entries+1]={type="note",text=value} end
    end
    local function add(def,setting,index,heading)
        local amount=math.floor(K.Clamp(setting.amount,0,99999))
        if not setting.enabled or amount<=0 then return false end
        if auctionTargets then
            local entry={id=def.id,ids=def.ids,amount=amount,kind=def.kind,name=def.name}
            local exchange=exchanges[def.id]
            if exchange then
                entry.reward=def
                entry.id,entry.ids,entry.name=exchange.material,{def.id,exchange.material},exchange.name
            end
            entries[#entries+1]=entry
            return true
        end
        local item=self:Item(def);self.tracked[def.id]=true
        local count
        if preview then count=index%2==0 and amount or math.floor(amount/2)
        else count=self:StockCount(def,counts) end
        if heading then section(heading) end
        entries[#entries+1]={type="item",id=def.id,text=item.name,icon=item.icon,count=count and math.floor(count),amount=amount}
        return true
    end
    section(L["职业材料"])
    local class=profile and profile.class
    local shown,waived=0,false
    if not auctionTargets and class and K.db.preparation.showMaterials then
        for _,def in ipairs(R:MaterialDefs(class)) do
            if def.vendor and self.needsReagents==false and not preview then waived=true
            elseif add(def,R:Setting("materials",class,def),shown+1) then shown=shown+1 end
        end
    end
    if waived then note(L["材料节约已生效"]) end
    if shown==0 and not waived then note(class and L["无已选职业材料"] or L["职业待识别"]) end
    shown=0
    local generalKey=R:GeneralKey(profile)
    for _,def in ipairs(self:GeneralDefs(profile)) do
        if add(def,R:Setting("general",generalKey,def),shown+1,shown==0 and def.kind) then shown=shown+1 end
    end
    local category
    shown=0
    if role and class then
        local potionKey=R:PotionKey(profile,role)
        local defs=shoppingProfile and buildDrugs(profile,role) or self:DrugDefs()
        for _,def in ipairs(defs) do
            local heading=category~=def.kind and def.kind
            if add(def,R:Setting("potions",potionKey,def),shown+1,heading) then
                category=def.kind;shown=shown+1
            end
        end
    end
    if shown==0 then
        section(L["药剂"])
        note(role and L["请在药剂选项中勾选"] or L["天赋待识别"])
    end
    if K.db.preparation.showCustom then
        shown=0
        for _,def in ipairs(R:CustomDefs(profile)) do
            if add(def,def.setting,shown+1,shown==0 and L["自定义清单"]) then shown=shown+1 end
        end
    end
    return entries
end
function M:Create()
    if self.frame then return end
    local f=CreateFrame("Frame","KzzRaidToolboxPreparation",UIParent)
    f:SetFrameStrata("LOW");f:EnableMouse(false);f:Hide();self.frame=f
    local bg=CreateFrame("Frame",nil,f,"BackdropTemplate")
    bg:SetFrameLevel(f:GetFrameLevel());bg:EnableMouse(false)
    bg:SetPoint("TOPLEFT",f,"TOPLEFT",-10,10);bg:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",10,-10)
    bg:SetBackdrop({bgFile=K.media.solid,edgeFile=K.media.solid,edgeSize=1})
    self.background=bg
    local header=CreateFrame("Button",nil,f)
    header:SetPoint("TOPLEFT",f)
    header:SetPoint("TOPRIGHT",f)
    local icon = CreateFrame("Frame", nil, header, "BackdropTemplate")
    icon:EnableMouse(false)
    icon:SetPoint("LEFT", header, "LEFT", HEADER_INSET, 0)
    icon:SetBackdrop({edgeFile=K.media.solid, edgeSize=1})
    icon:SetBackdropBorderColor(unpack(K.theme.accent))
    header.icon = icon

    header.plusHorizontal = icon:CreateTexture(nil, "OVERLAY")
    header.plusHorizontal:SetPoint("CENTER", icon, "CENTER")
    header.plusHorizontal:SetColorTexture(unpack(K.theme.accent))
    header.plusVertical = icon:CreateTexture(nil, "OVERLAY")
    header.plusVertical:SetPoint("CENTER", icon, "CENTER")
    header.plusVertical:SetColorTexture(unpack(K.theme.accent))

    header.label=header:CreateFontString(nil,"OVERLAY","GameFontNormal")
    header.label:SetPoint("LEFT", icon, "RIGHT", HEADER_ICON_GAP, 0)
    header:SetHighlightTexture(K.media.solid,"ADD")
    header:GetHighlightTexture():SetVertexColor(.24,.12,.15,.35)
    header:SetScript("OnClick",function()
        if InCombatLockdown() then return end
        local db=K.db.preparation
        db.collapsed=not db.collapsed
        M:Refresh()
    end)
    self.header=header
    self.measure=f:CreateFontString(nil,"ARTWORK");self.measure:Hide()
    self.drag=K.Movers:Create(f,self,function() return K.db.preparation end,
        L["副本材料药剂清单"],"KzzRaidToolboxPreparationMover",function() return not InCombatLockdown() end)
end
function M:Row(index)
    local row=self.rows[index];if row then return row end
    row=CreateFrame("Frame",nil,self.frame);row:EnableMouse(false)
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontNormal");row.label:SetJustifyH("LEFT");row.label:SetWordWrap(false)
    row.count=row:CreateFontString(nil,"OVERLAY","GameFontNormal");row.count:SetJustifyH("LEFT")
    row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetTexCoord(.3,.7,.3,.7)
    self.rows[index]=row;return row
end
function M:Hide()
    if self.drag then self.drag:Update(false) end
    if self.frame then self.frame:Hide() end
end
function M:Layout(entries,collapsed)
    self:Create()
    local db=K.db.preparation
    local path=GameFontNormal:GetFont()
    local function measure(text,size)
        self.measure:SetFont(path,size,"OUTLINE");self.measure:SetText(text)
        return self.measure:GetStringWidth()
    end
    local size=K.Clamp(db.fontSize+3,13,30)
    local text=L["材料清单"]
    local iconWidth=math.floor(size*.6+.5)
    local iconHeight=math.floor(size*.9+.5)
    local nameWidth=measure(text,size)
    local width,height=iconWidth+HEADER_ICON_GAP+nameWidth,size+10
    local model
    if collapsed then
        model={kind="text",items={},width=0,height=0}
    else
        local screenWidth=K.Movers:ScreenSize()
        model=K.PreparationRules:Layout(entries,db,measure,screenWidth-20)
    end
    for _,item in ipairs(model.items) do item.y=item.y+height end
    table.insert(model.items,1,{text=text,size=size,color=K.theme.accent,x=HEADER_INSET,y=0,width=width,
        nameWidth=nameWidth,height=height,iconWidth=iconWidth,iconHeight=iconHeight})
    model.width=math.max(model.width,width+2*HEADER_INSET)
    model.height=model.height+height
    return model
end
function M:Render(entries,collapsed)
    local model=self:Layout(entries,collapsed)
    local title=model.items[1]
    local header=self.header
    header:SetHeight(title.height)
    header.icon:SetSize(title.iconWidth, title.iconHeight)
    local markSize = title.iconWidth - 4
    header.plusHorizontal:SetSize(markSize, 1)
    header.plusVertical:SetSize(1, markSize)
    header.plusHorizontal:SetShown(collapsed == true)
    header.plusVertical:SetShown(collapsed == true)
    header.label:SetFont(GameFontNormal:GetFont(),title.size,"OUTLINE")
    header.label:SetText(title.text)
    header.label:SetTextColor(unpack(title.color))
    local db=K.db.preparation;local path=GameFontNormal:GetFont()
    for i=2,#model.items do
        local item=model.items[i]
        local row=self:Row(i-1)
        row.label:SetFont(path,item.size,"OUTLINE");row.label:SetText(item.text)
        row.label:SetTextColor(unpack(item.color))
        row.label:ClearAllPoints();row.label:SetPoint("TOPLEFT",row,"TOPLEFT",item.indent+(item.icon and item.size+7 or 0),0)
        local hasIcon=item.icon~=nil
        row.icon:SetShown(hasIcon);row.count:SetShown(item.count~=nil)
        if hasIcon then
            row.icon:ClearAllPoints();row.icon:SetPoint("TOPLEFT",row,"TOPLEFT",item.indent,0)
            row.icon:SetSize(item.size+2,item.size+2);row.icon:SetTexture(item.icon)
        end
        if item.count then
            row.count:SetFont(path,item.size,"OUTLINE");row.count:SetText(item.count)
            row.count:ClearAllPoints();row.count:SetPoint("TOPLEFT",row.label,"TOPRIGHT",item.countGap,0)
            row.count:SetTextColor(unpack(item.countColor))
        end
        row:ClearAllPoints();row:SetPoint("TOPLEFT",self.frame,"TOPLEFT",item.columnX,-item.y)
        row:SetSize(model.columnWidth,item.height);row:Show()
    end
    for i=#model.items,#self.rows do self.rows[i]:Hide() end
    self.background:SetBackdropColor(0,0,0,K.Clamp(db.backgroundOpacity,0,100)/100)
    self.background:SetBackdropBorderColor(.06,.06,.06,.5)
    self.background:SetShown(db.showBackground and db.locked)
    self.frame:SetSize(model.width,model.height);self.drag:Position();self.frame:Show();self.drag:Update(not db.locked)
end
function M:ClearUnresolved()
    for id,data in pairs(self.info) do if not data.ready then self.info[id]=nil end end
end
function M:WatchCustom(shown)
    self.customOpen=shown==true
    if self.customOpen then self:ClearUnresolved() else self.uiTracked={} end
    if not self.active and not self.customOpen and not self.drugsOpen then
        K:CancelAfter("preparation-refresh");self.queued=false
    end
    self:Listen()
end
function M:WatchDrugs(shown)
    if shown and not self.drugsOpen then
        self.profileDirty=true;self.drugDefs=nil;self:ClearUnresolved()
    end
    self.drugsOpen=shown
    if not self.active and not shown and not self.customOpen then
        K:CancelAfter("preparation-refresh");self.queued=false
    end
    self:Listen()
end
function M:Queue()
    if (not self.active and not self.customOpen and not self.drugsOpen) or InCombatLockdown() or self.queued then return end
    self.queued=true
    K:After("preparation-refresh",.2,function() M.queued=false;M:Refresh() end)
end
function M:Refresh()
    if InCombatLockdown() then self:Hide();return end
    local inScope=self:Scope()
    if inScope and not self.inDisplayScope then self.drugDefs=nil;self:ClearUnresolved() end
    self.inDisplayScope=inScope
    local db=K.db.preparation
    local preview=self.preview or not db.locked
    if preview or inScope then
        self:Render(db.collapsed and {} or self:Entries(preview),db.collapsed)
    else self:Hide() end
    self:Listen()
    K:Signal("PREPARATION")
end
function M:StopPreview()
    self.preview=false;K:CancelAfter("preparation-preview")
end
function M:Preview()
    if InCombatLockdown() then return end
    self.preview=true;self.drugDefs=nil;self:Refresh()
    K:After("preparation-preview",12,function() M.preview=false;M:Refresh() end)
end
function M:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do K.db.preparation[key]=K.defaults.preparation[key] end
    self:Refresh()
end
local talents={PLAYER_TALENT_UPDATE=true,PLAYER_SPECIALIZATION_CHANGED=true,ACTIVE_TALENT_GROUP_CHANGED=true,
    ACTIVE_COMBAT_CONFIG_CHANGED=true,TRAIT_CONFIG_UPDATED=true,CHARACTER_POINTS_CHANGED=true,SPELLS_CHANGED=true}
function M:Event(event,itemID,success)
    if event=="PLAYER_SPECIALIZATION_CHANGED" and (not K.Plain(itemID) or itemID~="player") then return end
    if event=="PLAYER_REGEN_DISABLED" then
        self:StopPreview();K:CancelAfter("preparation-refresh");self.queued=false;self.profileDirty=true
        self:Hide();self:Listen();return
    end
    if event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD" then self.profileDirty=true end
    if event=="PLAYER_REGEN_ENABLED" and not self.active then self:Refresh();return end
    if talents[event] then self.profileDirty=true end
    if event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_LEVEL_UP" or event=="SKILL_LINES_CHANGED" then
        self.drugDefs=nil
    end
    if event=="GET_ITEM_INFO_RECEIVED" then
        if not K.Plain(itemID) or type(itemID)~="number"
            or not (self.tracked[itemID] or (self.uiTracked and self.uiTracked[itemID]))
            or not K.Plain(success) or success~=true then return end
        self.info[itemID]=nil
    end
    if talents[event] and not self.drugsOpen and not self:Scope() and not self.preview and K.db.preparation.locked then
        if K.UI and K.UI.frame and K.UI.frame:IsShown() and K.UI.current=="preparation" then self:Queue() end
        return
    end
    self:Queue()
end
function M:Listen()
    local settingsOpen=self.customOpen or self.drugsOpen
    if not self.events then
        if not self.active and not self.preview and not settingsOpen and K.db.preparation.locked then return end
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,...) M:Event(event,...) end)
    end
    self.events:UnregisterAllEvents()
    if self.active or self.preview or settingsOpen or not K.db.preparation.locked then
        self.events:RegisterEvent("PLAYER_REGEN_DISABLED");self.events:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
    if InCombatLockdown() then return end
    local inScope=self:Scope()
    local showingItems=inScope and not K.db.preparation.collapsed
    if settingsOpen or showingItems then self.events:RegisterEvent("GET_ITEM_INFO_RECEIVED") end
    if self.active then
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","ZONE_CHANGED","ZONE_CHANGED_INDOORS"}) do self.events:RegisterEvent(event) end
    end
    if self.active or self.drugsOpen then
        self.events:RegisterEvent("PLAYER_LEVEL_UP")
        for event in pairs(talents) do pcall(self.events.RegisterEvent,self.events,event) end
    end
    if self.active or self.drugsOpen then
        self.events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        self.events:RegisterEvent("SKILL_LINES_CHANGED")
    end
    if showingItems then self.events:RegisterEvent("BAG_UPDATE_DELAYED") end
end
function M:Apply()
    local active=K.db.preparation.enabled==true
    if active and not self.active then self.profileDirty=true;self.drugDefs=nil end
    self.active=active
    if not self.active then self:StopPreview();K:CancelAfter("preparation-refresh");self.queued=false end
    if InCombatLockdown() then self:Hide();self:Listen() else self:Refresh() end
end
local function exchangeEko(event)
    local db=K.db.preparation
    if not M.active or not (db.autoWinterfall or db.autoFrostmaul) or InCombatLockdown() or IsShiftKeyDown() then return end
    local counts={}
    local function eligible(id)
        local exchange=byQuest[number(id)]
        return exchange and db[exchange.option] and (stock(exchange.material,counts) or 0)>0
    end
    if event=="GOSSIP_SHOW" then
        local api=C_GossipInfo
        if not api then return end
        for _,q in ipairs(call(api.GetActiveQuests) or {}) do
            if eligible(q.questID) and q.isComplete then
                call(api.SelectActiveQuest,q.questID)
                return
            end
        end
        for _,q in ipairs(call(api.GetAvailableQuests) or {}) do
            if eligible(q.questID) then
                call(api.SelectAvailableQuest,q.questID)
                return
            end
        end
    elseif event=="QUEST_GREETING" then
        for i=1,number(call(GetNumActiveQuests)) or 0 do
            if eligible(call(GetActiveQuestID,i)) and select(2,call(GetActiveTitle,i)) then
                call(SelectActiveQuest,i)
                return
            end
        end
        for i=1,number(call(GetNumAvailableQuests)) or 0 do
            local _,_,_,_,id=call(GetAvailableQuestInfo,i)
            if eligible(id) then call(SelectAvailableQuest,i);return end
        end
    elseif eligible(call(GetQuestID)) then
        if event=="QUEST_DETAIL" then
            call(AcceptQuest)
        elseif event=="QUEST_PROGRESS" and call(IsQuestCompletable) then
            call(CompleteQuest)
        elseif event=="QUEST_COMPLETE" then
            local choices=number(call(GetNumQuestChoices))
            if choices==0 or choices==1 then call(GetQuestReward,choices) end
        end
    end
end
K:RegisterModule("Preparation",function()
    for _,event in ipairs({"GOSSIP_SHOW","QUEST_GREETING","QUEST_DETAIL","QUEST_PROGRESS","QUEST_COMPLETE"}) do
        K:On(event,M,exchangeEko)
    end
end,function() M:Apply() end)
