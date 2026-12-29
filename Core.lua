local addonName,K=...
local L = K.L
_G.KzzRaidToolbox=K
K.name,K.version=addonName,"1.12.95"
K.teamBuffMaxPerLine=10
K.theme={accent={233/255,99/255,115/255,1},hex="e96373"}
K.icon="Interface\\AddOns\\KzzRaidToolbox\\Media\\KzzIcon.tga"
K.media={solid="Interface\\AddOns\\KzzRaidToolbox\\Media\\Solid"}
K.modules,K.listeners,K.signals={},{},{}
K.defaults={schema=1,minimap={shown=true,angle=245},window={},editor={texture="Solid",step=1,selected="teamBuffs"},
    teamBuffs={enabled=true,showInCombat=false,autoWhisper=true,reviveWhisper=true,locked=true,size=36,fontSize=12,spacing=4,growth="RIGHT",
        maxPerRow=7,rowGrowth="DOWN",columnGrowth="RIGHT",
        point="CENTER",relative="CENTER",x=0,y=110},
    personalBuffs={enabled=true,showInCombat=true,armor=true,intellect=true,sacrifice=true,righteousFury=true,locked=true,size=32,spacing=6,growth="RIGHT",
        point="LEFT",relative="CENTER",x=-335,y=170},
    frameBuffs={enabled=true,size=19},
    frameFocus={enabled=true},
    consumables={enabled=true,showInCombat=false,weapons=true,potions=true,locked=true,size=31,fontSize=11,spacing=4,growth="RIGHT",
        areas={outdoor=false,party=true,raid=true,pvp=false},custom={},order={},icons={},splitRows=false,maxPerRow=4,rowGrowth="DOWN",point="LEFT",relative="CENTER",x=-377,y=72},
    targetDebuffs={enabled=true,combatOnly=true,showAll=false,locked=true,size=31,fontSize=10,spacing=3,growth="RIGHT",
        selected={armor=true,faerie=true,demoralizing=true,wisdom=true},point="LEFT",relative="CENTER",x=-420,y=54},
    targetDebuffMitigation={enabled=true,order={},hidden={},locked=true,growth="RIGHT",point="LEFT",relative="CENTER",x=-420,y=20},
    totems={enabled=true,missingOnly=false,locked=true,size=31,spacing=4,growth="RIGHT",
        point="CENTER",relative="CENTER",x=0,y=-160},
    preparation={autoWinterfall=false,autoFrostmaul=false,auctionPanel=true,auctionRowHeight=39,auctionMissing=true,enabled=true,collapsed=false,locked=true,fontSize=14,columns=2,columnGap=24,showMaterials=true,
        showCustom=true,showBackground=true,backgroundOpacity=18,countGap=8,custom={},
        materials={},general={},potions={},point="TOPLEFT",relative="CENTER",x=-440,y=220},
    combatTimer={enabled=true,locked=true,onlyInCombat=true,holdSeconds=5,bossPriority=true,
        fontSize=20,font="RURUTIA",bold=false,color={1,1,1,1},strata="HIGH",format="MS",
        anchorToPlayer=true,point="CENTER",relative="CENTER",x=-72,y=-389},
    threat={enabled=true,locked=true,bigSize=50,smallSize=22,spacing=4,minPercent=50,
        bigThresholds={50,80,90},smallThresholds={500,1000,3000},
        bigColors={{1,1,1,1},{.5411765,1,.5215687,1},{1,.7803922,.0980392,1},{1,.027451,0,1}},
        smallColors={{1,.027451,0,1},{1,.45,.08,1},{1,.7803922,.0980392,1},{.5411765,1,.5215687,1}},
        point="CENTER",relative="CENTER",x=0,y=-180},
    cooldownAlerts={enabled=true,locked=true,fontSize=26,colorMode="YELLOW",color={1,.82,0,1},
        selected={trinket13=true,trinket14=true,burstPotion=true,racial=true},
        point="CENTER",relative="CENTER",x=0,y=0},
    reagents={enabled=false,minGold=50,amounts={
        DRUID={seed=0,leaf=300},PRIEST={candle=200},PALADIN={s_kings=500,s_divinity=0},
        MAGE={t_rune=10,p_rune=30,a_powder=100},WARLOCK={d_figure=0,i_stone=100},SHAMAN={ankh=0},
        ROGUE={d_poison=100,i_poison=100,w_poison=0,m_poison=0,c_poison=0}}},
    burstMonitor={enabled=true,locked=true,size=36,spacing=2,growth="RIGHT",
        areas={outdoor=true,party=true,raid=true,pvp=true},point="LEFT",relative="CENTER",x=-227,y=-159},
    trinkets={enabled=true,locked=true,size=40,spacing=6,growth="RIGHT",
        swapBadgeScale=65,procEnabled=true,procRules={},crusaderICD=60,order={},
        gear={weapons=true,ringUse=false,ringProc=false,setUse=false,setProc=false,boots=false,otherUse=false,otherProc=false},
        areas={outdoor=true,party=true,raid=true,pvp=true},point="LEFT",relative="CENTER",x=-43,y=-100,rules={}}}
