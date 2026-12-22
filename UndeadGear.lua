local _, K = ...
local L = K.L
local M = {requested={}}
K.UndeadGear = M

function M:Enabled()
    local db=K.db.undeadGear
    return db.area or db.target and (db.warn or db.suggest)
end

local refreshKey = "undead-gear-reminder"
local retryKey = "undead-gear-target-retry"
local muteKey = "undead-gear-mute"
local muteSeconds = 300
local events = {"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "ZONE_CHANGED","ZONE_CHANGED_NEW_AREA","ZONE_CHANGED_INDOORS","TOOLTIP_DATA_UPDATE","BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "ENCOUNTER_START", "ENCOUNTER_END", "ADDON_RESTRICTION_STATE_CHANGED",
    "PLAYER_DIFFICULTY_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}

-- Verified gear whose combat effect is exclusively against undead.
local knownUndeadGear = {
    [13209]={name=L["黎明之印"],icon="Interface\\Icons\\inv_misc_armorkit_18"},
    [19812]={name=L["黎明符文"],icon="Interface\\Icons\\inv_misc_rune_06"},
}

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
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

local function sceneKey()
    local scene,_,maxPlayers,instanceID,difficulty = K:MonitorArea()
    if K.db.undeadGear.areas[scene] ~= true then return end
    if scene=="outdoor" or scene=="pvp" then return scene end
    if maxPlayers ~= 5 and maxPlayers ~= 10 and maxPlayers ~= 20 then return end
    return scene..":"..(K.Number(instanceID,0))..":"..(K.Number(difficulty,0))..":"..maxPlayers
end

function M:EligibleScene()
    -- The regen event can arrive before the combat APIs agree on the new state.
    if self.loading or self.combatStarted or flag(call(InCombatLockdown)) ~= false
        or flag(call(UnitAffectingCombat,"player")) == true then return end
    return sceneKey()
end

local function zoneName(fn)
    local name=text(call(fn))
    if not name then return end
    name=name:match("^%s*(.-)%s*$")
    if name~="" and name~=UNKNOWN and name~="未知" and name:lower()~="unknown" then return name end
end

local function eligibleBoss()
    if flag(call(UnitExists,"target"))~=true
        or flag(call(UnitCanAttack,"player","target"))~=true
        or flag(call(UnitIsEnemy,"player","target"))~=true
        or flag(call(UnitIsPlayer,"target"))~=false
        or flag(call(UnitPlayerControlled,"target"))~=false
        or flag(call(UnitIsDeadOrGhost,"target"))~=false then return false end

    local level=K.Number(call(UnitLevel,"target"))
    if level~=-1 and level~=63 then return false end
    local classification=text(call(UnitClassification,"target"))
    if flag(call(UnitIsBossMob,"target"))==true or classification=="worldboss" then return true end
    for i=1,MAX_BOSS_FRAMES or 5 do
        if flag(call(UnitIsUnit,"target","boss"..i))==true then return true end
    end
    -- The client also uses -1 for hostile mobs far above the player's level.
    return level==-1 and (classification==nil or classification=="elite")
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
local function targetType()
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
    local words=kinds[id]
    if not name and words then return id,K.locale=="enUS" and words[#words] or words[1] end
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
        return L["请安装并启用 EUI 和 Forever 基础。"]
    end
    if call(e._Biome.Get,"enabled")~=true then return L["请在 EUI 的 Forever 基础启用「显示当前生物群系」。"] end
    return nil,ns
end
local function area()
    local _,ns=M:Dependency()
    if not ns or not zoneName(GetRealZoneText) then return end
    local subzone=call(GetSubZoneText)
    if not K.Plain(subzone) or type(subzone)~="string" then return end
    local current,list=call(ns and ns.CurrentBiomes)
    if not readable(current) or not readable(list) or not next(list) then return end
    local active,known,names={},{},{}
    for i,b in ipairs(list) do
        if not readable(b) or not text(b.name) or not positiveID(b.group) or not K.Plain(current[i]) then return end
        local selected=flag(current[i])
        if selected then names[#names+1]=b.name end
        local key=keys[b.group]
        if key then
            local token="BiomeText:"..key[1]
            local words=text(call(EllesmereUI.GameName,token))
            if words==token then words=key[2] end
            if not words and selected then return end
            for word in (words or ""):lower():gmatch("[^|]+") do
                known[word]=b.name
                if selected then active[word]=b.name end
            end
        end
    end
    return active,known,table.concat(names,"、")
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
local amount="%d+%.?%d*"
local function standaloneOutput(s)
    -- An unnamed multiplier is safe only when its antecedent describes one output stat.
    local zh=s:gsub("%s+",""):gsub("攻擊強度","攻击强度"):gsub("傷害","伤害")
        :gsub("^使你",""):gsub("^你的",""):gsub("^你",""):gsub("增加","提高")
        :gsub("點$",""):gsub("点$","")
    return zh:match("^攻击强度提高"..amount.."$") or zh:match("^%+"..amount.."攻击强度$")
        or zh:match("^造成的伤害提高"..amount.."%%$")
        or s:match("^%+%s*"..amount.." attack power$")
        or s:match("^increases? your attack power by "..amount.."$")
        or s:match("^increases? damage dealt by "..amount.."%%$")
        or s:match("^increases? the damage you deal by "..amount.."%%$")
end

local zhMultipliers={["两"]=true,["三"]=true,["四"]=true}
local enMultipliers={doubled=true,tripled=true,quadrupled=true}
local function multiplierRegion(s)
    local region,change=s:match("^在([^,]+),([^,]+)$")
    if region and (region:match("时$") or region:match("時$") or region:match("中$")) then
        change=change:gsub("^該","该"):gsub("變為","变为"):gsub("兩","两")
        local bonus=change:match("^该加成(.+)$") or change:match("^该效果(.+)$")
        if bonus=="翻倍" then return region end
        local factor=bonus and bonus:match("^变为(.+)倍$")
        local number=factor and tonumber(factor)
        if zhMultipliers[factor] or (number and factor:match("^"..amount.."$") and number>1) then return region end
    end
    local factor,place=s:match("^this effect is (%a+) in ([^,]+)$")
    if enMultipliers[factor] then return place end
end

local function biomeWord(s,word)
    local at=s:find(word,1,true)
    if at and (not word:match("^%a") or not
        (s:sub(at-1,at-1):match("%a") or s:sub(at+#word,at+#word):match("%a"))) then return at end
end

local function biomeMatch(s,groups,only,previousOutput)
    local inherited=only and previousOutput and multiplierRegion(s)
    for word,name in pairs(groups) do
        if inherited and biomeWord(inherited,word) then return name end
        local at=biomeWord(s,word)
        if at then
            if not only then return name end
            local before,after=s:sub(1,at-1),s:sub(at+#word)
            -- An extra region or comma can introduce an unrelated benefit.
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

local function eachEffect(raw,visit)
    local pieces={}
    -- Some clients put several explicitly labeled effects into one tooltip string.
    -- Preserve the punctuation and reset the antecedent at each new effect heading.
    local parts=raw:gsub("\r\n?","\n"):gsub("(\n+)","%1\1"):gsub("(。)","%1\1"):gsub("(；)","%1\1")
        :gsub("([.;]%s+)","%1\1")
    for part in parts:gmatch("[^\1]+") do
        if #pieces>0 and effect(part:lower():gsub("：",":")) then
            visit(table.concat(pieces):match("^%s*(.-)%s*$"))
            pieces={}
        end
        pieces[#pieces+1]=part
    end
    if #pieces>0 then visit(table.concat(pieces):match("^%s*(.-)%s*$")) end
end

local function addBiomeReasons(fullText,groups,only,add)
    -- Embedded line breaks can wrap a single sentence. Retain them in the display text.
    local body=fullText:lower():gsub("%s+"," "):gsub("：",":")
    if effect(body) then body=body:gsub("^[^:]*:%s*","",1) end
    body=body:gsub("。","\n"):gsub("；","\n"):gsub("%.%s+","\n")
    local previousOutput,reported=nil,{}
    for part in body:gmatch("[^\n;]+") do
        local clause=part:gsub("，",","):match("^%s*(.-)%s*$"):gsub("%.$","")
        -- A wrap can fall between any two Han characters. Keep English word boundaries.
        if clause:find("[\228-\233][\128-\191][\128-\191]") then clause=clause:gsub("%s+","") end
        local match=biomeMatch(clause,groups,only,previousOutput)
        if match and not reported[match] then
            add(match.." · "..fullText)
            reported[match]=true
        end
        previousOutput=only and standaloneOutput(clause)
    end
end

local function itemIcon(id,fixed)
    local icon=call(C_Item.GetItemIconByID,id)
    return positiveID(icon) or text(icon) or fixed and fixed.icon
end

function M:Scan(kind,label,groups,known)
    local db=K.db.undeadGear
    local equipRows,removeRows,seen={},{},{}
    local equipped={}
    for slot=1,19 do
        equipped[slot]=positiveID(call(GetInventoryItemID,"player",slot))
    end
    local wornIDs={}
    for _,id in pairs(equipped) do wornIDs[id]=true end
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
        if not worn and wornIDs[id] then return end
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
        local icon
        local function add(reason)
            if icon==nil then icon=itemIcon(id,fixed) or false end
            local action=worn and L["换下 · "] or L["换上 · "]
            local texture=icon and ("|T"..icon..":0|t ") or ""
            local row=action..(worn and L["身上 · "] or L["背包 · "])..texture..name.."  |cffffcf82"..reason.."|r"
            local rows=worn and removeRows or equipRows
            if not seen[row] then rows[#rows+1]=row;seen[row]=true end
        end
        local matching,removals={},{}
        local function keep(reason) matching[#matching+1]=reason end
        local function inactiveBiome(reason)
            removals[#removals+1]=L["当前群系不匹配 · "]..reason
        end
        local function inactiveTarget(reason)
            removals[#removals+1]=L["当前首领条件不匹配 · "]..reason
        end
        local matchedTarget=false
        local function inspectEffect(fullText)
            if groups then
                addBiomeReasons(fullText,groups,db.outputOnly,keep)
                if worn then addBiomeReasons(fullText,known,db.outputOnly,inactiveBiome) end
            end
            if not kind then return end
            local stats=fullText:lower():gsub("。","\n"):gsub("；","\n"):gsub("%.%s+","\n")
            for clause in stats:gmatch("[^\r\n;]+") do
                for k in pairs(kinds) do
                    if (k==kind or (worn and db.warn)) and versus(clause,k) then
                        if k==kind then
                            matchedTarget=true
                            if worn or db.suggest then keep(label.." · "..fullText) end
                        elseif worn and db.warn then
                            inactiveTarget(fullText)
                        end
                    end
                end
            end
        end
        for i=2,#lines do
            local line=lines[i]
            if not readable(line) or not K.Plain(line.leftText) or not K.Plain(line.type) then return end
            local raw=text(line.leftText)
            if raw then
                raw=raw:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
                if effect(raw:lower():gsub("：",":"),line.type) then eachEffect(raw,inspectEffect) end
            end
        end
        if fixed then
            local reason=L["亡灵专用 · #"]..id
            if kind==6 and not matchedTarget and (worn or db.suggest) then keep(reason)
            elseif worn and db.warn and kind and kind~=6 and #removals==0 then inactiveTarget(reason) end
        end
        if worn then
            if #matching==0 then for _,reason in ipairs(removals) do add(reason) end end
        else
            for _,reason in ipairs(matching) do add(reason) end
        end
    end
    for slot=1,19 do
        local id=equipped[slot]
        if id then inspect(id,true,nil,slot) end
    end
    if (groups and next(groups)) or (kind and db.suggest) then
        for bag=0,4 do
            for slot=1,K.Number(call(C_Container.GetContainerNumSlots,bag),0) do
                local id=positiveID(call(C_Container.GetContainerItemID,bag,slot))
                if id then inspect(id,false,bag,slot) end
            end
        end
    end
    table.sort(equipRows)
    table.sort(removeRows)
    local equip,remove=table.concat(equipRows,"\n"),table.concat(removeRows,"\n")
    if equip~="" and remove~="" then return equip.."\n\n"..remove end
    return equip..remove
end
local function createBody(frame)
    local body=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
    body:SetPoint("TOPLEFT",12,-10)
    body:SetJustifyH("LEFT")
    body:SetTextColor(1,1,1)
    body:SetWordWrap(true)
    if body.SetNonSpaceWrap then body:SetNonSpaceWrap(true) end
    return body
end

local function layoutBody(body,rows,names,preview)
    local size=K.Clamp(K.db.undeadGear.fontSize,10,32)
    local width=math.floor(math.min(UIParent:GetWidth()-40,math.max(430,size*32)))
    local title=preview and L["条件装备提醒 · 预览 · 点击收起"] or L["条件装备提醒 · 点击收起"]
    if names and names~="" then title=title.."  "..names end
    body:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE")
    body:SetWidth(width-24)
    body:SetText("|cffff879d"..title.."|r\n"..rows)
    return width,math.ceil(body:GetStringHeight())+22
end

local function previewRows()
    local example=knownUndeadGear[13209]
    local icon=itemIcon(13209,example)
    return L["换上 · "]..L["背包 · "].."|T"..icon..":0|t "..example.name..L["  |cffffcf82亡灵 · 对亡灵的攻击强度提高78点|r"]
end

function M:Create()
    if self.frame then return end
    local f=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    self.frame=f
    f:SetFrameStrata("HIGH")
    f:SetBackdrop({bgFile=K.media.solid,edgeFile=K.media.solid,edgeSize=1})
    f:SetBackdropColor(.025,.028,.04,.95)
    f:SetBackdropBorderColor(unpack(K.theme.accent))
    self.body=createBody(f)
    f:SetSize(layoutBody(self.body,previewRows(),nil,true))
    f:EnableMouse(true)
    f:SetScript("OnMouseUp",function()
        if K.Movers.editing then return end
        if self.previewing then
            self.previewing=nil
            f:Hide()
        else
            self:MuteReminder()
        end
    end)
    f:Hide()
    self.drag=K.Movers:Create(f,self,function() return K.db.undeadGear end,
        L["条件装备提醒"],"KzzConditionalGearMover",function() return K:CanConfigure() end)
    f:SetClampedToScreen(false)
    self.drag:Position()
end
function M:ResetPosition()
    local db=K.db.undeadGear
    db.point,db.relative,db.x,db.y="CENTER","CENTER",0,150
    self.drag:Position()
end

function M:Draw(rows,names)
    self.frame:SetSize(layoutBody(self.body,rows,names,self.previewing))
    self.frame:SetFrameStrata(self.previewing and "FULLSCREEN_DIALOG" or "HIGH")
    self.drag:Position()
    self.frame:Show()
end

function M:EditorModel()
    if not self:EligibleScene() then return {width=120,height=30} end
    self:Create()
    if not self.editorMeasure then
        self.editorMeasure=createBody(self.frame)
        self.editorMeasure:Hide()
    end
    local width,height=layoutBody(self.editorMeasure,previewRows(),nil,true)
    return {width=width,height=height,preview=true}
end

function M:DrawEditor(entry)
    if not entry.model.preview then
        if entry.gearBody then entry.gearBody:Hide() end
        return
    end
    entry.gearBody=entry.gearBody or createBody(entry.content)
    layoutBody(entry.gearBody,previewRows(),nil,true)
    entry.gearBody:Show()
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

function M:ClearMute()
    self.muteUntil=nil
    K:CancelAfter(muteKey)
end

function M:IsMuted()
    if not self.muteUntil then return false end
    if GetTime()>=self.muteUntil then self:ClearMute();return false end
    return true
end

function M:MuteReminder()
    self.muteUntil=GetTime()+muteSeconds
    self:Pause()
    K:After(muteKey,muteSeconds,function()
        self:ClearMute()
        self:Refresh()
    end)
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
        if self.muteUntil then return end
        local reason=self:Dependency()
        if reason~=last then last=reason;self:Schedule() end
    end)
end

function M:UpdateScope()
    local scope=self:EligibleScene()
    if self.scope~=scope then
        self:Pause()
        self.scope=scope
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
    local muted=self:IsMuted()
    if not self:UpdateScope() then return end
    if self.previewing then self:Draw(previewRows());return end
    if muted then return end
    local db=K.db.undeadGear
    if K.PlayerIsDead() or not eligibleBoss() then self.frame:Hide();return end
    local kind,label
    if db.target and (db.warn or db.suggest) then kind,label=targetType() end
    local groups,known,names
    if db.area then groups,known,names=area() end
    if not kind and not groups then self.frame:Hide();return end
    local rows=self:Scan(kind,label,groups,known)
    if rows=="" then self.frame:Hide();return end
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
        self:Pause()
    elseif event=="PLAYER_ENTERING_WORLD" then
        self.loading=nil
    elseif event=="PLAYER_TARGET_CHANGED" then
        self.pending,self.dataIDs,self.requested=nil,nil,{}
        if not self.previewing then self.frame:Hide() end
    end

    if self.muteUntil then self:IsMuted() end
    if not self:UpdateScope() then
        if event=="PLAYER_REGEN_ENABLED" and not self.loading and sceneKey() then
            self:Schedule()
        elseif event=="ZONE_CHANGED_NEW_AREA" then
            K:CancelAfter(refreshKey)
        end
        return
    end
    if self.muteUntil and not self.previewing then return end
    if not self:Enabled() then return end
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
    if not scope then
        K:CancelAfter(refreshKey)
        return
    end
    if scope==oldScope then self:WatchBiome() end
    self:Refresh()
end
K:RegisterModule("UndeadGear",nil,function() M:Apply() end)
