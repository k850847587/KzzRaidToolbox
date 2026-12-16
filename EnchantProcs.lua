local _,K=...
local L = K.L
-- Forever 1.60.1.71346: SpellItemEnchantment -> SpellEffect -> actual aura.
-- ProcCategoryRecovery is in ms. A proc frequency is not a cooldown.
local P={buttons={},active={},byID={}}
K.EnchantProcs=P
P.rules={
    {id=1900,name=L["十字军"],icon=135882,buffIDs={20007},duration=15,
        info=L["神圣力量 15 秒"]},
    {id=8216,name=L["洞察"],icon=135740,buffIDs={1299796},duration=10,icd=45,source=1248758,
        info=L["精神提高 10 秒，内置冷却 45 秒"]},
    {id=8217,name=L["启示"],icon=135934,buffIDs={1248808,1323377,1323392,1323400,1323410,1323418,1323419},
        info=L["下一次符合条件的法术必爆，最多 15 秒"]},
    {id=7940,name=L["大十字军"],icon=135986,buffIDs={1231124},info=L["正义之力 20 秒"]},
    {id=7943,name=L["大审判官"],icon=236246,buffIDs={1232169},info=L["正义审判 20 秒"]},
    {id=7941,name=L["大奥术师"],icon=135986,buffIDs={1231138},info=L["正义之火 20 秒，触发间隔 0.1 秒"]},
    {id=7942,name=L["大巫术师"],icon=135986,buffIDs={1231162},info=L["正义冲击 20 秒，触发间隔 0.1 秒"]},
    {id=1894,name=L["冰寒"],icon=135864,unit="target",buffIDs={20005},info=L["冰冻 5 秒"]},
    {id=1899,name=L["邪恶武器"],icon=136138,unit="target",buffIDs={20006},info=L["邪恶诅咒 12 秒"]},
    {id=912,name=L["屠魔"],icon=135920,unit="target",buffIDs={13907},info=L["惩击恶魔，昏迷最多 5 秒"]},
    {id=8721,name=L.ENCHANT_RECOVERY,icon=135915,unit="instant",source=1248761,cast=1248759,icd=10,
        info=L["瞬间治疗，内置冷却 10 秒"]},
    -- The melee and spell paths both deal damage with 439164. Only the
    -- spell path (442206) has a 12 s ICD. Never infer it from the damage.
    {id=7210,name=L["拆卸"],icon=136243,unit="instant",source=442206,icd=12,
        info=L["仅法术分支有 12 秒冷却，近战分支不计时"]},
}
local E=K.EquipmentMonitor
local defaults=E.order
for _,r in ipairs(P.rules) do
    r.unit=r.unit or "player"
    P.byID[r.id]=r
    r.ids={}
    for _,spellID in ipairs(r.buffIDs or {}) do r.ids[spellID]=true end
