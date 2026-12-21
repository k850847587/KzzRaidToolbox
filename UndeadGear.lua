local _, K = ...
local L = K.L
local M = {requested={}}
K.UndeadGear = M

local refreshKey = "undead-gear-reminder"
local retryKey = "undead-gear-target-retry"
local events = {"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "ZONE_CHANGED","ZONE_CHANGED_NEW_AREA","ZONE_CHANGED_INDOORS","TOOLTIP_DATA_UPDATE","BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "ENCOUNTER_START", "ENCOUNTER_END", "ADDON_RESTRICTION_STATE_CHANGED",
    "PLAYER_DIFFICULTY_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}

-- Verified gear whose combat effect is exclusively against undead.
local knownUndeadGear = {
    [13209]={name=L["黎明之印"],icon="Interface\\Icons\\inv_misc_armorkit_18",onlyUndead=true},
    [19812]={name=L["黎明符文"],icon="Interface\\Icons\\inv_misc_rune_06",onlyUndead=true},
}

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h end
end

local function flag(value)
    if not K.Plain(value) then return end
    if type(value) == "boolean" then return value end
    if value == 1 then return true elseif value == 0 then return false end
end

local function text(value)
    if K.Plain(value) and type(value) == "string" and value ~= "" then return value end
end

local function readable(value)
    return K.Plain(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function positiveID(value)
    value = K.Number(value)
    if value and value > 0 then return value end
end

local function instanceKey()
    local inside, kind = call(IsInInstance)
    if flag(inside) ~= true or not K.Plain(kind) or (kind ~= "party" and kind ~= "raid") then return end
    local _, instanceType, difficulty, _, capacity, _, _, instanceID = call(GetInstanceInfo)
    if not K.Plain(instanceType) or instanceType ~= kind then return end
    local maxPlayers = K.Number(capacity)
    if maxPlayers ~= 5 and maxPlayers ~= 10 and maxPlayers ~= 20 then return end
    return kind..":"..(K.Number(instanceID,0))..":"..(K.Number(difficulty,0))..":"..maxPlayers
end

function M:EligibleInstance()
    -- The regen event can arrive before the combat APIs agree on the new state.
    if self.loading or self.combatStarted or flag(call(InCombatLockdown)) ~= false
        or flag(call(UnitAffectingCombat,"player")) == true then return end
    return instanceKey()
end

local function targetLevelEligible()
    local level = K.Number(call(UnitLevel, "target"))
    local effective = K.Number(call(UnitEffectiveLevel, "target"))
    if level == 63 or level == -1 or effective == 63 or effective == -1 then return true end
    if (not level or level == 0) and (not effective or effective == 0) then
        return text(call(UnitClassification, "target")) == "worldboss"
    end
    return false
end

local combatTerms = {"攻击强度", "攻擊強度", "伤害", "傷害", "法术强度", "法術強度", "法術能量",
    "爆击", "爆擊", "暴击", "命中", "护甲", "護甲", "格挡", "格擋", "attack power", "damage",
    "spell power", "critical strike", "hit rating", "hit chance", "armor", "block", "dodge", "parry"}
local nonCombatTerms = {"经验", "經驗", "声望", "聲望", "experience", "reputation", "tracking", "追踪", "追蹤"}

local function contains(value, terms)
    for _,term in ipairs(terms) do
        if value:find(term, 1, true) then return true end
    end
    return false
end

local function effectLine(value, kind)
    local types = Enum and Enum.TooltipDataLineType
    if types and kind ~= nil and (kind == types.ItemSpellTriggerOnEquip
        or kind == types.ItemSpellTriggerOnUse or kind == types.ItemSpellTriggerOnProc) then return true end
    return value:match("^%s*装备%s*:") or value:match("^%s*裝備%s*:")
        or value:match("^%s*使用%s*:") or value:match("^%s*equip%s*:") or value:match("^%s*use%s*:")
        or value:match("^%s*chance on hit%s*:")
end


local kinds={
    [1]={"野兽","野獸","beast"},[2]={"龙类","龍類","dragonkin"},
    [3]={"恶魔","惡魔","demon"},[4]={"元素生物","元素","elemental"},
    [5]={"巨人","giant"},[6]={"亡灵","亡靈","不死族","不死生物","undead"},
    [7]={"人型生物","人形生物","humanoid"},[8]={"小动物","小動物","critter"},
    [9]={"机械","機械","mechanical"},[15]={"畸变怪","畸變怪","aberration"},
}
local function target()
    if flag(call(UnitExists,"target"))~=true or flag(call(UnitCanAttack,"player","target"))~=true
        or flag(call(UnitIsPlayer,"target"))~=false or flag(call(UnitPlayerControlled,"target"))~=false
        or flag(call(UnitIsDeadOrGhost,"target"))~=false then return end
    local name,id=call(UnitCreatureType,"target")
    if not K.Plain(name) or not K.Plain(id) then return end
    name=text(name) and name:lower()
    for n,words in pairs(kinds) do
        for _,word in ipairs(words) do
            if name==word then
                if not id or id==n then return n,name end
                return
            end
        end
    end
    if not name and kinds[id] then return id,kinds[id][1] end
end

-- EUI 10.2.2 BiomeGear localization keys. Geography stays entirely in EUI.
local keys={
    [9161]={"Forest","forest|grassland"},[9162]={"Marsh","marsh|swamp"},
    [9163]={"Wasteland","wasteland"},[9097]={"Desert","desert"},
    [9164]={"Snowy","snowy"},[9165]={"Mountain","mountainous"},
    [9202]={"Haunted","haunted"},[9324]={"Cavern","cavern|underground"},
    [9326]={"City","stronghold"},
}
function M:Dependency()
    local e=EllesmereUI
    local ns=e and e._ModuleNS and e._ModuleNS.EllesmereUIForeverEssentials
    if not (ns and ns.CurrentBiomes and e.GameName and e._Biome and e._Biome.Get) then
        return "请安装并启用 EUI 和 Forever 基础。"
    end
    if call(e._Biome.Get,"enabled")~=true then return "请在 EUI 的 Forever 基础启用「显示当前生物群系」。" end
    return nil,ns
end
local function area()
    local _,ns=M:Dependency()
    local current,list=call(ns and ns.CurrentBiomes)
    local groups,names={},{}
    if readable(current) and readable(list) then
        for i,b in ipairs(list) do
            if flag(current[i]) and readable(b) and text(b.name) and positiveID(b.group) then
                names[#names+1]=b.name
                local key=keys[b.group]
                if key then
                    local token="BiomeText:"..key[1]
                    local words=text(call(EllesmereUI.GameName,token))
                    if words==token then words=key[2] end
                    if words then
                        for w in words:lower():gmatch("[^|]+") do groups[w]=b.name end
                    end
                end
            end
        end
    end
    return groups,table.concat(names,"、")
end

local function output(s)
    s=s:gsub("(%d) +","%1"):gsub(" +(%d)","%1")
    -- Only explicit positive predicates. Reject ambiguous incoming modifiers.
    if contains(s,{"受到","承受","受伤","降低","减少","减免","敌人造成","对你","对自身","对玩家",
        "敌人的攻击强度","目标的攻击强度","taken","received","reduc","less damage","to you","by enemies"}) then return false end
    return s:find("攻击强度提高") or s:find("攻击强度增加") or s:find("攻击强度%+%d") or s:find("%+%d+攻击强度")
        or s:find("提高%d+点攻击强度") or s:find("增加%d+点攻击强度")
        or s:find("造成的伤害提高") or s:find("造成的伤害增加")
        or s:find("造成的物理伤害提高") or s:find("造成的法术伤害提高")
        or s:find("increases? your attack power") or s:find("attack power is increased")
        or s:find("increases? damage dealt") or s:find("damage dealt is increased")
        or s:find("increases? the damage you deal")
end
local function biomeMatch(s,groups,only)
    for word,name in pairs(groups) do
        local at=s:find(word,1,true)
        if at then
            local before,after=s:sub(1,at-1),s:sub(at+#word)
            local english=word:match("^%a")
            if not english or not (before:match("%a$") or after:match("^%a")) then
                if not only then return name end
                -- Restrict the benefit to the same condition. A second regional
                -- predicate or an extra comma may introduce another effect.
                local prefix=before:match("[^,]*$") or ""
                if prefix:find("在") or prefix:find("in ") or word:find("^在") then
                    local lead,tail=after:match("^([^,]*),(.*)$")
                    if not lead then lead=after end
                    if output(prefix) or (not contains(lead,{"在"," in "}) and output(lead)) then return name end
                    if tail and (lead=="" or lead=="中" or lead=="时" or lead=="中时"
                        or lead=="地区" or lead=="区域" or lead=="地区时" or lead=="区域时"
                        or lead=="环境中" or lead==" areas") then
                        local benefit=tail:match("^[^,]*")
                        if not contains(benefit,{"在"," in ","如果","when ","while "}) and output(benefit) then return name end
                    end
                end
            end
        end
    end
end
local function versus(s,kind)
    if not contains(s,combatTerms) or contains(s,nonCombatTerms) then return end
    for _,w in ipairs(kinds[kind]) do
        local term=w:match("^%a") and ("%f[%a]"..w.."s?%f[%A]") or w
        local ambiguous=(w=="元素" and contains(s,{"元素伤害","元素抗性","元素法术"}))
            or (w=="恶魔" and s:find("恶魔猎手")) or (w=="demon" and s:find("demon hunter"))
        if not ambiguous and
            (s:find("对"..term) or s:find("對"..term) or s:find("抗击"..term)
            or s:find("与"..term..".-战斗") or s:find("来自"..term)
            or s:find("against "..term) or s:find("fighting "..term)
            or s:find(" to "..term) or s:find(" from "..term)
            or s:find("、"..term) and s:find("对") or s:find("和"..term) and s:find("对")
            or s:find("against .- and "..term)) then return true end
    end
end
local function effect(s,t)
    if effectLine(s,t) then return true end
    for _,p in pairs({ITEM_SPELL_TRIGGER_ONEQUIP,ITEM_SPELL_TRIGGER_ONUSE,ITEM_SPELL_TRIGGER_ONPROC,
        (ITEM_SET_BONUS or ""):gsub("%%s.*","")}) do
        if type(p)=="string" and p~="" and s:sub(1,#p)==p:lower():gsub("：",":") then return true end
    end
end

function M:Scan(kind,label,groups)
    local db=K.db.undeadGear
    local rows,seen={},{}
    local level=positiveID(call(UnitLevel,"player"))
    self.pending,self.dataIDs={},{}
    local function waitForItem(id)
        self.pending[id]=true
        if not self.requested[id] then
            self.requested[id]=true
            call(C_Item.RequestLoadItemDataByID,id)
        end
    end
    local function inspect(id,worn,bag,slot)
        local fixed=knownUndeadGear[id]
        if not fixed and not worn and not flag(call(C_Item.IsEquippableItem,id)) then
            if flag(call(C_Item.IsItemDataCachedByID,id))==false then waitForItem(id) end
            return
        end
        local info,_,_,_,min=call(C_Item.GetItemInfo,id)
        if not worn and level and positiveID(min) and level<min then return end
        local data
        if worn then data=call(C_TooltipInfo.GetInventoryItem,"player",slot)
        else data=call(C_TooltipInfo.GetBagItem,bag,slot) end
        local lines=readable(data) and data.lines
        if readable(data) and positiveID(data.dataInstanceID) then self.dataIDs[data.dataInstanceID]=true end
        if not readable(lines) or not readable(lines[1]) then
            waitForItem(id)
            if not fixed then return end
            lines={}
        end
        if lines[1] and not K.Plain(lines[1].leftText) then return end
        local name=lines[1] and text(lines[1].leftText) or text(info) or fixed and fixed.name
        if not name then return end
        local function add(reason)
            local row=(worn and "身上 · " or "背包 · ")..name.."  |cffffcf82"..reason.."|r"
            if not seen[row] then rows[#rows+1]=row;seen[row]=true end
        end
        local undead,other,described=fixed~=nil,false,false
        for i=2,#lines do
            local line=lines[i]
            if not readable(line) or not K.Plain(line.leftText) or not K.Plain(line.type) then return end
            local raw=text(line.leftText)
            if raw then
                local value=raw:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("：",":")
                if effect(value:lower(),line.type) then
                    for clause in value:gsub("。","\n"):gsub("；","\n"):gsub("%.%s+","\n"):gmatch("[^\r\n;]+") do
                        local s=clause:lower():gsub("，",",")
                        if kind then
                            for k in pairs(kinds) do
                                if (k==kind or (worn and db.warn)) and versus(s,k) then
                                    if k==6 then undead=true else other=true end
                                    if k==kind and db.suggest then
                                        described=true
                                        add(label.." · "..clause)
                                    end
                                end
                            end
                        end
                        local match=biomeMatch(s,groups,db.outputOnly)
                        if match then add(match.." · "..clause) end
                    end
                end
            end
        end
        if kind==6 and fixed and db.suggest and not described then add("亡灵专用 · #"..id) end
        if kind and kind~=6 and db.warn and worn and undead and not other and targetLevelEligible() then
            add("当前为"..label.."，亡灵专属加成不生效")
        end
    end
    for slot=1,19 do
        local id=positiveID(call(GetInventoryItemID,"player",slot))
        if id then inspect(id,true,nil,slot) end
    end
    for bag=0,4 do
        for slot=1,K.Number(call(C_Container.GetContainerNumSlots,bag),0) do
            local id=positiveID(call(C_Container.GetContainerItemID,bag,slot))
            if id then inspect(id,false,bag,slot) end
        end
    end
    table.sort(rows)
    return table.concat(rows,"\n")
end


function M:Create()
    if self.frame then return end
    local f=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    self.frame=f
    f:SetSize(460,70)
    f:SetFrameStrata("HIGH")
    f:SetBackdrop({bgFile=K.media.solid,edgeFile=K.media.solid,edgeSize=1})
    f:SetBackdropColor(.025,.028,.04,.95)
    f:SetBackdropBorderColor(unpack(K.theme.accent))
    local body=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    self.body=body
    body:SetPoint("TOPLEFT",12,-10)
    body:SetJustifyH("LEFT")
    body:SetTextColor(1,1,1)
    body:SetWordWrap(true)
    f:EnableMouse(true)
    f:SetScript("OnMouseUp",function()
        if self.previewing then
            self.previewing=nil
        else
            self.dismissed=self.signature
        end
        f:Hide()
    end)
    f:Hide()
    self.drag=K.Movers:Create(f,self,function() return K.db.undeadGear end,
        "条件装备提醒","KzzConditionalGearMover",function() return K:CanConfigure() end)
    self.drag:Position()
end
function M:ResetPosition()
    local db=K.db.undeadGear
    db.point,db.relative,db.x,db.y="CENTER","CENTER",0,150
    self.drag:Position()
end

function M:Draw(rows,names)
    local size=K.Clamp(K.db.undeadGear.fontSize,10,32)
    local width=math.min(UIParent:GetWidth()-40,math.max(430,size*32))
    local title=self.previewing and "条件装备提醒 · 预览 · 点击收起" or "条件装备提醒 · 点击收起"
    if names and names~="" then title=title.."  "..names end
    self.body:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE")
    self.body:SetWidth(width-24)
    self.body:SetText("|cffff879d"..title.."|r\n"..rows)
    self.frame:SetSize(width,self.body:GetStringHeight()+22)
    self.frame:SetFrameStrata(self.previewing and "FULLSCREEN_DIALOG" or "HIGH")
    self.drag:Position()
    self.frame:Show()
end

local function previewRows()
    return "背包 · "..L["黎明之印"].."  |cffffcf82亡灵 · 对亡灵的攻击强度提高78点|r"
end

function M:Preview()
    if not self:UpdateScope() then return end
    self.previewing=true
    self:Draw(previewRows())
end

function M:Pause()
    K:CancelAfter(refreshKey)
    K:CancelAfter(retryKey)
    self.pending,self.dataIDs,self.requested=nil,nil,{}
    self.previewing=nil
    self.frame:Hide()
end

function M:WatchBiome()
    self.events:SetScript("OnUpdate",nil)
    if not self.scope or not K.db.undeadGear.area then return end
    local last,elapsed=self:Dependency(),0
    self.events:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<1 then return end
        elapsed=0
        if not self:UpdateScope() then return end
        local reason=self:Dependency()
        if reason~=last then last=reason;self:Schedule() end
    end)
end

function M:UpdateScope()
    local scope=self:EligibleInstance()
    if self.scope~=scope then
        self:Pause()
        self.scope=scope
        if scope and scope~=self.lastInstance then
            self.context,self.dismissed=nil,nil
            self.lastInstance=scope
        end
        self:WatchBiome()
        local mover=K.Movers
        local entry=mover.editing and mover.entries.undeadGear
        if entry then
            entry.model=mover:SampleModel(entry.def)
            mover:UpdateEntry(entry)
        end
    end
    return scope
end

function M:Refresh()
    if not self:UpdateScope() then return end
    if self.previewing then self:Draw(previewRows());return end
    local db=K.db.undeadGear
    if K.PlayerIsDead() then self.frame:Hide();return end
    local kind,label
    if db.target and (db.warn or db.suggest) then kind,label=target() end
    local groups,names={},""
    if db.area then groups,names=area() end
    local context=(label or "").."|"..names
    if names~="" then
        context=context.."|"..(text(call(GetRealZoneText)) or "").."|"..(text(call(GetSubZoneText)) or "")
    end
    if self.context~=context then self.dismissed=nil;self.context=context end
    if not kind and not next(groups) then self.frame:Hide();return end
    local rows=self:Scan(kind,label,groups)
    if rows=="" then
        if not next(self.pending) then self.dismissed=nil end
        self.frame:Hide()
        return
    end
    self.signature=context.."\n"..rows
    if self.signature==self.dismissed then self.frame:Hide();return end
    self.dismissed=nil
    self:Draw(rows,names)
end
function M:Schedule()
    K:After(refreshKey,.12,function() M:Refresh() end)
end
function M:OnEvent(event,id)
    if event=="PLAYER_REGEN_DISABLED" then
        self.combatStarted=true
        self:Pause()
    elseif event=="PLAYER_REGEN_ENABLED" then
        self.combatStarted=nil
    elseif event=="PLAYER_LEAVING_WORLD" then
        self.loading=true
        self.combatStarted=nil
        self.lastInstance=nil
        self:Pause()
    elseif event=="PLAYER_ENTERING_WORLD" then
        self.loading=nil
    end

    if not self:UpdateScope() then
        if event=="PLAYER_REGEN_ENABLED" and not self.loading and instanceKey() then
            self:Schedule()
        end
        return
    end
    local db=K.db.undeadGear
    if not (db.target and (db.suggest or db.warn) or db.area) then return end
    if event=="TOOLTIP_DATA_UPDATE" and not (positiveID(id) and self.dataIDs and self.dataIDs[id]) then return end
    if event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" then
        if not (positiveID(id) and self.pending and self.pending[id]) then return end
    end
    if event=="BAG_UPDATE_DELAYED" or event=="PLAYER_EQUIPMENT_CHANGED" then self.requested={} end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
        K:After(retryKey,.6,function() M:Refresh() end)
    end
    self:Schedule()
end
function M:Apply()
    self:Create()
    if not self.events then
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,...) M:OnEvent(...) end)
        for _,event in ipairs(events) do pcall(self.events.RegisterEvent,self.events,event) end
        for _,event in ipairs({"UNIT_FLAGS","UNIT_LEVEL","UNIT_FACTION","UNIT_CLASSIFICATION_CHANGED"}) do
            pcall(self.events.RegisterUnitEvent,self.events,event,"target")
        end
    end
    local oldScope=self.scope
    local scope=self:UpdateScope()
    if scope and scope==oldScope then self:WatchBiome() end
    if scope then self:Refresh() end
end
K:RegisterModule("UndeadGear",nil,function() M:Apply() end)