function K.Copy(value)
    if type(value)~="table" then return value end
    local out={};for key,item in pairs(value) do out[key]=K.Copy(item) end;return out
end
function K.Merge(target,defaults)
    for key,value in pairs(defaults) do
        if target[key]==nil then target[key]=K.Copy(value)
        elseif type(value)=="table" then
            if type(target[key])~="table" then target[key]={} end
            K.Merge(target[key],value)
        end
    end
    return target
end
function K.Plain(value)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,value)
        if not ok or secret then return false end
    end
    return true
end
function K.PlayerIsDead()
    local dead=UnitIsDead and UnitIsDead("player")
    return K.Plain(dead) and dead==true
end
function K.Number(value,fallback)
    if not K.Plain(value) then return fallback end
    local number=tonumber(value)
    if number and number==number and number~=math.huge and number~=-math.huge then return number end
    return fallback
end
function K.Clamp(value,lo,hi) return math.max(lo,math.min(hi,K.Number(value,lo))) end
function K.Text(value,fallback)
    if not K.Plain(value) then return fallback or L["<受限信息>"] end
    local ok,result=pcall(tostring,value)
    if ok and K.Plain(result) and type(result)=="string" then return result end
    return fallback or L["<无法读取>"]
end
function K.IsMouseOver(frame)
    if not K.Plain(frame) or not frame or type(frame.IsMouseOver)~="function" then return false end
    local ok,over=pcall(frame.IsMouseOver,frame)
    return ok and K.Plain(over) and over==true
end
function K:Print(value)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff"..K.theme.hex..L["KZZ 打本工具箱|r  "]..K.Text(value)) end
end
function K:On(event,owner,callback)
    if not self.listeners[event] then
        self.listeners[event]={}
        local ok=pcall(self.frame.RegisterEvent,self.frame,event)
        if not ok then self.listeners[event]=nil;return false end
    end
    self.listeners[event][owner]=callback;return true
end
function K:Subscribe(event,owner,callback)
    self.signals[event]=self.signals[event] or {};self.signals[event][owner]=callback
end
function K:Signal(event,...)
    for _,callback in pairs(self.signals[event] or {}) do callback(...) end