end
function P:Order()
    local list,seen={},{}
    for _,source in ipairs({K.db.trinkets.order,defaults}) do
        for _,key in ipairs(source) do
            if E.labels[key] and key~="weapons" and not seen[key] then
                list[#list+1]=key;seen[key]=true
            end
        end
    end
    return list
end
function P:Move(key,step)
    if not K:CanConfigure() then return end
    local keys=self:Order()
    for i,id in ipairs(keys) do
        local j=i+step
        if id==key and keys[j] then
            keys[i],keys[j]=keys[j],keys[i]
            K.db.trinkets.order=keys
            K.Trinkets:Apply()
            return
        end
    end
end
function P:Enabled(rule)
    local v=K.db.trinkets.procRules[rule.id]
    if v==nil then return rule.unit=="player" end
    return v==true
end
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,v=pcall(fn,...)
    if ok and K.Plain(v) then return v end
end
local function permanent(slot)
    local slots=Enum and Enum.WeaponSlot
    local kind=Enum and Enum.ItemEnchantType and Enum.ItemEnchantType.Permanent
    if slots and kind and C_Item then
        local list=read(C_Item.GetWeaponEnchantInfo,slot==16 and slots.MainHand or slots.OffHand)
        if type(list)=="table" then
            for _,e in ipairs(list) do
                if K.Plain(e) and type(e)=="table" and K.Plain(e.enchantType) and e.enchantType==kind
                    and K.Plain(e.hasEnchant) and e.hasEnchant then
                    local id=K.Number(e.enchantID)
                    if id and id>0 then return id end
                end
            end
        end
    end
    -- On some clients only temporary coatings are returned by the API.
    local link=read(GetInventoryItemLink,"player",slot)
    if type(link)=="string" then
        local id=link:match("item:%d+:(%d*)")
        if id then return tonumber(id) or 0 end
    end
    if K.Number(read(GetInventoryItemID,"player",slot),0)<=0 then return 0 end
end
function P:Equipped()
    local main,off=permanent(16),permanent(17)
    return {[16]=main,[17]=off},not main or not off
end
local function setEquipmentVisible(b,visible)
    b:SetAlpha(visible and 1 or 0)
    if b.cooldownVisual then b.cooldownVisual:SetShown(visible and b:IsShown()) end
end
local function showNativePair(self)
    local layer=self.pairLayer
    if layer then layer:SetShown(layer.configured and self.nativePair and not self.pairChanged or false) end
end
function P:CheckEquipment()
    if not K.db.trinkets.procEnabled then return false end
    local hands,waiting=self:Equipped()
    self.waiting=waiting
    local changed=false
    for slot=16,17 do
        local b=self.active[slot]
        local current=self.byID[hands[slot]]
        local same=b and (hands[slot]==nil or b.rule==current) and b.identity==E:WeaponKey(slot)
        if b and InCombatLockdown() then setEquipmentVisible(b,same) end
        if not same and (b or (current and K.db.trinkets.gear.weapons and self:Enabled(current))) then changed=true end
    end
    self.pairChanged=changed
    if InCombatLockdown() then
        for _,b in pairs(self.active) do
            if not b.weapon and (b.slot==16 or b.slot==17) then
                setEquipmentVisible(b,b.identity==E:WeaponKey(b.slot))
            end
        end
    end
    if self.pairLayer and self.pair and InCombatLockdown() then
        showNativePair(self)
    end
    return changed
end
function P:LayoutButtons(trinkets)
    local out={}
    for _,key in ipairs(self:Order()) do
        local b=trinkets[key]
        if b and b.itemID then out[#out+1]=b end
        for _,row in ipairs(self.rows or {}) do
            if row.sort==key and self.active[row.key] then out[#out+1]=self.active[row.key] end
        end
    end
    return out
end
function P.CooldownSeconds(rule)
    if rule==P.byID[1900] then
        local seconds=K.Number(K.db.trinkets.crusaderICD,K.defaults.trinkets.crusaderICD)
        return math.floor(K.Clamp(seconds,0,180))
    end
    return rule.icd or 0
end
local interval=P.CooldownSeconds
local function tooltip(b)
    if not GameTooltip then return end
    local row=b.row
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:ClearLines()
    GameTooltip:AddLine(row.name,1,.82,0)
    GameTooltip:AddLine(E.labels[row.group].." · "..row.description,1,1,1,true)
    local r=b.rule
    if r.info then GameTooltip:AddLine(r.info,.8,.85,.94,true) end
    if b.weapon and P.pair then
        GameTooltip:AddLine(L["相同附魔按独立触发记录计时。客户端未标明手别时，图标只区分两次触发。"],.7,.8,.95,true)
    end
    local icd=interval(r)
    if icd>0 then GameTooltip:AddLine(L["内置冷却 "]..icd..L[" 秒"],.6,.85,1) end
    if b.auraError then GameTooltip:AddLine(L["客户端未能加载光环显示。"],1,.4,.3) end
    GameTooltip:Show()
end
function P:Button(parent,row)
    local b=self.buttons[row.key]
    if b then return b end
    -- Display-only. Secure actions and the swap picker belong to trinkets.
    b=CreateFrame("Frame",nil,parent);b:Hide()
    b:EnableMouse(true)
    if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end
    b:SetScript("OnEnter",tooltip)
    b:SetScript("OnLeave",function(owner) if GameTooltip and GameTooltip:IsOwned(owner) then GameTooltip:Hide() end end)
    b.texture=b:CreateTexture(nil,"ARTWORK");b.texture:SetAllPoints(b)
    b.texture:SetTexCoord(.075,.925,.075,.925)
    K.Trinkets:CreateCooldown(b)
    if row.use then
        b.readyGlow,b.readyPulse=K.EdgeGlow:CreateReady(b.cooldownVisual or b);b.readyGlow:Hide()
    elseif row.weapon then
        b.flash,b.animation=K.ButtonGlow:CreateNative(b);b.flash:Hide()
        b.time=b:CreateFontString(nil,"OVERLAY","GameFontNormal")
        b.time:SetPoint("CENTER",b,"CENTER");b.time:SetTextColor(1,.82,0);b.time:Hide()
    end
    b.timerKey="equipment-proc-"..row.key
    self.buttons[row.key]=b
    return b
end
local function updatePairLayer()
    if not P.pair or not P.pair.buffIDs or not P.pairLayer then return end
    local now=GetTime()
    local main,off=P.active[16],P.active[17]
    local manual=main.manual and (main.untilTime or 0)>now or off.manual and (off.untilTime or 0)>now
    P.nativePair=not manual
    showNativePair(P)
end
local function paint(b)
    K:CancelAfter(b.timerKey)
    local now,icd=GetTime(),interval(b.rule)
    local remaining=b.start and (b.start+icd-now) or 0
    local left=b.untilTime and b.untilTime-now or 0
    if remaining>0 and left<=0 then K.Trinkets:PaintCooldown(b,b.start,icd)
    else K.Trinkets:PaintCooldown(b,0,0) end
    local showTime=b.manual and left>0
    local seconds=showTime and math.max(1,math.ceil(left-.001))
    if b.flash then
        if showTime or (b.rule.unit=="instant" and left>0) then
            b.flash:Show();if not b.animation:IsPlaying() then b.animation:Play() end
        else b.animation:Stop();b.flash:Hide() end
        if showTime then b.time:SetText(seconds);b.time:Show() else b.time:Hide() end
    end
    local delay=remaining
    if left>0 then
        local nextAuraUpdate=showTime and left-seconds+1 or left
        delay=remaining>0 and math.min(remaining,nextAuraUpdate) or nextAuraUpdate
    end
    if delay>0 then
        K:After(b.timerKey,delay+.025,function() if P.active[b.row.key]==b then paint(b) end end)
    else
        b.start,b.untilTime,b.instance,b.manual=nil,nil,nil,nil
    end
    if b.rule==P.pair then updatePairLayer() end
end
local function record(b,start,finish,manual)
    local now=GetTime()
    if not start or start>now+.15 or (start+interval(b.rule)<=now and finish<=now) then return end
    if b.start==start and b.untilTime==finish and b.manual==manual then return end
    b.start,b.untilTime,b.manual=start,finish,manual
    paint(b)
end
local function readableTable(value)
    return K.Plain(value) and type(value)=="table" and (not canaccesstable or canaccesstable(value))
end
local function auraUpdates(info,key)
    if readableTable(info) and readableTable(info[key]) then return info[key] end
    return {}
end
local function removedAura(info,instance)
    if not instance then return false end
    for _,id in ipairs(auraUpdates(info,"removedAuraInstanceIDs")) do
        if K.Plain(id) and id==instance then return true end
    end
    return false
end
local function auraTimes(rule,aura,gainedAt)
    local finish,duration=K.Number(aura.expirationTime),K.Number(aura.duration,rule.duration)
    if finish and duration and duration>0 then return finish-duration,finish end
    local instance=K.Number(aura.auraInstanceID)
    local clock=instance and read(C_UnitAuras and C_UnitAuras.GetAuraDuration,rule.unit,instance)
    if clock then
        local start=K.Number(read(clock.GetStartTime,clock))
        local ends=K.Number(read(clock.GetEndTime,clock))
        if start and ends and ends>start then return start,ends end
    end
    -- An exact, public addition supplies a gain time even when its timer is unavailable.
    if gainedAt and rule.duration then return gainedAt,gainedAt+rule.duration end
end
local function recordAura(b,aura,gainedAt)
    local start,finish=auraTimes(b.rule,aura,gainedAt)
    if not finish or finish<=GetTime() or (b.start and start<b.start-.3) then return false end
    b.instance=K.Number(aura.auraInstanceID) or b.instance
    record(b,start,finish)
    return true
end
local function endAura(b)
    b.instance,b.untilTime,b.manual=nil,nil,nil
    paint(b)
end
local function observeAura(b,info)
    local api=C_UnitAuras
    if not api then return end
    local id=b.rule.buffIDs[1]
    for _,aura in ipairs(auraUpdates(info,"addedAuras")) do
        if readableTable(aura) and b.rule.ids[K.Number(aura.spellId)] then
            local instance=K.Number(aura.auraInstanceID)
            local gainedAt=instance~=b.instance and GetTime() or nil
            if not instance and not b.untilTime then gainedAt=GetTime() end
            if recordAura(b,aura,gainedAt) then return end
        end
    end
    if removedAura(info,b.instance) then endAura(b);return end

    local payload=readableTable(info) and info or nil
    local full=K.Plain(info) and info==nil or
        (payload and K.Plain(payload.isFullUpdate) and payload.isFullUpdate)
    for _,value in ipairs(auraUpdates(info,"updatedAuraInstanceIDs")) do
        local instance=K.Number(value)
        if instance and (not b.instance or instance==b.instance) then
            local aura=read(api.GetAuraDataByAuraInstanceID,"player",instance)
            if readableTable(aura) and b.rule.ids[K.Number(aura.spellId)] and recordAura(b,aura) then return end
            if instance==b.instance then full=true end
        end
    end
    local ok,aura
    if api.GetPlayerAuraBySpellID then ok,aura=pcall(api.GetPlayerAuraBySpellID,id)
    elseif api.GetUnitAuraBySpellID then ok,aura=pcall(api.GetUnitAuraBySpellID,"player",id) end
    if ok and readableTable(aura) and recordAura(b,aura) then return end
    -- The direct lookup can fail while the public HELPFUL list is already populated.
    if full and b.rule==P.byID[1900] then
        local list=read(api.GetUnitAuras,"player","HELPFUL")
        if readableTable(list) then
            for _,entry in ipairs(list) do
                if readableTable(entry) and b.rule.ids[K.Number(entry.spellId)] and recordAura(b,entry) then return end
            end
        end
    end
    if ok and K.Plain(aura) and aura==nil and b.untilTime and not InCombatLockdown()
        and C_Secrets and read(C_Secrets.ShouldSpellAuraBeSecret,id)==false then
        endAura(b)
    end
end
local function observeTargetAuras()
    if not P.targetProcs then return end
    local auras=read(C_UnitAuras and C_UnitAuras.GetUnitAuras,"target","HARMFUL|PLAYER")
    if not readableTable(auras) then return end
    for _,aura in ipairs(auras) do
        if readableTable(aura) and K.Plain(aura.sourceUnit) and aura.sourceUnit=="player" then
            local buttons=P.targetProcs[K.Number(aura.spellId)]
            if buttons then
                for _,b in ipairs(buttons) do recordAura(b,aura) end
            end
        end
    end
end

local function observeCooldown(b)
    local rule=b.rule
    local cd=read(C_Spell and C_Spell.GetSpellCooldown,rule.source)
    if not readableTable(cd) then return end
    local start,duration=K.Number(cd.startTime),K.Number(cd.duration)
    if start and start>0 and duration and math.abs(duration-rule.icd)<.05 then
        if not b.start or math.abs(b.start-start)>.3 then record(b,start,start+(rule.duration or .8)) end
    end
end

-- Same enchant on both weapons. Keep existing instance assignments first.
-- sourceUnit is typically "player", which cannot identify a weapon. Never
-- duplicate a single proc, infer a hand from swings, or read protected frames.
local function snapshot(rule,info)
    local api=C_UnitAuras
    if not api then return {},false end
    local unit=rule.unit
    local filter=unit=="target" and "HARMFUL|PLAYER" or "HELPFUL"
    local list=read(api.GetUnitAuras,unit,filter)
    local complete=readableTable(list)
    local entries,seen={},{}
    local now=GetTime()
    local function add(aura,gainedAt)
        if not readableTable(aura) then return false end
        local id=K.Number(aura.spellId)
        if not id then return false end
        if not rule.ids[id] then return true end
        local key=K.Number(aura.auraInstanceID)
        if not key then return false end
        if seen[key] or removedAura(info,key) then return true end
        local start,finish=auraTimes(rule,aura,gainedAt)
        if not start then return false end
        if finish<=now then return true end
        local caster=read(api.GetAuraCasterGUID,unit,key)
        local hand
        if caster then
            for slot=16,17 do if P.active[slot].identity==caster then hand=slot end end
        end
        seen[key]=true
        entries[#entries+1]={key=key,start=start,finish=finish,hand=hand}
        return true
    end
    -- Public updates can arrive before the cached list contains the new duration.
    if unit=="player" then
        for _,value in ipairs(auraUpdates(info,"updatedAuraInstanceIDs")) do
            local key=K.Number(value)
            if key then add(read(api.GetAuraDataByAuraInstanceID,unit,key)) end
        end
    end
    if complete then
        for _,aura in ipairs(list) do if not add(aura) then complete=false end end
    end
    if unit=="player" then
        for _,aura in ipairs(auraUpdates(info,"addedAuras")) do
            if readableTable(aura) and rule.ids[K.Number(aura.spellId)] then
                local key=K.Number(aura.auraInstanceID)
                local gain=key and key~=P.active[16].instance and key~=P.active[17].instance and now or nil
                add(aura,gain)
            end
        end
    end
    table.sort(entries,function(a,b) return a.key<b.key end)
    return entries,complete
end
local function freeHand(used)
    local available
    local now=GetTime()
    for slot=16,17 do
        if not used[slot] then
            local b=P.active[slot]
            if not b.start or (b.start+interval(b.rule)<=now and (b.untilTime or 0)<=now) then return slot end
            if not available or b.start<P.active[available].start then available=slot end
        end
    end
    return available
end
local function pairCooldown()
    local r=P.pair
    if not r or r.unit~="instant" or not r.source then return end
    local cd=read(C_Spell and C_Spell.GetSpellCooldown,r.source)
    if type(cd)~="table" then return end
    local start,duration=K.Number(cd.startTime),K.Number(cd.duration)
    if not start or start<=0 or not duration or math.abs(duration-r.icd)>.05 then return end
    for slot=16,17 do
        local b=P.active[slot]
        if b.start and math.abs(b.start-start)<.3 then return end
    end
    if start+r.icd<=GetTime() then return end
    local b=P.active[freeHand({})]
    b.fromCD=true
    record(b,start,start+.8)
end
function P:SyncPair(info)
    if not self.pair or not self.pair.buffIDs then return end
    local ok,list,complete=pcall(snapshot,self.pair,info)
    if not ok then list,complete={},false end
    local assigned={}
    for _,a in ipairs(list) do
        local hand=a.hand
        if not hand then
            for slot=16,17 do
                if self.active[slot].instance==a.key then hand=slot;break end
            end
        end
        if hand and not assigned[hand] then a.hand=hand;assigned[hand]=a else a.hand=nil end
    end
    for _,a in ipairs(list) do
        if not a.hand then
            local hand=freeHand(assigned)
            if hand then assigned[hand]=a end
        end
    end
    for slot=16,17 do
        local b,a=self.active[slot],assigned[slot]
        if a then
            b.instance=a.key
            record(b,a.start,a.finish,true)
        elseif b.instance and (complete or removedAura(info,b.instance)) then
            endAura(b)
        end
    end
    updatePairLayer()
end
function P:AfterLayout(size,gap,growth)
    local pair=self.pair
    local layer=self.pairLayer
    if not pair or not pair.buffIDs then
        if layer then
            layer:Hide()
            if layer.container then pcall(layer.container.SetEnabled,layer.container,false) end
        end
        return
    end
    local main,off=self.active[16],self.active[17]
    if not layer then
        local cooldownLayer=K.Trinkets.cooldownLayer
        layer=CreateFrame("Frame",nil,cooldownLayer or main)
        layer:SetAllPoints(main);layer:EnableMouse(false)
        layer.replacesCooldown=cooldownLayer~=nil
        self.pairLayer=layer
    end
    local steps=off.orderIndex-main.orderIndex
    if steps<0 then growth=({LEFT="RIGHT",RIGHT="LEFT",UP="DOWN",DOWN="UP"})[growth] end
    local ok,err=pcall(K.TrinketAuras.ConfigurePair,K.TrinketAuras,layer,pair,size,math.abs(steps)*(size+gap),growth)
    layer.configured=ok
    layer.error=not ok and K.Text(err) or nil
    self:SyncPair()
end
-- Ignore incremental updates for unrelated auras. A full refresh or a change
-- to either matching instance re-reads the pair in one snapshot.
local function relevant(info)
    if not readableTable(info) or not K.Plain(info.isFullUpdate) or info.isFullUpdate then return true end
    local added=info.addedAuras
    if not K.Plain(added) or (added~=nil and not readableTable(added)) then return true end
    for _,a in ipairs(added or {}) do
        if not readableTable(a) or not K.Plain(a.spellId) or P.pair.ids[a.spellId] then return true end
    end
    for _,key in ipairs({"updatedAuraInstanceIDs","removedAuraInstanceIDs"}) do
        local instances=info[key]
        if not K.Plain(instances) or (instances~=nil and not readableTable(instances)) then return true end
        for _,id in ipairs(instances or {}) do
            if not K.Plain(id) or P.active[16].instance==id or P.active[17].instance==id then return true end
        end
    end
    return false
end
local function onEvent(_,event,unit,info,spell)
    if event=="PLAYER_TARGET_CHANGED" then
        if P.pair and P.pair.unit=="target" then
            for slot=16,17 do
                local b=P.active[slot]
                if b.instance or b.untilTime then endAura(b) end
            end
            if P.pairLayer and P.pairLayer.ready then P.pairLayer.container:UpdateAllAuras() end
            P:SyncPair()
        end
        observeTargetAuras()
    elseif event=="SPELL_UPDATE_COOLDOWN" then
        if P.queued then return end
        P.queued=true
        K:After("enchant-cooldowns",.1,function()
            P.queued=nil
            pairCooldown()
            for _,b in pairs(P.active) do
                if b.rule.source and b.rule~=P.pair then observeCooldown(b) end
            end
        end)
    elseif event=="UNIT_AURA" and K.Plain(unit) then
        if P.pair and unit==P.pair.unit and relevant(info) then P:SyncPair(info) end
        if unit=="player" then
            for _,b in pairs(P.active) do
                if b.rule~=P.pair and b.rule.unit=="player" and b.rule.duration and interval(b.rule)>0 then observeAura(b,info) end
            end
        elseif unit=="target" then
            observeTargetAuras()
        end
    elseif event=="UNIT_SPELLCAST_SUCCEEDED" and K.Plain(unit) and unit=="player" and K.Plain(spell) and spell then
        local now=GetTime()
        if P.pair and P.pair.cast==spell then
            -- A source cooldown and its cast can arrive in either order.
            for slot=16,17 do
                local start=P.active[slot].start
                if start and now-start<.3 and P.active[slot].fromCD then return end
            end
            local b=P.active[freeHand({})]
            b.fromCD=nil
            record(b,now,now+.8)
        end
        for _,b in pairs(P.active) do
            local r=b.rule
            if r~=P.pair and interval(r)>0 and ((r.duration and r.buffIDs[1]==spell) or r.cast==spell) then
                if not b.start or now-b.start>.5 then record(b,now,now+(r.duration or .8)) end
            end
        end
    end
end
local function hide(b)
    K:CancelAfter(b.timerKey)
    if b.flash then b.animation:Stop();b.flash:Hide();b.time:Hide() end
    if b.readyGlow then K.Trinkets:SetReady(b,false) end
    if not InCombatLockdown() then K.TrinketAuras:Stop(b) end
    b:Hide()
end
function P:Stop()
    if self.events then self.events:UnregisterAllEvents() end
    K:CancelAfter("enchant-cooldowns");self.queued=nil;self.waiting=nil
    for _,b in pairs(self.active) do hide(b) end
    self.active={};self.rows={};self.pair=nil;self.targetProcs=nil
    self:AfterLayout()
end
function P:Prepare(parent,size)
    if not K.db.trinkets.procEnabled then self:Stop();return end
    local rows=E:Detected()
    self.rows=rows;self.waiting=E.waiting
    local active={}
    for _,row in ipairs(rows) do
        if E:Enabled(row) then
            local b=self:Button(parent,row)
            local changed=b.identity~=row.identity
            if changed or b.rule~=row.rule then
                b.start,b.untilTime,b.instance,b.manual,b.fromCD=nil,nil,nil,nil,nil
            end
            if changed then b.lastItemStart,b.lastItemDuration=nil,nil end
            b.row,b.identity,b.rule,b.weapon=row,row.identity,row.rule,row.weapon
            b.slot,b.itemID=row.slot,row.itemID
            setEquipmentVisible(b,true);b:SetSize(size,size);K.Trinkets:SetIcon(b,row.icon)
            if b.flash then
                b.flash:SetScale(size/K.EdgeGlow.canvasSize)
                b.time:SetFont(GameFontNormal:GetFont(),math.max(7,math.floor(.3*size+.5)),"THICKOUTLINE")
            end
            if b.readyGlow then b.readyGlow:SetScale(size/K.EdgeGlow.canvasSize) end
            active[row.key]=b
        end
    end
    for key,b in pairs(self.active) do if not active[key] then hide(b) end end
    self.active=active
    self.pair=active[16] and active[17] and active[16].rule==active[17].rule and active[16].rule or nil
    self.pairChanged=false
    self.targetProcs=nil
    local listenAura,listenCD,listenCast,target
    for _,b in pairs(active) do
        local rule=b.rule
        if rule==self.pair then
            K.TrinketAuras:Stop(b)
            if rule.unit=="player" then listenAura=true elseif rule.unit=="target" then target=true
            else
                if rule.cast then listenCast=true end
                if rule.source then listenCD=true end
            end
        else
            if b.manual then b.manual=nil;b.instance=nil end
            K.TrinketAuras:Configure(b,rule.buffIDs and rule or nil,size,true)
            if interval(rule)>0 then
                if rule.cast or rule.duration then listenCast=true end
                if rule.duration and rule.unit=="player" then
                    listenAura=true
                    observeAura(b)
                elseif rule.duration and rule.unit=="target" then
                    target=true
                    self.targetProcs=self.targetProcs or {}
                    local id=rule.buffIDs[1]
                    local buttons=self.targetProcs[id] or {}
                    buttons[#buttons+1]=b
                    self.targetProcs[id]=buttons
                end
                if rule.source then listenCD=true;observeCooldown(b) end
            end
        end
        if not b.row.use then paint(b) end
    end
    pairCooldown()
    observeTargetAuras()
    K:CancelAfter("enchant-cooldowns");self.queued=nil
    if self.events then self.events:UnregisterAllEvents() end
    if not listenAura and not listenCD and not listenCast and not target then return end
    if not self.events then self.events=CreateFrame("Frame");self.events:SetScript("OnEvent",onEvent) end
    if listenCast then self.events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED","player") end
    if target then
        self.events:RegisterEvent("PLAYER_TARGET_CHANGED")
        if listenAura then self.events:RegisterUnitEvent("UNIT_AURA","target","player")
        else self.events:RegisterUnitEvent("UNIT_AURA","target") end
    elseif listenAura then self.events:RegisterUnitEvent("UNIT_AURA","player") end
    if listenCD and C_Spell and C_Spell.GetSpellCooldown then self.events:RegisterEvent("SPELL_UPDATE_COOLDOWN") end
end
function P:RefreshUses(due)
    local m=K.Trinkets
    for _,b in pairs(self.active) do
        if b.row.use then
            due=m:UpdateItemCooldown(b,due)
        end
    end
    return due
end
