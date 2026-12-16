local addonName,K=...
local L = K.L
local M={}
K.Reagents=M
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e,f,g,h,i=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i end
end
local function number(v)
    if K.Plain(v) and type(v)=="number" and v==v and v>=0 and v~=math.huge then return v end
end
local function integer(v)
    v=number(v);return v and v==math.floor(v) and v or nil
end
local function boolean(v) if K.Plain(v) and type(v)=="boolean" then return v end end
function M:NeedsReagents()
    if InCombatLockdown() then return nil end
    -- Query the actually known passive, not whether its unpurchased node or
    -- tooltip exists. IsSpellKnown also covers learned spells hidden from the book.
    local known=call(C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown,1225503)
    known=boolean(known)
    if known==nil then return nil,L["无法确认材料节约是否生效，已跳过本次补货。"] end
    return not known
end
local function itemID(index)
    local id=integer(call(GetMerchantItemID,index))
    if id and id>0 then return id end
    local link=call(GetMerchantItemLink,index)
    if K.Plain(link) and type(link)=="string" then return tonumber(link:match("item:(%d+)")) end
end
local function owned(id)
    return integer(call(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false,false,false))
end
local function info(index)
    local data=call(C_MerchantFrame and C_MerchantFrame.GetItemInfo,index)
    local price,pack,stock,buyable,usable,extended,name
    if K.Plain(data) and type(data)=="table" then
        if not K.Plain(data.currencyID) or data.currencyID~=nil then return end
        price,pack,stock=data.price,data.stackCount,data.numAvailable
        buyable,usable,extended,name=data.isPurchasable,data.isUsable,data.hasExtendedCost,data.name
    else
        local texture
        name,texture,price,pack,stock,buyable,usable,extended=call(GetMerchantItemInfo,index)
        if usable==nil then usable=buyable end
    end
    price,pack=integer(price),integer(pack)
    if not K.Plain(stock) or (stock~=-1 and not integer(stock)) then return end
    if not price or not pack or pack<1 or boolean(buyable)~=true or boolean(usable)~=true
        or boolean(extended)~=false then return end
    if not K.Plain(name) or type(name)~="string" then name=nil end
    return {price=price,pack=pack,stock=stock,name=name}
end
function M:Watch()
    if not K.db.reagents.enabled and not self.events then return end
    if not self.events then
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,...) M:Event(event,...) end)
    end
    self.events:UnregisterAllEvents()
    if not K.db.reagents.enabled then return end
    self.events:RegisterEvent("MERCHANT_SHOW");self.events:RegisterEvent("MERCHANT_CLOSED")
    if self.active then
        for _,event in ipairs({"MERCHANT_UPDATE","BAG_UPDATE_DELAYED","PLAYER_MONEY","PLAYER_REGEN_DISABLED",
            "UI_ERROR_MESSAGE","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","SPELLS_CHANGED","TRAIT_CONFIG_UPDATED"}) do
            self.events:RegisterEvent(event)
        end
    end
