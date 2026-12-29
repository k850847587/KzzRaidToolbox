local _,K=...
local L = K.L
local M={controllers={},entries={},padding=4}
K.Movers=M
M.definitions={
    {key="teamBuffs",title=L["自身 Buff"],module="TeamBuffs"},
    {key="personalBuffs",title=L["个人 Buff 监控"],module="PersonalBuffs"},
    {key="consumables",title=L["磨刀石与药剂"],module="Consumables"},
    {key="trinkets",title=L["饰品监控"],module="Trinkets"},
    {key="burstMonitor",title=L["爆发监控"],module="BurstMonitor"},
    {key="totems",title=L["图腾增益"],module="Totems"},
    {key="targetDebuffs",title=L["目标 Debuff · 输出"],module="TargetDebuffs"},
    {key="targetDebuffMitigation",title=L["目标 Debuff · 减伤"],module="TargetDebuffMitigation",parent="targetDebuffs"},
    {key="threat",title=L["仇恨显示"],module="ThreatDisplay"},
    {key="cooldownAlerts",title=L["冷却就绪提示"],module="CooldownAlerts"},
    {key="combatTimer",title=L["战斗计时"],module="CombatTimer"},
    {key="preparation",title=L["副本材料药剂清单"],module="Preparation"},
}
local function targetGroup(def) return def.key=="targetDebuffs" or def.key=="targetDebuffMitigation" end
local anchors={TOPLEFT={0,1},TOP={.5,1},TOPRIGHT={1,1},LEFT={0,.5},CENTER={.5,.5},RIGHT={1,.5},
    BOTTOMLEFT={0,0},BOTTOM={.5,0},BOTTOMRIGHT={1,0}}
local growthPoints={LEFT="RIGHT",RIGHT="LEFT",UP="BOTTOM",DOWN="TOP"}
local coordinateLabels={LEFT=L["左侧中心"],RIGHT=L["右侧中心"],BOTTOM=L["下侧中心"],TOP=L["上侧中心"],
    BOTTOMLEFT=L["左下角"],CENTER=L["中心"]}
local function fixedAnchor(key,db)
    if key=="cooldownAlerts" then return "CENTER" end
    if key=="trinkets" or key=="burstMonitor" or key=="personalBuffs" then return growthPoints[db.growth] or "LEFT" end
    if key=="dbmFullTimers" then return growthPoints[db.growth] or "TOP" end
end
local function pointOffset(point,width,height)
    local anchor=anchors[point] or anchors.CENTER
    return (anchor[1]-.5)*width,(anchor[2]-.5)*height
end
local Controller={};Controller.__index=Controller
function Controller:Begin()
    local db=self.getDB()
    if self.owner.moving then return end
    if self.direct then
        if not self.frame:IsShown() then return end
    elseif db.locked or not self.overlay:IsShown() then return end
    if self.canMove and not self.canMove() then return end
    self.frame:StartMoving();self.owner.moving=true
end
function Controller:Finish()
    if not self.owner.moving or (InCombatLockdown() and self.frame:IsProtected()) then return end
    self.frame:StopMovingOrSizing();self.owner.moving=false
    local point,_,relative,x,y=self.frame:GetPoint(1)
    if K.Plain(point) and K.Plain(relative) and K.Plain(x) and K.Plain(y)
        and type(x)=="number" and type(y)=="number" then
        local db=self.getDB()
        local fixedPoint=fixedAnchor(self.key,db)
        if fixedPoint and fixedPoint~=point then
            local width,height=self.frame:GetWidth(),self.frame:GetHeight()
            local oldX,oldY=pointOffset(point,width,height)
            local newX,newY=pointOffset(fixedPoint,width,height)
            x,y=x+newX-oldX,y+newY-oldY
        end
        db.point,db.relative,db.x,db.y=fixedPoint or point,relative,x,y
        if fixedPoint and not InCombatLockdown() then self:Position() end
    end
end
function Controller:Update(unlocked)
    if not unlocked then self:Finish() end
    if self.overlay then self.overlay:SetShown(unlocked and self.frame:IsShown() and true or false) end
end
function Controller:Position(frame)
    if self.owner.moving then return end
    local db=self.getDB()
    local point=fixedAnchor(self.key,db)
    if self.key=="cooldownAlerts" and db.point and db.point~=point then
        local preview=self.owner:EditorModel()
        local dx,dy=pointOffset(db.point,preview.width,preview.height)
        db.x,db.y=K.Number(db.x,0)-dx,K.Number(db.y,0)-dy
    end
    db.point=point or db.point
    frame=frame or self.frame
    frame:ClearAllPoints()
    frame:SetPoint(db.point or "CENTER",UIParent,db.relative or "CENTER",K.Number(db.x,0),K.Number(db.y,0))
end
function M:CreateDirect(frame,owner,getDB,canMove)
    local c=setmetatable({frame=frame,owner=owner,getDB=getDB,canMove=canMove,direct=true},Controller)
    frame:SetMovable(true);frame:SetClampedToScreen(true)
    return c
