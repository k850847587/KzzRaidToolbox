local addonName,K=...
local L = K.L
local A={promptHandles={},bought={}}
K.PreparationAuctionator=A
local createDialog="KZZ_RAID_AUCTIONATOR_CREATE"
local updateDialog="KZZ_RAID_AUCTIONATOR_UPDATE"
local reviewJob="preparation-auctionator"

local function integration()
    local auctionator=_G.Auctionator
    if type(auctionator)~="table" then return end
    local api=auctionator.API and auctionator.API.v1
    local manager=auctionator.Shopping and auctionator.Shopping.ListManager
    local isBound=auctionator.Utilities and auctionator.Utilities.IsBound
    if api and type(api.ConvertToSearchString)=="function" and manager
        and type(manager.GetIndexForName)=="function" and type(manager.GetByName)=="function"
        and type(manager.Create)=="function" and type(manager.Delete)=="function" and type(isBound)=="function" then
        return api,manager,isBound
    end
end

local function listName(preparation,profile,manager)
    local talent=preparation:TalentName(profile)
    if not talent then return end
    local matches=0
    for _,trees in pairs(K.PreparationRules.treeNames) do
        for _,name in ipairs(trees) do
            if name==talent then matches=matches+1 end
        end
    end
    local rules=K.PreparationRules
    local legacy=rules.legacyLabels[talent] or talent
    if matches>1 then
        local class=rules:ClassName(profile.class)
        talent=class..(K.locale=="enUS" and " " or "")..talent
        legacy=(rules.legacyLabels[class] or class)..legacy
    end
    local key=profile.class..":"..profile.tree..(profile.bear and ":bear" or "")
    local saved=K.db.preparation.auctionListNames
    local current=L["KZZ团本药剂清单-"]..talent
    local previous=type(saved)=="table" and saved[key]
    local candidates={current}
    if type(previous)=="string" and previous~=current then table.insert(candidates,1,previous) end
    if K.locale~="zhCN" then candidates[#candidates+1]="KZZ团本药剂清单-"..legacy end
    for _,candidate in ipairs(candidates) do
        local ok,index=pcall(manager.GetIndexForName,manager,candidate)
        if ok and index then return candidate,key end
    end
    return current,key
end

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
    local _,_,isBound=integration()
    return readItem(id,isBound)
end

local function requestable(id)
    local exists=C_Item and C_Item.DoesItemExistByID
    if not exists then return true end
    local ok,result=pcall(exists,id)
    return not ok or not K.Plain(result) or result~=false
end

local function readList(manager,name)
    return pcall(function()
        if not manager:GetIndexForName(name) then return end
        local items=manager:GetByName(name):GetAllItems()
        assert(type(items)=="table")
        return items
    end)
end

local function sameItems(first,second)
    if not first or not second then return first==second end
    if #first~=#second then return false end
    local counts={}
    for _,item in ipairs(first) do counts[item]=(counts[item] or 0)+1 end
    for _,item in ipairs(second) do
        if not counts[item] or counts[item]==0 then return false end
        counts[item]=counts[item]-1
    end
    return true
end

function A:Eligible()
    return K:CanConfigure() and K.db.preparation.enabled and K.Number(UnitLevel("player"),0)>=60
end

function A:Available()
    return self.open and self:Eligible()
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
    local bought=0
    if entry.ids then
        for _,id in ipairs(entry.ids) do bought=bought+self:Unclaimed(id,counts[id]) end
    else
        bought=self:Unclaimed(entry.id,stock)
    end
    return math.max(0,entry.amount-math.floor(stock)-bought),math.floor(stock),bought
end

function A:Terms(isBound)
    local quantities,waiting,counts={},{},{}
    local stockUnavailable=false
    for _,entry in ipairs(K.Preparation:Entries(false,true)) do
        local remaining=self:Remaining(entry,counts)
        if remaining~=0 then
            local item,bound=readItem(entry.id,isBound)
            if item and not bound then
                if remaining then
                    quantities[item]=math.max(quantities[item] or 0,remaining)
                else
                    stockUnavailable=true
                end
            elseif not item and requestable(entry.id) then
                waiting[entry.id]=true
            end
        end
    end
    self.waiting=waiting
    if next(waiting) then
        local request=C_Item and C_Item.RequestLoadItemDataByID
        if request then
            for id in pairs(waiting) do
                if not self.requested[id] then
                    self.requested[id]=true
                    pcall(request,id)
                end
            end
        end
        return
    end
    if stockUnavailable then return end

    local terms={}
    for item,quantity in pairs(quantities) do
        terms[#terms+1]={searchString=item,isExact=true,quantity=quantity}
    end
    table.sort(terms,function(a,b) return a.searchString<b.searchString end)
    return terms
end

function A:Plan()
    if not self:Available() then return end
    local api,manager,isBound=integration()
    if not api then return end
    local module=K.Preparation
    local profile,role=module:Context()
    if not role then return end
    local name,key=listName(module,profile,manager)
    if not name then return end
    local terms=self:Terms(isBound)
    if not terms then return end
    local items={}
    for _,term in ipairs(terms) do
        local ok,search=pcall(api.ConvertToSearchString,addonName,term)
        if not ok or not K.Plain(search) or type(search)~="string" or search=="" then return end
        items[#items+1]=search
    end
    local ok,before=readList(manager,name)
    if not ok then return end
    if before then K.db.preparation.auctionListNames[key]=name end
    return {manager=manager,name=name,key=key,items=items,before=before}
end

function A:HidePrompt()
    self.prompt=nil
    StaticPopup_Hide(createDialog)
    StaticPopup_Hide(updateDialog)
end

function A:StockChanged(id)
    K:Signal("PREPARATION_STOCK",id)
    self.stockDirty=true
    self:Queue()
end

function A:Review()
    if not self.open or self.checked and not self.stockDirty then return end
    local plan=self:Plan()
    if not plan then return end
    local inventoryOnly,previous=self.checked,self.reviewed
    self.checked,self.stockDirty,self.reviewed=true,false,plan
    if inventoryOnly and (not plan.before or previous and previous.name==plan.name
        and sameItems(previous.items,plan.items)) then return end
    if self.prompt then self:HidePrompt() end
    if (not plan.before and #plan.items==0) or sameItems(plan.items,plan.before) then return end
    local dialog=plan.before and updateDialog or createDialog
    self.prompt=plan
    if not StaticPopup_Show(dialog,plan.name,tostring(#plan.items),plan) then self.prompt=nil end
end

local function auctionFrame()
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() then return AuctionHouseFrame end
    if AuctionFrame and AuctionFrame:IsShown() then return AuctionFrame end
end

function A:RecordPurchase(id,quantity)
    id,quantity=K.Number(id,0),K.Number(quantity,0)
    if id<=0 or quantity<=0 or not self:Eligible() then return end
    local counts={}
    for _,entry in ipairs(K.Preparation:Entries(false,true)) do
        local matches=entry.id==id
        if entry.ids and not matches then
            for _,variant in ipairs(entry.ids) do
                if variant==id then matches=true;break end
            end
        end
        if matches then
            -- Auction purchases count until their mail is collected into the bags.
            local stock=K.Preparation:StockCount({id=id},counts)
            local amount=self:Unclaimed(id,stock)+quantity
            local previous=self.bought[id]
            self.bought[id]={amount=amount,stock=stock or previous and previous.stock,at=GetServerTime()}
            self:StockChanged(id)
            return
        end
    end
end

function A:Queue()
    if self.open then K:After(reviewJob,.2,function() self:Review() end) end
end

local function replaceItems(manager,name,items)
    local list=manager:GetByName(name)
    list:ClearItems()
    list:AppendItems(items)
end

function A:Accept(reviewed)
    if self.prompt~=reviewed then return end
    self.prompt=nil
    local plan=self:Plan()
    -- Recheck both sides before changing the named list.
    if not plan or plan.name~=reviewed.name or plan.manager~=reviewed.manager
        or not sameItems(plan.items,reviewed.items) or not sameItems(plan.before,reviewed.before) then
        self.checked=false
        self:Queue()
        return
    end
    local manager,name=plan.manager,plan.name
    pcall(function()
        if not plan.before then manager:Create(name) end
        replaceItems(manager,name,plan.items)
    end)
    local read,actual=readList(manager,name)
    if read and sameItems(actual,plan.items) then
        K.db.preparation.auctionListNames[plan.key]=name
        K:Print((plan.before and L["已更新"] or L["已新增"])..L[" Auctionator 购物清单「"]..name..L["」。"])
        return
    end
    if read and not sameItems(actual,plan.before) then
        if plan.before then pcall(replaceItems,manager,name,plan.before)
        elseif actual then pcall(manager.Delete,manager,name) end
    end
    K:Print(L["Auctionator 购物清单同步失败，请重新打开拍卖行再试。"])
end

local function centerPrompt(frame)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",auctionFrame() or UIParent,"CENTER",0,0)
end

local function stopPromptDrag(handle)
    if not handle.dragging then return end
    local frame=handle:GetParent()
    frame:StopMovingOrSizing()
    frame:SetUserPlaced(handle.userPlaced)
    handle.dragging=false
end

local function showPrompt(frame)
    centerPrompt(frame)
    local handle=A.promptHandles[frame]
    if not handle then
        handle=CreateFrame("Frame",nil,frame)
        A.promptHandles[frame]=handle
        handle:SetPoint("TOPLEFT",frame,"TOPLEFT",6,-6)
        handle:SetPoint("BOTTOMRIGHT",frame,"RIGHT",-6,0)
        handle:EnableMouse(true)
        handle:RegisterForDrag("LeftButton")
        handle:SetScript("OnDragStart",function(owner)
            if A.open then frame:StartMoving();owner.dragging=true end
        end)
        handle:SetScript("OnDragStop",stopPromptDrag)
    end
    handle.movable=frame:IsMovable()
    handle.clamped=frame:IsClampedToScreen()
    handle.userPlaced=frame:IsUserPlaced()
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    handle:Show()
end

local function hidePrompt(frame)
    local handle=A.promptHandles[frame]
    if not handle then return end
    stopPromptDrag(handle)
    handle:Hide()
    frame:SetMovable(handle.movable)
    frame:SetClampedToScreen(handle.clamped)
end

local function popup(text,button)
    return {text=text,button1=button,button2=L["稍后"],timeout=0,hideOnEscape=true,
        AnchorDialogFrame=centerPrompt,OnShow=showPrompt,OnHide=hidePrompt,
        OnAccept=function(_,data) A:Accept(data) end,
        OnCancel=function(_,data) if A.prompt==data then A.prompt=nil end end}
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
    end)
    K:On("MAIL_CLOSED",A,function()
        K:After("preparation-mail-close",.5,function() updateBags();A.collecting=nil end)
    end)
    K:On("COMMODITY_PURCHASED",A,function(_,id,quantity) A:RecordPurchase(id,quantity) end)
    K:On("ITEM_PURCHASED",A,function(_,id) A:RecordPurchase(id,1) end)
    K:On("BAG_UPDATE_DELAYED",A,function()
        updateBags()
        if A.open then A:StockChanged() end
    end)
    if type(StaticPopupDialogs)~="table" or not StaticPopup_Show or not StaticPopup_Hide then return end
    StaticPopupDialogs[createDialog]=popup(L["Auctionator 还没有「%s」。\n按当前缺口新增 %s 项备货？"],L["新增"])
    StaticPopupDialogs[updateDialog]=popup(L["Auctionator 的「%s」备货缺口有变化。\n更新为当前的 %s 项？"],L["更新"])
    K:On("AUCTION_HOUSE_SHOW",A,function()
        A:HidePrompt()
        A.open=true
        A.checked,A.stockDirty,A.reviewed=false,false,nil
        A.waiting=nil
        A.requested={}
        A:Queue()
    end)
    K:On("AUCTION_HOUSE_CLOSED",A,function()
        A.open=false
        A.waiting=nil
        K:CancelAfter(reviewJob)
        A:HidePrompt()
    end)
    local function itemLoaded(_,id,success)
        if K.Plain(id) and K.Plain(success) and success==true and A.waiting and A.waiting[id] then A:Queue() end
    end
    K:On("GET_ITEM_INFO_RECEIVED",A,itemLoaded)
    K:On("ITEM_DATA_LOAD_RESULT",A,itemLoaded)
    K:On("ADDON_LOADED",A,function(_,name) if name=="Auctionator" then A:Queue() end end)
    K:On("PLAYER_REGEN_ENABLED",A,function() A:Queue() end)
end)
