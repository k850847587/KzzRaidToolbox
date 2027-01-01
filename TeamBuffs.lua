local addonName,K=...
local L = K.L
local B={buttons={},states={},givers={},notified={},lastSent={},lookups={}}
K.TeamBuffs=B
local D=K.CharacterStats
local P=K.PallyPowerSync
local iconZoom=.30
local anchorCoordinates={TOPLEFT={0,1},TOP={.5,1},TOPRIGHT={1,1},LEFT={0,.5},CENTER={.5,.5},
    RIGHT={1,.5},BOTTOMLEFT={0,0},BOTTOM={.5,0},BOTTOMRIGHT={1,0}}
-- Names join the single and group buffs for readable data. Spell ranks select the native battleground icons.
local definitions={
    {key="mark",title=L["爪子"],class="DRUID",icon="Spell_Nature_Regeneration",
        ids={1126,5232,6756,5234,8907,9884,9885,21849,21850},
        names={{"野性印记","野性印記","Mark of the Wild"},{"野性赐福","野性賜福","Gift of the Wild"}}},
    {key="fortitude",title=L["耐力"],class="PRIEST",icon="Spell_Holy_WordFortitude",
        ids={1243,1244,1245,2791,10937,10938,21562,21564},
        names={{"真言术：韧","真言術：韌","Power Word: Fortitude"},{"坚韧祷言","堅韌禱言","Prayer of Fortitude"}}},
    {key="intellect",title=L["智力"],class="MAGE",icon="Spell_Holy_MagicalSentry",
        ids={1459,1460,1461,10156,10157,23028},
        names={{"奥术智慧","秘法智慧","Arcane Intellect"},{"奥术光辉","秘法光輝","Arcane Brilliance"}}},
    {key="spirit",title=L["精神"],class="PRIEST",icon="Spell_Holy_DivineSpirit",
        ids={14752,14818,14819,27841,27681},
        names={{"神圣之灵","神聖之靈","Divine Spirit"},{"精神祷言","精神禱言","Prayer of Spirit"}}},
    {key="kings",title=L["王者"],class="PALADIN",icon="Spell_Magic_MageArmor",
        ids={20217,25898},
        names={{"王者祝福","王者祝福","Blessing of Kings"},{"强效王者祝福","強效王者祝福","Greater Blessing of Kings"}}},
    {key="might",title=L["力量"],class="PALADIN",icon="Spell_Holy_FistOfJustice",
        ids={19740,19834,19835,19836,19837,19838,25291,25782,25916},
        names={{"力量祝福","力量祝福","Blessing of Might"},{"强效力量祝福","強效力量祝福","Greater Blessing of Might"}}},
    {key="wisdom",title=L["智慧"],class="PALADIN",icon="Spell_Holy_SealOfWisdom",
        ids={19742,19850,19852,19853,19854,25290,25894,25918},
        names={{"智慧祝福","智慧祝福","Blessing of Wisdom"},{"强效智慧祝福","強效智慧祝福","Greater Blessing of Wisdom"}}},
}
-- Shared aura families include frame-only reminders without changing the
-- seven self-buff icons, their preview or whisper rules.
local auraDefinitions={unpack(definitions)}
auraDefinitions[#auraDefinitions+1]={key="thorns",title=L["荆棘术"],class="DRUID",icon="Spell_Nature_Thorns",
    names={{"荆棘术","荊棘術","Thorns"}}}
local byName,byKey={},{}
for _,def in ipairs(auraDefinitions) do
    byKey[def.key]=def
    for _,aliases in ipairs(def.names) do for _,name in ipairs(aliases) do byName[name]=def end end
end
B.definitions=definitions
B.auraDefinitions=auraDefinitions
local function number(v)
    if K.Plain(v) and type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end
end
local function text(v) if K.Plain(v) and type(v)=="string" and v~="" then return v end end
local casterClasses={MAGE=true,WARLOCK=true,PRIEST=true}
local noManaClasses={WARRIOR=true,ROGUE=true}
local blessingKeys={"kings","might","wisdom"}
local otherBlessing={class="PALADIN",key="other"}
local function needsBuff(key,class,mode)
    if noManaClasses[class] then return key~="intellect" and key~="spirit" and key~="wisdom" end
    if key=="might" then return not casterClasses[class] and (mode=="melee" or mode=="ranged") end
    return key~="spirit" or class~="HUNTER"
end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...);if ok then return a,b end
end
local function fighting()
    if InCombatLockdown() then return true end
    local combat=call(UnitAffectingCombat,"player")
    if not K.Plain(combat) then return false,true end
    return combat==true
end
local function flying() return K.Travel and K.Travel.blocked end
local function suspended()
    local combat,unknown=fighting()
    return combat or unknown or flying()
end
local function inScope()
    local grouped=call(IsInGroup)
    if not K.Plain(grouped) then return false end
    if grouped==false then B.blessingOwners=nil;B.lastGroupSent=nil end
    if grouped~=true then return false end
    local inside,kind=call(IsInInstance)
    kind=text(kind)
    return K.Plain(inside) and inside==true and (kind=="party" or kind=="raid" or kind=="pvp"),kind
end
local function deadOrGhost()
    if type(UnitIsDeadOrGhost)=="function" then
        local dead=call(UnitIsDeadOrGhost,"player")
        if K.Plain(dead) and type(dead)=="boolean" then return dead end
        return
    end
    local ghost=call(UnitIsGhost,"player")
    if K.Plain(ghost) then return K.PlayerIsDead() or ghost==true end
end
local function whisperInInstance(kind)
    return kind=="party" or kind=="raid"
end
local function groupRequestChannel(kind)
    if not whisperInInstance(kind) then return end
    local grouped=call(IsInGroup)
    if not K.Plain(grouped) or grouped~=true then return end
    local instance=LE_PARTY_CATEGORY_INSTANCE and call(IsInGroup,LE_PARTY_CATEGORY_INSTANCE)
    if K.Plain(instance) and instance==true then return "INSTANCE_CHAT" end
    local raid=call(IsInRaid)
    if K.Plain(raid) and type(raid)=="boolean" then return raid and "RAID" or "PARTY" end
end
local function reviveInstance()
    local grouped=call(IsInGroup)
    if not K.Plain(grouped) or grouped~=true then return end
    local area,name=K:MonitorArea()
    if whisperInInstance(area) then return name or true end