end
function M:Create(frame,owner,getDB,title,name,canMove)
    local c=setmetatable({frame=frame,owner=owner,getDB=getDB,canMove=canMove},Controller)
    frame:SetMovable(true);frame:SetClampedToScreen(true)
    local overlay=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    c.overlay=overlay
    overlay:SetFrameStrata("HIGH");overlay:SetFrameLevel(150);overlay:SetToplevel(true)
    overlay:SetPoint("TOPLEFT",frame,"TOPLEFT",-4,4)
    overlay:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",4,-4)
    overlay:SetBackdrop({bgFile=K.media.solid,edgeFile=K.media.solid,edgeSize=1})
    overlay:SetBackdropColor(.40,.10,.15,.18);overlay:SetBackdropBorderColor(unpack(K.theme.accent))
    overlay:EnableMouse(true);overlay:RegisterForDrag("LeftButton")
    overlay:SetScript("OnMouseDown",function(_,mouse) if mouse=="LeftButton" then c:Begin() end end)
    overlay:SetScript("OnMouseUp",function(_,mouse) if mouse=="LeftButton" then c:Finish() end end)
    overlay:SetScript("OnDragStart",function() c:Begin() end)
    overlay:SetScript("OnDragStop",function() c:Finish() end)
    overlay:SetScript("OnHide",function() c:Finish() end)
    overlay:Hide()
    local caption=overlay:CreateFontString(nil,"OVERLAY","GameFontNormal")
    caption:SetFontObject(GameFontNormal);caption:SetTextColor(unpack(K.theme.accent))
    caption:SetPoint("BOTTOMLEFT",overlay,"TOPLEFT",0,4)
    caption:SetText(title..L["：拖动框内任意位置"])
    for _,def in ipairs(M.definitions) do
        if K[def.module]==owner then c.key=def.key;M.controllers[def.key]=c;break end
    end
    return c
end
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e=pcall(fn,...);if ok then return a,b,c,d,e end
end
local function number(v) if K.Plain(v) then return K.Number(v) end end
function M:ScreenSize()
    return math.max(1,number(call(UIParent.GetWidth,UIParent)) or 1920),math.max(1,number(call(UIParent.GetHeight,UIParent)) or 1080)
end
function M:IsBottomLeft(key) return key=="teamBuffs" or key=="consumables" end
function M:CoordinatePoint(key)
    if self:IsBottomLeft(key) then return "BOTTOMLEFT" end
    return fixedAnchor(key,K.db[key]) or "CENTER"
end
function M:CoordinateLabel(key)
    return coordinateLabels[self:CoordinatePoint(key)]
end
function M:AnchorBottomLeft(frame,db)
    if db.point=="BOTTOMLEFT" then return end
    local old=anchors[db.point] or anchors.CENTER
    db.x=K.Number(db.x,0)-old[1]*frame:GetWidth()
    db.y=K.Number(db.y,0)-old[2]*frame:GetHeight()
    db.point="BOTTOMLEFT"
