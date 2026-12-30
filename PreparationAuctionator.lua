local _,K=...
local A={bought={}}
K.PreparationAuctionator=A

local function readItem(id,isBound)
    local getInfo=C_Item and C_Item.GetItemInfo or GetItemInfo
    if not getInfo then return end
    local ok,name,bound=pcall(function()
        local info={getInfo(id)}
        if K.Plain(info[1]) and type(info[1])=="string" and info[1]~=""
            and K.Plain(info[14]) and type(info[14])=="number" then
            if isBound then return info[1],isBound(info) end
            local bindType=info[14]
            return info[1],bindType~=0 and bindType~=2 and bindType~=3
        end
    end)
    if ok and K.Plain(bound) then return name,bound==true end
end

function A:AuctionItem(id)
    local isBound=Auctionator and Auctionator.Utilities and Auctionator.Utilities.IsBound
    return readItem(id,isBound)
end

function A:Eligible()
    return K:CanConfigure() and K.db.preparation.enabled and K.Number(UnitLevel("player"),0)>=60
end

function A:Unclaimed(id,stock)
    local receipt=self.bought[id]
    if not receipt then return 0 end
    if stock then
        if self.collecting and receipt.stock and stock>receipt.stock then
            receipt.amount=math.max(0,receipt.amount-(stock-receipt.stock))
        end
        receipt.stock=stock
        if receipt.amount==0 then self.bought[id]=nil end
    end
    return receipt.amount
end

function A:Remaining(entry,counts)
    local stock=K.Preparation:StockCount(entry,counts)
    if stock==nil then return end
    -- Each E'ko turn-in needs three crystals. Use loose crystals toward the next batch.
    if entry.reward then
        local finished=counts[entry.reward.id]
        local crystals=counts[entry.id]
        local pending=self:Unclaimed(entry.id,crystals)
        local batches=math.ceil((entry.amount-finished)/3)
        return math.max(0,batches*3-crystals-pending),math.floor(stock),pending
    end
    local bought=0
    if entry.ids then
        for _,id in ipairs(entry.ids) do bought=bought+self:Unclaimed(id,counts[id]) end
    else
        bought=self:Unclaimed(entry.id,stock)
    end
    local need=math.max(0,entry.amount-math.floor(stock)-bought)
    return need,math.floor(stock),bought
end

-- One transaction may produce a success, an item event and a system
-- message, sometimes split across stacks. Count the largest reported total.
local recent={}
local function unmatched(id,amount,source)
    local now=GetTime()
    local batch=recent[id]
    if not batch or now-batch.time>5 then
        batch={total=0,time=now}
        recent[id]=batch
    end
    batch[source]=(batch[source] or 0)+amount
    batch.time=now
    local added=math.max(0,batch[source]-batch.total)
    batch.total=batch.total+added
    return added
end

local function matches(entry,id,name)
    if id then
        if entry.id==id then return id end
        if entry.reward then return end
        for _,variant in ipairs(entry.ids or {}) do if variant==id then return id end end
    end
    if name and (entry.name==name or K.Preparation:Item(entry).name==name) then
        return entry.id
    end
end

function A:RecordPurchase(id,quantity,name,source)
    id,quantity=K.Number(id,0),K.Number(quantity,0)
    if (id<=0 and not name) or quantity<=0 or not self:Eligible() then return end
    local shop=K.PreparationShop
    for _,entry in ipairs(K.Preparation:Entries(false,true,shop and shop.preview)) do
        local item=matches(entry,id>0 and id or nil,name)
        if item then
            local added=unmatched(item,quantity,source or (name and "chat" or "event"))
            if added==0 then return end
            local stock=K.Preparation:StockCount({id=item},{})
            local amount=self:Unclaimed(item,stock)+added
            local previous=self.bought[item]
            self.bought[item]={amount=amount,stock=stock or previous and previous.stock,at=GetServerTime()}
            K:Signal("PREPARATION_STOCK",item)
            return
        end
    end
end

-- Confirm captures the actual item and final quantity, including edits made
-- on the buy page. Never use the shopping target or a price quote as a sale.
local commodity,bid
local function remember(item,quantity)
    item,quantity=K.Number(item,0),K.Number(quantity,0)
    if item>0 and quantity>0 then
        return {id=item,quantity=quantity,time=GetTime()}
    end
end

local function completed(order)
    if order and GetTime()-order.time<30 then
        A:RecordPurchase(order.id,order.quantity,nil,"confirmed")
    end
end

