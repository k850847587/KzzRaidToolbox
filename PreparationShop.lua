local addonName,K=...
local L,prep,stock=K.L,K.Preparation,K.PreparationAuctionator
local Shop={rows={}}
K.PreparationShop=Shop

-- Shop for selected consumables and custom items, not class reagents.
function Shop:Items()
    local items,seen,counts={},{},{}
    for _,entry in ipairs(prep:Entries(false,true,self.preview)) do
        local row=seen[entry.id]
        if not row then
            local name,bound=stock:AuctionItem(entry.id)
            if not bound then
                local item=prep:Item(entry)
                local need,bag,mail=stock:Remaining(entry,counts)
                row={id=entry.id,kind=entry.kind or L["自定义清单"],text=name or item.name or ("#"..entry.id),
                    icon=item.icon,ready=item.ready,amount=entry.amount,need=need,bag=bag,mail=mail}
                items[#items+1]=row
                seen[entry.id]=row
            end
        elseif entry.amount>row.amount then
            row.amount=entry.amount
            row.need,row.bag,row.mail=stock:Remaining(entry,counts)
        end
        if entry.reward and row then
            local reward=prep:Item(entry.reward)
            row.materialName=entry.name
            row.searchName=row.searchName or row.text
            row.text,row.icon=reward.name or entry.reward.name,reward.icon
            row.rewardID=entry.reward.id
            row.ready=row.ready and reward.ready
            row.bag=counts[row.rewardID] or 0
            row.material=counts[row.id] or 0
        end
    end
    return items
end

local function auction()
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() then return AuctionHouseFrame end
    if AuctionFrame and AuctionFrame:IsShown() then return AuctionFrame end
end
local function visible()
    return Shop.open and K.db.preparation.auctionPanel and stock:Eligible() and auction()
end
local function status(text)
    Shop.footer:SetText(text or L["点击查价并填数量，核价后手动购买。"])
end
local function cancelSearch()
    Shop.pending,Shop.waiting=nil,nil
    K:CancelAfter("shop-fill")
    K:CancelAfter("shop-timeout")
end

-- The native list rebuilds its selection as search results arrive. Apply once
-- after that event, and only to the row the player actually requested.
local function fillQuantity()
    local task=Shop.pending
    if not task or not visible() then cancelSearch();return end
    local f=AuctionHouseFrame and AuctionHouseFrame.CommoditiesBuyFrame
    local current=f and f:IsVisible() and f.GetItemID and f:GetItemID()
    if not K.Plain(current) or current~=task.id then cancelSearch();status();return end
    local quantity=C_AuctionHouse.GetCommoditySearchResultsQuantity(task.id)
    if not K.Plain(quantity) or type(quantity)~="number" then cancelSearch();status(L["请在拍卖行核对数量。"]);return end
    if quantity<=0 then
        cancelSearch();status(L["暂无在售商品"]);return
    end
    cancelSearch()
    -- Bags may have changed while this search was in flight.
    local wanted
    for _,row in ipairs(Shop:Items()) do
        if row.id==task.id then
            if row.need and row.need>0 then wanted=stock:PurchaseQuantity(row.id,row.need,quantity) end
            break
        end
    end
    if not wanted or wanted==0 then status(L["请在拍卖行核对数量。"]);return end
    local display=f.BuyDisplay
    -- A price refresh should never overwrite a quantity already edited by the player.
    local previous=display:GetQuantitySelected()
    if not K.Plain(previous) or previous and previous>1 then status(L["请在拍卖行核对数量。"]);return end
    local events=AuctionHouseFrameMixin and AuctionHouseFrameMixin.Event
    local event=events and events.CommoditiesQuantitySelectionChanged
    if event and AuctionHouseFrame.TriggerEvent then
        AuctionHouseFrame:TriggerEvent(event,wanted)
    else
        display:SetQuantitySelected(wanted)
    end
    local filled=display:GetQuantitySelected()
    if not K.Plain(filled) or filled~=wanted then status(L["请在拍卖行核对数量。"]);return end
    status(wanted<task.need and L["在售不足，已填 %d 件。"]:format(wanted) or L["已填 %d 件，请核价后购买。"]:format(wanted))
end

local function results(_,id)
    local task=Shop.pending
    if task and K.Plain(id) and task.id==id then K:After("shop-fill",0,fillQuantity) end
end

local function search(row)
    local f,ah=AuctionHouseFrame,C_AuctionHouse
    local key=ah and ah.MakeItemKey and ah.MakeItemKey(row.id)
    local info=key and ah.GetItemKeyInfo and ah.GetItemKeyInfo(key)
    if f and f:IsShown() and f.SelectBrowseResult and info and K.Plain(info.isCommodity) and type(info.isCommodity)=="boolean" then
        if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
            Shop.waiting=row.id
            status(L["正在查询…"])
            K:After("shop-timeout",6,function()
                if Shop.waiting==row.id then cancelSearch();status(L["拍卖行正忙，请稍后再点。"]) end
            end)
            return
        end
        local buy=f.CommoditiesBuyFrame
        local display=buy and buy.BuyDisplay
        local target=info.isCommodity and buy or f.ItemBuyFrame
        local alreadyOpen=target and target:IsVisible()
        if not alreadyOpen and f.BuyTab and f.BuyTab.Click then f.BuyTab:Click() end
        if f.SetSearchText then f:SetSearchText(row.searchName or row.text) end
        if info.isCommodity and row.need>0 and display and buy.GetItemID and display.SetQuantitySelected and display.GetQuantitySelected
            and ah.GetCommoditySearchResultsQuantity then
            Shop.pending=row
            status(L["正在查询…"])
            K:After("shop-timeout",10,function()
                if Shop.pending==row then cancelSearch();status(L["请在拍卖行核对数量。"]) end
            end)
        elseif info.isCommodity and row.need>0 then
            status(L["请在拍卖行核对数量。"])
        else
            status(row.need==0 and L["已备齐，仅查询价格。"] or L["按件出售，请选择拍卖条目。"])
        end
        f:SelectBrowseResult({itemKey=key,minPrice=0,totalQuantity=0})
        -- Switching between two items on the same page skips the native OnShow query.
        local context=AuctionHouseSearchContext
        if alreadyOpen and context and f.RefreshSearchResults then
            f:RefreshSearchResults(info.isCommodity and context.BuyCommodities or context.BuyItems,key)
        end
        return
    end
    local api=Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.MultiSearchAdvanced then
        api.MultiSearchAdvanced(addonName,{{searchString=row.searchName or row.text,isExact=true,quantity=row.need>0 and row.need or nil}})
        status(L["已在 Auctionator 中搜索，请核对数量。"])
    else
        status(L["物品信息暂不可用，请稍后再点。"])
    end
end

function Shop:Select(id)
    if not visible() then return end
    cancelSearch()
    local items=self:Items()
    for _,item in ipairs(items) do
        if item.id==id then
            if not item.need then status(L["物品信息暂不可用，请稍后再点。"]);return end
            self.selected=id
            self:Refresh(items)
            local ok=pcall(search,item)
            if not ok then cancelSearch();status(L["查询失败，请重新点击。"]) end
            return
        end
    end
    self:Refresh()
end

-- Each talent slot has its own combat config. Never infer an inactive
-- feral build from the active spellbook, equipment, or shapeshift form.
local function groupTree(configID)
    local api=C_Traits
    local config=api.GetConfigInfo(configID)
    local tree=config and config.treeIDs and config.treeIDs[1]
    local groups=tree and api.GetGroupDisplayInfoByTreeID(tree)
    if not groups or #groups~=3 then return end
    local ordered={groups[1],groups[2],groups[3]}
    table.sort(ordered,function(a,b) return a.orderIndex<b.orderIndex end)
    local ids={ordered[1].groupID,ordered[2].groupID,ordered[3].groupID}
    local currencies=api.GetGroupCurrencyInfo(configID,ids)
    if not currencies then return end
    local points={}
    for _,group in ipairs(currencies) do
        local data=group.currencyInfos and group.currencyInfos[1]
        if data then points[group.traitNodeGroupID]=K.Number(data.spent) end
    end
    local best,highest,tied=nil,0,false
    for i,id in ipairs(ids) do
        local spent=points[id] or 0
        if spent>highest then highest,best,tied=spent,i,false
        elseif spent==highest then tied=true end
    end
    if not tied then return best end
end

local function readBuild(class,slot)
    local config=C_SpecializationInfo.GetCombatConfigIDForSpecGroup(slot)
    if not config or config<=0 then return end
    local tree=groupTree(config)
    if not tree then return end
    local key,name=K.TalentIdentity:Identify(class,tree,config,true)
    if not key then return end
    local mode=K:ModeForTree(class,tree)
    return {class=class,tree=tree,specKey=key,specName=name,bear=key=="DRUID:bear",autoMode=mode,mode=mode}
end

function Shop:ReadBuilds()
    local active=prep:Context()
    local spec=C_SpecializationInfo
    local current=spec and spec.GetActiveSpecGroup and K.Number(spec.GetActiveSpecGroup())
    if current~=1 and current~=2 then current=nil end
    local other=current and 3-current
    local alt
    if other and active and active.class and K:CanConfigure() then
        local ok,result=pcall(readBuild,active.class,other)
        if ok then alt=result end
    end
    local currentName=prep:TalentName(active) or L["天赋待识别"]
    self.choices={{value=0,label=(current==2 and L["副天赋"] or current==1 and L["主天赋"] or L["当前天赋"]).." · "..currentName}}
    if alt then
        self.choices[2]={value=other,label=(other==1 and L["主天赋"] or L["副天赋"]).." · "..alt.specName}
    end
    self.alt=alt
    self.activeLabel=L["当前天赋"].." · "..currentName
    self.preview=self.slot==other and alt or nil
    if not self.preview then self.slot=nil end
end

function Shop:ChooseBuild(slot)
    if not visible() or not K:CanConfigure() then return end
    cancelSearch()
    self.slot,self.selected=slot~=0 and slot or nil,nil
    self:ReadBuilds()
    self.scroll:SetVerticalScroll(0)
    status()
    self:Refresh()
end

local WIDTH=308
local accent=K.theme.accent
local function label(frame,size,x,y,width,color)
    local text=K.UI.widgets.font(frame,size,color)
    text:SetPoint("TOPLEFT",x,-y)
    text:SetWidth(width);text:SetWordWrap(false)
    return text
end

function Shop:Create(parent)
    local w=K.UI.widgets
    local panel=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    self.frame=panel
    panel:EnableMouse(true);panel:SetClampedToScreen(true)
    panel:SetMovable(true);panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart",function(f) if K:CanConfigure() then f:StartMoving() end end)
    panel:SetScript("OnDragStop",function(f) f:StopMovingOrSizing() end)
    w.panel(panel)
    local stripe=panel:CreateTexture(nil,"ARTWORK")
    stripe:SetColorTexture(unpack(accent));stripe:SetSize(3,21);stripe:SetPoint("TOPLEFT",0,-14)
    label(panel,16,12,16,169,accent):SetText(L["KZZ副本药剂采购清单"])
    local close=w.button(panel,"×",26,function() self:Close() end)
    close:SetHeight(26);close:SetPoint("TOPRIGHT",-10,-12)
    local filter=w.checkbox(panel,L["只看缺货"],function() return K.db.preparation.auctionMissing end,
        function(v) K.db.preparation.auctionMissing=v;self.scroll:SetVerticalScroll(0);self:Refresh() end,80,true)
    filter:SetPoint("TOPLEFT",14,-52);self.filter=filter
    self.build=w.dropdown(panel,function() return self.choices end,function()
        return self.slot or 0,self.preview and self.choices[2].label or self.activeLabel
    end,function(slot) self:ChooseBuild(slot) end,178,addonName.."ShopBuild",true)
    self.build:SetPoint("TOPRIGHT",-12,-47)
    self.summary=label(panel,12,180,19,85)
    self.summary:SetJustifyH("RIGHT")
    local scroll=w.scrollFrame(panel);self.scroll=scroll
    scroll:SetPoint("TOPLEFT",10,-85);scroll:SetPoint("BOTTOMRIGHT",-30,43)
    local child=CreateFrame("Frame",nil,scroll)
    child:SetSize(WIDTH-40,1);scroll:SetScrollChild(child);self.child=child
    self.empty=label(child,14,0,30,WIDTH-40,{.68,.76,.80});self.empty:SetJustifyH("CENTER")
    self.footer=label(panel,12,10,0,WIDTH-20,{.82,.84,.87})
    self.footer:ClearAllPoints();self.footer:SetPoint("BOTTOM",0,12);self.footer:SetJustifyH("CENTER")
    self.footer:SetWordWrap(true)
    status()
end

local function showStock(b)
    local item=b.item
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    GameTooltip:AddLine(item.text,unpack(accent,1,3))
    if item.need then
        GameTooltip:AddLine(L["背包 %d  ·  待领取 %d  ·  目标 %d"]:format(item.bag,item.mail,item.amount),1,1,1)
    end
    if item.material and item.need then
        GameTooltip:AddLine(L["%s 背包 %d  ·  待领取 %d"]:format(item.searchName,item.material,item.mail),1,.82,.35)
    end
    GameTooltip:Show()
end

function Shop:Row(index)
    if self.rows[index] then return self.rows[index] end
    local w=K.UI.widgets
    local row=w.button(self.child,"",WIDTH-40,function(b) self:Select(b.item.id) end)
    row:SetHeight(39)
    row.icon=row:CreateTexture(nil,"ARTWORK")
    row.icon:SetSize(29,29);row.icon:SetPoint("LEFT",5,0);row.icon:SetTexCoord(.075,.925,.075,.925)
    row.count=w.font(row,14)
    row.count:SetPoint("RIGHT",-10,0);row.count:SetJustifyH("RIGHT");row.count:SetWordWrap(false)
    row.label:ClearAllPoints();row.label:SetPoint("LEFT",41,0);row.label:SetPoint("RIGHT",row.count,"LEFT",-6,0)
    row.label:SetJustifyH("LEFT");row.label:SetWordWrap(false)
    row.heading=label(self.child,13,1,0,WIDTH-44,accent)
    row:HookScript("OnEnter",showStock)
    row:HookScript("OnLeave",function() GameTooltip:Hide() end)
    self.rows[index]=row
    return row
end

function Shop:Refresh(items)
    local parent=visible()
    if not parent then
        if self.frame then self.frame:Hide();status() end
        cancelSearch()
        return
    end
    if not self.choices then self:ReadBuilds() end
    if not self.frame then self:Create(parent) end
    local f=self.frame
    local scale=K.Clamp(K.db.preparation.auctionRowHeight or 39,26,60)/39
    if not f:IsShown() or self.position or self.scale~=scale then
        self.scale=scale
        self.build.popup:Hide()
        f:SetScale(scale)
        -- The dropdown popup is parented to UIParent rather than to the panel.
        self.build.popup:SetScale(f:GetEffectiveScale()/UIParent:GetEffectiveScale())
        self.position=nil
        local left=parent:GetLeft() or 0
        local right=UIParent:GetWidth()*UIParent:GetEffectiveScale()/parent:GetEffectiveScale()-(parent:GetRight() or 0)
        local onLeft=left>(WIDTH+10)*scale or left>right
        f:ClearAllPoints()
        local height=math.max(280,math.min(parent:GetHeight(),610))
        local available=UIParent:GetHeight()*UIParent:GetEffectiveScale()/f:GetEffectiveScale()
        f:SetSize(WIDTH,math.min(height,available-12))
        f:SetPoint(onLeft and "TOPRIGHT" or "TOPLEFT",parent,onLeft and "TOPLEFT" or "TOPRIGHT",onLeft and -8 or 8,0)
    end
    f:Show()
    items=items or self:Items()
    self.build.refresh()
    K.UI.widgets.enabled(self.build,self.alt~=nil)
    self.filter.refresh()
    local y,n,missing,category=0,0,0,nil
    self.loading={}
    for _,item in ipairs(items) do
        if item.need and item.need>0 then missing=missing+1 end
        if not item.ready then
            self.loading[item.id]=true
            if item.rewardID then self.loading[item.rewardID]=true end
        end
        local purchased=item.mail and item.mail>0
        local awaitingExchange=item.material and item.need and item.material>0 and item.bag<item.amount
        if not K.db.preparation.auctionMissing or item.need~=0 or purchased or awaitingExchange then
            n=n+1
            local row=self:Row(n)
            row.item=item
            row.heading:SetShown(category~=item.kind)
            if category~=item.kind then
                category=item.kind
                row.heading:ClearAllPoints();row.heading:SetPoint("TOPLEFT",1,-y-6)
                row.heading:SetText(category);y=y+26
            end
            row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-y);y=y+42
            row.icon:SetTexture(item.icon)
            row.label:SetText(item.material and (item.text.." ("..item.materialName..")") or item.text)
            local extra=(item.material or 0)+(item.mail or 0)
            local pending=extra>0 and "(+"..extra..")" or ""
            row.count:SetText((item.bag or "–")..pending.."/"..item.amount)
            if item.need==0 then row.count:SetTextColor(.4,.86,.63)
            else row.count:SetTextColor(unpack(accent)) end
            row.selected=self.selected==item.id;K.UI.widgets.paint(row);row:Show()
            if GameTooltip and GameTooltip:IsOwned(row) then showStock(row) end
        end
    end
    for i=n+1,#self.rows do self.rows[i].heading:Hide();self.rows[i]:Hide() end
    self.summary:SetText(L["缺 %d / %d 项"]:format(missing,#items))
    self.empty:SetShown(n==0)
    self.empty:SetText(#items>0 and L["清单已备齐"] or L["请先在药剂清单中勾选物品"])
    self.child:SetHeight(math.max(y,65))
    self.scroll:SetVerticalScroll(math.min(self.scroll:GetVerticalScroll(),math.max(0,y-self.scroll:GetHeight())))
end

function Shop:Queue()
    if self.open then K:After("shop-refresh",.1,function() self:Refresh() end) end
end
function Shop:Close()
    self.open,self.selected,self.loading=false,nil,nil
    K:CancelAfter("shop-builds")
    self.slot,self.preview,self.choices,self.alt=nil,nil,nil,nil
    K:CancelAfter("shop-refresh")
    if self.toggle then self.toggle.selected=false;K.UI.widgets.paint(self.toggle) end
    self:Refresh()
end

-- Keep the native title, price scan and the guide's scan/cooldown button
-- clear. Check visible peers too, since other addons may load after AH_SHOW.
local function placeToggle(button,owner)
    local width=owner:GetWidth()
    local size=button:GetWidth()
    local center=width/2
    local want=center+56
    local left,top=owner:GetLeft(),owner:GetTop()
    if not left or not top then return end
    local zones={}
    local function reserve(f)
        if f==button or f==Shop.frame or f:IsForbidden() or not f:IsShown() then return end
        local w,h=f:GetWidth(),f:GetHeight()
        if w<=0 or h<=0 or w>width*.55 or h>74 then return end
        local scale=f:GetEffectiveScale()/owner:GetEffectiveScale()
        local x,y=f:GetLeft(),f:GetTop()
        if not x or not y then return end
        x,y=x*scale-left,y*scale-top
        if y<=45 and y>=-30 then zones[#zones+1]={x-6,x+w*scale+6,y-h*scale,y} end
    end
    for _,child in ipairs({owner:GetChildren()}) do pcall(reserve,child) end
    local function free(x,y)
        for _,zone in ipairs(zones) do
            if x<zone[2] and x+size>zone[1] and y-22<zone[4] and y>zone[3] then return false end
        end
        return true
    end
    local function position(x,y)
        if button.anchorX==x and button.anchorY==y then return end
        button:ClearAllPoints();button:SetPoint("TOPLEFT",owner,"TOPLEFT",x,y)
        button.anchorX,button.anchorY=x,y
    end
    -- The guide anchors its scanner 36 px from the top right. Reserve its
    -- whole lane even before the asynchronous scan button has been created.
    for x=want,width-178-size,4 do if free(x,-3) then position(x,-3);return end end
    for x=center-size-62,220,-4 do if free(x,-3) then position(x,-3);return end end
    local ceiling=UIParent:GetHeight()*UIParent:GetEffectiveScale()/owner:GetEffectiveScale()-top
    if ceiling>=29 then
        for dx=0,center-size,8 do
            if free(want-dx,27) then position(want-dx,27);return end
        end
    end
    position(width+8,-4)
end

function Shop:UpdateToggle()
    local parent=self.atAuction and K.db.preparation.auctionPanel and stock:Eligible() and auction()
    if not parent then
        if self.toggle then self.toggle:Hide() end
        if self.open then
            if not K:CanConfigure() then self:Refresh() else self:Close() end
        end
        return
    end
    if not self.toggle then
        local b=K.UI.widgets.button(parent,L["副本药剂采购清单"],136,function()
            if self.open then self:Close() else self:Open() end
        end)
        b:SetHeight(22);b.label:SetFont(GameFontNormal:GetFont(),13,"")
        b:SetFrameLevel(parent:GetFrameLevel()+8)
        self.toggle=b
    end
    placeToggle(self.toggle,parent)
    self.toggle:Show()
    -- nil means first display this visit. Respect a manual close on delayed layout updates.
    if self.open==nil then self:Open();return end
    self.toggle.selected=self.open==true
    K.UI.widgets.paint(self.toggle)
end

function Shop:Open()
    if not auction() or not stock:Eligible() then return end
    self.open,self.position=true,true
    self.toggle.selected=true;K.UI.widgets.paint(self.toggle)
    prep.profileDirty=true;prep:ClearUnresolved()
    self:ReadBuilds()
    if self.scroll then self.scroll:SetVerticalScroll(0);status() end
    self:Refresh()
end

local function talentsChanged()
    if not Shop.open then return end
    K:After("shop-builds",.25,function()
        if not Shop.open or not visible() then return end
        cancelSearch();prep.profileDirty=true
        Shop:ReadBuilds();Shop:Refresh()
    end)
end

K:RegisterModule("PreparationShop",function()
    K:On("AUCTION_HOUSE_SHOW",Shop,function()
        Shop.atAuction=true
        Shop:UpdateToggle()
        -- The guide may create its scanner a few frames after the AH opens.
        K:After("shop-toggle",.5,function() Shop:UpdateToggle() end)
    end)
    K:On("AUCTION_HOUSE_CLOSED",Shop,function()
        Shop.atAuction=nil;K:CancelAfter("shop-toggle")
        Shop:Close();Shop.open=nil
        Shop:UpdateToggle()
    end)
    K:On("PLAYER_REGEN_DISABLED",Shop,function() if Shop.atAuction then Shop:UpdateToggle() end end)
    K:On("PLAYER_REGEN_ENABLED",Shop,function()
        if not Shop.atAuction then return end
        Shop:UpdateToggle()
        if Shop.open then talentsChanged() end
    end)
    for _,event in ipairs({"PLAYER_TALENT_UPDATE","ACTIVE_TALENT_GROUP_CHANGED","ACTIVE_COMBAT_CONFIG_CHANGED",
        "PLAYER_SPECIALIZATION_CHANGED","TRAIT_CONFIG_UPDATED"}) do K:On(event,Shop,talentsChanged) end
    K:On("GET_ITEM_INFO_RECEIVED",Shop,function(_,id,ok)
        if Shop.loading and K.Plain(id) and Shop.loading[id] and K.Plain(ok) and ok then
            prep.info[id]=nil;Shop:Queue()
        end
    end)
    K:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY",Shop,function()
        if Shop.waiting then Shop:Select(Shop.waiting) end
    end)
    K:On("COMMODITY_SEARCH_RESULTS_RECEIVED",Shop,results)
    K:On("COMMODITY_SEARCH_RESULTS_UPDATED",Shop,results)
    K:Subscribe("PREPARATION_STOCK",Shop,function(id)
        if id and (Shop.waiting==id or Shop.pending and Shop.pending.id==id) then cancelSearch();status() end
        if id and Shop.open then Shop:Refresh() else Shop:Queue() end
    end)
    K:Subscribe("PREPARATION",Shop,function() Shop:Queue() end)
    K:Subscribe("SETTINGS",Shop,function() Shop:UpdateToggle();Shop:Queue() end)
end)