end
function M:IconLayout(rows,size,gap,growth,maxPerRow,rowGrowth)
    local step=size+gap
    local count=math.max(1,#rows)
    local columns=maxPerRow and math.min(count,maxPerRow) or count
    local lines=math.ceil(count/columns)
    local vertical=not maxPerRow and (growth=="UP" or growth=="DOWN")
    local width,height=columns*step-gap,lines*step-gap
    local positions={}
    for i,row in ipairs(rows) do
        local line,column=math.floor((i-1)/columns),(i-1)%columns
        local x,y
        if vertical then
            x=0;y=(growth=="UP" and column or columns-1-column)*step
        else
            x=(growth=="LEFT" and columns-1-column or column)*step
            y=(rowGrowth=="UP" and line or lines-1-line)*step
        end
        positions[row.key]={x=x,y=y}
    end
    if vertical then width,height=height,width end
    return width,height,positions,size
end
local function asset(value)
    if K.Plain(value) and (type(value)=="number" or type(value)=="string") then return value end
end
local function sampleText(value)
    return K.Plain(value) and type(value)=="string" and value or nil
end
local function textWidth(text,size)
    local chars=#text:gsub("[\128-\191]","")
    local ascii=#text:gsub("[^\1-\127]","")
    return (chars-ascii+ascii*.62)*size
end
local sampleIcons={
    mark="Spell_Nature_Regeneration",fortitude="Spell_Holy_WordFortitude",intellect="Spell_Holy_MagicalSentry",
    spirit="Spell_Holy_DivineSpirit",kings="Spell_Magic_MageArmor",might="Spell_Holy_FistOfJustice",wisdom="Spell_Holy_SealOfWisdom",
    armor="Ability_Warrior_Sunder",faerie="Spell_Nature_FaerieFire",demoralizing="Ability_Druid_DemoralizingRoar",
}
function M:TrinketIcon(slot)
    local button=K.Trinkets and K.Trinkets.buttons and K.Trinkets.buttons[slot]
    local texture=button and button.texture
    return texture and asset(call(texture.GetTexture,texture)) or "Interface\\Icons\\"..
        (slot==13 and "INV_Jewelry_TrinketPVP_01" or "INV_Misc_Bone_06")
end
function M:SampleModel(def)
    local db,owner=K.db[def.key],K[def.module]
    if owner and owner.EditorModel then return owner:EditorModel() end
    local model={items={}};local items=model.items
    local yellow={1,.82,0,1};local white={1,1,1,1}
    local iconWidth,iconHeight,iconPositions,iconSize
    local function icon(key,texture,text,stack)
        items[#items+1]={key=key,icon=texture,text=text,stack=stack}
    end
    if def.key=="teamBuffs" then
        local list={{key="mark"},{key="fortitude"},{key="intellect"},{key="spirit"},{key="kings"},{key="might"}}
        for _,buff in ipairs(list) do if sampleIcons[buff.key] then icon(buff.key,"Interface\\Icons\\"..sampleIcons[buff.key],"30M") end end
    elseif def.key=="consumables" then
        local list=owner and type(owner.Samples)=="function" and owner:Samples() or {
            {key="sampleWeapon",icon="Interface\\Icons\\INV_Staff_13"},
            {key="sampleDrug",icon="Interface\\Icons\\INV_Potion_98"}}
        for i,row in ipairs(list) do
            local present=row.previewPresent
            if present==nil then present=i%2==1 end
            icon(row.key,row.icon or 134400,present and (row.imbue and "60M" or "30M") or nil)
            local item=items[#items]
            item.desaturated=not present;item.glow=not present
        end
    elseif def.key=="trinkets" then
        local p=K.EnchantProcs
        local e=K.EquipmentMonitor
        local rows=e and db.procEnabled and e:Detected() or {}
        for _,id in ipairs(p and p:Order() or {13,14}) do
            if id==13 then icon("trinket13",self:TrinketIcon(13))
            elseif id==14 then
                icon("trinket14",self:TrinketIcon(14),"42")
                items[#items].desaturated=true
            else
                for _,row in ipairs(rows) do
                    if row.sort==id and e:Enabled(row) then
                        icon("gear"..row.key,row.icon,"8")
                        items[#items].glow=true
                    end
                end
            end
        end
    elseif def.key=="burstMonitor" then
        for _,sample in ipairs(owner and owner.Samples and owner:Samples() or {}) do
            icon(sample.key,sample.icon,sample.text)
            items[#items].desaturated=sample.desaturated
        end
    elseif def.key=="totems" and owner then
        for _,buff in ipairs(owner:Selection()) do icon(buff.key,"Interface\\Icons\\"..buff.icon,buff.shortName) end
    elseif targetGroup(def) then
        local list=owner and (type(owner.Selection)=="function" and owner:Selection(true) or owner.list) or {}
        if def.key=="targetDebuffs" and owner and #list<3 then
            local stats=K.CharacterStats
            local profile=stats and call(stats.GetProfile,stats)
            if type(profile)=="table" and (profile.autoMode or profile.mode)=="heal" then
                local samples,seen={},{}
                for _,buff in ipairs(list) do
                    samples[#samples+1]=buff
                    seen[buff.key]=true
                end
                for _,buff in ipairs(owner.definitions or {}) do
                    if #samples>=3 then break end
                    if buff.category=="physical" and not seen[buff.key] then
                        samples[#samples+1]=buff
                        seen[buff.key]=true
                    end
                end
                list=samples
            end
        end
        for _,buff in ipairs(list) do
            icon(buff.key,"Interface\\Icons\\"..buff.icon,"30",buff.key=="armor" and "5" or nil)
        end
    end
    if def.key=="teamBuffs" or def.key=="consumables" or def.key=="trinkets" or def.key=="burstMonitor" or def.key=="totems" or targetGroup(def) then
        model.kind="icons"
        if owner and type(owner.IconLayout)=="function" then
            iconWidth,iconHeight,iconPositions,iconSize=owner:IconLayout(items)
        end
        local style=targetGroup(def) and K.db.targetDebuffs or db
        local size,gap=iconSize or K.Clamp(style.size,10,100),K.Clamp(style.spacing,0,40)
        if targetGroup(def) then
            size=math.floor(K.Clamp(style.size,16,100)+.5)
            gap=K.Clamp(style.spacing,0,30)
        end
        local per=def.key=="teamBuffs" and math.floor(K.Clamp(db.maxPerRow,1,K.teamBuffMaxPerLine)) or math.max(1,#items)
        local main,cross=math.min(math.max(1,#items),per),math.ceil(math.max(1,#items)/per)
        local vertical=db.growth=="UP" or db.growth=="DOWN"
        local a,b=main*(size+gap)-gap,cross*(size+gap)-gap
        model.width,model.height=iconWidth or (vertical and b or a),iconHeight or (vertical and a or b)
        for i,item in ipairs(items) do
            local line,column=math.floor((i-1)/per),(i-1)%per
            local position=iconPositions and iconPositions[item.key]
            if position then
                item.x,item.y=position.x,model.height-size-position.y
            elseif vertical then
                item.x=(db.columnGrowth=="LEFT" and cross-1-line or line)*(size+gap)
                item.y=(db.growth=="UP" and main-1-column or column)*(size+gap)
            else
                item.x=(db.growth=="LEFT" and main-1-column or column)*(size+gap)
                item.y=(db.rowGrowth=="UP" and cross-1-line or line)*(size+gap)
            end
            item.width,item.height=size,size;item.size=K.Number(style.fontSize,12)
            item.color=yellow;item.center=targetGroup(def) or def.key=="trinkets" or def.key=="burstMonitor"
            if def.key=="totems" and item.text then
                item.size=owner:LabelSize(size)
                item.color=white
            end
        end
        return model
    end
    local y,width=0,0
    local function row(text,size,color,indent,texture,count,countColor)
        local w=textWidth(text,size)+(texture and size+6 or 0)
        local gap=K.Clamp(db.countGap,0,60)
        if count then w=w+gap+textWidth(count,size) end
        local item={text=text,size=size,color=color or white,x=indent or 0,y=y,icon=texture,count=count,
            countGap=gap,countColor=countColor,width=w,height=size+7,nameWidth=textWidth(text,size)}
        items[#items+1]=item;y=y+item.height;width=math.max(width,item.x+w)
        return item
    end
    model.kind="text"
    if def.key=="threat" then
        local big,small,gap=K.Clamp(db.bigSize,12,100),K.Clamp(db.smallSize,8,60),K.Clamp(db.spacing,-5,5)
        local color=owner and owner.Color
        local r,g,b=call(color,owner,"big",85)
        local first=row("85",big,r and {r,g,b,1} or white);first.flags="THICKOUTLINE";first.center=true
        first.font=owner and owner.big and sampleText(call(owner.big.GetFont,owner.big))
        y=big+gap
        r,g,b=call(color,owner,"small",1200)
        local second=row("+1.2k",small,r and {r,g,b,1} or yellow);second.center=true
        second.font=owner and owner.small and sampleText(call(owner.small.GetFont,owner.small))
        width=math.max(100,big*2.5,second.width);first.width,second.width=width,width
    elseif def.key=="combatTimer" then
        local first=row(db.format=="HMS" and "00:01:23" or "01:23",K.Clamp(db.fontSize,10,60),db.color)
        first.center=true;first.flags=db.bold and "THICKOUTLINE" or "OUTLINE"
        first.font=owner and owner.text and sampleText(call(owner.text.GetFont,owner.text))
    elseif def.key=="preparation" then
        local rules=K.PreparationRules
        local cached=owner and owner.Context and owner:Context() or owner and owner.profile or {}
        local stats=K.CharacterStats or {}
        local profile={class=cached.class or stats.class,tree=cached.tree or stats.tree,
            mode=cached.autoMode or cached.mode or stats.mode,bear=cached.bear}
        local role=rules and rules:Role(profile)
        local entries={}
        local function section(text) entries[#entries+1]={type="section",text=text} end
        local function note(text) entries[#entries+1]={type="note",text=text} end
        local function add(definition,kind,key,setting,heading)
            key=definition.settingKey or key
            local saved=setting or db[kind] and db[kind][key] and db[kind][key][definition.id]
            local amount=math.floor(K.Clamp(saved and saved.amount or rules:DefaultAmount(kind,definition),0,99999))
            if amount==0 or (saved and not saved.enabled) then return false end
            if heading then section(heading) end
            local info=owner and owner.info and owner.info[definition.id]
            entries[#entries+1]={type="item",text=info and sampleText(info.name) or definition.name or (L["物品 #"]..definition.id),
                icon=info and asset(info.icon) or "Interface\\Icons\\INV_Misc_Bag_10",count=amount,amount=amount}
            return true
        end
        section(L["职业材料"])
        local start=#entries
        if db.showMaterials and profile.class and rules and K.ReagentRules then
            for _,definition in ipairs(rules:MaterialDefs(profile.class)) do add(definition,"materials",profile.class) end
        end
        if #entries==start then note(profile.class and L["无已选职业材料"] or L["职业材料预览"]) end
        if rules then
            local general=owner and owner.GeneralDefs and owner:GeneralDefs() or rules:GeneralDefs(math.huge)
            local generalKey=rules:GeneralKey(profile)
            local shown=false
            for _,definition in ipairs(general) do
                if add(definition,"general",generalKey,nil,not shown and definition.kind) then shown=true end
            end
        end
        local category
        if rules and role and profile.class then
            local potionKey=rules:PotionKey(profile,role)
            local drugs=owner and owner.DrugDefs and owner:DrugDefs() or rules:DrugDefs(profile,role,math.huge,{})
            for _,definition in ipairs(drugs) do
                local heading=category~=definition.kind and definition.kind
                if add(definition,"potions",potionKey,nil,heading) then category=definition.kind end
            end
        end
        if not category then
            section(L["药剂"])
            note(role and L["请在药剂选项中勾选"] or L["天赋待识别"])
        end
        if db.showCustom and rules then
            local shown=false
            for _,definition in ipairs(rules:CustomDefs(profile)) do
                if add(definition,"custom",nil,definition.setting,not shown and L["自定义清单"]) then shown=true end
            end
        end
        if owner and owner.Layout then return owner:Layout(entries) end
        local screenWidth=self:ScreenSize()
        return rules:Layout(entries,db,textWidth,screenWidth-20)
    end
    if #items==0 then row(L["未选择预览项目"],14,{.65,.7,.76,1}) end
    model.width,model.height=math.max(64,width),math.max(20,y)
    return model
end
function M:IncludePreviewRect(bounds,x,y,width,height)
    if width<=0 or height<=0 then return end
    bounds.left=math.min(bounds.left or x,x)
    bounds.top=math.min(bounds.top or y,y)
    bounds.right=math.max(bounds.right or x+width,x+width)
    bounds.bottom=math.max(bounds.bottom or y+height,y+height)
end
function M:PreviewTextSize(label,text,size,maxWidth)
    if not text or text=="" then return 0,0 end
    local width=number(call(label.GetStringWidth,label))
    local height=number(call(label.GetStringHeight,label))
    if not width or width<=0 then width=textWidth(text,size) end
    if not height or height<=0 then height=size end
    return maxWidth and math.min(width,maxWidth) or width,height
end
function M:DrawSamples(entry)
    local model=entry.model;if not model then return end
    local bounds={}
    local owner=K[entry.def.module]
    if owner and owner.DrawEditor then owner:DrawEditor(entry,bounds);return bounds end
    local parent=entry.content
    entry.samples=entry.samples or {}
    for i,item in ipairs(model.items) do
        local f=entry.samples[i]
        if not f then
            f=CreateFrame("Frame",nil,parent);f:EnableMouse(false)
            f.icon=f:CreateTexture(nil,"ARTWORK");f.label=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
            f.stack=f:CreateFontString(nil,"OVERLAY","GameFontNormal");f.count=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
            f.label:SetWordWrap(false);f.count:SetWordWrap(false);entry.samples[i]=f
        end
        local x,y,width,height=item.x,item.y,item.width,item.height
        f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
        f:SetSize(width,height)
        local size=item.size or 14;local path=item.font or GameFontNormal:GetFont()
        f.label:SetFont(path,size,item.flags or "OUTLINE");f.label:SetText(item.text or "");f.label:SetTextColor(unpack(item.color or {1,1,1,1}))
        f.label:ClearAllPoints();f.icon:ClearAllPoints();f.icon:SetShown(item.icon~=nil)
        if item.icon then f.icon:SetTexture(item.icon);f.icon:SetDesaturated(item.desaturated and true or false);f.icon:SetTexCoord(.075,.925,.075,.925) end
        local labelRight
        if model.kind=="icons" then
            f.icon:SetAllPoints(f);f.label:SetPoint(item.center and "CENTER" or "BOTTOM",f,item.center and "CENTER" or "BOTTOM",0,1)
            local textW,textH=self:PreviewTextSize(f.label,item.text,size)
            local textTop=y+(item.center and (height-textH)/2 or height-textH)-1
            self:IncludePreviewRect(bounds,x,y,width,height)
            self:IncludePreviewRect(bounds,x+(width-textW)/2,textTop,textW,textH)
            labelRight=x+(width+textW)/2
        else
            if item.icon then
                f.icon:SetSize(size+2,size+2);f.icon:SetPoint("LEFT",f,"LEFT",0,0)
                self:IncludePreviewRect(bounds,x,y+(height-size-2)/2,size+2,size+2)
            end
            local anchor=item.center and "CENTER" or "LEFT"
            local offset=item.center and 0 or item.icon and (item.indent and size+7 or size+6) or 0
            local labelWidth=item.nameWidth or width
            f.label:SetPoint(anchor,f,anchor,offset,0)
            f.label:SetWidth(labelWidth);f.label:SetJustifyH(anchor)
            local textW,textH=self:PreviewTextSize(f.label,item.text,size,labelWidth)
            local textLeft=x+(item.center and (width-textW)/2 or offset)
            self:IncludePreviewRect(bounds,textLeft,y+(height-textH)/2,textW,textH)
            labelRight=x+(item.center and (width+labelWidth)/2 or offset+labelWidth)
        end
        f.stack:SetFont(path,size,"OUTLINE");f.stack:ClearAllPoints();f.stack:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0)
        f.stack:SetText(item.stack or "");f.stack:SetTextColor(1,1,1,1)
        f.count:SetFont(path,size,"OUTLINE");f.count:ClearAllPoints();f.count:SetPoint("LEFT",f.label,"RIGHT",item.countGap or 0,0)
        f.count:SetText(item.count or "");f.count:SetTextColor(unpack(item.countColor or {1,1,1,1}));f:Show()
        local stackW,stackH=self:PreviewTextSize(f.stack,item.stack,size)
        local countW,countH=self:PreviewTextSize(f.count,item.count,size)
        self:IncludePreviewRect(bounds,x+width-stackW,y,stackW,stackH)
        self:IncludePreviewRect(bounds,labelRight+(item.countGap or 0),y+(height-countH)/2,countW,countH)
        if K.ButtonGlow then
            if item.glow then K.ButtonGlow:Start(f) else K.ButtonGlow:Stop(f) end
        end
    end
    for i=#model.items+1,#entry.samples do entry.samples[i]:Hide() end
    return bounds
end
function M:FallbackSize(def,db)
    local entry=self.editing and self.entries[def.key]
    if entry and entry.model then return entry.model.width,entry.model.height end
    local owner=K[def.module]
    if targetGroup(def) or (owner and owner.EditorModel) then local model=self:SampleModel(def);return model.width,model.height end
    local size=K.Clamp(db.size,10,100);local gap=K.Clamp(db.spacing,0,40);local count=0
    if def.key=="teamBuffs" then count=6
    elseif def.key=="trinkets" or def.key=="burstMonitor" then count=2
    elseif def.key=="totems" and owner then count=#owner:Selection()
    elseif def.key=="targetDebuffs" and db.selected then
        for _,enabled in pairs(db.selected) do if enabled then count=count+1 end end
    end
    if count>0 then
        local vertical=db.growth=="UP" or db.growth=="DOWN"
        local per=def.key=="teamBuffs" and K.Clamp(db.maxPerRow,1,K.teamBuffMaxPerLine) or count
        local main,wrap=math.min(count,per),math.ceil(count/per)
        local a,b=main*(size+gap)-gap,wrap*(size+gap)-gap
        return vertical and b or a,vertical and a or b
    end
    if def.key=="threat" then return math.max(100,K.Number(db.bigSize,50)*2.5),K.Number(db.bigSize,50)+K.Number(db.smallSize,22)+8 end
    local fs=K.Number(db.fontSize,20)
    if def.key=="combatTimer" then return fs*5.5,fs*1.4 end
    if def.key=="preparation" then return 260,fs*11 end
    if def.key=="cooldownAlerts" then return fs*13,fs*1.5 end
    return size,size
end
function M:Rectangle(def)
    local db=K.db[def.key];local c=self.controllers[def.key]
    local anchor=fixedAnchor(def.key,db)
    local f=not anchor and c and c.frame
    local sw,sh=self:ScreenSize();local w,h=self:FallbackSize(def,db)
    local fw,fh=f and number(call(f.GetWidth,f)),f and number(call(f.GetHeight,f))
    local scale=f and number(call(f.GetEffectiveScale,f));local uiScale=number(call(UIParent.GetEffectiveScale,UIParent)) or 1
    local ratio=scale and scale/uiScale or 1
    local x,y;if f then x,y=call(f.GetCenter,f) end
    x,y=number(x),number(y)
    if fw and fh and fw>0 and fh>0 and x and y then
        local ux,uy=call(UIParent.GetCenter,UIParent)
        local cx,cy=x*ratio-(number(ux) or sw/2),y*ratio-(number(uy) or sh/2)
        if self.editing and self.entries[def.key] and self.entries[def.key].model then
            local point=db.anchorToPlayer and call(f.GetPoint,f,1) or db.point
            point=anchors[point] or anchors.CENTER
            return cx+(.5-point[1])*(w-fw*ratio),cy+(.5-point[2])*(h-fh*ratio),w,h
        end
        return cx,cy,fw*ratio,fh*ratio
    end
    local point,relative=anchors[anchor or db.point] or anchors.CENTER,anchors[db.relative] or anchors.CENTER
    return K.Number(db.x,0)+(relative[1]-.5)*sw+(.5-point[1])*w,
        K.Number(db.y,0)+(relative[2]-.5)*sh+(.5-point[2])*h,w,h
end
-- Keep the toolbox accent's hue at the low brightness of EUI unlock overlays.
local accent=K.theme.accent
local editorTint={r=accent[1]*.21,g=accent[2]*.21,b=accent[3]*.21}
local editorOpacity=.72
function M:PaintEntry(entry)
    local selected=self.selected==entry.def.key
    if self.euiEditing then
        -- EUI paints the mover over the sample, so avoid a second dark layer.
        entry.box:SetBackdrop(nil)
        return
    end
    entry.box:SetBackdrop({bgFile=K.media.solid,edgeFile=K.media.solid,edgeSize=1})
    entry.box:SetBackdropColor(editorTint.r,editorTint.g,editorTint.b,.95*editorOpacity)
    entry.box:SetBackdropBorderColor(unpack(selected and K.theme.accent or {.46,.26,.30,1}))
    entry.caption:SetTextColor(unpack(selected and K.theme.accent or {.88,.89,.92,1}))
end
function M:PlaceEntry(entry)
    entry.box:ClearAllPoints()
    entry.box:SetPoint("CENTER",UIParent,"CENTER",entry.x+entry.boxOffsetX,entry.y+entry.boxOffsetY)
    entry.box:SetSize(entry.boxWidth,entry.boxHeight)
end
function M:UpdateEntry(entry)
    local x,y,w,h=self:Rectangle(entry.def)
    entry.x,entry.y,entry.width,entry.height=x,y,w,h
    entry.content:SetSize(w,h)
    local bounds=self:DrawSamples(entry) or {}
    local left,top=math.floor(bounds.left or 0),math.floor(bounds.top or 0)
    local right,bottom=math.ceil(bounds.right or w),math.ceil(bounds.bottom or h)
    -- Icon groups share their live footprint. Timer and stack text may overhang.
    local padding=self.padding
    if entry.model and entry.model.kind=="icons" then
        left,top,right,bottom,padding=0,0,w,h,0
    end
    entry.boxWidth,entry.boxHeight=right-left+2*padding,bottom-top+2*padding
    -- Keep the preview's logical anchor when its visible bounds are asymmetric.
    entry.boxOffsetX,entry.boxOffsetY=(left+right-w)/2,(h-top-bottom)/2
    entry.content:ClearAllPoints()
    entry.content:SetPoint("TOPLEFT",entry.box,"TOPLEFT",padding-left,top-padding)
    if not entry.dragging and not (self.euiEditing and entry.box:IsShown()) then self:PlaceEntry(entry) end
    self:PaintEntry(entry)
end
function M:Select(key)
    local entry=self.entries[key]
    if not self.editing or not entry or not entry.box:IsShown() or not self:EntryEnabled(entry.def) then return false end
    self.selected=key;K.db.editor.selected=key
    for _,entry in pairs(self.entries) do self:PaintEntry(entry) end
    self:UpdateEntry(self.entries[key]);K:Signal("UI_EDITOR");return true
end
function M:Coordinates()
    local entry=self.entries[self.selected]
    if not entry then return 0,0 end
    local offsetX,offsetY=pointOffset(self:CoordinatePoint(entry.def.key),entry.width,entry.height)
    return entry.x+offsetX,entry.y+offsetY
end
function M:SetCoordinates(x,y)
    if not self.editing or not K:CanConfigure() then return false,L["请脱战后编辑。"] end
    x,y=number(x),number(y)
    local entry=self.entries[self.selected]
    if not entry or not self:EntryEnabled(entry.def) or not x or not y then return false,L["请输入有效的 X、Y 坐标。"] end
    local offsetX,offsetY=pointOffset(self:CoordinatePoint(entry.def.key),entry.width,entry.height)
    self:SaveCenter(entry,x-offsetX,y-offsetY)
    self:PlaceEntry(entry)
    K:Signal("UI_EDITOR");return true
end
function M:SaveCenter(entry,x,y)
    local width,height=entry.width,entry.height
    local sw,sh=self:ScreenSize()
    local coordinatePoint=self:CoordinatePoint(entry.def.key)
    local maxX,maxY=math.max(0,(sw-entry.boxWidth)/2),math.max(0,(sh-entry.boxHeight)/2)
    x=K.Clamp(x+entry.boxOffsetX,-maxX,maxX)-entry.boxOffsetX
    y=K.Clamp(y+entry.boxOffsetY,-maxY,maxY)-entry.boxOffsetY
    local db=K.db[entry.def.key]
    if coordinatePoint~="CENTER" then db.point,db.relative=coordinatePoint,"CENTER" end
    if entry.def.key=="combatTimer" and db.anchorToPlayer then db.point,db.relative="CENTER","CENTER" end
    db.point=anchors[db.point] and db.point or "CENTER";db.relative=anchors[db.relative] and db.relative or "CENTER"
    local point,relative=anchors[db.point],anchors[db.relative]
    db.x=x-(relative[1]-.5)*sw-(.5-point[1])*width
    db.y=y-(relative[2]-.5)*sh-(.5-point[2])*height
    if entry.def.key=="combatTimer" then db.anchorToPlayer=false end
    local c=self.controllers[entry.def.key]
    if c then c:Position() end
    entry.x,entry.y=x,y
end
function M:Nudge(dx,dy)
    local x,y=self:Coordinates();local step=K.Clamp(K.db.editor.step,1,100)
    return self:SetCoordinates(x+dx*step,y+dy*step)
end
function M:FinishEntry(entry,save)
    if not entry.dragging then return end
    entry.box:StopMovingOrSizing();entry.dragging=false
    if save and self.editing and K:CanConfigure() then
        local x,y=call(entry.box.GetCenter,entry.box);local ux,uy=call(UIParent.GetCenter,UIParent)
        if number(x) and number(y) and number(ux) and number(uy) then
            local offsetX,offsetY=pointOffset(self:CoordinatePoint(entry.def.key),entry.width,entry.height)
            local anchorX,anchorY=x-ux-entry.boxOffsetX+offsetX,y-uy-entry.boxOffsetY+offsetY
            self:Select(entry.def.key)
            self:SetCoordinates(anchorX,anchorY)
        end
    end
end
function M:CreateEntry(def)
    if self.entries[def.key] then return self.entries[def.key] end
    local entry={def=def};self.entries[def.key]=entry
    local box=CreateFrame("Frame",nil,UIParent,"BackdropTemplate");entry.box=box
    box:SetMovable(true);box:SetClampedToScreen(true);box:SetFrameStrata("DIALOG");box:SetFrameLevel(200)
    entry.content=CreateFrame("Frame",nil,box);entry.content:EnableMouse(false)
    box:EnableMouse(true);box:RegisterForDrag("LeftButton")
    entry.caption=box:CreateFontString(nil,"OVERLAY","GameFontNormal")
    entry.caption:SetFont(GameFontNormal:GetFont(),13,"OUTLINE");entry.caption:SetPoint("BOTTOMLEFT",box,"TOPLEFT",0,4)
    entry.caption:SetText(def.title);entry.caption:SetWordWrap(false)
    box:SetScript("OnMouseDown",function(_,mouse) if mouse=="LeftButton" then self:Select(def.key) end end)
    box:SetScript("OnDragStart",function()
        if self.editing and K:CanConfigure() then self:Select(def.key);entry.dragging=true;box:StartMoving() end
    end)
    box:SetScript("OnDragStop",function() self:FinishEntry(entry,true) end)
    box:SetScript("OnMouseUp",function() self:FinishEntry(entry,true) end)
    box:SetScript("OnHide",function() self:FinishEntry(entry,false) end)
    box:Hide();return entry
end
function M:EntryEnabled(def)
    local module=K[def.module]
    local db=K.db[def.key]
    if not module or not db or db.enabled~=true then return false end
    if K:SuppressionReason(def.parent or def.key) then return false end
    if def.key=="combatTimer" and module:Suppressed() then return false end
    if def.key=="dbmTimeline" and K.DBMEnhancement:TimelineSuppressed() then return false end
    if def.parent and K.db[def.parent].enabled~=true then return false end
    return true
end

function M:SyncEntries()
    if not self.editing or not K:CanConfigure() then return end
    local first
    for _,def in ipairs(self.definitions) do
        local module=K[def.module]
        local entry=self.entries[def.key]
        if self:EntryEnabled(def) then
            first=first or def.key
            if not entry or not entry.box:IsShown() then
                if type(module.Create)=="function" then module:Create() end
                local db,c=K.db[def.key],self.controllers[def.key]
                db.locked=true
                if c then
                    if self:IsBottomLeft(def.key) then
                        self:AnchorBottomLeft(c.frame,db);c:Position()
                    elseif fixedAnchor(def.key,db) then
                        c:Position()
                    end
                    c:Update(false)
                    c.editorAlpha=number(call(c.frame.GetAlpha,c.frame)) or 1
                    c.frame:SetAlpha(0)
                end
                entry=self:CreateEntry(def)
                entry.box:EnableMouse(not self.euiEditing)
                entry.caption:SetShown(not self.euiEditing)
            end
            if not entry.dragging then
                entry.model=self:SampleModel(def)
                self:UpdateEntry(entry)
                entry.box:Show()
            end
        elseif entry and entry.box:IsShown() then
            entry.box:Hide()
            local c=self.controllers[def.key]
            if c and c.editorAlpha~=nil then
                c.frame:SetAlpha(c.editorAlpha)
                c.editorAlpha=nil
            end
        end
    end
    local selected=self.entries[self.selected]
    self.selected=selected and self:EntryEnabled(selected.def) and selected.box:IsShown() and self.selected or first
    for _,entry in pairs(self.entries) do self:PaintEntry(entry) end
    K:Signal("UI_EDITOR")
end

-- Register the same sample boxes in EUI. The real buttons may be secure,
-- hidden outside combat or smaller than the complete preview.
local function unlockAPI()
    if not K:IsLoaded("EllesmereUI") then return end
    if not K:EllesmereActive() then return end
    local E=_G.EllesmereUI
    if type(E.MakeUnlockElement)~="function" or type(E.RegisterUnlockElements)~="function"
        or type(E.RegisterUnlockModeListener)~="function" or type(E.OpenUnlockMode)~="function" then return end
    return E
end

local function unlockSession(active)
    if active then
        if M.editing or not K:CanConfigure() then return end
        M.editing,M.euiEditing=true,true
        M.selected=K.db.editor.selected
        M:SyncEntries()
    elseif M.euiEditing then
        M:CloseEditor(false)
    end
end

local unlockGroup=L["KZZ 打本工具箱"]
local function unlockElement(E,def,index)
    local function current()
        -- EUI snapshots positions before it sends the session-open notification.
        if E._unlockActive and not M.editing and not M.euiPaused then unlockSession(true) end
        return M.entries[def.key]
    end
    local function hidden()
        return not K.db or not M:EntryEnabled(def)
    end
    local function load()
        if hidden() then return end
        local entry=current()
        local x,y
        if entry and M.euiEditing then
            x,y=entry.x+entry.boxOffsetX,entry.y+entry.boxOffsetY
        else
            x,y=M:Rectangle(def)
        end
        return {point="CENTER",relPoint="CENTER",x=x,y=y}
    end
    return E.MakeUnlockElement({
        key="KzzRaidToolbox_"..def.key,label=unlockGroup..L["："]..def.title,group=unlockGroup,order=730+index,
        moverBg=editorTint,noResize=true,noAnchorTo=true,noAnchorTarget=true,noInitHook=true,noSpecLayout=true,
        isHidden=hidden,
        getFrame=function()
            if hidden() then return end
            local entry=current()
            return entry and entry.box
        end,
        getSize=function()
            if hidden() then return 0,0 end
            local entry=current()
            if entry and entry.boxWidth then return entry.boxWidth,entry.boxHeight end
            return M:FallbackSize(def,K.db[def.key])
        end,
        loadPos=load,
        savePos=function(_,point,relative,x,y,_,_,restoring)
            -- EUI commits only pending moves. A discard must preserve the original
            -- anchor (including a combat timer attached to the player frame).
            if restoring or not point or not M.euiEditing or not K:CanConfigure() then return end
            local entry=M.entries[def.key]
            x,y=number(x),number(y)
            if not entry or not x or not y or hidden() then return end
            local sw,sh=M:ScreenSize()
            local rx,ry=pointOffset(relative or point,sw,sh)
            local px,py=pointOffset(point,entry.boxWidth,entry.boxHeight)
            M:SaveCenter(entry,x+rx-px-entry.boxOffsetX,y+ry-py-entry.boxOffsetY)
        end,
        applyPos=function()
            local entry=M.entries[def.key]
            if M.euiEditing and entry and K:CanConfigure() and not hidden() then M:PlaceEntry(entry) end
        end,
        clearPos=function()
            local owner=K[def.module]
            if M.euiEditing and K:CanConfigure() and not hidden() and owner and owner.ResetPosition then
                owner:ResetPosition()
                local entry=M.entries[def.key]
                if entry then M:UpdateEntry(entry);M:PlaceEntry(entry) end
            end
        end,
    })
end

local function syncUnlockElements()
    local E=M.unlockUI
    if not E then return end
    local added={}
    for i,def in ipairs(M.definitions) do
        local elem=M.unlockElements[def.key]
        if M:EntryEnabled(def) then
            if not elem then
                elem=unlockElement(E,def,i)
                M.unlockElements[def.key]=elem
                M.unlockKeys[elem.key]=true
                added[#added+1]=elem
            end
        elseif elem and E.UnregisterUnlockElement then
            E:UnregisterUnlockElement(elem.key)
            M.unlockElements[def.key]=nil
            M.unlockKeys[elem.key]=nil
        end
    end
    if #added>0 then E:RegisterUnlockElements(added,K.name) end
end
local function registerUnlock()
    local E=unlockAPI()
    if not E then return end
    if M.unlockUI==E then
        syncUnlockElements()
        return E
    end
    M.unlockUI,M.unlockElements,M.unlockKeys=E,{},{}
    -- EUI constrains its title to the mover width and disables wrapping by default.
    if E._unlockAttachMover and hooksecurefunc then
        hooksecurefunc(E,"_unlockAttachMover",function(mover,box,key)
            if not M.unlockKeys[key] then return end
            if mover._bg then mover._bg:SetAlpha(editorOpacity) end
            if not mover._label then return end
            mover._label:SetWordWrap(true)
            mover._label:SetNonSpaceWrap(true)
        end)
    end
    syncUnlockElements()
    E:RegisterUnlockModeListener(K.name,function(active)
        M.euiPaused=nil
        unlockSession(active)
    end,function(show)
        M.euiPaused=not show
        unlockSession(show)
    end)
    return E
end

function M:OpenEditor()
    if not K:CanConfigure() then K:Print(L["请脱战后编辑 UI。"]);return false end
    if self.editing then return true end
    local E=registerUnlock()
    if E then
        if K.UI and K.UI.frame then K.UI.frame:Hide() end
        E:OpenUnlockMode()
        return true
    end
    if not K.UI or not K.UI.CreateEditor then return false end
    K.UI:CreateEditor();self.editing=true
    self.returnPage=K.UI.current and K.UI.current~="editor" and K.UI.current or "teamBuffs"
    self.selected=K.db.editor.selected
    self:SyncEntries()
    if K.UI.frame then K.UI.frame:Hide() end
    self.view:Show()
    return true
end
function M:CloseEditor(restore)
    if not self.editing then return end
    for _,entry in pairs(self.entries) do self:FinishEntry(entry,K:CanConfigure());entry.box:Hide() end
    self.editing,self.euiEditing=false,nil
    for _,c in pairs(self.controllers) do
        if c.editorAlpha~=nil then c.frame:SetAlpha(c.editorAlpha);c.editorAlpha=nil end
    end
    if self.view then self.view:Hide() end
    if K:CanConfigure() then
        K:Apply()
        if restore~=false then K:Open(self.returnPage or "teamBuffs") end
    end
end
function M:ResetSelected()
    if not self.editing or not K:CanConfigure() then return end
    local entry=self.entries[self.selected];local module=entry and K[entry.def.module]
    if module and self:EntryEnabled(entry.def) and type(module.ResetPosition)=="function" then module:ResetPosition();self:UpdateEntry(entry);K:Signal("UI_EDITOR") end
end
function M:Init()
    K.db.editor.texture="Solid"
    for _,def in ipairs(self.definitions) do K.db[def.key].locked=true end
    if LibStub then
        local ok,lsm=pcall(function() return LibStub("LibSharedMedia-3.0",true) end)
        if ok and lsm and type(lsm.Register)=="function" then
            lsm:Register("background","Solid",K.media.solid);lsm:Register("statusbar","Solid",K.media.solid)
        end
    end
    K:On("PLAYER_LOGIN",self,registerUnlock)
    K:On("PLAYER_REGEN_DISABLED",self,function() if M.editing then M:CloseEditor(false) end end)
    K:Subscribe("SETTINGS",self,function()
        self:SyncEntries()
        syncUnlockElements()
    end)
end
K:RegisterModule("Movers",function() M:Init() end)