end
function B:CanRun()
    if deadOrGhost()==true or K.PlayerIsDead() then self:Pause();return false,L["死亡期间暂停团队 Buff 监控。"] end
    local combat,unknown=fighting()
    if combat and not K.db.teamBuffs.showInCombat then self:Pause();return false,L["战斗中暂停团队 Buff 监控。"] end
    if flying() then
        if self.active and not K.db.teamBuffs.locked then
            self.paused=false;self.layoutPreview=true;self.dormant=false;return true
        end
        self:Pause();return false,L["飞行途中暂停团队 Buff 监控。"]
    end
    if unknown then self:Pause();return false,L["战斗状态暂不可读，已暂停团队 Buff 监控。"] end
    if self.paused then return false,L["团队 Buff 监控已暂停。"] end
    local inInstance,kind=inScope()
    if not inInstance then
        if self.active and not K.db.teamBuffs.locked then
            self.layoutPreview=true;self.dormant=false;return true
        end
        self.layoutPreview=nil;self:WaitForScope();return false,L["仅在组队且位于副本或战场时显示。"]
    end
    self.layoutPreview=nil
    self.dormant=false
    return true,nil,kind
end
local function restricted(allowCombat)
    if suspended() and not allowCombat then return true end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok,value=pcall(C_Secrets.ShouldAurasBeSecret)
        return not ok or not K.Plain(value) or value~=false
    end
    return false
end
local function fullName(unit)
    local name,realm=call(UnitFullName or UnitName,unit)
    name,realm=text(name),text(realm)
    if not name then return nil end
    return realm and name.."-"..realm or name
end
local function better(old,new,def)
    if not old then return new end
    if def.class=="PALADIN" and old.appliedAt and new.appliedAt and old.appliedAt~=new.appliedAt then
        return new.appliedAt>old.appliedAt and new or old
    end
    if old.expires==0 or new.expires==nil then return old end
    if new.expires==0 or not old.expires or new.expires>old.expires then return new end
    return old
end