end
function M:Finish(reason)
    self.active=false;self.pending=nil
    for _,key in ipairs({"step","timeout"}) do K:CancelAfter("reagents-"..key) end
    self:Watch()
    local messages={}
    for i=1,#(self.targets or {}) do
        local entry=self.totals and self.totals[i]
        if entry then messages[#messages+1]=entry.name.."×"..entry.count end
    end
    self.totals=nil
    if #messages>0 then K:Print(L["已补充："]..table.concat(messages,L["、"])..L["。"]) end
    if reason then K:Print(reason) end
end
function M:Confirm()
    local pending=self.pending
    if not pending then return true end
    local count=owned(pending.id)
    if not count or count<pending.before+pending.count then return false end
    local amount=pending.count
    local entry=self.totals[pending.target]
    if entry then entry.count=entry.count+amount
    else self.totals[pending.target]={name=pending.name,count=amount} end
    self.pending=nil;K:CancelAfter("reagents-timeout")
    return true
end
function M:Queue()
    if not self.active then return end
    K:After("reagents-step",.15,function() M:Step() end)
end
function M:Step()
    if not self.active then return end
    if not K.db.reagents.enabled or InCombatLockdown() or not self.open then self:Finish();return end
    local needed,reason=self:NeedsReagents()
    if needed~=true then self:Finish(reason);return end
    if MerchantFrame and MerchantFrame.selectedTab==2 then self:Finish();return end
    local current=call(UnitGUID,"npc")
    if self.merchant and K.Plain(current) and current and current~=self.merchant then self:Finish();return end
    if not self:Confirm() then return end
    local count=integer(call(GetMerchantNumItems))
    if not count or count>2000 then self:Finish();return end
    if count==0 and not self.waited then self.waited=true;self:Queue();return end
    local money=integer(call(GetMoney))
    if not money then self:Finish();return end
    local reserve=math.floor(K.Clamp(K.db.reagents.minGold,0,10000)*10000)
    local budget=math.max(0,money-reserve)
    self.budget=math.min(self.budget or budget,budget)
    budget=self.budget
    local sawNeed,unaffordable=false,false
    for targetIndex,target in ipairs(self.targets) do
        local have=owned(target.id)
        if have and have<target.amount then
            for index=1,count do
                if itemID(index)==target.id then
                    local data=info(index)
                    if data and data.stock~=0 then
                        sawNeed=true
                        local maximum=integer(call(GetMerchantItemMaxStack,index)) or data.pack
                        local packs=math.ceil((target.amount-have)/data.pack)
                        packs=math.min(packs,math.floor(maximum/data.pack))
                        if data.stock>=0 then packs=math.min(packs,math.floor(data.stock/data.pack)) end
                        if data.price>0 then packs=math.min(packs,math.floor(budget/data.price)) end
                        if packs>0 then
                            if self.attempts>=128 then self:Finish(L["本次补货已达批次上限，请重新打开商人继续。"]);return end
                            -- Recheck the item identity immediately before a purchase, never
                            -- carry merchant indices across callbacks or vendor updates.
                            local verified=info(index)
                            if itemID(index)~=target.id or not verified or verified.price~=data.price
                                or verified.pack~=data.pack then self:Finish();return end
                            local needed,reason=self:NeedsReagents()
                            if not self.active or needed~=true then self:Finish(reason);return end
                            local amount=packs*data.pack
                            self.attempts=self.attempts+1
                            -- Reserve the money before the server has updated GetMoney.
                            self.budget=budget-packs*data.price
                            self.pending={id=target.id,count=amount,before=have,target=targetIndex,name=data.name or target.name}
                            local generation=self.generation
                            K:After("reagents-timeout",3,function()
                                if M.active and M.generation==generation then
                                    if InCombatLockdown() or not M.open or not K.db.reagents.enabled then M:Finish();return end
                                    local needed,reason=M:NeedsReagents()
                                    if needed~=true then M:Finish(reason);return end
                                    if M:Confirm() then M:Queue()
                                    else M:Finish(L["材料补货未完成，本次已停止；请检查背包和商人库存。"]) end
                                end
                            end)
                            local ok,result=pcall(BuyMerchantItem,index,amount)
                            if not self.active then return end
                            if not ok or not K.Plain(result) or result==false then
                                self:Finish(L["客户端未接受自动购买，本次补货已停止。"]);return
                            end
                            self:Queue();return
                        elseif data.price>budget then unaffordable=true end
                    end
                end
            end
        end
    end
    self:Finish(sawNeed and unaffordable and L["已保留设定金币，未能全部补足材料。"] or nil)
end
function M:Begin()
    if self.open or not K.db.reagents.enabled or InCombatLockdown() then return end
    self.open=true
    local needed,reason=self:NeedsReagents()
    if needed~=true then self:Finish(reason);return end
    local targets=K.ReagentRules:Targets()
    if #targets==0 then return end
    self.generation=(self.generation or 0)+1
    self.targets=targets;self.active=true;self.pending=nil;self.attempts=0;self.waited=false;self.totals={};self.budget=nil
    local guid=call(UnitGUID,"npc")
    self.merchant=K.Plain(guid) and type(guid)=="string" and guid or nil
    self:Watch();self:Queue()
end
function M:Event(event,arg)
    if event=="MERCHANT_SHOW" then self:Begin()
    elseif event=="MERCHANT_CLOSED" then self.open=false;self:Finish()
    elseif event=="PLAYER_REGEN_DISABLED" then self:Finish()
    elseif self.active then
        if event=="SPELLS_CHANGED" or event=="TRAIT_CONFIG_UPDATED" then
            local needed,reason=self:NeedsReagents()
            if needed~=true then self:Finish(reason) else self:Queue() end
        elseif event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
            if K.Plain(arg) and arg==addonName then self:Finish(L["客户端阻止了自动购买，本次补货已停止。"]) end
        elseif event=="UI_ERROR_MESSAGE" and self.pending then self:Finish(L["购买出现错误，本次材料补货已停止。"])
        else self:Queue() end
    end
end
function M:Apply()
    if self.active then self:Finish() end
    self.open=false;self:Watch()
end
K:RegisterModule("Reagents",nil,function() M:Apply() end)