end
function K:RegisterModule(name,init,apply) self.modules[#self.modules+1]={name=name,init=init,apply=apply} end
function K:IsLoaded(name)
    local check=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return check and check(name)
end

function K:SuppressionReason(key)
    if key=="dbmEnhancement" and self:IsLoaded("BigWigs") then
        return L["BigWigs 已加载，DBM 增强已自动暂停。"]
    elseif key=="trinkets" and self:IsLoaded("RurutiaSA_Trinkets") then
        local db=_G.RurutiaSA_TrinketsDB
        if not (db and db.options and db.options.enabled==false) then
            return L["露露饰品监控已启用，饰品监控已自动暂停。"]
        end
    end
end

function K:Apply()
    local reportError=geterrorhandler()
    for _,module in ipairs(self.modules) do
        if module.apply then xpcall(module.apply,reportError) end
    end
    self:Signal("SETTINGS")
end
local jobs,timers={},{}
function K:CancelAfter(key)
    jobs[key]=(jobs[key] or 0)+1
    if timers[key] then timers[key]:Cancel();timers[key]=nil end
end
function K:After(key,delay,callback)
    self:CancelAfter(key)
    local generation=jobs[key]
    local function run() if jobs[key]==generation then timers[key]=nil;callback() end end
    if C_Timer.NewTimer then timers[key]=C_Timer.NewTimer(delay or 0,run) else C_Timer.After(delay or 0,run) end
end
function K:EllesmereActive()
    return type(_G.EllesmereUI)=="table" and not _G.EUI_CLIENT_BLOCKED
end
function K:CanConfigure() return not InCombatLockdown() end
function K:MonitorArea()
    local ok,inside,kind=pcall(IsInInstance)
    if not ok or not K.Plain(inside) or not K.Plain(kind) then return end
    if inside==false and (kind=="none" or kind==nil) then return "outdoor" end
    if inside~=true then return end
    if kind=="pvp" then return "pvp" end
    if kind~="party" and kind~="raid" then return end
    local known,name,instanceType,difficulty,_,capacity,_,_,instanceID=pcall(GetInstanceInfo)
    local maxPlayers=known and K.Number(capacity,0) or 0
    local area=(kind=="raid" or maxPlayers>=10) and "raid" or "party"
    local instanceName=known and K.Plain(name) and type(name)=="string" and name or nil
    -- Some monitors require a verified capacity. Wait for both APIs to agree during transitions.
    if known and K.Plain(instanceType) and instanceType==kind then
        return area,instanceName,maxPlayers,instanceID,difficulty
    end
    return area,instanceName
end
function K:Open(page) if self.UI then self.UI:Open(page) end end
local function importLegacy(db)
    if db.legacyImported then return end
    local old=_G.KzzToolboxDB
    if type(old)=="table" then
        for _,group in ipairs({"teamBuffs","frameBuffs"}) do
            local source=old[group]
            if type(source)=="table" then
                db[group]=type(db[group])=="table" and db[group] or {}
                for key,default in pairs(K.defaults[group]) do
                    local value=source[key]
                    if db[group][key]==nil and type(value)==type(default) then
                        if type(value)~="number" or K.Number(value) then db[group][key]=K.Copy(value) end
                    end
                end
            end
        end
    end
    db.legacyImported=true
end
K.frame=CreateFrame("Frame")
K.frame:SetScript("OnEvent",function(_,event,...)
    if event=="ADDON_LOADED" and ...==addonName and not K.db then
        K.existingProfile=type(KzzRaidToolboxDB)=="table" and next(KzzRaidToolboxDB)~=nil
        KzzRaidToolboxDB=type(KzzRaidToolboxDB)=="table" and KzzRaidToolboxDB or {}
        KzzRaidToolboxDB.walkDrink=nil
        local freshTarget=type(KzzRaidToolboxDB.targetDebuffs)~="table"
        importLegacy(KzzRaidToolboxDB)
        local alerts=KzzRaidToolboxDB.cooldownAlerts
        local selected=type(alerts)=="table" and alerts.selected
        if type(selected)=="table" then
            if selected.burstPotion==nil and type(selected.majorHealing)=="boolean" then
                selected.burstPotion=selected.majorHealing
            end
            selected.majorHealing=nil
        end
        local preparation=KzzRaidToolboxDB.preparation
        local potions=type(preparation)=="table" and preparation.potions
        if type(potions)=="table" and potions.cat==nil and type(potions.physical)=="table" then
            -- Keep existing feral DPS selections when separating the cat checklist.
            potions.cat=K.Copy(potions.physical)
        end
        K.db=K.Merge(KzzRaidToolboxDB,K.defaults)
        local checklist=K.db.preparation
        if not checklist.catNaturalFlaskDefaultApplied then
            -- Apply the revised feral DPS checklist selection once.
            checklist.potions.cat[274274].enabled=true
            checklist.catNaturalFlaskDefaultApplied=true
        end
        local totems=K.db.totems
        totems.missingOnly=totems.missingOnly==true
        totems.selected,totems.order=nil,nil
        if totems.missingGrowth~="LEFT" and totems.missingGrowth~="RIGHT" then
            totems.missingGrowth=totems.growth
        end
        local trinkets=K.db.trinkets
        if not trinkets.crusaderICDMigrated then
            -- Zero was previously the default. An explicit zero after this migration still disables the timer.
            if K.Number(trinkets.crusaderICD)==0 then trinkets.crusaderICD=K.defaults.trinkets.crusaderICD end
            trinkets.crusaderICDMigrated=true
        end
        -- A fresh profile already has both independent position presets.
        -- Only old, unsplit profiles need the legacy adjacent-row migration.
        if freshTarget then K.db.targetDebuffs.splitGrowthVersion=1 end
        for _,module in ipairs(K.modules) do if module.init then module.init() end end
    end
    for _,callback in pairs(K.listeners[event] or {}) do callback(event,...) end
    if event=="PLAYER_LOGIN" then K:After("startup",.5,function()
        K:Apply()
        K.ready=true
        if K.ReleaseNotes then K.ReleaseNotes:OnLogin() end
    end) end
end)
K.frame:RegisterEvent("ADDON_LOADED");K.frame:RegisterEvent("PLAYER_LOGIN")
SLASH_KZZRAIDTOOLBOX1="/kzzfb"
SlashCmdList.KZZRAIDTOOLBOX=function(text)
    text=(text or ""):lower():match("^%s*(.-)%s*$")
    K:Open(text=="trinkets" and "trinkets" or nil)
end