function B:BuildRoster()
    if not self:CanRun() then self.rosterDirty=true;return end
    if self.layoutPreview then return end
    local roster,guids,classes={},{},{}
    local paladinCount,onlyPaladin=0,nil
    local function add(unit)
        local guid=text(call(UnitGUID,unit))
        local _,class=call(UnitClass,unit);class=text(class)
        if not guid or not class or guids[guid] then return end
        local connected=call(UnitIsConnected,unit)
        local entry={unit=unit,guid=guid,class=class,name=fullName(unit),online=K.Plain(connected) and connected==true}
        roster[#roster+1]=entry;guids[guid]=entry
        if class=="PALADIN" then paladinCount=paladinCount+1;onlyPaladin=entry end
        if entry.online then classes[class]=(classes[class] or 0)+1 end
    end
    local raid=call(IsInRaid)
    local count=math.floor(K.Clamp(number(call(GetNumGroupMembers)) or 0,0,40))
    if K.Plain(raid) and raid==true then
        for i=1,count do add("raid"..i) end
    else
        add("player")
        for i=1,math.min(4,math.max(0,count-1)) do add("party"..i) end
    end
    self.roster,self.byGUID,self.classes=roster,guids,classes
    self.playerGUID=text(call(UnitGUID,"player"));self.rosterDirty=false
    self.rosterComplete=#roster==count and guids[self.playerGUID]~=nil
    local _,class=call(UnitClass,"player");self.playerClass=text(class)
    self.onlyPaladin=paladinCount==1 and self.rosterComplete and onlyPaladin or nil
    if P then P:ApplyRoster(roster,self.rosterComplete,self.playerGUID,self.playerClass,paladinCount) end
    -- A partial roster or a disconnect does not mean the paladin left.
    if self.rosterComplete and self.blessingOwners then
        for key,guid in pairs(self.blessingOwners) do
            if not guids[guid] then self.blessingOwners[key]=nil end
        end
    end
    -- Store giver GUIDs, never raid indices that can be reassigned.
    for key,guid in pairs(self.givers) do if not guids[guid] then self.givers[key]=nil end end
    for guid in pairs(self.lastSent) do if not guids[guid] then self.lastSent[guid]=nil end end
    self:WatchProfile()
end
local healerClasses={DRUID=true,PRIEST=true,PALADIN=true,SHAMAN=true}
local function singleBlessing(mode)
    if mode~="heal" then return "kings" end
    local _,kind=call(IsInInstance)
    return text(kind)=="pvp" and "kings" or "wisdom"
end
function B:WatchProfile()
    local paladins=self.classes.PALADIN or 0
    local needsProfile=healerClasses[self.playerClass] or self.playerClass=="HUNTER" and paladins>=2
    if not self.dormant and paladins>0 and needsProfile and not suspended() then
        if not self.onProfile then self.onProfile=function()
            if not B.active or B.paused or B.dormant or suspended() then return end
            local mode=D:GetProfile().autoMode
            if mode~=B.mode then B.mode=mode;B:Queue() end
        end end
        D:Subscribe(self,self.onProfile)
        self.mode=D:GetProfile().autoMode
    else
        if not fighting() then self.mode=nil end
        D:Unsubscribe(self)
    end
end
function B:Selection()
    local list={}
    local paladins=(self.classes or {}).PALADIN or 0
    local physical=needsBuff("might",self.playerClass,self.mode)
    for _,def in ipairs(definitions) do
        local include=(self.classes or {})[def.class]
        if def.class=="PALADIN" and paladins==1 then
            include=def.key==singleBlessing(self.mode)
        elseif def.key=="might" then include=paladins>=2
        elseif def.key=="wisdom" then include=paladins>=3 or paladins==2 and not physical end
        if include and include~=0 and needsBuff(def.key,self.playerClass,self.mode) then list[#list+1]=def end
    end
    return list
end
function B:PrepareLookups()
    if suspended() then return end
    for _,def in ipairs(auraDefinitions) do
        local lookups,seen,covered,complete={},{},{},true
        for variant,aliases in ipairs(def.names) do
            for _,alias in ipairs(aliases) do
                local info=call(C_Spell and C_Spell.GetSpellInfo,alias)
                if K.Plain(info) and type(info)=="table" then
                    local name,id=text(info.name),number(info.spellID)
                    if name and id and byName[name]==def then
                        covered[variant]=true
                        if not seen[name] then seen[name]=true;lookups[#lookups+1]={name=name,id=id} end
                    end
                end
            end
            if not covered[variant] then complete=false end
        end
        self.lookups[def.key]={entries=lookups,complete=complete}
    end
    self.lookupsReady=true
end
local function sameAura(entry,previous)
    return previous and previous.present and (entry.instanceID or entry.expires)
        and entry.instanceID==previous.instanceID and entry.name==previous.name and entry.expires==previous.expires
end
local function observeBlessing(self,observed,def,entry)
    local guid=entry.giver
    local member=guid and self.byGUID[guid]
    if not member or member.class~="PALADIN" then return end
    -- A short blessing may overlap an older one. Once superseded, that exact
    -- older aura must not reclaim the paladin on the next scan.
    local previous=self.states[def.key]
    if sameAura(entry,previous) and previous.giver==guid and previous.superseded then
        entry.superseded=true
        return
    end
    entry.blessing=def.key
    local prior=observed[guid]
    if not prior or (entry.appliedAt or 0)>(prior.appliedAt or 0)
        or (entry.appliedAt==prior.appliedAt and (entry.instanceID or 0)>(prior.instanceID or 0)) then
        if prior and prior.blessing~=entry.blessing then prior.superseded=true end
        observed[guid]=entry
    elseif prior.blessing~=entry.blessing then
        entry.superseded=true
    end
end
function B:Entry(aura,readSource,unit,def)
    local name=text(aura.name)
    def=def or (name and byName[name])
    if not def then return nil end
    local source=readSource~=false and text(aura.sourceUnit)
    local giver=source and text(call(UnitGUID,source)) or nil
    local instanceID=number(aura.auraInstanceID)
    if not giver and readSource~=false and def.class=="PALADIN" and instanceID and unit then
        local auras=C_UnitAuras
        giver=text(call(auras and auras.GetAuraCasterGUID,unit,instanceID))
    end
    local duration,expires=number(aura.duration),number(aura.expirationTime)
    local appliedAt=expires and expires>0 and duration and duration>0 and expires-duration or nil
    return def,{known=true,present=true,name=name,icon=number(aura.icon),duration=duration,
        expires=expires,instanceID=instanceID,appliedAt=appliedAt,giver=giver}
end
-- Shared name-based reader. Consumers own their visibility and saved state.
function B:ReadUnitAuras(unit,list,readSource,observed)
    local states={}
    local allowCombat=unit=="player" and K.db.teamBuffs.showInCombat and fighting() and not flying()
    if suspended() and not allowCombat then return states end
    if #list==0 then return states end
    local wanted={};for _,def in ipairs(list) do wanted[def.key]=true end
    if not restricted(allowCombat) and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local complete,unknown=false,false
        -- Unreadable entries stay unknown and use the client's native slots.
        -- One helpful-only name scan per merged event, never in restricted combat.
        for i=1,256 do
            local ok,aura=pcall(C_UnitAuras.GetAuraDataByIndex,unit,i,"HELPFUL")
            if not ok or not K.Plain(aura) then unknown=true;break end
            if aura==nil then complete=true;break end
            if type(aura)~="table" or (canaccesstable and not canaccesstable(aura)) or not text(aura.name) then unknown=true
            else
                local name=text(aura.name)
                local match=name and byName[name]
                -- Other blessings can release a binding without adding an icon or a whisper.
                if observed and not match and (name:match("祝福$") or name:match("^Blessing of ")
                    or name:match("^Greater Blessing of ")) then match=otherBlessing end
                if match and (wanted[match.key] or (observed and match.class=="PALADIN")) then
                    local def,entry=self:Entry(aura,readSource,unit,match)
                    if observed and def.class=="PALADIN" then observeBlessing(self,observed,def,entry) end
                    if wanted[def.key] then states[def.key]=better(states[def.key],entry,def) end
                end
            end
        end
        for _,def in ipairs(list) do states[def.key]=states[def.key] or {known=complete and not unknown,present=false} end
    else
        -- Query only names explicitly allowed by the per-spell secret predicate.
        for _,def in ipairs(list) do
            local lookup=self.lookups[def.key]
            local complete=lookup and lookup.complete or false
            if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
                and C_Secrets and C_Secrets.ShouldSpellAuraBeSecret) then complete=false
            else
                for _,query in ipairs(lookup and lookup.entries or {}) do
                    local ok,secret=pcall(C_Secrets.ShouldSpellAuraBeSecret,query.id)
                    if not ok or not K.Plain(secret) or secret~=false then complete=false
                    else
                        local success,aura=pcall(C_UnitAuras.GetAuraDataBySpellName,unit,query.name,"HELPFUL")
                        if not success or not K.Plain(aura) then complete=false
                        elseif aura~=nil then
                            if type(aura)~="table" or (canaccesstable and not canaccesstable(aura)) then complete=false
                            else
                                local found,entry=self:Entry(aura,readSource,unit)
                                if found==def then
                                    if observed and def.class=="PALADIN" then observeBlessing(self,observed,def,entry) end
                                    states[def.key]=better(states[def.key],entry,def)
                                else complete=false end
                            end
                        end
                    end
                end
            end
            states[def.key]=states[def.key] or {known=complete,present=false}
        end
    end
    return states
end
local function rememberBlessings(self,observed,states)
    local owners=self.blessingOwners or {}
    self.blessingOwners=owners
    -- Release before claiming so that A and B can swap in a single UNIT_AURA batch.
    for key,guid in pairs(owners) do
        local cast=observed[guid]
        if cast and cast.blessing~=key then owners[key]=nil end
    end
    for _,key in ipairs(blessingKeys) do
        local cast=states[key]
        local latest=cast and observed[cast.giver]
        if not owners[key] and latest and latest.blessing==key then
            owners[key]=cast.giver
        end
    end
end
function B:ReadAuras(list)
    if not self:CanRun() then return {} end
    if self.layoutPreview then return {} end
    local reads=list
    if (self.classes.PALADIN or 0)>0 and not noManaClasses[self.playerClass] then
        reads={unpack(list)}
        local included={}
        for _,def in ipairs(list) do included[def.key]=true end
        for _,key in ipairs(blessingKeys) do
            if not included[key] then reads[#reads+1]=byKey[key] end
        end
    end
    local observed=self.rosterComplete and self.classes.PALADIN and {} or nil
    local states=self:ReadUnitAuras("player",reads,true,observed)
    if observed then rememberBlessings(self,observed,states) end
    for _,def in ipairs(reads) do
        local key=def.key
        local entry=states[key] or {known=false}
        if entry.known then
            if entry.present then
                local previous=self.states[key]
                if def.class=="PALADIN" and not entry.giver and sameAura(entry,previous) then
                    entry.giver=previous.giver
                    entry.superseded=previous.superseded
                end
                self.givers[key]=entry.giver
            end
        else
            -- Keep the last readable state for display and suppress requests
            -- until the current aura can be read.
            local previous=self.states[key]
            if previous then entry=K.Copy(previous);entry.known=false;states[key]=entry end
        end
    end
    return states
end

function B:Recipient(def)
    if def.class=="PALADIN" then
        if not self.rosterComplete then return nil,L["队伍名单尚未完整，暂时无法确认祝福提供者。"] end
        if self.onlyPaladin then
            if def.key~=singleBlessing(self.mode) then return nil,L["单骑士时，战场内所有职业只请求王者。战场外治疗请求智慧，其他天赋请求王者。"] end
            local member=self.onlyPaladin
            if member.online and member.name then return member,nil,L["单骑士"] end
            return nil,L["队内骑士暂时无法联系。"]
        end
        -- A complete roster with multiple paladins can request unresolved blessings in group chat.
        local ownPaladin=self.playerClass=="PALADIN" and 1 or 0
        local canRequestGroup=(self.classes.PALADIN or 0)>ownPaladin
        local owner=self.blessingOwners and self.blessingOwners[def.key]
        if P then
            local assigned,reason,unresolved=P:Provider(def.key,self.roster or {},owner)
            if assigned then return assigned,nil,"PallyPower" end
            if reason then return nil,reason,nil,unresolved and canRequestGroup end
        end
        local member=owner and self.byGUID[owner]
        if member and member.class=="PALADIN" then
            if member.name then
                if member.online then return member,nil,L["实际施法"] end
                return nil,member.name..L["（施法者暂离线）"]
            end
            return nil,L["队内骑士暂时无法联系。"]
        end
        return nil,L["尚未识别施法者或同步到这项祝福的分配。"],nil,canRequestGroup
    end
    local giver=self.givers[def.key]
    local member=giver and (self.byGUID or {})[giver]
    if member and member.online and member.name then return member end
    -- Other families retain their current group-only fallback. Prefer another
    -- player when the local character is also eligible.
    local own
    for _,candidate in ipairs(self.roster or {}) do
        if candidate.class==def.class and candidate.online and candidate.name then
            if candidate.guid~=self.playerGUID then return candidate end
            own=candidate
        end
    end
    if own then return own end
    return nil,L["队伍中没有可联系的给予者。"]
end
function B:Cycle(state)
    return (state.giver or "?")..":"..(state.name or "?")..":"..tostring(math.floor((state.expires or 0)+.5))
end
local function chatRestricted()
    if K.Chat and K.Chat.Locked and K.Chat:Locked() then return true end
    local check=C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if type(check)~="function" then return false end
    local ok,locked=pcall(check)
    return not ok or not K.Plain(locked) or locked==true
end
function B:GetWhisperSender()
    if self.sendDisabled or chatRestricted() then return end
    local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    if type(send)=="function" then return send end
end
local function draftRequest(channel,name,message)
    local util=ChatFrameUtil
    local choose=util and util.ChooseBoxForSend or ChatEdit_ChooseBoxForSend
    local edit=call(choose) or ChatFrame1EditBox
    if not edit then
        return false,L[name and "游戏当前无法打开密语输入框。" or "游戏当前无法打开聊天输入框。"]
    end
    -- Let the client parse the whisper and initialize the same state as a typed /w.
    -- The slash parser splits names at spaces, so keep the direct path for those.
    if name and util and util.SendTellWithMessage and not name:find("%s") then
        local ok,ready=pcall(function()
            if util.SendTellWithMessage(name,message)==false then return false end
            local active=util.GetActiveWindow and util.GetActiveWindow() or edit
            if active.HasFocus and not active:HasFocus() then return false end
            if active.GetChatType and active.GetTellTarget then
                local kind,target=active:GetChatType(),active:GetTellTarget()
                if K.Plain(kind) and K.Plain(target) and (kind~="WHISPER" or target~=name) then
                    if not active.GetText or active:GetText()==message then active:SetText("") end
                    return false
                end
            end
            return true
        end)
        if not ok or not ready then return false,L["游戏当前无法填写密语。"] end
        return true,L["已填入密语，按回车发送。"]
    end
    local activate=util and util.ActivateChat or ChatEdit_ActivateChat
    local ok=pcall(function()
        if activate then activate(edit) else edit:Show();edit:SetFocus() end
        if edit.SetChatType then edit:SetChatType(channel) else edit:SetAttribute("chatType",channel) end
        if name then
            -- Set the recipient directly so character surnames with spaces stay intact.
            if edit.SetTellTarget then edit:SetTellTarget(name) else edit:SetAttribute("tellTarget",name) end
        end
        edit:SetText(message)
        if edit.UpdateHeader then edit:UpdateHeader() else call(ChatEdit_UpdateHeader,edit) end
        if edit.SetCursorPosition then edit:SetCursorPosition(#message) end
    end)
    if not ok then return false,L[name and "游戏当前无法填写密语。" or "游戏当前无法填写队伍请求。"] end
    return true,L[name and "已填入密语，按回车发送。" or "已填入队伍请求，按回车发送。"]
end
function B:LastRequest(member)
    if member then return self.lastSent[member.guid] end
    return self.lastGroupSent
end
function B:Send(member,defs,automatic)
    if not self.active or self.previewUntil or self.layoutPreview then return false,L["当前为预览，不会发送密语。"] end
    if automatic and suspended() then return false end
    local ready,reason,kind=self:CanRun()
    if not ready then return false,reason end
    if self.layoutPreview then return false,L["当前为预览，不会发送密语。"] end
    if self.rosterDirty or not member then self:BuildRoster() end
    local channel,name
    if member then
        local current=(self.byGUID or {})[member.guid]
        local connected=current and call(UnitIsConnected,current.unit)
        -- Revalidate the recipient before sending in case roster tokens changed.
        if not current or text(call(UnitGUID,current.unit))~=member.guid or not K.Plain(connected)
            or connected~=true or fullName(current.unit)~=member.name then
            self.rosterDirty=true;return false,L["给予者已离队或暂时无法联系。"]
        end
        if member.guid==self.playerGUID then return false,L["这个 Buff 可以由你自己补。"] end
        channel,name="WHISPER",member.name
    else
        channel=groupRequestChannel(kind)
        if not channel then return false,L["仅在五人本和团队副本中通过队伍频道请求祝福。"] end
    end
    for _,def in ipairs(defs) do
        if def.class=="PALADIN" or not member then
            local recipient,reason,_,requestGroup=self:Recipient(def)
            if member then
                if not recipient or recipient.guid~=member.guid then
                    return false,reason or L["请向已识别的队内来源者请求祝福。"]
                end
            elseif recipient or not requestGroup then
                return false,reason or L["请向已识别的队内来源者请求祝福。"]
            end
        end
    end
    local now=GetTime()
    local last=self:LastRequest(member)
    if last and now-last<10 then
        return false,L[member and "刚刚已向该玩家请求，请稍候。" or "刚刚已在队伍频道请求，请稍候。"]
    end
    local names={}
    for _,def in ipairs(defs) do names[#names+1]=def.names[1][K.auraNameIndex] end
    local message=L["麻烦补一下"]..table.concat(names,L["、"])..L["，谢谢！"]
    local send=self:GetWhisperSender()
    if not send then
        if automatic then return false end
        return draftRequest(channel,name,message)
    end
    self.sending,self.blockedDuringSend=true,false
    local ok,result=pcall(send,message,channel,nil,name)
    self.sending=false
    if not ok or not K.Plain(result) or result==false or self.blockedDuringSend then
        self.sendDisabled=true
        if automatic then
            K:Print(L["客户端暂停了团队 Buff 自动请求。左键可填写手动请求。"])
            return false
        end
        return draftRequest(channel,name,message)
    end
    if member then self.lastSent[member.guid]=now else self.lastGroupSent=now end
    -- Clicking also satisfies the automatic request for this aura cycle.
    for _,def in ipairs(defs) do
        local state=self.states[def.key]
        if state and state.known then
            if state.present then self.notified[def.key]=self:Cycle(state)
            elseif self.reviveRequest then self.reviveRequest.requested[def.key]=true end
        end
    end
    return true
end
function B:Click(key)
    if not self:CanRun() then return end
    if self.previewUntil or self.layoutPreview then return end
    self.rosterDirty=true;self:Refresh(true)
    local def=byKey[key]
    local selected=false
    for _,entry in ipairs(self.list or {}) do if entry==def then selected=true;break end end
    if not selected then return end
    local member,reason,_,requestGroup=self:Recipient(def)
    if not member and not requestGroup then K:Print(reason);return end
    local _,hint=self:Send(member,{def},false)
    if hint then K:Print(hint) end
end
function B:TrackInstanceDeath()
    local instance=K.db.teamBuffs.reviveWhisper and reviveInstance()
    self.reviveRequest=instance and {instance=instance,requested={}} or nil
end

function B:PendingRevive(now)
    local request=self.reviveRequest
    if not request or deadOrGhost()~=false then return end
    local instance=reviveInstance()
    if not instance or (instance~=true and request.instance~=true and instance~=request.instance)
        or (request.deadline and now>=request.deadline) then
        self.reviveRequest=nil
        return
    end
    if not request.readyAt then
        -- Let the resurrected player's auras and the roster settle after combat.
        request.readyAt=now+1.2
        request.deadline=request.readyAt+12
        request.nextCheck=request.readyAt
    end
    return request
end

function B:AutoRequests()
    local db=K.db.teamBuffs
    if not (db.autoWhisper or self.reviveRequest) or (K.Movers and K.Movers.editing) then return end
    if self.paused or suspended() or self.previewUntil or self.layoutPreview then return end
    local ready,_,kind=self:CanRun()
    if not ready or self.layoutPreview then return end
    if not whisperInInstance(kind) then self.reviveRequest=nil;return end
    local now=GetTime()
    local revive=self:PendingRevive(now)
    if revive and now<revive.readyAt then return end
    local sender=self:GetWhisperSender()
    local expire=db.autoWhisper and sender
    if not expire and not revive then return end

    local groups,order={},{}
    local groupChannel=groupRequestChannel(kind)
    local waiting=false
    for _,def in ipairs(self.list or {}) do
        local state=self.states[def.key]
        local checkMissing=revive and not revive.requested[def.key]
        local readable=state and state.known
        local missing=checkMissing and readable and state.present==false
        local cycle
        if expire and readable and state.present and state.expires and state.expires>now and state.expires-now<=30 then
            cycle=self:Cycle(state)
            if self.notified[def.key]==cycle then cycle=nil end
        end
        if checkMissing and not readable then waiting=true end
        if missing or cycle then
            local member,_,_,requestGroup=self:Recipient(def)
            if (member and member.guid~=self.playerGUID) or (requestGroup and groupChannel) then
                local key=member and member.guid or "group"
                local group=groups[key]
                if not group then group={member=member,defs={}};groups[key]=group;order[#order+1]=group end
                group.defs[#group.defs+1]=def
                group.missing=group.missing or missing
            elseif missing and not member then waiting=true
            elseif cycle and def.class~="PALADIN" then self.notified[def.key]=cycle end
        end
    end

    local nextCheck=revive and revive.deadline
    for _,group in ipairs(order) do
        local canSend=sender and not self.sendDisabled
        local last=group.missing and self:LastRequest(group.member)
        if canSend and last and now-last<10 then
            waiting=true
            nextCheck=math.min(nextCheck,last+10+.05)
        else
            local sent=canSend and self:Send(group.member,group.defs,true)
            if group.missing and not sent then
                waiting=true
                if not sender and not revive.restrictionHint then
                    revive.restrictionHint=true
                    K:Print(L["复活补 Buff 的自动请求暂受限制，左键缺失图标可填写请求。"])
                end
            end
        end
    end
    if revive and self.reviveRequest==revive then
        if waiting then revive.nextCheck=nextCheck else self.reviveRequest=nil end
    end
end

function B:Create()
    if self.frame then return end
    self.frame=CreateFrame("Frame","KzzRaidToolboxTeamBuffs",UIParent)
    self.frame:SetFrameStrata("MEDIUM");self.frame:Hide()
    self.drag=K.Movers:Create(self.frame,self,function() return K.db.teamBuffs end,
        L["团队 Buff 监控"],"KzzRaidToolboxTeamBuffsMover",function() return not fighting() end)
    local finish=self.drag.Finish
    self.drag.Finish=function(controller)
        local moved=B.moving
        finish(controller)
        if moved then B:Anchor() end
    end
    for _,def in ipairs(definitions) do
        local button=CreateFrame("Button",nil,self.frame)
        button.buffDefinition=def
        button:RegisterForClicks("LeftButtonUp")
        button.icon=button:CreateTexture(nil,"ARTWORK");button.icon:SetAllPoints(button)
        -- Match FA/WA icon zoom: texture span = 1 - 0.5 * zoom.
        local inset=.25*iconZoom
        button.icon:SetTexCoord(inset,1-inset,inset,1-inset)
        button.time=button:CreateFontString(nil,"OVERLAY","GameFontNormal");button.time:SetPoint("BOTTOM",0,2)
        button:SetScript("OnClick",function() B:Click(def.key) end)
        button:SetScript("OnEnter",function(owner) B:Tooltip(owner,def) end)
        button:SetScript("OnLeave",function() B.tooltipOwner=nil;if GameTooltip then GameTooltip:Hide() end end)
        button:Hide();self.buttons[def.key]=button
    end
end
function B:Anchor()
    if self.moving or not self.frame then return end
    local db=K.db.teamBuffs
    K.Movers:AnchorBottomLeft(self.frame,db);self.drag:Position()
end
local function minuteFormatter()
    if not B.minuteFormatter then
        local formatter=C_StringUtil.CreateNumericRuleFormatter()
        formatter:SetBreakpoints({{threshold=0,format="%dM",step=60,
            rounding=Enum.NumericRuleFormatRounding.Up,components={{div=60}}}})
        B.minuteFormatter=formatter
    end
    return B.minuteFormatter
end

B.MinuteFormatter=minuteFormatter

function B:PrepareNative()
    if self.nativeUnavailable then return false end
    if self.nativeContainer then return true end
    self.nativeUnavailable=true
    if C_AddOns then call(C_AddOns.LoadAddOn,"Blizzard_AuraContainer") end
    local host,container
    local ok=pcall(function()
        host=CreateFrame("Frame",nil,self.frame)
        host:SetAllPoints(self.frame)
        host:EnableMouse(false)
        container=CreateFrame("AuraContainer",nil,host,"CustomAuraContainerTemplate")
        container:SetAllPoints(host)
        container:SetFrameLevel(self.frame:GetFrameLevel()+16)
        container:EnableMouse(false)
        container:Hide()
        container:SetEnabled(false)
        if container.SetAuraProcessingPolicy and CustomAuraContainerAuraProcessingPolicy then
            container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
        end
        local inset=.25*iconZoom
        local path=GameFontNormal:GetFont()
        local color=NORMAL_FONT_COLOR or {r=1,g=.82,b=0}
        local formatter=call(minuteFormatter)
        for _,def in ipairs(definitions) do
            local button=self.buttons[def.key]
            local ids={}
            for _,id in ipairs(def.ids) do ids[id]=true end
            container:AddAuraSlot(def.key,"HELPFUL",{
                candidateFilters={includeSpellIDs=ids},
                initializeFrame=function(aura)
                    -- The client owns the adopted button and its duration after setup.
                    aura:SetAllPoints(button)
                    aura:SetFrameLevel(container:GetFrameLevel()+1)
                    aura:EnableMouse(false)
                    local cover=aura:CreateTexture(nil,"BACKGROUND")
                    cover:SetAllPoints(aura)
                    cover:SetColorTexture(0,0,0,1)
                    local icon=aura:CreateTexture(nil,"ARTWORK")
                    icon:SetAllPoints(aura)
                    icon:SetTexCoord(inset,1-inset,inset,1-inset)
                    aura:SetIcon(icon)
                    local time=aura:CreateFontString(nil,"OVERLAY","GameFontNormal")
                    time:SetPoint("BOTTOM",0,2)
                    time:SetFont(path,14,"THICKOUTLINE")
                    time:SetTextColor(color.r,color.g,color.b)
                    if not formatter or not pcall(aura.SetDurationText,aura,time,{textFormatter=formatter}) then
                        aura:SetDurationText(time)
                    end
                end,
            })
            container:SetAuraSlotEnabled(def.key,false)
            if container.SetAuraSlotSortMethod and AuraContainerSortMethod and AuraContainerSortDirection then
                container:SetAuraSlotSortMethod(def.key,AuraContainerSortMethod.ExpirationOnly,AuraContainerSortDirection.Reverse)
            end
        end
        container:SetUnit("player")
    end)
    if not ok then
        if container then call(container.SetEnabled,container,false) end
        if host then host:Hide() end
        return false
    end
    self.nativeHost,self.nativeContainer,self.nativeSlots=host,container,{}
    self.nativeUnavailable=nil
    return true
end

function B:StopNative()
    if not self.nativeEnabled then return end
    self.nativeHost:Hide()
    call(self.nativeContainer.Hide,self.nativeContainer)
    call(self.nativeContainer.SetEnabled,self.nativeContainer,false)
    self.nativeEnabled=false
end

function B:UpdateNative(wanted,fontSize)
    if not wanted or not next(wanted) then self:StopNative();return end
    if not self:PrepareNative() then return end
    if self.nativeFontSize~=fontSize then
        self.nativeHost:SetScale(fontSize/14)
        self.nativeFontSize=fontSize
    end
    local container=self.nativeContainer
    local ok=pcall(function()
        for _,def in ipairs(definitions) do
            local enabled=wanted[def.key]==true
            if enabled~=(self.nativeSlots[def.key]==true) then
                container:SetAuraSlotEnabled(def.key,enabled)
                self.nativeSlots[def.key]=enabled
            end
        end
        if not self.nativeEnabled then
            self.nativeEnabled=true
            container:SetEnabled(true)
            container:Show()
            self.nativeHost:Show()
        end
    end)
    if not ok then
        self:StopNative()
        self.nativeUnavailable=true
    end
end

function B:BindTime(button,state)
    if button.binding then button.binding:SetEnabled(false) end
    button.time:SetText("")
    if self.layoutPreview then return end
    if not state.present then return end
    if state.expires==0 then button.time:SetText("∞");return end
    if not state.expires or not state.duration or state.duration<=0 then button.time:SetText("?");return end
    if not button.binding and C_DurationUtil and C_DurationUtil.CreateDurationTextBinding
        and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum and Enum.DurationTextBindingProperty
        and Enum.NumericRuleFormatRounding then
        local ok=pcall(function()
            local formatter=minuteFormatter()
            button.duration=C_DurationUtil.CreateDuration()
            button.binding=C_DurationUtil.CreateDurationTextBinding()
            button.binding:SetFontString(button.time)
            button.binding:SetTextFormat("{}",{{property=Enum.DurationTextBindingProperty.RemainingDuration,formatter=formatter}})
            button.binding:SetDuration(button.duration)
        end)
        if not ok then
            if button.binding then call(button.binding.SetEnabled,button.binding,false) end
            button.binding,button.duration=nil,nil
        end
    end
    if button.binding then
        button.duration:SetTimeFromEnd(state.expires,state.duration);button.binding:SetEnabled(true)
    else
        local left=math.max(0,state.expires-GetTime())
        button.time:SetText(math.ceil(left/60).."M")
        self.needsTextTimer=true
    end
end
function B:Render(list,states)
    local canRun,_,kind=self:CanRun()
    if not canRun then return end
    local nativeSlots=(kind=="pvp" or fighting()) and not self.previewUntil and not self.layoutPreview and {}
    self:Create()
    local db=K.db.teamBuffs
    local size=math.floor(K.Clamp(db.size,16,100)+.5)
    local fontSize=math.floor(K.Clamp(db.fontSize,8,40)+.5)
    local color=NORMAL_FONT_COLOR or {r=1,g=.82,b=0}
    local spacing=math.floor(K.Clamp(db.spacing,0,30)+.5)
    local vertical=db.growth=="UP" or db.growth=="DOWN"
    local limit=math.floor(K.Clamp(db.maxPerRow,1,K.teamBuffMaxPerLine)+.5)
    local primary=math.max(1,math.min(limit,#list))
    local secondary=math.max(1,math.ceil(#list/limit))
    self.wrapColumns=vertical and secondary or primary
    self.wrapRows=vertical and primary or secondary
    if self.layoutReady then self:Anchor() end
    self.frame:SetSize(self.wrapColumns*(size+spacing)-spacing,self.wrapRows*(size+spacing)-spacing)
    self.layoutReady=true;self:Anchor()
    local seen={}
    self.needsTextTimer=false
    local path=GameFontNormal:GetFont()
    for i,def in ipairs(list) do
        local button,state=self.buttons[def.key],states[def.key] or {known=false}
        local durationUnreadable=state.present and state.expires~=0
            and (not state.expires or not state.duration or state.duration<=0)
        if nativeSlots and (not state.known or durationUnreadable) then
            nativeSlots[def.key]=true
        end
        seen[def.key]=true;button:SetSize(size,size);button:ClearAllPoints()
        local within=(i-1)%limit;local wrapped=math.floor((i-1)/limit)
        local x,y,point
        if vertical then
            local left=db.columnGrowth=="LEFT"
            local up=db.growth=="UP"
            point=(up and "BOTTOM" or "TOP")..(left and "RIGHT" or "LEFT")
            x=(left and -1 or 1)*wrapped*(size+spacing);y=(up and 1 or -1)*within*(size+spacing)
        else
            local left=db.growth=="LEFT"
            local up=db.rowGrowth=="UP"
            point=(up and "BOTTOM" or "TOP")..(left and "RIGHT" or "LEFT")
            x=(left and -1 or 1)*within*(size+spacing);y=(up and 1 or -1)*wrapped*(size+spacing)
        end
        button:SetPoint(point,self.frame,point,x,y)
        button.icon:SetTexture(state.icon or "Interface\\Icons\\"..def.icon)
        button.icon:SetDesaturated(not state.present)
        button.icon:SetVertexColor(1,1,1,1)
        button.time:SetFont(path,fontSize,"THICKOUTLINE");button.time:SetTextColor(color.r,color.g,color.b)
        self:BindTime(button,state);button:Show()
        if state.known and not state.present then K.ButtonGlow:Start(button) else K.ButtonGlow:Stop(button) end
    end
    for key,button in pairs(self.buttons) do
        if not seen[key] then
            if button.binding then button.binding:SetEnabled(false) end
            K.ButtonGlow:Stop(button);button:Hide()
        end
    end
    self.frame:SetShown(#list>0 or not db.locked or self.previewUntil~=nil)
    self:UpdateNative(nativeSlots,fontSize)
    self.drag:Update(not db.locked and not fighting())
    if self.needsTextTimer then
        K:After("team-buffs-text",1,function()
            if B.frame:IsShown() and (B.active or B.previewUntil) then B:Render(B.list or {},B.states) end
        end)
    else K:CancelAfter("team-buffs-text") end
end
function B:Tooltip(button,def)
    local ready,_,kind=self:CanRun()
    if not ready then return end
    if not GameTooltip then return end
    self.tooltipOwner=button
    GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(def.title,1,.82,0)
    local state=self.states[def.key]
    GameTooltip:AddLine(table.concat({def.names[1][K.auraNameIndex],def.names[2][K.auraNameIndex]}," / "),1,1,1,true)
    if self.previewUntil or self.layoutPreview then
        GameTooltip:AddLine(L["预览，不会发送密语。"],.6,.8,1)
    else
        local readable=state and state.known
        if not readable then
            local message=self.nativeEnabled and self.nativeSlots[def.key] and L["已有 Buff 由游戏显示，施法者暂不可读。"]
                or L["Buff 状态暂不可读。"]
            GameTooltip:AddLine(message,1,.75,.25,true)
        end
        local member,reason,source,requestGroup=self:Recipient(def)
        if member then
            if source then GameTooltip:AddDoubleLine(L["提供者"],member.name..L["（"]..source..L["）"],1,.82,0,1,1,1) end
            local draft=not self:GetWhisperSender()
            local hint=draft and (L["左键填写密语给 "]..member.name) or (source and L["左键请求祝福"] or L["左键密语 "]..member.name)
            GameTooltip:AddLine(member.guid==self.playerGUID and L["可自行补充"] or hint,.6,.85,1,true)
        else
            GameTooltip:AddLine(reason,.7,.7,.7,true)
            if requestGroup and groupRequestChannel(kind) then
                local hint=self:GetWhisperSender() and L["左键在队伍频道请求祝福"] or L["左键填写队伍频道请求"]
                GameTooltip:AddLine(hint,.6,.85,1,true)
            end
        end
    end
    GameTooltip:Show()
end
function B:Schedule()
    K:CancelAfter("team-buffs-due")
    if not self.active or self.paused or suspended() or self.previewUntil or self.layoutPreview then return end
    local ready,_,kind=self:CanRun()
    if not ready or self.layoutPreview then return end
    local now=GetTime()
    local whisperScope=whisperInInstance(kind)
    local revive=whisperScope and self.reviveRequest
    local nextTime=revive and not (K.Movers and K.Movers.editing) and revive.nextCheck
    local canRequest=whisperScope and K.db.teamBuffs.autoWhisper and self:GetWhisperSender()
    for _,def in ipairs(self.list or {}) do
        local state=self.states[def.key]
        if state and state.known and state.present and state.expires and state.expires>now then
            local due=state.expires+.05
            if canRequest and self.notified[def.key]~=self:Cycle(state) then
                local requestAt=state.expires-30+.05
                local member,_,_,requestGroup=self:Recipient(def)
                local last
                if member or (requestGroup and groupRequestChannel(kind)) then last=self:LastRequest(member) end
                if last then requestAt=math.max(requestAt,last+10+.05) end
                if requestAt>now and requestAt<state.expires then due=requestAt end
            end
            if not nextTime or due<nextTime then nextTime=due end
        end
    end
    if nextTime then K:After("team-buffs-due",math.max(.05,nextTime-now),function() B:Refresh() end) end
end
function B:Refresh(manual)
    if not self.active then return end
    if not self:CanRun() then return end
    if self.layoutPreview then self:ShowLayout();return end
    if self.previewUntil then return end
    self.refreshQueued=false
    K:CancelAfter("team-buffs-refresh")
    if self.rosterDirty then self:BuildRoster() end
    local list=self:Selection()
    self.states=self:ReadAuras(list);self.list=list
    self:Render(list,self.states)
    local owner=self.tooltipOwner
    if owner and GameTooltip and GameTooltip:IsOwned(owner) then
        if owner:IsShown() then self:Tooltip(owner,owner.buffDefinition)
        else GameTooltip:Hide();self.tooltipOwner=nil end
    end
    if not manual then self:AutoRequests() end
    self:Schedule()
end
function B:Queue(roster)
    if not self.active then return end
    if roster then self.rosterDirty=true end
    if not self:CanRun() then return end
    if self.layoutPreview then return end
    if self.refreshQueued then return end
    self.refreshQueued=true
    K:After("team-buffs-refresh",.15,function() B:Refresh() end)
end
function B:Preview()
    if fighting() then K:Print(L["战斗中暂停团队 Buff 监控。"]);return end
    self.paused=false
    local ready,message=self:CanRun()
    if not ready then K:Print(message);return end
    if self.layoutPreview then self:ShowLayout();return end
    self:Create();K:CancelAfter("team-buffs-due");K:CancelAfter("team-buffs-refresh")
    self.refreshQueued=false
    self.previewUntil=GetTime()+15
    local _,class=call(UnitClass,"player");self.playerClass=text(class)
    if not D.registered then D:Refresh(true) end
    local mode=D:GetProfile().autoMode
    local states,list={},{}
    for i,def in ipairs(definitions) do
        if needsBuff(def.key,self.playerClass,mode) then
            list[#list+1]=def;states[def.key]={known=true,present=i%2==1,expires=GetTime()+1800,duration=1800}
        end
    end
    self.list,self.states=list,states;self.drag:Position();self:Render(list,states)
    self:WatchEvents()
    K:After("team-buffs-preview",15,function() B:StopPreview();B:Apply() end)
end
function B:StopPreview()
    if self.previewUntil then self.states={} end
    self.previewUntil=nil;K:CancelAfter("team-buffs-preview")
end
function B:ShowLayout()
    if P then P:Reset() end
    self:StopPreview();self.refreshQueued=false;self.dormant=false
    for _,key in ipairs({"refresh","due","text"}) do K:CancelAfter("team-buffs-"..key) end
    D:Unsubscribe(self)
    self.roster={};self.byGUID={};self.classes={};self.givers={};self.rosterDirty=true
    local list,states={},{}
    for _,key in ipairs({"mark","fortitude","intellect","spirit","kings"}) do
        list[#list+1]=byKey[key];states[key]={known=true,present=true}
    end
    self.list,self.states=list,states
    self:Render(list,states);self:WatchEvents()
end
function B:HideViews()
    self:StopNative()
    if self.drag then self.drag:Update(false) end
    for _,button in pairs(self.buttons) do
        if button.binding then button.binding:SetEnabled(false) end
        K.ButtonGlow:Stop(button);button:Hide()
    end
    if self.tooltipOwner then
        if GameTooltip then GameTooltip:Hide() end
        self.tooltipOwner=nil
    end
    if self.frame then self.frame:Hide() end
end
function B:WatchEvents()
    local mode=self.active and (self.paused and "paused" or self.layoutPreview and "layout" or self.dormant and "idle" or "active")
        or self.previewUntil and "preview" or "off"
    if self.eventMode==mode then return end
    if not self.events then
        if mode=="off" then return end
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,...) B:Event(event,...) end)
    end
    self.events:UnregisterAllEvents();self.eventMode=mode
    if mode=="off" then return end
    for _,event in ipairs({"PLAYER_REGEN_ENABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"}) do
        self.events:RegisterEvent(event)
    end
    if mode=="paused" then return end
    self.events:RegisterEvent("PLAYER_REGEN_DISABLED")
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","GROUP_ROSTER_UPDATE"}) do
        self.events:RegisterEvent(event)
    end
    if mode=="idle" or mode=="layout" then return end
    if mode=="preview" then return end
    for _,event in ipairs({"ADDON_RESTRICTION_STATE_CHANGED",
        "SPELLS_CHANGED","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","UNIT_CONNECTION","CHAT_MSG_ADDON"}) do
        pcall(self.events.RegisterEvent,self.events,event)
    end
    self.events:RegisterUnitEvent("UNIT_AURA","player")
end
function B:WaitForScope()
    if deadOrGhost()==false then self.reviveRequest=nil end
    if P then P:Reset() end
    self.layoutPreview=nil;self.dormant=true;self.rosterDirty=true;self.refreshQueued=false
    self:StopPreview()
    for _,key in ipairs({"refresh","due","text"}) do K:CancelAfter("team-buffs-"..key) end
    D:Unsubscribe(self);self:HideViews()
    self.list={};self.states={};self.roster={};self.byGUID={};self.classes={};self.givers={}
    self:WatchEvents()
end
function B:Pause()
    local revive=self.reviveRequest
    if revive then revive.readyAt,revive.deadline,revive.nextCheck=nil,nil,nil end
    if P then P:Pause() end
    self.paused=true;self.layoutPreview=nil;self.rosterDirty=true;self.refreshQueued=false;self.lookupsReady=false
    self:StopPreview()
    for _,key in ipairs({"refresh","due","text"}) do K:CancelAfter("team-buffs-"..key) end
    D:Unsubscribe(self);self:HideViews();self:WatchEvents()
end
function B:Event(event,unit,...)
    if event=="CHAT_MSG_ADDON" then
        if P and P:ReadMessage(unit,...) then self:Queue() end
        return
    end
    if event=="PLAYER_ENTERING_WORLD" or event=="ADDON_RESTRICTION_STATE_CHANGED" then
        self.nativeUnavailable=nil;self.sendDisabled=nil
        if P then
            if event=="PLAYER_ENTERING_WORLD" then P:Reset()
            elseif P.active then P:QueueRequest() end
        end
    end
    if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
        if self.sending and text(unit)==addonName then self.blockedDuringSend=true end
    elseif event=="PLAYER_REGEN_DISABLED" then
        self:StopPreview()
        self:Apply()
    elseif event=="PLAYER_DEAD" then
        self:TrackInstanceDeath()
        self:Pause()
    elseif event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST"
        or event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
        self:Apply()
    elseif event=="UNIT_AURA" then
        if text(unit)=="player" then self:Queue() end
    elseif event=="SPELLS_CHANGED" then
        if not self:CanRun() then return end
        self:PrepareLookups()
        self:Queue(true)
    else self:Queue(event=="GROUP_ROSTER_UPDATE" or event=="UNIT_CONNECTION") end
end
function B:Apply()
    local db=K.db.teamBuffs
    if not db.reviveWhisper then self.reviveRequest=nil end
    if not db.enabled then
        self.reviveRequest=nil
        if P then P:Reset() end
        self.blessingOwners=nil
        self.active=false;self.paused=false;self.layoutPreview=nil;self.dormant=false;self.refreshQueued=false;self:StopPreview();D:Unsubscribe(self)
        for _,key in ipairs({"refresh","due","text"}) do K:CancelAfter("team-buffs-"..key) end
        self:HideViews();self:WatchEvents()
        return
    end
    self.active=true
    if not self.reviveRequest and db.reviveWhisper and deadOrGhost()==true then self:TrackInstanceDeath() end
    if fighting() and not db.showInCombat then self:Pause();return end
    self.paused=false
    if not self:CanRun() then return end
    self:Create();self:WatchEvents()
    if db.showInCombat and not InCombatLockdown() then self:PrepareNative() end
    if not fighting() then self.drag:Finish();self.drag:Position() end
    if self.layoutPreview then self:ShowLayout();return end
    self:BuildRoster()
    if not self.lookupsReady and not suspended() then self:PrepareLookups() end
    if self.previewUntil then self:Render(self.list,self.states) else self:Refresh() end
end
function B:ResetPosition()
    local db,default=K.db.teamBuffs,K.defaults.teamBuffs
    for _,key in ipairs({"point","relative","x","y"}) do db[key]=default[key] end
    self:Apply()
end
K:RegisterModule("TeamBuffs",function()
    K:Subscribe("TRAVEL",B,function() B:Apply() end)
end,function() B:Apply() end)