local function trackConfirmations()
    local api=C_AuctionHouse
    if not api or not hooksecurefunc then return end
    if type(api.ConfirmCommoditiesPurchase)=="function" then
        hooksecurefunc(api,"ConfirmCommoditiesPurchase",function(itemID,quantity)
            commodity=remember(itemID,quantity)
        end)
        K:On("COMMODITY_PURCHASE_SUCCEEDED",A,function()
            local order=commodity
            commodity=nil
            completed(order)
        end)
        K:On("COMMODITY_PURCHASE_FAILED",A,function() commodity=nil end)
    end
    if type(api.PlaceBid)=="function" and type(api.GetAuctionInfoByID)=="function" then
        hooksecurefunc(api,"PlaceBid",function(auctionID)
            bid=nil
            auctionID=K.Number(auctionID,0)
            if auctionID<=0 then return end
            local ok,info=pcall(api.GetAuctionInfoByID,auctionID)
            if not ok or not K.Plain(info) or not info or not K.Plain(info.itemKey) or not info.itemKey then return end
            bid=remember(info.itemKey.itemID,info.quantity or 1)
            if bid then bid.auctionID=auctionID end
        end)
        K:On("AUCTION_HOUSE_PURCHASE_COMPLETED",A,function(_,auctionID)
            if not bid or bid.auctionID~=K.Number(auctionID,0) then return end
            local order=bid
            bid=nil
            completed(order)
        end)
    end
    K:On("AUCTION_HOUSE_SHOW",A,function() commodity,bid=nil,nil end)
end

local function auctionWon(_,message)
    if not K.Plain(message) or type(message)~="string" then return end
    if not (message:find("赢得了",1,true) or message:find("贏得了",1,true)
        or message:find("You won an auction for",1,true)) then return end
    local id=message:match("|Hitem:(%d+)")
    local text=message:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H.-|h(.-)|h","%1")
    text=text:gsub("（","("):gsub("）",")"):gsub("。",""):gsub("%.$","")
    text=text:match("^%s*(.-)%s*$")
    local count=text:match("%s*%((%d+)%)%s*$")
    if count then text=text:gsub("%s*%(%d+%)%s*$","") end
    local name=text:match("^你赢得了对(.-)的竞标$") or text:match("^你贏得了對(.-)的競標$")
        or text:match("^你赢得了对(.-)的拍卖$") or text:match("^你贏得了對(.-)的拍賣$")
        or text:match("^You won an auction for (.-)$")
    if not name then return end
    name=name:match("^%s*(.-)%s*$")
    name=name:match("^%[(.+)%]$") or name
    A:RecordPurchase(id,count or 1,name)
end

-- Recover missed purchases from buyer invoices only. A mailbox can refresh
-- repeatedly or show a partial page, so never add the same attachment twice.
local function reconcileMail()
    if not A.collecting or not A:Eligible() or not GetInboxInvoiceInfo or not GetInboxItem or not GetInboxNumItems then return end
    local totals={}
    for index=1,K.Number(GetInboxNumItems(),0) do
        local kind=GetInboxInvoiceInfo(index)
        if K.Plain(kind) and kind=="buyer" then
            for slot=1,ATTACHMENTS_MAX_RECEIVE or 16 do
                local _,id,_,quantity=GetInboxItem(index,slot)
                id,quantity=K.Number(id,0),K.Number(quantity,0)
                if id>0 and quantity>0 then totals[id]=(totals[id] or 0)+quantity end
            end
        end
    end
    if not next(totals) then return end
    local seen={}
    for _,entry in ipairs(K.Preparation:Entries(false,true)) do
        for _,id in ipairs(entry.ids or {entry.id}) do
            if totals[id] and not seen[id] then
                seen[id]=true
                local stock=K.Preparation:StockCount({id=id},{})
                if stock and totals[id]>A:Unclaimed(id,stock) then
                    A.bought[id]={amount=totals[id],stock=stock,at=GetServerTime()}
                end
            end
        end
    end
end

K:RegisterModule("PreparationAuctionator",function()
    if type(KzzRaidToolboxPendingPurchases)~="table" then KzzRaidToolboxPendingPurchases={} end
    A.bought=KzzRaidToolboxPendingPurchases
    local cutoff=GetServerTime()-30*86400
    for id,receipt in pairs(A.bought) do
        if type(receipt)~="table" or K.Number(receipt.at,0)<cutoff or K.Number(receipt.amount,0)<=0 then
            A.bought[id]=nil
        end
    end
    local function updateBags()
        if not K:CanConfigure() then return end
        local counts={}
        for id in pairs(A.bought) do
            A:Unclaimed(id,K.Preparation:StockCount({id=id},counts))
        end
    end
    -- Only a bag gain at the mailbox consumes a purchase receipt. Other
    -- sources (trade, crafting, vendors) merely update the baseline.
    K:On("MAIL_SHOW",A,function()
        K:CancelAfter("preparation-mail-close")
        updateBags();A.collecting=true
        reconcileMail()
    end)
    K:On("MAIL_INBOX_UPDATE",A,function()
        if A.collecting then K:After("preparation-inbox",.15,reconcileMail) end
    end)
    K:On("MAIL_CLOSED",A,function()
        K:CancelAfter("preparation-inbox")
        K:After("preparation-mail-close",.5,function() updateBags();A.collecting=nil end)
    end)
    trackConfirmations()
    K:On("CHAT_MSG_SYSTEM",A,auctionWon)
    K:On("COMMODITY_PURCHASED",A,function(_,id,quantity) A:RecordPurchase(id,quantity) end)
    K:On("ITEM_PURCHASED",A,function(_,id,quantity) A:RecordPurchase(id,K.Number(quantity,1)) end)
    K:On("BAG_UPDATE_DELAYED",A,function()
        updateBags()
        if K.PreparationShop.open then K:Signal("PREPARATION_STOCK") end
    end)
end)
