local addonName,K=...
local L,prep,stock=K.L,K.Preparation,K.PreparationAuctionator
local Shop={rows={}}
K.PreparationShop=Shop

-- Match Auctionator's targets: selected consumables and custom items, not class reagents.
function Shop:Items()
    local items,seen,counts={},{},{}
    for _,entry in ipairs(prep:Entries(false,true)) do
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
            if row.need and row.need>0 then wanted=math.min(quantity,row.need) end
            break
        end
    end
    if not wanted then status(L["请在拍卖行核对数量。"]);return end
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
        if f.SetSearchText then f:SetSearchText(row.text) end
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
        api.MultiSearchAdvanced(addonName,{{searchString=row.text,isExact=true,quantity=row.need>0 and row.need or nil}})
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
    stripe:SetColorTexture(unpack(accent));stripe:SetSize(3,36);stripe:SetPoint("TOPLEFT",0,-12)
    label(panel,17,14,12,246,accent):SetText(L["KZZ 采购清单"])
    self.spec=label(panel,12,14,35,246,{.70,.74,.80})
    local close=w.button(panel,"×",26,function() self:Close() end)
    close:SetHeight(26);close:SetPoint("TOPRIGHT",-10,-12)
    local filter=w.checkbox(panel,L["只看缺货"],function() return K.db.preparation.auctionMissing end,
        function(v) K.db.preparation.auctionMissing=v;self.scroll:SetVerticalScroll(0);self:Refresh() end,132,true)
    filter:SetPoint("TOPLEFT",14,-60);self.filter=filter
    self.summary=label(panel,13,174,63,120)
    self.summary:SetJustifyH("RIGHT")
    local scroll=w.scrollFrame(panel);self.scroll=scroll
    scroll:SetPoint("TOPLEFT",10,-90);scroll:SetPoint("BOTTOMRIGHT",-30,43)
    local child=CreateFrame("Frame",nil,scroll)
    child:SetSize(WIDTH-40,1);scroll:SetScrollChild(child);self.child=child
    self.empty=label(child,14,0,30,WIDTH-40,{.68,.76,.80});self.empty:SetJustifyH("CENTER")
    self.footer=label(panel,12,10,0,WIDTH-20,{.82,.84,.87})
    self.footer:ClearAllPoints();self.footer:SetPoint("BOTTOM",0,12);self.footer:SetJustifyH("CENTER")
    self.footer:SetWordWrap(true)
    status()
end

function Shop:Row(index)
    if self.rows[index] then return self.rows[index] end
    local w=K.UI.widgets
    local row=w.button(self.child,"",WIDTH-40,function(b) self:Select(b.item.id) end)
    row:SetHeight(39)
    row.icon=row:CreateTexture(nil,"ARTWORK")
    row.icon:SetSize(29,29);row.icon:SetPoint("LEFT",5,0);row.icon:SetTexCoord(.075,.925,.075,.925)
    row.label:ClearAllPoints()
    row.label:SetWidth(121);row.label:SetJustifyH("LEFT");row.label:SetWordWrap(false)
    row.receipt=label(row,11,41,21,135,{.41,.89,.72})
    row.count=label(row,12,164,13,55);row.count:SetJustifyH("RIGHT")
    row.buy=label(row,13,220,12,45);row.buy:SetJustifyH("CENTER")
    row.heading=label(self.child,13,1,0,WIDTH-44,accent)
    row:HookScript("OnEnter",function(b)
        local item=b.item
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:AddLine(item.text,unpack(accent,1,3))
        if item.need then
            GameTooltip:AddLine(L["背包 %d  ·  待领取 %d  ·  目标 %d"]:format(item.bag,item.mail,item.amount),1,1,1)
        end
        GameTooltip:Show()
    end)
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
    if not self.frame then self:Create(parent) end
    local f=self.frame
    if not f:IsShown() or self.position then
        self.position=nil
        local left=parent:GetLeft() or 0
        local right=UIParent:GetWidth()*UIParent:GetEffectiveScale()/parent:GetEffectiveScale()-(parent:GetRight() or 0)
        local onLeft=left>WIDTH+10 or left>right
        f:ClearAllPoints()
        f:SetSize(WIDTH,math.max(280,math.min(parent:GetHeight(),610)))
        f:SetPoint(onLeft and "TOPRIGHT" or "TOPLEFT",parent,onLeft and "TOPLEFT" or "TOPRIGHT",onLeft and -8 or 8,0)
    end
    f:Show()
    items=items or self:Items()
    self.spec:SetText(prep:Describe())
    self.filter.refresh()
    local y,n,missing,category=0,0,0,nil
    self.loading={}
    for _,item in ipairs(items) do
        if item.need and item.need>0 then missing=missing+1 end
        if not item.ready then self.loading[item.id]=true end
        local purchased=item.mail and item.mail>0
        if not K.db.preparation.auctionMissing or item.need~=0 or purchased then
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
            row.label:SetPoint("LEFT",41,purchased and 8 or 0)
            row.label:SetText(item.text)
            row.receipt:SetShown(purchased or false)
            if purchased then row.receipt:SetText(L["已买 %d · 待取信"]:format(item.mail)) end
            row.count:SetText((item.bag and item.bag+item.mail or "–").."/"..item.amount)
            row.buy:SetText(item.need and (item.need>0 and "+"..item.need or L["齐"]) or "…")
            if item.need==0 then row.buy:SetTextColor(.4,.86,.63)
            else row.buy:SetTextColor(unpack(accent)) end
            row.selected=self.selected==item.id;K.UI.widgets.paint(row);row:Show()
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
    self.open,self.selected,self.loading=nil,nil,nil
    K:CancelAfter("shop-refresh")
    self:Refresh()
end

K:RegisterModule("PreparationShop",function()
    K:On("AUCTION_HOUSE_SHOW",Shop,function()
        Shop.open,Shop.position=true,true
        prep.profileDirty=true;prep:ClearUnresolved()
        if Shop.scroll then Shop.scroll:SetVerticalScroll(0);status() end
        Shop:Queue()
    end)
    K:On("AUCTION_HOUSE_CLOSED",Shop,function() Shop:Close() end)
    K:On("PLAYER_REGEN_DISABLED",Shop,function() if Shop.open then Shop:Refresh() end end)
    K:On("PLAYER_REGEN_ENABLED",Shop,function() Shop:Queue() end)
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
        Shop:Queue()
    end)
    K:Subscribe("PREPARATION",Shop,function() Shop:Queue() end)
    K:Subscribe("SETTINGS",Shop,function() Shop:Queue() end)
end)
