local _, K = ...
local L = K.L
local theme=K.theme
local U={pages={},navigation={},refreshers={},tabButtons={},selectedTabs={}}
K.UI=U
local background={bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1}
local function panel(frame,r,g,b,a)
    frame:SetBackdrop(background)
    frame:SetBackdropColor(r or .035,g or .037,b or .048,a or .98)
    frame:SetBackdropBorderColor(.09,.11,.14,1)
end
local function font(parent,size,color)
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    local path=GameFontNormal:GetFont()
    label:SetFont(path,size or 15,"")
    label:SetTextColor(unpack(color or {.94,.95,.97}))
    label:SetJustifyH("LEFT")
    return label
end
local function hint(frame,text)
    frame:HookScript("OnEnter",function(owner)
        GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
        GameTooltip:AddLine(text,1,1,1,true);GameTooltip:Show()
    end)
    frame:HookScript("OnLeave",function() GameTooltip:Hide() end)
end
local function wheel(owner,delta)
    local current=owner
    while current do
        if current.kzzScroll then current:Wheel(delta);return end
        current=current:GetParent()
    end
end
local function scrollableControl(control)
    control:EnableMouseWheel(true)
    control:SetScript("OnMouseWheel",wheel)
end
local function paint(b)
    local active=b.selected
    local opacity=b.backgroundAlpha or 1
    if active then b:SetBackdropColor(.20,.075,.10,opacity);b:SetBackdropBorderColor(.65,.24,.32,opacity)
    elseif b.hovered then b:SetBackdropColor(.12,.08,.10,opacity);b:SetBackdropBorderColor(.40,.20,.25,opacity)
    else b:SetBackdropColor(.055,.058,.07,opacity);b:SetBackdropBorderColor(.23,.16,.19,opacity) end
    if b.indicator then b.indicator:SetShown(active and true or false);b.indicator:SetAlpha(opacity) end
end
local function button(parent,text,width,callback)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:EnableMouse(true)
    b:SetSize(width or 130,30);panel(b,.075,.065,.075,1)
    b.label=font(b,14);b.label:SetPoint("CENTER");b.label:SetWidth(b:GetWidth()-8)
    b.label:SetJustifyH("CENTER");b.label:SetWordWrap(true);b.label:SetText(text)
    b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetColorTexture(unpack(theme.accent))
    b.indicator:SetPoint("BOTTOMLEFT",1,1);b.indicator:SetPoint("BOTTOMRIGHT",-1,1);b.indicator:SetHeight(2);b.indicator:Hide()
    b:SetScript("OnEnter",function() b.hovered=true;paint(b) end)
    b:SetScript("OnLeave",function() b.hovered=false;paint(b) end)
    b:SetScript("OnClick",callback)
    scrollableControl(b);paint(b)
    return b
end
local function checkbox(parent,text,get,set,width,isolated)
    local b=CreateFrame("CheckButton",nil,parent,"BackdropTemplate")
    b:EnableMouse(true)
    b:SetSize(20,20);panel(b,.04,.038,.045,1)
    b.mark=b:CreateTexture(nil,"OVERLAY");b.mark:SetColorTexture(unpack(theme.accent))
    b.mark:SetPoint("TOPLEFT",5,-5);b.mark:SetPoint("BOTTOMRIGHT",-5,5)
    b.label=font(b,14);b.label:SetPoint("LEFT",b,"RIGHT",8,0)
    b.label:SetWidth(width or 260)
    b:SetHitRectInsets(0,-(width or 260),0,0)
    b.refresh=function()
        b.sync=true;b:SetChecked(get() and true or false);b.mark:SetShown(b:GetChecked());b.sync=false
    end
    b:SetScript("OnClick",function()
        if b.sync then return end
        b.mark:SetShown(b:GetChecked())
        if K:CanConfigure() then
            set(b:GetChecked() and true or false)
            if K.Movers and K.Movers.editing then K.Movers:SyncEntries() end
        else
            b.refresh()
        end
    end)
    b:SetScript("OnEnter",function() b:SetBackdropBorderColor(unpack(theme.accent)) end)
    b:SetScript("OnLeave",function() b:SetBackdropBorderColor(.23,.16,.19,1) end)
    scrollableControl(b)
    b.label:SetText(text);b.refresh()
    if not isolated then U.refreshers[#U.refreshers+1]=b.refresh end
    return b
end
local function slider(parent,label,get,set,lo,hi,step,width,isolated)
    local holder=CreateFrame("Frame",nil,parent)
    holder:SetSize(width or 310,54)
    holder.title=font(holder,14);holder.title:SetPoint("TOPLEFT");holder.title:SetText(label)
    holder.title:SetWidth((width or 310)-2);holder.title:SetWordWrap(false)
    local s=CreateFrame("Slider",nil,holder,"BackdropTemplate")
    s:SetOrientation("HORIZONTAL");s:SetSize((width or 310)-63,12)
    s:SetPoint("TOPLEFT",0,-28)
    s:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"});s:SetBackdropColor(.17,.2,.25,1)
    s:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb=s:GetThumbTexture();thumb:SetSize(9,18);thumb:SetVertexColor(unpack(theme.accent))
    s:SetMinMaxValues(lo,hi);s:SetValueStep(step or 1)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local edit=CreateFrame("EditBox",nil,holder,"BackdropTemplate")
    edit:SetSize(52,25);edit:SetPoint("LEFT",s,"RIGHT",10,0)
    panel(edit,.03,.032,.04,1);edit:SetTextInsets(6,6,2,2)
    edit:SetAutoFocus(false);edit:SetFontObject(GameFontNormal);edit:SetNumeric(lo>=0)
    holder.slider,holder.edit=s,edit
    local function value(v) return math.floor(K.Clamp(v,lo,hi)/(step or 1)+.5)*(step or 1) end
    holder.refresh=function()
        holder.sync=true
        local v=value(get());s:SetValue(v);edit:SetText(tostring(v))
        holder.sync=false
    end
    s:SetScript("OnValueChanged",function(_,v)
        if holder.sync then return end
        v=value(v);edit:SetText(tostring(v));set(v)
    end)
    edit:SetScript("OnEnterPressed",function(owner)
        local v=value(owner:GetText());set(v);holder.refresh();owner:ClearFocus()
    end)
    edit:SetScript("OnEscapePressed",function(owner) holder.refresh();owner:ClearFocus() end)
    holder.refresh();if not isolated then U.refreshers[#U.refreshers+1]=holder.refresh end
    scrollableControl(s);scrollableControl(edit)
    return holder
end
local function enabled(widget,on)
    -- EditBox exposes Enable/Disable, not Button's SetEnabled convenience API.
    local function set(control)
        if on then control:Enable() else control:Disable() end
    end
    if widget.slider then set(widget.slider);set(widget.edit)
    else set(widget) end
    if widget.label then widget.label:SetTextColor(on and .94 or .45,on and .95 or .47,on and .97 or .5) end
    widget:SetAlpha(on and 1 or .5)
end
local function scrollFrame(parent)
    -- Keep the client's native hit testing, paging and dragging; replace its art.
    local f=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    f.kzzScroll=true;f:EnableMouse(true)
    local bar=f.ScrollBar
    local thumb=bar:GetThumbTexture()
    for _,region in ipairs({bar:GetRegions()}) do
        if region~=thumb and region:IsObjectType("Texture") then region:SetAlpha(0) end
    end
    thumb:SetTexture("Interface\\Buttons\\WHITE8X8");thumb:SetVertexColor(unpack(theme.accent))
    local track=CreateFrame("Frame",nil,bar,"BackdropTemplate")
    track:SetAllPoints();track:SetFrameLevel(math.max(0,bar:GetFrameLevel()-1));track:EnableMouse(false)
    panel(track,.03,.032,.04,1)
    local up,down=bar:GetChildren()
    local function skinArrow(arrow,text)
        for _,region in ipairs({arrow:GetRegions()}) do
            if region:IsObjectType("Texture") then region:SetAlpha(0) end
        end
        local bg=CreateFrame("Frame",nil,arrow,"BackdropTemplate")
        bg:SetAllPoints();bg:EnableMouse(false);panel(bg,.055,.058,.07,1)
        bg.text=font(bg,10);bg.text:SetPoint("CENTER");bg.text:SetText(text)
        hooksecurefunc(arrow,"Enable",function() bg:SetAlpha(1) end)
        hooksecurefunc(arrow,"Disable",function() bg:SetAlpha(.4) end)
        arrow:HookScript("OnEnter",function() bg:SetBackdropBorderColor(unpack(theme.accent)) end)
        arrow:HookScript("OnLeave",function() bg:SetBackdropBorderColor(.23,.16,.19,1) end)
    end
    skinArrow(up,"▲");skinArrow(down,"▼")
    function f:SyncScrollBar()
        if self.syncing then return end
        self.syncing=true
        local range=math.max(0,self:GetVerticalScrollRange())
        local current=K.Clamp(self:GetVerticalScroll(),0,range)
        if self:GetVerticalScroll()~=current then self:SetVerticalScroll(current) end
        bar:SetMinMaxValues(0,math.max(1,range));bar:SetValue(current)
        local height=math.max(24,bar:GetHeight()-36)
        local visible=math.max(1,self:GetHeight())
        thumb:SetSize(8,math.max(24,math.min(height,height*visible/(visible+range))))
        if range>0 and current>0 then up:Enable() else up:Disable() end
        if range>0 and current<range then down:Enable() else down:Disable() end
        bar:SetShown(range>0)
        self.syncing=false
    end
    function f:Wheel(delta)
        self:SetVerticalScroll(K.Clamp(self:GetVerticalScroll()-delta*48,0,self:GetVerticalScrollRange()))
        self:SyncScrollBar()
    end
    f.rail,f.bar=bar,bar
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    f:HookScript("OnScrollRangeChanged",function() f:SyncScrollBar() end)
    f:HookScript("OnVerticalScroll",function() f:SyncScrollBar() end)
    f:HookScript("OnSizeChanged",function() f:SyncScrollBar() end)
    f:HookScript("OnShow",function() f:SyncScrollBar() end)
    scrollableControl(bar)
    up:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    down:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    bar:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    return f
end
local function dropdown(parent,entries,get,set,width,name,isolated)
    width=width or 340
    local b=button(parent,"",width,function() end)
    b.label:ClearAllPoints();b.label:SetJustifyH("LEFT");b.label:SetPoint("LEFT",10,0);b.label:SetWidth(width-40);b.label:SetWordWrap(false)
    local arrow=font(b,11);arrow:SetText("▼");arrow:SetPoint("RIGHT",-10,0)
    U.dropdownSerial=(U.dropdownSerial or 0)+1
    local popupName=name.."_"..U.dropdownSerial
    local popup=CreateFrame("Frame",popupName,UIParent,"BackdropTemplate")
    b.popup=popup;popup.rows={};popup:Hide();panel(popup)
    popup:SetFrameStrata("FULLSCREEN_DIALOG");popup:SetToplevel(true);popup:SetClampedToScreen(true);popup:EnableMouse(true)
    local scroll=scrollFrame(popup);scroll:SetPoint("TOPLEFT",4,-4);scroll:SetPoint("BOTTOMRIGHT",-23,4)
    local content=CreateFrame("Frame",nil,scroll);content:SetSize(width-30,1);scroll:SetScrollChild(content)
    popup.scroll,popup.content=scroll,content
    local function render()
        local list=entries();local selected=get()
        popup:SetSize(width,math.max(1,math.min(#list,7))*28+8)
        content:SetSize(width-30,math.max(1,#list*28))
        for i,entry in ipairs(list) do
            local row=popup.rows[i]
            if not row then
                row=button(content,"",width-32,function() end);popup.rows[i]=row
                row:SetHeight(26);row:SetPoint("TOPLEFT",0,-(i-1)*28)
                row.label:ClearAllPoints();row.label:SetJustifyH("LEFT");row.label:SetPoint("LEFT",8,0);row.label:SetWidth(width-50);row.label:SetWordWrap(false)
                row:SetScript("OnClick",function() popup:Hide();set(row.value);if not isolated then U:Refresh() end end)
            end
            row.value=entry.value;row.label:SetText(entry.label);row.selected=entry.value==selected;paint(row);row:Show()
        end
        for i=#list+1,#popup.rows do popup.rows[i]:Hide() end
        scroll:SyncScrollBar()
    end
    b.refresh=function()
        local value,label=get()
        if not label then for _,entry in ipairs(entries()) do if entry.value==value then label=entry.label;break end end end
        b.label:SetText(label or L["请选择"])
        if popup:IsShown() then render() end
    end
    b:SetScript("OnClick",function()
        if popup:IsShown() then popup:Hide();return end
        if U.openDropdown then U.openDropdown:Hide() end
        render();popup:ClearAllPoints();popup:SetPoint("TOPLEFT",b,"BOTTOMLEFT",0,-2)
        U.openDropdown=popup;popup:Show();scroll:SetVerticalScroll(0)
    end)
    popup:SetScript("OnShow",function() popup:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    popup:SetScript("OnHide",function() popup:UnregisterAllEvents();if U.openDropdown==popup then U.openDropdown=nil end end)
    popup:SetScript("OnEvent",function()
        if not K.IsMouseOver(b) and not K.IsMouseOver(popup) then popup:Hide() end
    end)
    b:HookScript("OnHide",function() popup:Hide() end)
    if UISpecialFrames then table.insert(UISpecialFrames,popupName) end
    b.refresh();if not isolated then U.refreshers[#U.refreshers+1]=b.refresh end
    return b
end
U.widgets={panel=panel,font=font,button=button,checkbox=checkbox,slider=slider,dropdown=dropdown,
    scrollFrame=scrollFrame,enabled=enabled,paint=paint}
function U:Section(parent,title)
    local y=parent.cursor or 0
    local label=font(parent,18,theme.accent);label:SetPoint("TOPLEFT",10,-y);label:SetText(title)
    parent.cursor=y+34
end
function U:Paragraph(parent,text,height)
    local label=font(parent,14,{.66,.7,.76})
    label:SetPoint("TOPLEFT",10,-parent.cursor);label:SetWidth(650)
    label:SetWordWrap(true);label:SetText(text)
    local actual=label:GetStringHeight()
    parent.cursor=parent.cursor+math.max(height or 0,actual)+18
    return label
end
function U:Check(parent,text,get,set,description)
    local y=parent.cursor
    local b=checkbox(parent,text,get,set,610);b:SetPoint("TOPLEFT",8,-y)
    parent.cursor=y+38
    if description then hint(b,description) end
    return b
end
function U:Range(parent,text,get,set,lo,hi,width)
    local setter=set;set=function(v) if K:CanConfigure() then setter(v) end end
    local s=slider(parent,text,get,set,lo,hi,1,width or 420)
    s:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+70
    return s
end
function U:Choice(parent,title,choices,get,set)
    local label=font(parent,14);label:SetPoint("TOPLEFT",12,-parent.cursor)
    label:SetWidth(646);label:SetWordWrap(false);label:SetText(title)
    parent.cursor=parent.cursor+32
    local width=math.min(150,math.floor((646-(#choices-1)*10)/#choices))
    for i,choice in ipairs(choices) do
        local control=button(parent,choice.name,width,function() if K:CanConfigure() then set(choice.key) end;U:Refresh() end)
        control:SetPoint("TOPLEFT",12+(i-1)*(width+10),-parent.cursor)
        self.refreshers[#self.refreshers+1]=function() control.selected=get()==choice.key;paint(control) end
    end
    parent.cursor=parent.cursor+44
end
function U:Color(parent,title,get,set)
    local y=parent.cursor
    local swatch=button(parent,title,190,function()
        local picker=ColorPickerFrame
        if not picker then K:Print(L["可在右侧输入六位颜色代码。"]);return end
        local old=K.Copy(get())
        local function changed()
            local r,g,b=picker:GetColorRGB()
            local alpha=picker.GetColorAlpha and picker:GetColorAlpha() or old[4] or 1
            set({r,g,b,alpha});U:Refresh()
        end
        local function cancelled() set(K.Copy(old));U:Refresh() end
        if picker.SetupColorPickerAndShow then
            picker:SetupColorPickerAndShow({r=old[1],g=old[2],b=old[3],opacity=old[4] or 1,hasOpacity=true,
                swatchFunc=changed,opacityFunc=changed,cancelFunc=cancelled})
        else
            picker.func=changed;picker.opacityFunc=changed;picker.cancelFunc=cancelled
            picker.hasOpacity=true;picker.opacity=1-(old[4] or 1)
            picker:SetColorRGB(old[1],old[2],old[3]);picker:Show()
        end
    end)
    swatch:SetPoint("TOPLEFT",12,-y)
    swatch.sample=swatch:CreateTexture(nil,"OVERLAY");swatch.sample:SetSize(18,18);swatch.sample:SetPoint("LEFT",7,0)
    swatch.label:ClearAllPoints();swatch.label:SetJustifyH("LEFT");swatch.label:SetPoint("LEFT",swatch.sample,"RIGHT",8,0)
    local edit=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
    panel(edit,.03,.032,.04,1);edit:SetSize(100,30);edit:SetPoint("LEFT",swatch,"RIGHT",12,0)
    edit:SetFontObject(GameFontNormal);edit:SetTextInsets(6,6,2,2);edit:SetAutoFocus(false)
    edit:SetScript("OnEnterPressed",function(owner)
        local text=owner:GetText():gsub("^#","")
        if #text==6 and text:match("^%x+$") then
            set({tonumber(text:sub(1,2),16)/255,tonumber(text:sub(3,4),16)/255,tonumber(text:sub(5,6),16)/255,get()[4] or 1})
        else K:Print(L["颜色代码应为六位十六进制，例如 #4DB8DB。"]) end
        owner:ClearFocus();U:Refresh()
    end)
    edit:SetScript("OnEscapePressed",function(owner) owner:ClearFocus();U:Refresh() end)
    self.refreshers[#self.refreshers+1]=function()
        local color=get();swatch.sample:SetColorTexture(unpack(color))
        edit:SetText(string.format("#%02X%02X%02X",math.floor(K.Clamp(color[1],0,1)*255+.5),
            math.floor(K.Clamp(color[2],0,1)*255+.5),math.floor(K.Clamp(color[3],0,1)*255+.5)))
    end
    scrollableControl(edit);parent.cursor=y+42
    return swatch
end
local directions={{key="RIGHT",name=L["向右"]},{key="LEFT",name=L["向左"]},{key="UP",name=L["向上"]},{key="DOWN",name=L["向下"]}}
function U:ShowBuffRequest(command,anchor)
    local box=self.buffRequestBox
    if not box then
        local frame=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
        frame:SetFrameStrata("FULLSCREEN_DIALOG");frame:SetFrameLevel(100)
        frame:SetToplevel(true);frame:SetClampedToScreen(true);frame:SetSize(420,106)
        frame:EnableMouse(true);panel(frame)
        local title=font(frame,14,theme.accent)
        title:SetPoint("TOPLEFT",14,-12)
        frame.title=title
        local close=button(frame,L["关闭"],64,function() frame:Hide() end)
        close:SetPoint("TOPRIGHT",-8,-5)
        box=CreateFrame("EditBox",nil,frame,"BackdropTemplate")
        box:SetHeight(28);box:SetPoint("TOPLEFT",14,-37);box:SetPoint("TOPRIGHT",-14,-37)
        panel(box,.03,.032,.04,1);box:SetFontObject(GameFontHighlight)
        box:SetTextInsets(6,6,0,0);box:SetAutoFocus(false)
        box:SetScript("OnEscapePressed",function() frame:Hide() end)
        local copy=button(frame,L["复制"],64,function()
            box:SetFocus()
            box:HighlightText()
            title:SetText(L["已全选。按 Ctrl+C 复制并关闭。"])
        end)
        copy:SetPoint("BOTTOMRIGHT",-8,-5)
        box:SetScript("OnEditFocusLost",function()
            if not copy:IsMouseOver() then frame:Hide() end
        end)
        -- Keep the edit box focused until the client has processed the copy.
        local copying
        box:SetScript("OnKeyDown",function(edit,key)
            if key~="C" then return end
            copying=IsControlKeyDown()
            if copying and edit.GetTextHighlight then
                local first,last=edit:GetTextHighlight()
                copying=first and last and first~=last
            end
        end)
        box:SetScript("OnKeyUp",function(_,key)
            if key~="C" then return end
            if copying or (copying==nil and IsControlKeyDown()) then frame:Hide() end
            copying=nil
        end)
        frame:SetScript("OnHide",function() copying=nil;box:ClearFocus() end)
        local hint=font(frame,13)
        hint:SetPoint("LEFT",frame,"BOTTOMLEFT",14,20)
        hint:SetPoint("RIGHT",copy,"LEFT",-8,0)
        hint:SetText(L["按回车打开聊天，Ctrl+V 粘贴，确认后按回车发送。"])
        self.buffRequestBox=box
    end
    local frame=box:GetParent()
    frame:ClearAllPoints()
    local size=math.floor(K.Clamp(K.db.teamBuffs.size,16,100)+.5)
    frame:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,2*size+8)
    frame.title:SetText(L["尚未发送。Ctrl+C 复制后自动关闭。"])
    frame:Show()
    box:SetText(command)
    box:SetFocus()
    box:HighlightText()
end

function U:BuildTeamBuffs(parent)
    local function apply() K.TeamBuffs:Apply() end
    self:Check(parent,L["战斗中显示"],function() return K.db.teamBuffs.showInCombat end,
        function(v) K.db.teamBuffs.showInCombat=v;apply() end)
    self:Paragraph(parent,L["在地下城、团队副本或战场组队时监控自身 Buff。战斗中可手动点击请求，自动请求只在脱战后发送。"])
    self:Paragraph(parent,L["战士／盗贼不监控智力和精神，猎人不监控精神。图标沿所选方向从固定起始边增长。"])
    local preview=button(parent,L["预览图标（15秒）"],220,function() K.TeamBuffs:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["图标大小"],function() return K.db.teamBuffs.size end,
        function(v) K.db.teamBuffs.size=v;apply() end,16,100)
    self:Range(parent,L["文字大小"],function() return K.db.teamBuffs.fontSize end,
        function(v) K.db.teamBuffs.fontSize=v;apply() end,8,40)
    self:Range(parent,L["图标间隔"],function() return K.db.teamBuffs.spacing end,
        function(v) K.db.teamBuffs.spacing=v;apply() end,0,30)
    self:Choice(parent,L["图标增长方向"],directions,function() return K.db.teamBuffs.growth end,
        function(v) K.db.teamBuffs.growth=v;apply() end)
    self:BuildTeamBuffLayout(parent,apply)
    local reset=button(parent,L["重置图标位置"],190,function() K.TeamBuffs:ResetPosition() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Section(parent,L["请求 Buff"])
    self:Check(parent,L["剩余 30 秒时自动密语"],function() return K.db.teamBuffs.autoWhisper end,
        function(v) K.db.teamBuffs.autoWhisper=v;apply() end)
    self:Check(parent,L["副本复活脱战后自动密语"],function() return K.db.teamBuffs.reviveWhisper end,
        function(v) K.db.teamBuffs.reviveWhisper=v;apply() end,
        L["在五人本和团队副本复活脱战后，重新检查缺少的团队 Buff，并向提供者发送请求。"])
    self:Paragraph(parent,L["左键直接向提供者密语请求 Buff，右键复制请求。客户端限制插件发言时，等限制解除后左键重试。自动请求仅在五人本和团队副本脱战且客户端允许发言时发送。"])
    self:Paragraph(parent,L["只有一名骑士时，战场内所有职业都请求王者。战场外治疗请求智慧（回蓝），其他天赋请求王者。多骑士时优先按 PallyPower 分配请求。没有分配时，记住给你施放这项祝福的骑士。祝福消失后仍向他请求，直到他离队或给你换了其他祝福。多骑士时，无法识别提供者的祝福通过队伍或团队频道请求。"])
    self:Paragraph(parent,L["两名骑士时，治疗和法系监控王者、智慧，物理天赋监控王者、力量。三名及以上时，有蓝条的物理天赋再加智慧。战士和盗贼只监控王者、力量。光环状态受限时暂停相关自动密语，悬停图标可查看状态。"])
end
function U:BuildPersonalBuffClasses(parent)
    local module,db=K.PersonalBuffs,K.db.personalBuffs
    local function check(key,label,hint)
        self:Check(parent,label,function() return db[key] end,
            function(value) db[key]=value;module:Apply() end,hint)
    end
    check("armor",L["法师与术士 · 护甲提醒"],L["战场推荐恶魔皮肤／冰甲术，其余场景推荐魔甲术／法师护甲。已有任一种对应护甲时收起提醒。"])
    check("intellect",L["法师 · 奥术智慧"],L["自身有奥术智慧或奥术光辉时收起提醒。"])
    check("sacrifice",L["术士 · 恶魔牺牲"],L["点出恶魔牺牲后监控四种牺牲增益。缺失时提醒吃宝宝。"])
    check("righteousFury",L["防护骑士 · 正义之怒"],L["在地下城或团队副本战斗中，缺少正义之怒时提示。"])
end
function U:BuildPersonalBuffs(parent)
    local module,db=K.PersonalBuffs,K.db.personalBuffs
    self:Check(parent,L["战斗中显示"],function() return db.showInCombat end,
        function(v) db.showInCombat=v;module:Apply() end)
    self:Section(parent,L["显示设置"])
    local preview=button(parent,L["预览图标（10秒）"],190,function() module:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["图标大小"],function() return db.size end,function(value) db.size=value;module:Refresh() end,16,100)
    self:Range(parent,L["图标间隔"],function() return db.spacing end,function(value) db.spacing=value;module:Refresh() end,0,30)
    self:Choice(parent,L["图标增长方向"],directions,function() return db.growth end,function(value) db.growth=value;module:Refresh() end)
    local reset=button(parent,L["重置图标位置"],190,function() module:ResetPosition() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
end

function U:BuildFrameFocus(parent)
    self:Check(parent,L["启用快速焦点"],function() return K.db.frameFocus.enabled end,
        function(v) K.db.frameFocus.enabled=v;K.FrameFocus:Apply() end)
    self:Paragraph(parent,L["Shift＋左键点击鼠标指向的玩家、怪物、NPC 或单位框体设为焦点。Shift＋左键点击场景空地清除焦点。框体上已有的施法绑定优先。"])
end
function U:BuildFrameBuffs(parent)
    local toggle=self:Check(parent,L["启用 Buff 团队框架"],function()
        return not K.FrameBuffs:AvoidEUI() and K.db.frameBuffs.enabled
    end,function(v)
        if not K.FrameBuffs:AvoidEUI() then K.db.frameBuffs.enabled=v;K.FrameBuffs:Apply() end
    end,L["战士／盗贼不提示智力、精神，猎人不提示精神。"])
    local status=self:Paragraph(parent,"",40)
    self.refreshers[#self.refreshers+1]=function()
        K.FrameBuffs:SyncEUI()
        local avoid=K.FrameBuffs:AvoidEUI()
        enabled(toggle,not avoid)
        status:SetText(avoid and L["EUI 团队框架已开启缺失增益提示。工具箱已自动避让，关闭 EUI 的缺失增益提示后可恢复。"]
            or L["未检测到 EUI 团队框架的缺失增益提示，可使用工具箱的 Buff 团队框架。"])
    end
    self:Paragraph(parent,L["小德监控爪子，并检查坦克职责队友的荆棘术；法师监控智力，牧师监控耐力和精神。缺少时在框体中央显示发光图标，有 Buff 隐藏，战斗或乘坐飞行点时暂停。"])
    self:Range(parent,L["图标大小"],function() return K.db.frameBuffs.size end,
        function(v) K.db.frameBuffs.size=v;K.FrameBuffs:Apply() end,10,60)
    local preview=button(parent,L["预览缺失图标（10秒）"],230,function() K.FrameBuffs:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    local refresh=button(parent,L["刷新框架"],160,function() K.FrameBuffs:Apply() end)
    refresh:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self.refreshers[#self.refreshers+1]=function()
        local active=not K.FrameBuffs:AvoidEUI()
        enabled(preview,active);enabled(refresh,active)
    end
end
function U:BuildTeamBuffLayout(parent,apply)
    local db=K.db.teamBuffs
    local function vertical() return db.growth=="UP" or db.growth=="DOWN" end
    local range=self:Range(parent,L["每行最多几个"],function() return db.maxPerRow end,
        function(v) db.maxPerRow=v;apply() end,1,K.teamBuffMaxPerLine)
    local label=font(parent,14);label:SetPoint("TOPLEFT",12,-parent.cursor)
    parent.cursor=parent.cursor+30
    local rows={{value="UP",label=L["向上"]},{value="DOWN",label=L["向下"]}}
    local columns={{value="RIGHT",label=L["向右"]},{value="LEFT",label=L["向左"]}}
    local direction=dropdown(parent,function() return vertical() and columns or rows end,
        function() return vertical() and db.columnGrowth or db.rowGrowth end,function(value)
            if not K:CanConfigure() then return end
            if vertical() then db.columnGrowth=value else db.rowGrowth=value end
            apply()
        end,230,"KzzRaidToolboxTeamRows")
    direction:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self.refreshers[#self.refreshers+1]=function()
        range.title:SetText(vertical() and L["每列最多几个"] or L["每行最多几个"])
        label:SetText(vertical() and L["多列增长方向"] or L["多行增长方向"])
    end
end
local function sceneOptions(parent,db,apply)
    parent.cursor=parent.cursor+8
    U:Section(parent,L["显示场景"])
    local options={{"outdoor",L["在野外显示"]},{"party",L["在 5 人地下城显示"]},
        {"raid",L["在团队副本显示"]},{"pvp",L["在战场显示"]}}
    for index,option in ipairs(options) do
        local key,label=option[1],option[2]
        local control=checkbox(parent,label,function() return db.areas[key] end,
            function(v) db.areas[key]=v;apply() end,265)
        local column,row=(index-1)%2,math.floor((index-1)/2)
        control:SetPoint("TOPLEFT",8+column*320,-parent.cursor-row*38)
    end
    parent.cursor=parent.cursor+76
end
function U:BuildTrinkets(parent)
    local function apply() K.Trinkets:Apply() end
    self:Paragraph(parent,L["战斗中可用的主动饰品显示就绪发光。效果生效时图标发光，中央显示效果剩余时间。效果结束后，仍在冷却的图标褪色并显示冷却余时。下方的场景设置同时控制饰品和装备监控。"])
    local preview=button(parent,L["预览发光与冷却（8秒）"],250,function() K.Trinkets:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    sceneOptions(parent,K.db.trinkets,apply)
end
function U:BuildEquipmentMonitor(parent)
    local p,e=K.EnchantProcs,K.EquipmentMonitor
    self:Section(parent,L["当前装备可监控的效果"])
    local status=font(parent,14);status:SetPoint("TOPLEFT",12,-parent.cursor)
    status:SetWidth(640);status:SetWordWrap(true)
    parent.gearSummary=status
    local start=parent.cursor
    local options=CreateFrame("Frame",nil,parent)
    options:SetWidth(666);options.cursor=0;scrollableControl(options)
    local function refresh()
        local rows,notes=e:Summary()
        local lines={}
        local db=K.db.trinkets
        if not db.enabled then lines[1]=L["|cffffcc66饰品监控总开关已关闭。|r"]
        elseif not db.areas[K:MonitorArea()] then lines[1]=L["|cffffcc66当前场景未启用监控。|r"] end
        if InCombatLockdown() then lines[#lines+1]=L["战斗中保留上次检测结果，脱战后自动更新。"] end
        for _,row in ipairs(rows) do
            local on=e:Enabled(row)
            local label=on and L["|cff73d69b已开启|r"] or L["|cff999faa未开启|r"]
            local effect=row.description
            if row.weapon then effect=L["附魔 · "]..effect
            elseif row.group=="setProc" then effect=L["套装被动 · "]..effect
            elseif row.group=="setUse" then effect=L["套装部件"]..effect end
            local rule=row.trinket and K.TrinketRules:CooldownRule(row.itemID) or row.rule
            local icd=p.CooldownSeconds(rule)
            if icd>0 then effect=effect..L["（内置冷却 "]..icd..L[" 秒）"] end
            lines[#lines+1]=label.."  |T"..row.icon..":18:18:0:0:64:64:5:59:5:59|t "..row.name.."　"..effect
        end
        if #rows==0 then lines[#lines+1]=L["当前未检测到可监控的装备效果。"] end
        if #notes>0 then lines[#lines+1]=L["|cffc7aa77套装尚未激活　"]..table.concat(notes,"　").."|r" end
        if e.waiting or (e.missing and next(e.missing)) then lines[#lines+1]=L["正在等待物品信息…"] end
        status:SetText(table.concat(lines,"\n"))
        local y=start+math.max(status:GetStringHeight(),#lines*19)+22
        options:ClearAllPoints();options:SetPoint("TOPLEFT",0,-y)
        parent.cursor=y+options.cursor;parent:SetHeight(parent.cursor+15)
        if U.currentContent==parent then U.scroll:SyncScrollBar() end
    end
    local function apply() K.Trinkets:Apply();refresh() end
    self:Section(options,L["监控开关"])
    self:Check(options,L["启用装备监控"],function() return K.db.trinkets.procEnabled end,
        function(v) K.db.trinkets.procEnabled=v;apply() end)
    for i,g in ipairs(e.groups) do
        local group=g
        local b=checkbox(options,group.name,function() return K.db.trinkets.gear[group.key] end,
            function(v) K.db.trinkets.gear[group.key]=v;apply() end,265)
        b:SetPoint("TOPLEFT",8+(i-1)%2*320,-options.cursor)
        if i%2==0 then options.cursor=options.cursor+36 end
    end
    self:Paragraph(options,L["上方列出当前已装备的饰品和装备效果。饰品沿用饰品监控总开关。下方开关控制其他装备，套装奖励满足件数后才显示。"])
    local preview=button(options,L["预览武器发光（8秒）"],230,function() K.Trinkets:Preview(true) end)
    preview:SetPoint("TOPLEFT",12,-options.cursor)
    local scan=button(options,L["重新检测"],140,function() if K:CanConfigure() then apply() end end)
    scan:SetPoint("LEFT",preview,"RIGHT",10,0);options.cursor=options.cursor+46
    self:Section(options,L["武器附魔"])
    self:Paragraph(options,L["主副手分别使用武器图标。触发时中央显示增益余时，增益结束后切回冷却余时。相同附魔分别计时，游戏未标明手别时按独立触发记录分配图标。"])
    self:Range(options,L["十字军内置冷却（秒，0 关闭）"],function() return p.CooldownSeconds(p.byID[1900]) end,
        function(v) K.db.trinkets.crusaderICD=v;apply() end,0,180)
    local groups={player=L["自身增益"],target=L["当前目标上的减益"],instant=L["瞬发效果"]}
    local last
    for _,entry in ipairs(p.rules) do
        local rule=entry
        if last~=rule.unit then
            last=rule.unit;self:Section(options,groups[last])
            if last=="instant" then self:Paragraph(options,L["仅在客户端提供明确触发或冷却数据时计时。"]) end
        end
        self:Check(options,rule.name.."　"..rule.info,function() return p:Enabled(rule) end,
            function(v) K.db.trinkets.procRules[rule.id]=v;apply() end)
    end
    options:SetHeight(options.cursor)
    self.refreshers[#self.refreshers+1]=refresh
    refresh()
end
function U:BuildTrinketIcons(parent)
    local p=K.EnchantProcs
    local function apply() K.Trinkets:Apply() end
    self:Range(parent,L["图标大小"],function() return K.db.trinkets.size end,
        function(v) K.db.trinkets.size=v;apply() end,16,100)
    self:Range(parent,L["待换图标大小（%）"],function() return K.db.trinkets.swapBadgeScale end,
        function(v) K.db.trinkets.swapBadgeScale=v;K.TrinketSwap:RefreshDisplay() end,40,100)
    self:Range(parent,L["图标间隔"],function() return K.db.trinkets.spacing end,
        function(v) K.db.trinkets.spacing=v;apply() end,0,30)
    self:Choice(parent,L["图标增长方向"],directions,function() return K.db.trinkets.growth end,
        function(v) K.db.trinkets.growth=v;apply() end)
    local reset=button(parent,L["重置图标位置"],190,function() K.Trinkets:ResetPosition() end)
    local defaults=button(parent,L["恢复默认顺序"],190,function()
        if K:CanConfigure() then K.db.trinkets.order={};apply();U:Refresh() end
    end)
    defaults:SetPoint("LEFT",reset,"RIGHT",10,0)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Section(parent,L["排列顺序"])
    self:Paragraph(parent,L["第一个图标靠近起点，其他图标沿所选方向排列。主副手可分开移动。同类装备按栏位排列，未装备或未开启的项目不留空位。"])
    local rows={}
    parent.orderRows=rows
    for i in ipairs(p:Order()) do
        local row=CreateFrame("Frame",nil,parent,"BackdropTemplate")
        row:SetSize(646,36);panel(row,.05,.045,.055,.9)
        row:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+42
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetSize(26,26)
        row.icon:SetPoint("LEFT",8,0);row.icon:SetTexCoord(.075,.925,.075,.925)
        row.title=font(row,14);row.title:SetPoint("LEFT",46,0);row.title:SetWidth(435)
        row.up=button(row,L["上移"],66,function() p:Move(row.key,-1);U:Refresh() end)
        row.up:SetPoint("RIGHT",-80,0)
        row.down=button(row,L["下移"],66,function() p:Move(row.key,1);U:Refresh() end)
        row.down:SetPoint("RIGHT",-6,0)
        rows[i]=row
    end
    local function refresh()
        local e,icons=K.EquipmentMonitor,{}
        for _,item in ipairs(e:Detected()) do icons[item.sort]=icons[item.sort] or item.icon end
        for i,key in ipairs(p:Order()) do
            local row=rows[i]
            row.key=key
            local texture=icons[key]
            if key==13 or key==14 then texture=K.Movers:TrinketIcon(key)
            elseif key==16 or key==17 then texture=texture or e:Texture(key) end
            row.icon:SetShown(texture~=nil)
            if texture then row.icon:SetTexture(texture) end
            row.title:SetText(i.."　"..e.labels[key])
            enabled(row.up,i>1);enabled(row.down,i<#rows)
        end
    end
    self.refreshers[#self.refreshers+1]=refresh
    refresh()
end

function U:BuildTrinketSwap(parent)
    local swap = K.TrinketSwap
    local db = swap.db
    self:Section(parent, L["鼠标指向更换"])
    self:Check(parent, L["启用鼠标指向更换"], function() return db.manual end,
        function(value) db.manual = value; swap:Apply() end)
    self:Paragraph(parent, L["左键使用当前饰品。悬停监控图标可点选替换饰品，白框标出当前栏位和指向的候选饰品。背包和角色栏也可用快捷键。待换饰品以白框和「换」字显示在对应图标内部左上角，右键主图标可取消手动排队。"])
    self:Choice(parent, L["悬停替换列表方向"], {{key="UP",name=L["向上"]},{key="DOWN",name=L["向下"]}},
        function() return db.pickerDirection end, function(value)
            db.pickerDirection = value
            swap:RefreshPicker()
        end)
    local bindings = button(parent, L["打开按键设置"], 128, function()
        if K:CanConfigure() then
            U.frame:Hide()
            Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
        end
    end)
    bindings:SetPoint("TOPLEFT", 12, -parent.cursor)
    local keys = font(parent, 13, {.71, .75, .81})
    keys:SetPoint("LEFT", bindings, "RIGHT", 14, 0)
    self.refreshers[#self.refreshers + 1] = function()
        local function binding(command)
            local key = GetBindingKey(command)
            return key and GetBindingText(key, "KEY_") or L["未绑定"]
        end
        keys:SetText(L["上槽 "] .. binding("KZZRAIDTRINKETUPPER") .. L["     下槽 "] .. binding("KZZRAIDTRINKETLOWER"))
    end
    parent.cursor = parent.cursor + 48

    self:Section(parent, L["自动换饰品"])
    self:Check(parent, L["启用自动换饰品"], function() return db.automatic end, function(value)
        db.automatic = value
        swap:Apply()
    end)
    self:Paragraph(parent, L["按当前天赋使用对应队列。常带进入冷却且替换可用时换出，常带转好或替换用完后换回。手动换上的队列饰品用过后恢复轮换，也可点击「恢复自动」。"])

    local editingTalent = swap.activeTalent or 1
    local talents = {{value = 1, label = L["天赋 1"]}, {value = 2, label = L["天赋 2"]}}
    local talentSelector = dropdown(parent, function() return talents end, function()
        return editingTalent
    end, function(group)
        if K:CanConfigure() then editingTalent = group end
    end, 162, "KzzRaidToolboxTrinketSwapTalent")
    local caption = font(parent, 14)
    caption:SetPoint("TOPLEFT", 12, -parent.cursor - 6)
    caption:SetText(L["编辑队列"])
    talentSelector:SetPoint("LEFT", caption, "RIGHT", 14, 0)
    local active = font(parent, 13, {.71, .75, .81})
    active:SetPoint("LEFT", talentSelector, "RIGHT", 16, 0)
    self.refreshers[#self.refreshers + 1] = function()
        local group = swap.activeTalent
        active:SetText(group and (L["当前天赋  "] .. group) or L["正在读取当前天赋"])
    end
    parent.cursor = parent.cursor + 49

    for _, slot in ipairs(swap.slots) do
        local title = font(parent, 15, theme.accent)
        title:SetPoint("TOPLEFT", 12, -parent.cursor - 7)
        title:SetText(slot == 13 and L["饰品栏 1（上槽）"] or L["饰品栏 2（下槽）"])
        local status = font(parent, 13, {.71, .75, .81})
        status:SetPoint("LEFT", title, "RIGHT", 16, 0)
        local resume = button(parent, L["恢复自动"], 100, function()
            if K:CanConfigure() and editingTalent == swap.activeTalent then swap:Resume(slot) end
        end)
        resume:SetPoint("TOPLEFT", 522, -parent.cursor)
        self.refreshers[#self.refreshers + 1] = function()
            local editingActive = editingTalent == swap.activeTalent
            status:SetText(editingActive and swap:IsHeld(slot) and L["手动优先"] or "")
            resume:SetShown(editingActive)
        end
        parent.cursor = parent.cursor + 36

        for position, caption in ipairs({L["1  常带"], L["2  替换"]}) do
            local x = 12 + (position - 1) * 314
            local label = font(parent, 13)
            label:SetPoint("TOPLEFT", x, -parent.cursor)
            label:SetText(caption)
            local selectItem = dropdown(parent, function()
                return swap:Choices(editingTalent, slot, position)
            end, function()
                local id
                if position == 1 then id = swap:PrimaryItem(editingTalent, slot)
                else id = db.queuesByTalent[editingTalent][slot][2] end
                return id, swap:Label(id)
            end, function(id)
                if K:CanConfigure() then swap:SetChoice(editingTalent, slot, position, id) end
            end, 296, "KzzRaidToolboxTrinketSwapChoice")
            selectItem:SetPoint("TOPLEFT", x, -parent.cursor - 21)
        end
        parent.cursor = parent.cursor + 69
    end
end
local function edit(parent,title,width)
    local label=font(parent,14);label:SetPoint("TOPLEFT",12,-parent.cursor);label:SetText(title)
    local control=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
    panel(control,.03,.032,.04,1);control:SetSize(width or 500,30)
    control:SetPoint("TOPLEFT",12,-parent.cursor-27)
    control:SetFontObject(GameFontNormal);control:SetAutoFocus(false);control:SetTextInsets(8,8,2,2)
    control:SetScript("OnEscapePressed",function(owner) owner:ClearFocus() end)
    scrollableControl(control);parent.cursor=parent.cursor+76;return control
end
local function consumableModule(parent)
    if K.Consumables and K.ConsumableRules then return K.Consumables end
    U:Paragraph(parent,L["请完全退出游戏后重新进入，以载入新增模块。"])
end
function U:BuildConsumables(parent)
    local M=consumableModule(parent);if not M then return end
    local db=K.db.consumables
    self:Check(parent,L["战斗中显示"],function() return db.showInCombat end,
        function(v) db.showInCombat=v;M:Apply() end)
    self:Check(parent,L["显示武器涂抹"],function() return db.weapons end,function(v) db.weapons=v;M:Apply() end)
    self:Check(parent,L["显示药剂 Buff"],function() return db.potions end,function(v) db.potions=v;M:Apply() end)
    self:Paragraph(parent,L["食物、合剂和药剂按天赋和场景显示。可在「图标排序」单独隐藏图标或设置背包有货才显示。防战左键力量食物，熊德左键敏捷食物，右键都用耐力食物。"])
    self:Paragraph(parent,L["战斗中保留进战前的按钮和左右键绑定。点击可使用允许在战斗中使用的物品，脱战后重新选择背包物品。"])
    self:Paragraph(parent,L["合剂图标显示当前实际生效的合剂和剩余时间。猫德在海加尔山、海加尔峰和深穴内优先使用自然侵攻合剂，其次精炼智慧合剂。"])
    self:Paragraph(parent,L["武器涂抹按优先级顺延。左键用第一种，右键用第二种，只有一种时两键相同。所有猎人优先用最高等级的可用法力油，增强萨优先风怒武器，之后和其他物理职业一样，先选元素磨刀石，再选其他适用石头。风怒和石头分别计时。"])
    self:Paragraph(parent,L["盗贼只用毒药，速效优先于致命。术士只用职业石，法术石优先于火焰石。其余法系输出只用巫师油，治疗只用法力油，同类油优先用高等级。"])
    local preview=button(parent,L["预览图标（10秒）"],220,function() M:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["图标大小"],function() return db.size end,function(v) db.size=v;M:Apply() end,16,100)
    self:Range(parent,L["文字大小"],function() return db.fontSize end,function(v) db.fontSize=v;M:Apply() end,8,40)
    self:Range(parent,L["图标间隔"],function() return db.spacing end,function(v) db.spacing=v;M:Apply() end,0,30)
    self:Check(parent,L["分行显示"],function() return db.splitRows end,function(v) db.splitRows=v;M:RefreshLayout();U:Refresh() end)
    local iconCount=edit(parent,L["每行图标数（最少 4 个）"],104)
    iconCount:SetNumeric(true)
    local function refreshCount() iconCount:SetText(tostring(M:IconsPerRow())) end
    local function saveCount()
        local value=K.Number(iconCount:GetText())
        if value and db.splitRows and K:CanConfigure() then
            local count=math.max(4,math.floor(value))
            if count~=M:IconsPerRow() then db.maxPerRow=count;M:RefreshLayout() end
        end
        refreshCount()
    end
    iconCount:SetScript("OnEditFocusLost",saveCount)
    iconCount:SetScript("OnEnterPressed",function(owner) saveCount();owner:ClearFocus() end)
    iconCount:SetScript("OnEscapePressed",function(owner) refreshCount();owner:ClearFocus() end)
    local horizontal={{value="RIGHT",label=L["向右"]},{value="LEFT",label=L["向左"]}}
    local vertical={{value="UP",label=L["向上"]},{value="DOWN",label=L["向下"]}}
    local label=font(parent,14);label:SetPoint("TOPLEFT",12,-parent.cursor);label:SetText(L["图标增长方向"])
    local rowLabel=font(parent,14);rowLabel:SetPoint("TOPLEFT",326,-parent.cursor);rowLabel:SetText(L["行增长方向"])
    parent.cursor=parent.cursor+28
    local choice=dropdown(parent,function()
        if db.splitRows then return horizontal end
        return {horizontal[1],horizontal[2],vertical[1],vertical[2]}
    end,function()
        if db.splitRows and (db.growth=="UP" or db.growth=="DOWN") then return "RIGHT" end
        return db.growth
    end,function(v) if K:CanConfigure() then db.growth=v;M:RefreshLayout() end end,300,"KzzRaidToolboxConsumableGrowth")
    choice:SetPoint("TOPLEFT",12,-parent.cursor)
    local rowChoice=dropdown(parent,function() return vertical end,function() return db.rowGrowth end,
        function(v) if K:CanConfigure() and db.splitRows then db.rowGrowth=v;M:RefreshLayout() end end,
        300,"KzzRaidToolboxConsumableRowGrowth")
    rowChoice:SetPoint("TOPLEFT",326,-parent.cursor);parent.cursor=parent.cursor+48
    local function updateRowControls()
        enabled(rowChoice,db.splitRows);enabled(iconCount,db.splitRows);refreshCount()
    end
    self.refreshers[#self.refreshers+1]=updateRowControls;updateRowControls()
    local reset=button(parent,L["重置图标位置"],190,function() M:ResetPosition() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    sceneOptions(parent,db,function() M:Apply() end)
end
function U:BuildConsumableOrder(parent)
    local M=consumableModule(parent);if not M then return end
    self:Paragraph(parent,L["取消「显示」可隐藏该图标。勾选「背包有货才显示」后，同类物品有一种可用就显示，全部用完即隐藏，即使增益还在。武器涂抹也计入已学会的涂抹技能。"])
    self:Paragraph(parent,L["未勾选时，缺货的药剂会标记「缺」。赞扎、诅咒之地药剂和龙息红椒在有货或增益生效时显示。战斗中固定图标，脱战后再检查背包。"])
    self:Paragraph(parent,L["在「显示设置」修改每行图标数。开启分行后，这里会自动标出每行的分隔线。"])
    local reset=button(parent,L["恢复默认顺序"],170,function() M:SetIconOrder(K.Copy(K.defaults.consumables.order));U:Refresh() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor)
    local preview=button(parent,L["预览图标（10秒）"],174,function() M:Preview() end)
    preview:SetPoint("LEFT",reset,"RIGHT",10,0)
    parent.cursor=parent.cursor+48
    local start,rows=parent.cursor,{}
    parent.orderRows=rows
    local function refresh()
        local definitions=K.ConsumableRules:IconOrder()
        local split=K.db.consumables.splitRows
        local perRow,y=M:IconsPerRow(),start
        for i,def in ipairs(definitions) do
            local row=rows[i]
            if not row then
                row=CreateFrame("Frame",nil,parent,"BackdropTemplate")
                row:SetSize(646,36);panel(row,.05,.045,.055,.9)
                row.title=font(row,14);row.title:SetPoint("LEFT",12,0)
                row.title:SetWidth(208)
                row.options=K.ConsumableRules:IconOptions(def)
                local function update()
                    M.inventoryDirty=true
                    M:RefreshLayout()
                    U:Refresh()
                end
                row.showIcon=checkbox(row,L["显示"],function() return row.options.enabled~=false end,
                    function(v) row.options.enabled=v;update() end,70,true)
                row.showIcon:SetPoint("LEFT",230,0)
                row.stock=checkbox(row,L["背包有货才显示"],function() return row.options.bagOnly end,
                    function(v) row.options.bagOnly=v;update() end,148,true)
                row.stock:SetPoint("LEFT",330,0)
                row.line=row:CreateTexture(nil,"ARTWORK");row.line:SetColorTexture(unpack(theme.accent))
                row.line:SetPoint("TOPLEFT",row,"BOTTOMLEFT",0,-7)
                row.line:SetPoint("TOPRIGHT",row,"BOTTOMRIGHT",0,-7);row.line:SetHeight(1)
                row.up=button(row,L["上移"],66,function() M:MoveIcon(row.key,-1);U:Refresh() end)
                row.up:SetPoint("RIGHT",-80,0)
                row.down=button(row,L["下移"],66,function() M:MoveIcon(row.key,1);U:Refresh() end)
                row.down:SetPoint("RIGHT",-6,0)
                rows[i]=row
            end
            row.key=def.key
            row.options=K.ConsumableRules:IconOptions(def)
            row.showIcon.refresh();row.stock.refresh()
            enabled(row.stock,row.options.enabled~=false)
            local rowEnd=split and i<#definitions and i%perRow==0
            row.line:SetShown(rowEnd)
            local item=def.id and (K:CanConfigure() and M:Item(def.id,def.title) or M.info[def.id])
            row.title:SetText(item and item.name or def.title)
            row:ClearAllPoints();row:SetPoint("TOPLEFT",12,-y);row:Show()
            y=y+(rowEnd and 52 or 42)
            enabled(row.up,i>1);enabled(row.down,i<#definitions)
        end
        for i=#definitions+1,#rows do rows[i]:Hide() end
        parent.cursor=y
        parent:SetHeight(parent.cursor+15)
        if self.currentContent==parent then self.scroll:SyncScrollBar() end
    end
    self.refreshers[#self.refreshers+1]=refresh
    refresh()
end
function U:BuildConsumableRules(parent)
    if not consumableModule(parent) then return end
    self:Paragraph(parent,L["输入物品 ID 和吃下后获得的 Buff ID，添加需要监控的药剂。每种药剂一个图标，点击使用。"])
    parent.itemID=edit(parent,L["物品 ID"],220);parent.buffID=edit(parent,"Buff ID",220)
    local save=button(parent,L["添加／保存"],180,function()
        local ok,message=K.ConsumableRules:Save(parent.itemID:GetText(),parent.buffID:GetText())
        parent.message:SetText(ok and L["已保存。"] or message)
        if ok then
            K.Consumables:Item(tonumber(parent.itemID:GetText()))
            parent.itemID:SetText("");parent.buffID:SetText("");parent.itemID:ClearFocus();parent.buffID:ClearFocus()
            K.Consumables:Apply();U:UpdateConsumableRules(parent)
        end
    end)
    save:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+44
    parent.message=font(parent,13,theme.accent);parent.message:SetPoint("TOPLEFT",12,-parent.cursor);parent.message:SetText("")
    parent.cursor=parent.cursor+32;parent.ruleStart=parent.cursor;parent.ruleRows={}
    parent:HookScript("OnShow",function() U:UpdateConsumableRules(parent) end)
    self:UpdateConsumableRules(parent)
end
function U:UpdateConsumableRules(parent)
    local entries=K.ConsumableRules:List()
    for i,entry in ipairs(entries) do
        local row=parent.ruleRows[i]
        if not row then
            row=CreateFrame("Frame",nil,parent,"BackdropTemplate");panel(row,.05,.045,.055,.9)
            row:SetSize(646,84);row:SetPoint("TOPLEFT",12,-parent.ruleStart-(i-1)*92)
            row.entry=entry
            row.check=checkbox(row,L["显示"],function() return row.entry.setting.enabled~=false end,function(v)
                if not K:CanConfigure() then return end
                row.entry.setting.enabled=v;K.Consumables:Apply()
            end,85,true);row.check:SetPoint("TOPLEFT",8,-8)
            row.name=font(row,14);row.name:SetPoint("TOPLEFT",108,-12);row.name:SetWidth(346)
            row.details=font(row,12,{.65,.7,.76});row.details:SetPoint("TOPLEFT",108,-42);row.details:SetWidth(346)
            row.edit=button(row,L["编辑"],70,function()
                parent.itemID:SetText(tostring(row.entry.id));parent.buffID:SetText(tostring(row.entry.buffID))
            end);row.edit:SetPoint("TOPRIGHT",-90,-9)
            row.remove=button(row,L["删除"],70,function()
                if K.ConsumableRules:Remove(row.entry.id) then K.Consumables:Apply();U:UpdateConsumableRules(parent) end
            end);row.remove:SetPoint("TOPRIGHT",-8,-9)
            parent.ruleRows[i]=row
        end
        row.entry=entry
        local info=K.Consumables.info[entry.id]
        row.name:SetText(info and info.name or (L["物品 #"]..entry.id))
        row.details:SetText(L["物品 ID："]..entry.id..L["    Buff ID："]..entry.buffID)
        row.check.refresh();row:Show()
    end
    for i=#entries+1,#parent.ruleRows do parent.ruleRows[i]:Hide() end
    parent.cursor=parent.ruleStart+#entries*92
    if parent.SetHeight then parent:SetHeight(math.max(1,parent.cursor+20)) end
end
function U:BuildRules(parent)
    self:Paragraph(parent,L["内置规则自动生效。装备后可在「装备监控」查看效果。手动添加规则可覆盖同一饰品的内置效果。"])
    self:Paragraph(parent,L["输入物品 ID 和触发 Buff ID。多个 ID 用逗号分隔。自身触发选自己，施加给敌人的效果选目标。"])
    parent.itemID=edit(parent,L["物品 ID"],220)
    parent.buffIDs=edit(parent,"Buff ID",600)
    parent.ruleUnit="player"
    self:Choice(parent,L["监控单位"],{{key="player",name=L["自己"]},{key="target",name=L["目标（自己施加）"]}},
        function() return parent.ruleUnit end,function(v) parent.ruleUnit=v end)
    local save=button(parent,L["添加／保存规则"],180,function()
        if not K:CanConfigure() then K:Print(L["请脱战后修改规则。"]);return end
        local ok,message=K.TrinketRules:Save(parent.itemID:GetText(),parent.buffIDs:GetText(),parent.ruleUnit)
        parent.message:SetText(ok and L["规则已保存。"] or message)
        if ok then parent.itemID:ClearFocus();parent.buffIDs:ClearFocus() end
    end)
    save:SetPoint("TOPLEFT",12,-parent.cursor)
    local restore=button(parent,L["恢复默认规则"],180,function()
        if not K:CanConfigure() then K:Print(L["请脱战后修改规则。"]);return end
        K.TrinketRules:RestoreDefaults();parent.message:SetText(L["已恢复默认规则，自定义饰品保留。"])
    end)
    restore:SetPoint("LEFT",save,"RIGHT",12,0);parent.cursor=parent.cursor+42
    parent.message=font(parent,13,theme.accent);parent.message:SetPoint("TOPLEFT",12,-parent.cursor)
    parent.message:SetWidth(620);parent.message:SetText("");parent.cursor=parent.cursor+36
    self:Section(parent,L["自定义饰品规则"])
    parent.ruleStart=parent.cursor;parent.ruleRows={};self:UpdateRules(parent)
end
function U:UpdateRules(parent)
    local entries=K.TrinketRules:List()
    for i,entry in ipairs(entries) do
        local row=parent.ruleRows[i]
        if not row then
            row=CreateFrame("Frame",nil,parent,"BackdropTemplate");panel(row,.05,.045,.055,.9)
            row:SetSize(646,82);row:SetPoint("TOPLEFT",12,-parent.ruleStart-(i-1)*90)
            row.name=font(row,14);row.name:SetPoint("TOPLEFT",10,-10);row.name:SetWidth(425)
            row.details=font(row,12,{.65,.7,.76});row.details:SetPoint("TOPLEFT",10,-38);row.details:SetWidth(425)
            row.edit=button(row,L["编辑"],70,function()
                local def=K.TrinketRules:Get(row.itemID) or K.TrinketRules.defaults[row.itemID]
                if not def then return end
                parent.itemID:SetText(tostring(row.itemID));parent.buffIDs:SetText(table.concat(def.buffIDs,","))
                parent.ruleUnit=def.unit;U:Refresh();U.scroll:SetVerticalScroll(0);U.scroll:SyncScrollBar()
            end)
            row.edit:SetPoint("RIGHT",row,"RIGHT",-88,0)
            row.remove=button(row,L["删除"],70,function()
                if not K:CanConfigure() then K:Print(L["请脱战后修改规则。"]);return end
                if not K.TrinketRules:Get(row.itemID) and K.TrinketRules.defaults[row.itemID] then
                    K.db.trinkets.rules[row.itemID]=nil;K:Signal("TRINKET_RULES")
                else K.TrinketRules:Remove(row.itemID) end
            end)
            row.remove:SetPoint("RIGHT",row,"RIGHT",-10,0);parent.ruleRows[i]=row
        end
        row.itemID=entry.itemID
        local def=entry.rule
        local name=K.TrinketRules.defaults[entry.itemID] and K.TrinketRules.defaults[entry.itemID].name
        if not name and C_Item and C_Item.GetItemInfo then
            local ok,value=pcall(C_Item.GetItemInfo,entry.itemID)
            if ok and K.Plain(value) and type(value)=="string" then name=value end
        end
        row.name:SetText((name or L["物品"]).."  #"..entry.itemID)
        row.details:SetText(def and ((def.unit=="target" and L["目标"] or L["自己"]).."  ·  Buff "..table.concat(def.buffIDs,", ")) or L["已停用"])
        row.remove.label:SetText(def and (K.TrinketRules.defaults[entry.itemID] and L["停用"] or L["删除"]) or L.RESTORE_RULE)
        row:Show()
    end
    for i=#entries+1,#parent.ruleRows do parent.ruleRows[i]:Hide() end
    parent.cursor=parent.ruleStart+#entries*90;parent:SetHeight(parent.cursor+15)
    if self.currentContent==parent then self.scroll:SyncScrollBar() end
end
function U:BuildTotems(parent)
    local db=K.db.totems
    local totems=K.Totems
    local function apply() totems:Apply() end
    self:Check(parent,L["仅缺失时显示"],function() return db.missingOnly end,
        function(v) db.missingOnly=v;apply();self:Refresh() end,
        L["只显示缺少的增益，获得增益后剩余图标自动收拢。"])
    self:Paragraph(parent,L["副本战斗中，队伍或团队里有战士时，物理天赋才监控战斗怒吼。战士自己不显示战斗怒吼。按全团或小队名单统计萨满，离线或死亡仍计入。法系和治疗只看法力之泉，物理天赋加大地之力和风怒，2 名萨满起再加风之优雅。战士和盗贼跳过法力之泉。"])
    local preview=button(parent,L["预览图标（10秒）"],220,function() K.Totems:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["图标大小"],function() return K.db.totems.size end,
        function(v) K.db.totems.size=v;apply() end,16,100)
    self:Range(parent,L["图标间隔"],function() return K.db.totems.spacing end,
        function(v) K.db.totems.spacing=v;apply() end,0,30)
    self:Choice(parent,L["图标增长方向"],{{key="RIGHT",name=L["向右"]},{key="LEFT",name=L["向左"]}},
        function() return totems:Growth() end,function(v) db[totems:GrowthKey()]=v;apply() end)
    local reset=button(parent,L["重置图标位置"],190,function() K.Totems:ResetPosition() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    if not totems:UsesMana() then
        local mana=self:Check(parent,L["法力之泉图腾"],function() return false end,function() end,L["战士和盗贼不监控法力之泉。"])
        enabled(mana,false)
    end
end
function U:BuildTargetDebuffMonsters(parent)
    local db,mitigation=K.db.targetDebuffs,K.db.targetDebuffMitigation
    local function apply() K.TargetDebuffs:ApplyAll() end
    self:Check(parent,L["仅战斗中显示"],function() return db.combatOnly end,
        function(v) db.combatOnly=v;apply() end)
    self:Check(parent,L["显示减伤 Debuff"],function() return mitigation.enabled end,
        function(v) mitigation.enabled=v;apply() end)
    self:Check(parent,L["全部显示输出 Debuff"],function() return db.showAll end,
        function(v) db.showAll=v;apply() end)
    self:Paragraph(parent,L["输出默认按天赋和队伍职业筛选。开启全部显示后，破甲、精灵之火、鲁莽诅咒和元素诅咒会一起显示。减伤包括挫志（含骑士辩护、虚弱诅咒）、雷霆一击、致死效果、智慧审判和圣光审判。"])
end
function U:BuildMitigationOrder(parent)
    local M=K.TargetDebuffMitigation
    self:Paragraph(parent,L["勾选要监控的减伤效果。实战按队伍职业筛选，预览显示所有已勾选项。"])
    local reset=button(parent,L["恢复默认顺序"],170,function()
        M:Config().order={};M:Apply();U:Refresh()
    end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor)
    local preview=button(parent,L["预览图标（10秒）"],174,function() M:Preview() end)
    preview:SetPoint("LEFT",reset,"RIGHT",10,0)
    parent.cursor=parent.cursor+48
    local rows={}
    for i in ipairs(M:IconOrder()) do
        local row=CreateFrame("Frame",nil,parent,"BackdropTemplate")
        row:SetSize(646,36);panel(row,.05,.045,.055,.9)
        row:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+42
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetSize(28,28);row.icon:SetPoint("LEFT",8,0)
        row.icon:SetTexCoord(.075,.925,.075,.925)
        row.title=font(row,14);row.title:SetPoint("LEFT",46,0)
        row.showIcon=checkbox(row,L["显示"],function() return not M:Config().hidden[row.key] end,
            function(v) M:Config().hidden[row.key]=not v or nil;M:Apply() end,70,true)
        row.showIcon:SetPoint("LEFT",388,0)
        row.up=button(row,L["上移"],66,function() M:MoveIcon(i,-1);U:Refresh() end)
        row.up:SetPoint("RIGHT",-80,0)
        row.down=button(row,L["下移"],66,function() M:MoveIcon(i,1);U:Refresh() end)
        row.down:SetPoint("RIGHT",-6,0)
        rows[i]=row
    end
    local function refresh()
        for i,def in ipairs(M:IconOrder()) do
            local row=rows[i]
            row.key=def.key
            row.icon:SetTexture("Interface\\Icons\\"..def.icon)
            row.title:SetText(i.."　"..def.name)
            row.showIcon.refresh()
            enabled(row.up,i>1);enabled(row.down,i<#rows)
        end
    end
    self.refreshers[#self.refreshers+1]=refresh
    refresh()
end
function U:BuildTargetDebuffIcons(parent)
    local function apply() K.TargetDebuffs:ApplyAll() end
    local preview=button(parent,L["预览图标（10秒）"],220,function() K.TargetDebuffs:PreviewAll() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["图标大小"],function() return K.db.targetDebuffs.size end,
        function(v) K.db.targetDebuffs.size=v;apply() end,16,100)
    self:Range(parent,L["文字大小"],function() return K.db.targetDebuffs.fontSize end,
        function(v) K.db.targetDebuffs.fontSize=v;apply() end,8,40)
    self:Range(parent,L["图标间隔"],function() return K.db.targetDebuffs.spacing end,
        function(v) K.db.targetDebuffs.spacing=v;apply() end,0,30)
    local choices={{value="RIGHT",label=L["向右"]},{value="LEFT",label=L["向左"]},
        {value="UP",label=L["向上"]},{value="DOWN",label=L["向下"]}}
    for _,entry in ipairs({{key="targetDebuffs",label=L["输出增长方向"],name="KzzRaidToolboxTargetOutputGrowth"},
        {key="targetDebuffMitigation",label=L["减伤增长方向"],name="KzzRaidToolboxTargetMitigationGrowth"}}) do
        local key=entry.key
        local label=font(parent,14);label:SetPoint("TOPLEFT",12,-parent.cursor);label:SetText(entry.label)
        parent.cursor=parent.cursor+28
        local control=dropdown(parent,function() return choices end,function() return K.db[key].growth end,
            function(v) if K:CanConfigure() then K.db[key].growth=v;apply() end end,300,entry.name)
        control:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+48
    end
    local reset=button(parent,L["重置图标位置"],190,function() K.TargetDebuffs:ResetAll() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
end
function U:BuildBurstMonitor(parent)
    local M=K.BurstMonitor
    if not M then
        self:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"])
        return
    end
    local db=K.db.burstMonitor
    local function layout() M:RefreshLayout() end
    self:Paragraph(parent,L["消耗品图标右下角显示背包数量，缺货显示 0。爆发药按当前天赋选择。盗贼和猫德另列蓟叶茶。工程达到 200 后，地精工兵炸药单独计数，另一格显示背包中数量最多的炸弹，缺货时显示致密炸药。"])
    self:Check(parent,L["点击使用药水、符文和茶"],function() return db.clickToUse end,
        function(value) db.clickToUse=value;M:Apply() end)
    self:Paragraph(parent,L["治疗天赋显示特效法力药水。治疗、猫德和猎人另有一格符文，优先显示恶魔符文，用完切换为黑暗符文。两种都没有时显示黑暗符文和 0。"])
    local preview=button(parent,L["预览爆发监控（8秒）"],218,function() M:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["图标大小"],function() return db.size end,function(v) db.size=v;layout() end,16,100)
    self:Range(parent,L["图标间隔"],function() return db.spacing end,function(v) db.spacing=v;layout() end,0,30)
    self:Choice(parent,L["图标增长方向"],directions,function() return db.growth end,function(v) db.growth=v;layout() end)
    local reset=button(parent,L["重置图标位置"],190,function()
        if K:CanConfigure() then M:ResetPosition() end
    end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    sceneOptions(parent,db,function() M:Apply() end)
end
function U:BuildCooldownAlerts(parent)
    if not K.CooldownAlerts then
        self:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"])
        return
    end
    local M=K.CooldownAlerts
    local function apply() M:Apply() end
    self:Paragraph(parent,L["冷却结束时提示 4 秒。监控已装备的主动饰品、背包中的爆发药和已学会的种族爆发技能。"])
    local preview=button(parent,L["预览提示（5秒）"],210,function() M:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["文字大小"],function() return K.db.cooldownAlerts.fontSize end,
        function(v) K.db.cooldownAlerts.fontSize=v;apply() end,12,60)
    self:Choice(parent,L["文字颜色"],{{key="YELLOW",name=L["暴雪黄"]},{key="WHITE",name=L["白色"]},{key="CUSTOM",name=L["自定义"]}},
        function() return K.db.cooldownAlerts.colorMode end,
        function(v) K.db.cooldownAlerts.colorMode=v;apply() end)
    self:Color(parent,L["自定义颜色"],function() return K.db.cooldownAlerts.color end,function(v)
        if not K:CanConfigure() then return end
        K.db.cooldownAlerts.color=v;K.db.cooldownAlerts.colorMode="CUSTOM";apply()
    end)
    local reset=button(parent,L["重置提示位置"],190,function()
        if K:CanConfigure() then M:ResetPosition() end
    end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Section(parent,L["提示项目"])
    for _,def in ipairs(M.definitions) do
        local key=def.key
        self:Check(parent,def.name,function() return K.db.cooldownAlerts.selected[key] end,
            function(v) K.db.cooldownAlerts.selected[key]=v;apply() end)
    end
end
local function threatModule(parent)
    if not K.ThreatDisplay then
        U:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"])
        return
    end
    return K.ThreatDisplay
end
function U:BuildThreat(parent)
    local M=threatModule(parent);if not M then return end
    self:Paragraph(parent,L["仅地下城／团队副本战斗中显示。大字为仇恨百分比；小字落后为 +、领先为 -，没有可比较的仇恨时隐藏。"])
    local preview=button(parent,L["预览数字与分档颜色（8秒）"],260,function() M:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Range(parent,L["大字字号"],function() return K.db.threat.bigSize end,
        function(v) K.db.threat.bigSize=v;M:Apply() end,12,100)
    self:Range(parent,L["小字字号"],function() return K.db.threat.smallSize end,
        function(v) K.db.threat.smallSize=v;M:Apply() end,8,60)
    self:Range(parent,L["数字间隔"],function() return K.db.threat.spacing end,
        function(v) K.db.threat.spacing=v;M:Apply() end,-5,5)
    self:Range(parent,L["仇恨超过此百分比时显示"],function() return K.db.threat.minPercent end,
        function(v) K.db.threat.minPercent=v;M:Apply() end,0,99)
    local reset=button(parent,L["重置仇恨显示位置"],210,function() if K:CanConfigure() then M:ResetPosition() end end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
end
local function threatColors(parent,kind)
    local M=threatModule(parent);if not M then return end
    local big=kind=="big"
    U:Paragraph(parent,big and L["按大字的仇恨百分比分四档，默认沿用原 WA 配色。"]
        or L["按差值的绝对值分四档，正负共用分档颜色；不足 1000 显示整数，达到 1000 显示 x.xk。"])
    for i=1,3 do
        local index=i
        U:Range(parent,L["第"]..i..L["处分界"]..(big and L["（%）"] or L["（仇恨值）"]),
            function() local limits={M:Limits(kind)};return limits[index] end,
            function(v) M:SetThreshold(kind,index,v);U:Refresh() end,1,big and 99 or 50000)
    end
    for i=1,4 do
        local index=i
        local swatch=U:Color(parent,L["第"]..i..L["档颜色"],function() return K.db.threat[kind.."Colors"][index] end,
            function(v)
                if not K:CanConfigure() then return end
                K.db.threat[kind.."Colors"][index]=v;M:Render()
            end)
        U.refreshers[#U.refreshers+1]=function()
            local a,b,c=M:Limits(kind);local labels
            if big then labels={"≤"..a.."%",a.."%～"..b.."%",b.."%～"..c.."%",">"..c.."%"}
            else labels={"<"..a,a.."～"..(b-1),b.."～"..(c-1),"≥"..c} end
            swatch.label:SetText(labels[index])
        end
    end
end
function U:BuildThreatBigColors(parent) threatColors(parent,"big") end
function U:BuildThreatSmallColors(parent) threatColors(parent,"small") end
local function preparationModule(parent)
    if not K.Preparation or not K.PreparationRules then
        U:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"])
        return
    end
    return K.Preparation
end
function U:BuildPreparation(parent)
    local M=preparationModule(parent);if not M then return end
    self:Check(parent,L["启用拍卖行采购清单"],function() return K.db.preparation.auctionPanel end,
        function(v) K.db.preparation.auctionPanel=v;K.PreparationShop:UpdateToggle() end,
        L["打开拍卖行时自动展开清单，点击顶部按钮可收起或展开。可预览另一套天赋的药剂需求，调整行高可等比缩放整个清单。"])
    self:Range(parent,L["采购清单行高"],function() return K.db.preparation.auctionRowHeight end,
        function(v) K.db.preparation.auctionRowHeight=v;K.PreparationShop:Refresh() end,26,60)
    self:Check(parent,L["自动交寒水魂晶任务"],function() return K.db.preparation.autoWinterfall end,
        function(v) K.db.preparation.autoWinterfall=v end,
        L["与巫医玛艾里交谈时，自动用寒水魂晶兑换魂能之力。按住 Shift 暂停。"])
    self:Check(parent,L["自动交霜槌魂精任务"],function() return K.db.preparation.autoFrostmaul end,
        function(v) K.db.preparation.autoFrostmaul=v end,
        L["与巫医玛艾里交谈时，自动用霜槌魂精兑换魂能之击。按住 Shift 暂停。"])
    self:Paragraph(parent,L["60级及以上，仅在奥格瑞玛、幽暗城、雷霆崖、暴风城、铁炉堡、达纳苏斯脱战显示。按职业与天赋检查背包数量，数量不足红色、备齐绿色。"])
    self:Paragraph(parent,L["点击游戏界面上的「材料清单」标题即可展开或收起。"])
    self:Range(parent,L["字体大小"],function() return K.db.preparation.fontSize end,
        function(v) K.db.preparation.fontSize=v;M:Apply() end,10,28)
    local columnsLabel=font(parent,14);columnsLabel:SetText(L["清单列数"])
    columnsLabel:SetPoint("TOPLEFT",12,-parent.cursor-8)
    local choices={{value=1,label=L["单列"]},{value=2,label=L["双列"]},{value=3,label=L["三列"]}}
    local function columnMode() return K.PreparationRules:ColumnMode(K.db.preparation) end
    parent.prepColumns=dropdown(parent,function() return choices end,columnMode,
        function(value) if K:CanConfigure() then K.db.preparation.columns=value;M:Apply() end end,
        192,"KzzRaidToolboxPreparationColumns")
    parent.prepColumns:SetPoint("TOPLEFT",128,-parent.cursor);parent.cursor=parent.cursor+44
    local columnGap
    columnGap=self:Range(parent,L["列间距"],function() return K.db.preparation.columnGap end,function(v)
        if columnMode()~=2 then columnGap.refresh();return end
        K.db.preparation.columnGap=v;M:Apply()
    end,0,80)
    local function updateColumnControls()
        local active=columnMode()==2
        enabled(columnGap,active)
        if not active then columnGap.edit:ClearFocus() end
    end
    self.refreshers[#self.refreshers+1]=updateColumnControls;updateColumnControls()
    self:Range(parent,L["名称与数量间隔"],function() return K.db.preparation.countGap end,
        function(v) K.db.preparation.countGap=v;M:Apply() end,0,60)
    self:Check(parent,L["显示背景"],function() return K.db.preparation.showBackground end,
        function(v) K.db.preparation.showBackground=v;M:Apply() end)
    self:Range(parent,L["背景透明度（%）"],function() return K.db.preparation.backgroundOpacity end,
        function(v) K.db.preparation.backgroundOpacity=v;M:Apply() end,0,100)
    local reset=button(parent,L["重置准备清单位置"],210,function() if K:CanConfigure() then M:ResetPosition() end end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
end
local function preparationAmount(parent,get,set)
    local box=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
    panel(box,.03,.032,.04,1);box:SetSize(92,28);box:SetFontObject(GameFontNormal)
    box:SetAutoFocus(false);box:SetNumeric(true);box:SetTextInsets(8,8,2,2)
    function box.refresh(force)
        if box.editing and not force then return end
        box:SetText(tostring(math.floor(K.Clamp(get(),0,99999))))
    end
    local function commit()
        local raw=box:GetText();local value=raw:match("^%d+$") and tonumber(raw)
        if value and value<=99999 and K:CanConfigure() and value~=get() then set(value) end
        box.refresh(true)
    end
    box:SetScript("OnEditFocusGained",function() box.editing=true end)
    box:SetScript("OnEditFocusLost",function() box.editing=false;commit() end)
    box:SetScript("OnEnterPressed",function() commit();box:ClearFocus() end)
    box:SetScript("OnEscapePressed",function() box.editing=false;box.refresh(true);box:ClearFocus() end)
    scrollableControl(box);box.refresh();return box
end
function U:UpdatePreparationChoices(parent,kind)
    local M,R=K.Preparation,K.PreparationRules
    if not M or not R then return end
    local defs,key,empty={},nil,nil
    local profile,role=M:Context();local class=profile and profile.class
    if kind=="general" then
        defs,key=R:GeneralDefs(nil,profile),R:GeneralKey(profile)
        parent.summary:SetText(key=="ANY" and L["共享通用清单"] or M:Describe())
    else
        parent.summary:SetText(M:Describe())
        key=kind=="materials" and class or R:PotionKey(profile,role)
        if kind=="materials" and class then defs=R:MaterialDefs(class)
        elseif kind=="potions" then defs=M:DrugDefs() end
        empty=class and (kind=="materials" and L["当前职业没有预设施法材料。"] or L["当前天赋暂无药剂选项。"]) or L["职业待识别。"]
    end
    parent.empty:SetText(#defs==0 and empty or "")
    local sections=parent.prepSections
    local y,count,category=parent.choiceStart,0
    for i,def in ipairs(defs) do
        if sections and category~=def.kind then
            category=def.kind;count=count+1
            local heading=sections[count]
            if not heading then heading=font(parent,17,theme.accent);sections[count]=heading end
            if count>1 then y=y+8 end
            heading:ClearAllPoints();heading:SetPoint("TOPLEFT",12,-y)
            heading:SetText(category);heading:Show();y=y+28
        end
        local row=parent.prepRows[i]
        if not row then
            row=CreateFrame("Frame",nil,parent);row:SetSize(646,40)
            row.setting={enabled=false,amount=0}
            row.check=checkbox(row,"",function() return row.setting.enabled end,function(v)
                row.setting.enabled=v;M:Apply()
            end,420,true)
            row.check:SetPoint("LEFT",0,0)
            row.amount=preparationAmount(row,function() return row.setting.amount end,function(v)
                row.setting.amount=v;M:Apply()
            end)
            row.amount:SetPoint("RIGHT",-2,0)
            row.check:SetScript("OnEnter",function(owner)
                GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:AddLine(row.name,1,.82,0)
                GameTooltip:AddLine(row.def.kind.."  ·  #"..row.def.id,1,1,1)
                if row.def.note then GameTooltip:AddLine(row.def.note,.75,.8,.85,true) end
                GameTooltip:Show()
            end)
            row.check:SetScript("OnLeave",function() GameTooltip:Hide() end)
            parent.prepRows[i]=row
        end
        local setting=R:Setting(kind,key,def)
        if row.setting~=setting then row.amount:ClearFocus();row.amount.editing=false end
        row.def,row.setting,row.name=def,setting,def.name
        row:ClearAllPoints();row:SetPoint("TOPLEFT",sections and 20 or 12,-y)
        row.check.label:SetText(row.name);row.check.refresh();row.amount.refresh();row:Show()
        y=y+42
    end
    for i=#defs+1,#parent.prepRows do parent.prepRows[i].amount:ClearFocus();parent.prepRows[i]:Hide() end
    if sections then for i=count+1,#sections do sections[i]:Hide() end end
    parent.cursor=math.max(y,parent.choiceStart+42)+6;parent:SetHeight(parent.cursor+15)
    if self.currentContent==parent then self.scroll:SyncScrollBar() end
end
function U:BuildPreparationMaterials(parent)
    local M=preparationModule(parent);if not M then return end
    self:Check(parent,L["显示职业材料"],function() return K.db.preparation.showMaterials end,
        function(v) K.db.preparation.showMaterials=v;M:Apply() end)
    self:Paragraph(parent,L["只列当前职业的最高档材料，清单数量独立保存。勾选并输入数量，0 不列入；材料节约生效时不要求商人材料，术士灵魂碎片仍保留。"])
    parent.summary=font(parent,15,theme.accent);parent.summary:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+34
    parent.empty=font(parent,14,{.65,.7,.76});parent.empty:SetPoint("TOPLEFT",12,-parent.cursor)
    parent.prepRows={};parent.choiceStart=parent.cursor;self:UpdatePreparationChoices(parent,"materials")
end
local function buildPreparationDrugChoices(parent,kind,description)
    local M=preparationModule(parent);if not M then return end
    U:Paragraph(parent,description)
    parent.summary=font(parent,15,theme.accent);parent.summary:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+34
    parent.empty=font(parent,14,{.65,.7,.76});parent.empty:SetPoint("TOPLEFT",12,-parent.cursor)
    parent.prepRows={};parent.choiceStart=parent.cursor
    if kind=="potions" then parent.prepSections={} end
    parent:HookScript("OnShow",function() M:WatchDrugs(true);U:UpdatePreparationChoices(parent,kind) end)
    parent:HookScript("OnHide",function() M:WatchDrugs(false) end)
    M:WatchDrugs(true);U:UpdatePreparationChoices(parent,kind)
end
function U:BuildPreparationGeneral(parent)
    buildPreparationDrugChoices(parent,"general",L["通用药剂列在职业材料之后。战士默认勾选有限无敌药水。增强萨使用独立清单。"])
end
function U:BuildPreparationPotions(parent)
    buildPreparationDrugChoices(parent,"potions",L["勾选要备的药剂、食物和涂抹并填写数量，拍卖行采购清单按这份清单计算缺口。武器涂抹按当前武器和天赋选取。武器战和狂暴战默认备沙漠肉丸子、冬泉火酒、猫鼬药剂、强效力量药剂和土狼兴奋剂。其他备选可按需勾选。有法力的坦克可按需勾选黑暗符文与恶魔符文。"])
end
function U:UpdatePreparationCustom(parent)
    local M,R=K.Preparation,K.PreparationRules
    if not M or not R then return end
    local defs=R:CustomList();M.uiTracked={}
    parent.empty:SetText(#defs==0 and L["尚未添加自定义物品。"] or "")
    for i,def in ipairs(defs) do
        M.uiTracked[def.id]=true
        local row=parent.customRows[i]
        if not row then
            row=CreateFrame("Frame",nil,parent,"BackdropTemplate");panel(row,.05,.045,.055,.9)
            row:SetSize(646,76);row.entry={enabled=false,amount=0}
            row.check=checkbox(row,"",function() return row.entry.enabled end,function(v)
                row.entry.enabled=v;M:Apply()
            end,370,true)
            row.check:SetPoint("TOPLEFT",8,-12);row.check.label:SetWidth(315);row.check.label:SetWordWrap(false)
            row.details=font(row,12,{.65,.7,.76});row.details:SetPoint("TOPLEFT",38,-48);row.details:SetWidth(580)
            row.amount=preparationAmount(row,function() return row.entry.amount end,function(v)
                row.entry.amount=v;M:Apply()
            end)
            row.amount:SetPoint("TOPRIGHT",row,"TOPRIGHT",-156,-8)
            row.edit=button(row,L["编辑"],64,function()
                if not K:CanConfigure() then return end
                parent:ResetCustomForm()
                parent.editingEntry=row.entry
                parent.form={class=row.def.class,tree=row.def.tree,amount=row.entry.amount,enabled=row.entry.enabled}
                parent.itemID:SetText(tostring(row.def.id));parent.amount.refresh(true)
                parent.message:SetText(L["编辑后点击添加／保存。"]);U:Refresh()
                U.scroll:SetVerticalScroll(0);U.scroll:SyncScrollBar()
            end)
            row.edit:SetPoint("TOPRIGHT",row,"TOPRIGHT",-80,-8)
            row.remove=button(row,L["删除"],64,function()
                if not R:RemoveCustom(row.entry) then return end
                if parent.editingEntry==row.entry then parent:ResetCustomForm() end
                M:Apply()
            end)
            row.remove:SetPoint("TOPRIGHT",row,"TOPRIGHT",-8,-8)
            parent.customRows[i]=row
        end
        if row.entry~=def.setting then row.amount:ClearFocus();row.amount.editing=false end
        row.entry,row.def=def.setting,def
        row:ClearAllPoints();row:SetPoint("TOPLEFT",12,-parent.customStart-(i-1)*82)
        row.check.label:SetText(M:Item(def).name);row.check.refresh();row.amount.refresh()
        local tree=def.tree==0 and L["全部天赋"] or R.treeNames[def.class][def.tree]
        row.details:SetText("#"..def.id.."  ·  "..R:ClassName(def.class)..(def.class~="ANY" and " · "..tree or ""))
        row:Show()
    end
    for i=#defs+1,#parent.customRows do parent.customRows[i].amount:ClearFocus();parent.customRows[i]:Hide() end
    parent.cursor=parent.customStart+math.max(1,#defs)*82+6;parent:SetHeight(parent.cursor+15)
    if self.currentContent==parent then self.scroll:SyncScrollBar() end
end
function U:BuildPreparationCustom(parent)
    local M=preparationModule(parent);if not M then return end
    local R=K.PreparationRules
    self:Check(parent,L["显示自定义清单"],function() return K.db.preparation.showCustom end,
        function(v) K.db.preparation.showCustom=v;M:Apply() end)
    self:Paragraph(parent,L["输入物品 ID 和准备数量，勾选后显示，数量 0 不列入。同一物品优先使用指定天赋的设置，其次职业，最后全部职业。"])
    parent.form={class="ANY",tree=0,amount=10,enabled=true}
    local top=parent.cursor
    local idLabel=font(parent,14);idLabel:SetText(L["物品 ID"]);idLabel:SetPoint("TOPLEFT",12,-top)
    parent.itemID=CreateFrame("EditBox",nil,parent,"BackdropTemplate");panel(parent.itemID,.03,.032,.04,1)
    parent.itemID:SetSize(180,28);parent.itemID:SetPoint("TOPLEFT",12,-top-24)
    parent.itemID:SetFontObject(GameFontNormal);parent.itemID:SetAutoFocus(false);parent.itemID:SetNumeric(true)
    parent.itemID:SetTextInsets(8,8,2,2);parent.itemID:SetScript("OnEscapePressed",function(owner) owner:ClearFocus() end)
    scrollableControl(parent.itemID)
    local amountLabel=font(parent,14);amountLabel:SetText(L["数量"]);amountLabel:SetPoint("TOPLEFT",220,-top)
    parent.amount=preparationAmount(parent,function() return parent.form.amount end,function(v) parent.form.amount=v end)
    parent.amount:SetPoint("TOPLEFT",220,-top-24)
    local visible=checkbox(parent,L["显示"],function() return parent.form.enabled end,
        function(v) parent.form.enabled=v end,150,true)
    visible:SetPoint("TOPLEFT",355,-top-26)
    local classLabel=font(parent,14);classLabel:SetText(L["职业"]);classLabel:SetPoint("TOPLEFT",12,-top-72)
    parent.classChoice=dropdown(parent,function() return R.classes end,function() return parent.form.class end,
        function(value) if K:CanConfigure() then parent.form.class=value;parent.form.tree=0 end end,
        240,"KzzRaidToolboxPreparationClass")
    parent.classChoice:SetPoint("TOPLEFT",12,-top-98)
    parent.treeLabel=font(parent,14);parent.treeLabel:SetText(L["天赋"]);parent.treeLabel:SetPoint("TOPLEFT",274,-top-72)
    parent.treeChoice=dropdown(parent,function() return R:Trees(parent.form.class) end,function() return parent.form.tree end,
        function(value) if K:CanConfigure() then parent.form.tree=value end end,
        240,"KzzRaidToolboxPreparationTree")
    parent.treeChoice:SetPoint("TOPLEFT",274,-top-98)
    self.refreshers[#self.refreshers+1]=function()
        local shown=parent.form.class~="ANY"
        parent.treeLabel:SetShown(shown);parent.treeChoice:SetShown(shown)
    end
    parent.cursor=top+144
    function parent:ResetCustomForm()
        self.itemID:ClearFocus();self.amount:ClearFocus();self.editingEntry=nil
        self.form={class="ANY",tree=0,amount=10,enabled=true}
        self.itemID:SetText("");self.amount.refresh(true);self.message:SetText("")
    end
    parent.save=button(parent,L["添加／保存"],150,function()
        local ok,result=R:SaveCustom(parent.itemID:GetText(),parent.amount:GetText(),parent.form.class,
            parent.form.tree,parent.form.enabled,parent.editingEntry)
        if not ok then parent.message:SetText(result);return end
        parent:ResetCustomForm();parent.message:SetText(L["已保存。"]);M:Apply();U:Refresh()
    end)
    parent.save:SetPoint("TOPLEFT",12,-parent.cursor)
    local clear=button(parent,L["清空编辑"],130,function() parent:ResetCustomForm();U:Refresh() end)
    clear:SetPoint("LEFT",parent.save,"RIGHT",12,0);parent.cursor=parent.cursor+44
    parent.message=font(parent,13,theme.accent);parent.message:SetPoint("TOPLEFT",12,-parent.cursor)
    parent.message:SetWidth(620);parent.cursor=parent.cursor+30
    self:Section(parent,L["已有条目"])
    parent.empty=font(parent,14,{.65,.7,.76});parent.empty:SetPoint("TOPLEFT",12,-parent.cursor)
    parent.customRows={};parent.customStart=parent.cursor
    parent:HookScript("OnShow",function() M:WatchCustom(true);U:UpdatePreparationCustom(parent) end)
    parent:HookScript("OnHide",function() M:WatchCustom(false) end)
    M:WatchCustom(true);self:UpdatePreparationCustom(parent)
end
K:RegisterModule("PreparationUI",function()
    K:Subscribe("PREPARATION",U,function()
        if U.updatingPreparation or not U.frame or not U.frame:IsShown() or U.current~="preparation" then return end
        U.updatingPreparation=true
        for _,kind in ipairs({"materials","general","potions"}) do
            local page=U.pages["preparation/"..kind]
            if page and (kind=="materials" or (K.Preparation.drugsOpen and U.currentTab==kind)) then U:UpdatePreparationChoices(page,kind) end
        end
        local custom=U.pages["preparation/custom"]
        if custom and K.Preparation.customOpen then U:UpdatePreparationCustom(custom) end
        U:Refresh();U.updatingPreparation=false
    end)
end)
function U:BuildReagents(parent)
    if not K.Reagents or not K.ReagentRules then
        self:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"])
        return
    end
    self:Check(parent,L["启用自动购买施法材料"],function() return K.db.reagents.enabled end,
        function(v) K.db.reagents.enabled=v;K.Reagents:Apply() end)
    self:Paragraph(parent,L["只补充当前职业各类最高等级材料。材料节约生效时自动跳过购买，数量为 0 时不购买；整包出售时可能略超出设定数量。"])
    self:Range(parent,L["至少保留金币（G）"],function() return K.db.reagents.minGold end,
        function(v) K.db.reagents.minGold=v;K.Reagents:Apply() end,0,10000)
    local class,groups=K.ReagentRules:Current()
    if not class or #groups==0 then self:Paragraph(parent,L["当前职业没有预设的施法材料。"]);return end
    local amounts=K.ReagentRules:Amounts(class)
    for _,group in ipairs(groups) do
        local title=group.title..L["："]..group.itemName
        self:Range(parent,title,function() return amounts[group.key] or 0 end,
            function(v) amounts[group.key]=v;K.Reagents:Apply() end,0,1000)
    end
end

function U:BuildConvenienceCombatTimer(parent)
    self:BuildCombatTimer(parent)
    if K.CombatTimer then
        self:Section(parent,L["外观与位置"])
        self:BuildCombatTimerStyle(parent)
    end
end
function U:BuildCombatTimer(parent)
    if not K.CombatTimer then self:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"]);return end
    local db=K.db.combatTimer
    local function apply() K.CombatTimer:Apply() end
    local timer=K.CombatTimer
    local toggle=self:Check(parent,L["启用战斗计时"],function() return not timer:Suppressed() and db.enabled end,
        function(v) if not timer:Suppressed() then db.enabled=v;apply() end end,
        L["EllesmereUI 伤害统计开启独立战斗计时器时暂停。"])
    local status=self:Paragraph(parent,timer:Suppressed() and L["EUI 独立战斗计时已开启，工具箱已自动避让。"] or L["未检测到已启用的 EUI 独立战斗计时，工具箱无需避让。"])
    local preview=button(parent,L["预览计时（8秒）"],220,function() timer:Preview() end)
    self.refreshers[#self.refreshers+1]=function()
        local active=not timer:Suppressed()
        status:SetText(active and L["未检测到已启用的 EUI 独立战斗计时，工具箱无需避让。"] or L["EUI 独立战斗计时已开启，工具箱已自动避让。"])
        enabled(toggle,active);enabled(preview,active)
    end
    preview:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Check(parent,L["仅战斗中显示"],function() return db.onlyInCombat end,function(v) db.onlyInCombat=v;apply() end,
        L["取消后，脱战时短暂保留本次战斗用时。"])
    self:Range(parent,L["脱战保留时长（秒）"],function() return db.holdSeconds end,
        function(v) db.holdSeconds=v;apply() end,0,30)
    self:Check(parent,L["首领计时优先"],function() return db.bossPriority end,function(v) db.bossPriority=v;apply() end,
        L["首领战以开战事件开始计时，短暂脱战不中断。"])
    self:Choice(parent,L["时间格式"],{{key="MS",name=L["分:秒"]},{key="HMS",name=L["时:分:秒"]}},
        function() return db.format end,function(v) db.format=v;apply() end)
    local reset=button(parent,L["重置计时位置"],190,function() K.CombatTimer:ResetPosition() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
end
function U:BuildCombatTimerStyle(parent)
    if not K.CombatTimer then self:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"]);return end
    local db=K.db.combatTimer
    local function apply() K.CombatTimer:Apply() end
    self:Range(parent,L["文字大小"],function() return db.fontSize end,function(v) db.fontSize=v;apply() end,10,60)
    self:Choice(parent,L["字体"],{{key="RURUTIA",name=L["默认字体"]},{key="GAME",name=L["游戏默认"]}},
        function() return db.font end,function(v) db.font=v;apply() end)
    self:Check(parent,L["加粗描边"],function() return db.bold end,function(v) db.bold=v;apply() end)
    self:Color(parent,L["文字颜色"],function() return db.color end,function(v) db.color=v;apply() end)
    local reset=button(parent,L["恢复白色"],150,function() db.color={1,1,1,1};apply();U:Refresh() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    self:Choice(parent,L["显示层级"],{{key="LOW",name=L["低"]},{key="MEDIUM",name=L["中"]},{key="HIGH",name=L["高"]},
        {key="DIALOG",name=L["对话框"]},{key="FULLSCREEN",name=L["全屏"]},{key="FULLSCREEN_DIALOG",name=L["全屏对话框"]}},
        function() return db.strata end,function(v) db.strata=v;apply() end)
    self:Range(parent,L["横向偏移"],function() return db.x end,function(v) db.x=v;apply() end,-1000,1000)
    self:Range(parent,L["纵向偏移"],function() return db.y end,function(v) db.y=v;apply() end,-1000,1000)
end
local function dbmCheck(ui, parent, db, key, label, description)
    return ui:Check(parent, label, function() return db[key] end, function(value)
        db[key] = value
        if db == K.db.dbmEnhancement and (key == "enabled" or key == "autoRole") then
            K.DBMEnhancement:QueueAutoRole()
        end
        K.DBMEnhancement:Refresh(true)
    end, description)
end

local function dbmRange(ui, parent, db, key, label, minimum, maximum)
    ui:Range(parent, label, function() return db[key] end, function(value)
        db[key] = value
        K.DBMEnhancement:Refresh(true)
    end, minimum, maximum)
end

function U:BuildDBMPosition(parent, key, module)
    local db = K.db[key]
    self:Section(parent, L["位置与预览"])
    local lock = dbmCheck(self, parent, db, "locked", L["锁定位置"])
    local preview = button(parent, L["预览（8 秒）"], 151, function() K.DBMEnhancement:Preview(key) end)
    local reset = button(parent, L["重置位置"], 151, function() K[module]:ResetPosition() end)
    preview:SetPoint("TOPLEFT", 12, -parent.cursor)
    reset:SetPoint("LEFT", preview, "RIGHT", 10, 0)
    parent.cursor = parent.cursor + 46
    return lock, preview
end

function U:BuildDBMCountdown(parent)
    local module, db, common = K.DBMEnhancement, K.db.dbmCountdown, K.db.dbmEnhancement
    dbmCheck(self, parent, common, "autoRole", L["自动职责"],
        L["开启后接管 DBM 自动职责。登录、重载、重新开启或切换天赋后，首次可设置队伍职责时各执行一次。治疗天赋设为治疗，其余设为输出。之后可手动调整。"])
    local hideDBM = self:Check(parent, L["隐藏已替换的 DBM / BigWigs 技能条"],
        function() return not module:TimelineSuppressed() and common.hideDBM end,
        function(value)
            if not module:TimelineSuppressed() then common.hideDBM = value; module:Refresh(true) end
        end, L["同时适用于 DBM 和 BigWigs。全程计时条超出上限时排队显示。只开竖向时间轴时，仅隐藏已上轴的原生条。"]
            .. "\n" .. L["露露轻量时间轴开启时，KZZ 只暂停竖向时间轴。全程计时条继续显示，原生条由露露管理。"])
    self.refreshers[#self.refreshers + 1] = function() enabled(hideDBM, not module:TimelineSuppressed()) end
    dbmCheck(self, parent, db, "enabled", L["显示开怪与休息倒计时"])
    dbmCheck(self, parent, db, "hideNative", L["隐藏暴雪队伍倒计时进度条"],
        L["增强倒计时条显示时隐藏原生的队伍倒计时进度条。"])
    dbmCheck(self, parent, db, "hidePullNumbers", L["隐藏开怪大数字"],
        L["显示增强开怪倒计时条时，隐藏屏幕中央的开怪大数字。"])

    local open = button(parent, L["开始开怪倒计时"], 161, function() module:StartCountdown("pull") end)
    local rest = button(parent, L["开始休息倒计时"], 161, function() module:StartCountdown("break") end)
    local cancel = button(parent, L["取消倒计时"], 126, function() module:StartCountdown() end)
    open:SetPoint("TOPLEFT", 12, -parent.cursor)
    rest:SetPoint("LEFT", open, "RIGHT", 10, 0)
    cancel:SetPoint("LEFT", rest, "RIGHT", 10, 0)
    parent.cursor = parent.cursor + 50
    dbmRange(self, parent, db, "pullSeconds", L["开怪时长（秒）"], 1, 60)
    dbmRange(self, parent, db, "breakMinutes", L["休息时长（分钟）"], 1, 60)
    self:Section(parent, L["倒计时样式"])
    for _, option in ipairs({ { "pullColor", L["开怪条颜色"] }, { "breakColor", L["休息条颜色"] } }) do
        local key, name = option[1], option[2]
        self:Color(parent, name, function() return db[key] end, function(value)
            db[key] = value
            module:Refresh(true)
        end)
    end
    dbmRange(self, parent, db, "width", L["宽度"], 140, 550)
    dbmRange(self, parent, db, "height", L["高度"], 16, 42)
    dbmRange(self, parent, db, "fontSize", L["文字大小"], 10, 26)
    self:BuildDBMPosition(parent, "dbmCountdown", "DBMCountdown")
end

function U:BuildDBMTimeline(parent)
    local module, db = K.DBMEnhancement, K.db.dbmTimeline
    local toggle = self:Check(parent, L["显示竖向时间轴"], function()
        return not module:TimelineSuppressed() and db.enabled
    end, function(value)
        if not module:TimelineSuppressed() then db.enabled = value; module:Refresh(true) end
    end)
    local notice = self:Paragraph(parent, L["露露轻量时间轴启用时，自动暂停 KZZ 竖向时间轴，关闭后恢复之前的设置。"], 48)
    dbmRange(self, parent, db, "window", L["时间轴长度（秒）"], 2, 40)
    dbmRange(self, parent, db, "length", L["轨道长度"], 100, 450)
    dbmRange(self, parent, db, "size", L["图标大小"], 18, 60)
    dbmRange(self, parent, db, "fontSize", L["文字大小"], 10, 26)
    self:Choice(parent, L["文字方向"], {
        { key = "LEFT", name = L["图标左侧"] }, { key = "RIGHT", name = L["图标右侧"] },
    }, function() return db.nameSide end, function(value)
        db.nameSide = value
        K.DBMEnhancement:Refresh(true)
    end)
    dbmRange(self, parent, db, "nameGap", L["文字与图标间距"], 0, 40)
    local lock, preview = self:BuildDBMPosition(parent, "dbmTimeline", "DBMTimeline")
    self.refreshers[#self.refreshers + 1] = function()
        local suppressed = module:TimelineSuppressed()
        notice:SetText(suppressed
            and L["已避让露露轻量时间轴（Rurutia_Timeline）。KZZ 竖向时间轴已暂停，关闭露露后恢复原设置。"]
            or L["露露轻量时间轴启用时，自动暂停 KZZ 竖向时间轴，关闭后恢复之前的设置。"])
        if suppressed then notice:SetTextColor(1, .78, .28)
        else notice:SetTextColor(.66, .7, .76) end
        enabled(toggle, not suppressed)
        enabled(lock, not suppressed)
        enabled(preview, not suppressed)
    end
end

function U:BuildDBMFullTimers(parent)
    local db = K.db.dbmFullTimers
    dbmCheck(self, parent, db, "enabled", L["显示全程计时条"])
    dbmCheck(self, parent, db, "showBorder", L["显示边框"])
    dbmCheck(self, parent, db, "hideOnTimeline", L["进入竖向时间轴后收起对应全程条"])
    dbmRange(self, parent, db, "aboveSeconds", L["轴顶提前显示（秒，0 关闭）"], 0, 120)
    dbmCheck(self, parent, db, "alwaysShowAbove", L["一直显示在轴顶"],
        L["还未开始沿轴移动的技能图标在轴顶向上排列。最先移动的图标靠近轴顶。数量沿用最多显示条数。"])
    dbmCheck(self, parent, db, "fillElapsed", L["填充已过时间（进度增长）"])
    self:Choice(parent, L["新增计时条的增长方向"], {
        { key = "DOWN", name = L["向下"] }, { key = "UP", name = L["向上"] },
        { key = "LEFT", name = L["向左"] }, { key = "RIGHT", name = L["向右"] },
    }, function() return db.growth end, function(value) db.growth = value; K.DBMEnhancement:Refresh(true) end)
    dbmRange(self, parent, db, "limit", L["最多显示条数"], 1, 16)
    dbmRange(self, parent, db, "width", L["宽度"], 140, 550)
    dbmRange(self, parent, db, "height", L["高度"], 16, 42)
    dbmRange(self, parent, db, "spacing", L["条间距"], 0, 18)
    dbmRange(self, parent, db, "fontSize", L["文字大小"], 10, 26)
    self:BuildDBMPosition(parent, "dbmFullTimers", "DBMFullTimers")
end

function U:ShowReleaseNotes(notes)
    local f=self.releaseNotesFrame
    if not f then
        f=CreateFrame("Frame","KzzRaidToolboxReleaseNotes",UIParent,"BackdropTemplate")
        self.releaseNotesFrame=f
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        panel(f,.034,.038,.05,1)
        local title=font(f,18,theme.accent)
        title:SetPoint("TOPLEFT",18,-16);title:SetText(L["更新日志"])
        f.body=font(f,14)
        f.body:SetPoint("TOPLEFT",18,-47)
        f.body:SetJustifyH("LEFT")
        f.body:SetWordWrap(true)
        local close=button(f,L["关闭"],100,function() f:Hide() end)
        close:SetPoint("BOTTOM",0,13)
        table.insert(UISpecialFrames,"KzzRaidToolboxReleaseNotes")
    end
    local width=math.min(590,UIParent:GetWidth()-32)
    f.body:SetWidth(width-36)
    f.body:SetText(notes)
    f:SetSize(width,f.body:GetStringHeight()+104)
    f:Show()
    return f:IsShown()
end

function U:CreateEditor()
    local mover=K.Movers
    if mover.view then return end
    local coordinatesTop=48+#mover.definitions*30+14
    local f=CreateFrame("Frame","KzzRaidToolboxLayoutEditor",UIParent,"BackdropTemplate")
    f:SetSize(340,coordinatesTop+282);f:SetPoint("RIGHT",UIParent,"RIGHT",-30,0)
    f:SetBackdrop({bgFile=K.media.solid,edgeFile=K.media.solid,edgeSize=1})
    f:SetBackdropColor(0,0,0,.45);f:SetBackdropBorderColor(.23,.16,.19,1)
    f:SetFrameStrata("DIALOG");f:SetFrameLevel(400);f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true)
    mover.view=f;f:Hide();table.insert(UISpecialFrames,"KzzRaidToolboxLayoutEditor")
    local title=font(f,18,theme.accent);title:SetPoint("TOPLEFT",18,-16);title:SetText(L["KZZ UI 编辑"])
    local drag=CreateFrame("Frame",nil,f);drag:SetPoint("TOPLEFT");drag:SetPoint("TOPRIGHT");drag:SetHeight(42)
    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() f:StartMoving() end)
    drag:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    local controls={rows={}};self.editorControls=controls
    for index,def in ipairs(mover.definitions) do
        local row=button(f,def.title,304,function() mover:Select(def.key) end)
        row:SetHeight(26);row:SetPoint("TOPLEFT",18,-48-(index-1)*30)
        controls.rows[def.key]=row
    end
    local function field(label,x,y,width)
        local text=font(f,13);text:SetPoint("TOPLEFT",x,y);text:SetText(label)
        local box=CreateFrame("EditBox",nil,f,"BackdropTemplate")
        panel(box,.03,.032,.04,1);box:SetSize(width or 140,30);box:SetPoint("TOPLEFT",x,y-22)
        box:SetFont(GameFontNormal:GetFont(),14,"OUTLINE");box:SetTextInsets(8,8,2,2);box:SetAutoFocus(false)
        box:SetScript("OnEditFocusGained",function(owner) owner.editing=true end)
        box:SetScript("OnEditFocusLost",function(owner) owner.editing=false end)
        box:SetScript("OnEscapePressed",function(owner) owner:ClearFocus();U:RefreshEditor() end)
        box.caption=text
        return box
    end
    controls.x=field(L["中心 X"],18,-coordinatesTop,144);controls.y=field(L["中心 Y"],178,-coordinatesTop,144)
    local function commit()
        local ok,message=mover:SetCoordinates(controls.x:GetText(),controls.y:GetText())
        if ok then controls.x:ClearFocus();controls.y:ClearFocus();U:RefreshEditor() end
        controls.message:SetText(ok and L["位置已保存"] or message or "")
    end
    controls.x:SetScript("OnEnterPressed",commit);controls.y:SetScript("OnEnterPressed",commit)
    controls.apply=button(f,L["应用坐标"],144,commit);controls.apply:SetPoint("TOPLEFT",18,-coordinatesTop-62)
    controls.step=field(L["微调步长"],178,-coordinatesTop-56,144);controls.step:SetNumeric(true)
    local function step()
        local value=K.Number(controls.step:GetText())
        if value then K.db.editor.step=K.Clamp(math.floor(value),1,100) end
        controls.step:ClearFocus();U:RefreshEditor()
    end
    controls.step:SetScript("OnEnterPressed",step);controls.step:SetScript("OnEditFocusLost",function(owner) owner.editing=false end)
    local function arrow(name,dx,dy,x,y)
        local b=button(f,name,52,function()
            step();controls.x:ClearFocus();controls.y:ClearFocus()
            mover:Nudge(dx,dy);U:RefreshEditor()
        end)
        b:SetPoint("TOPLEFT",x,y);return b
    end
    controls.up=arrow(L["上"],0,1,144,-coordinatesTop-110)
    controls.left=arrow(L["左"],-1,0,84,-coordinatesTop-144);controls.down=arrow(L["下"],0,-1,144,-coordinatesTop-144);controls.right=arrow(L["右"],1,0,204,-coordinatesTop-144)
    controls.reset=button(f,L["重置选中框体的位置"],304,function() mover:ResetSelected() end)
    controls.reset:SetPoint("TOPLEFT",18,-coordinatesTop-188)
    controls.finish=button(f,L["完成编辑"],304,function() mover:CloseEditor(true) end)
    controls.finish:SetPoint("TOPLEFT",18,-coordinatesTop-226)
    controls.message=font(f,12,{.65,.7,.76});controls.message:SetPoint("BOTTOMLEFT",18,9);controls.message:SetText(L["方向键微调 · 位置自动保存"])
    local arrows={UP={0,1},DOWN={0,-1},LEFT={-1,0},RIGHT={1,0}}
    if f.EnableKeyboard and f.SetPropagateKeyboardInput then
        f:EnableKeyboard(true)
        f:SetPropagateKeyboardInput(true)
        f:SetScript("OnKeyDown",function(owner,key)
            if not K:CanConfigure() then return end
            local delta=arrows[key]
            local focused=(GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
                or controls.x.editing or controls.y.editing or controls.step.editing
            local entry=mover.entries[mover.selected]
            local moved=delta and mover.editing and entry and entry.box:IsShown() and not entry.dragging
                and not focused and not (IsModifierKeyDown and IsModifierKeyDown()) and mover:Nudge(delta[1],delta[2])
            owner:SetPropagateKeyboardInput(not moved)
        end)
        f:SetScript("OnKeyUp",function(owner)
            if K:CanConfigure() then owner:SetPropagateKeyboardInput(true) end
        end)
        f:SetScript("OnShow",function(owner)
            if K:CanConfigure() then owner:SetPropagateKeyboardInput(true) end
        end)
    end
    f:SetScript("OnHide",function() if mover.editing then mover:CloseEditor(true) end end)
    K:Subscribe("UI_EDITOR",self,function() U:RefreshEditor() end)
end
function U:RefreshEditor()
    if not self.editorControls then return end
    local c,mover=self.editorControls,K.Movers
    if self.editorSelected~=mover.selected then
        c.x:ClearFocus();c.y:ClearFocus();self.editorSelected=mover.selected
    end
    local visible=0
    for _,def in ipairs(mover.definitions) do
        local row=c.rows[def.key]
        local enabled=mover:EntryEnabled(def)
        row:SetShown(enabled and true or false)
        if enabled then
            row:SetPoint("TOPLEFT",18,-48-visible*30)
            visible=visible+1
            row.selected=def.key==mover.selected;paint(row)
        end
    end
    local origin=mover:CoordinateLabel(mover.selected).." "
    c.x.caption:SetText(origin.."X");c.y.caption:SetText(origin.."Y")
    local x,y=mover:Coordinates()
    if not c.x.editing then c.x:SetText(string.format("%.1f",x)) end
    if not c.y.editing then c.y:SetText(string.format("%.1f",y)) end
    if not c.step.editing then c.step:SetText(tostring(math.floor(K.Clamp(K.db.editor.step,1,100)))) end
end
-- Navigation has its own styling so action buttons retain their normal borders.
local function paintNavigation(b)
    local active=b.selected
    b.indicator:SetShown(active)
    b.fill:SetColorTexture(theme.accent[1],theme.accent[2],theme.accent[3],
        active and .20 or b.hovered and .09 or 0)
    if active or b.hovered then b.label:SetTextColor(1,1,1)
    else b.label:SetTextColor(.83,.84,.88) end
end

local function navigationButton(parent,text,width,height,tab,callback)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(width,height)
    b.fill=b:CreateTexture(nil,"BACKGROUND")
    b.fill:SetAllPoints()
    b.indicator=b:CreateTexture(nil,"ARTWORK")
    b.indicator:SetColorTexture(unpack(theme.accent))
    if tab then
        b.indicator:SetPoint("BOTTOMLEFT");b.indicator:SetPoint("BOTTOMRIGHT");b.indicator:SetHeight(2)
    else
        b.indicator:SetPoint("TOPLEFT");b.indicator:SetPoint("BOTTOMLEFT");b.indicator:SetWidth(3)
    end
    b.label=font(b,14)
    b.label:SetJustifyH(tab and "CENTER" or "LEFT")
    b.label:SetPoint("LEFT",tab and 3 or 14,0)
    b.label:SetPoint("RIGHT",-4,0)
    b.label:SetWordWrap(true)
    b.label:SetText(text)
    b:SetScript("OnEnter",function() b.hovered=true;paintNavigation(b) end)
    b:SetScript("OnLeave",function() b.hovered=false;paintNavigation(b) end)
    b:SetScript("OnClick",callback)
    scrollableControl(b)
    paintNavigation(b)
    return b
end

local function addPowerButton(nav,page)
    local module=K[page.module]
    local db=K.db[page.key]
    if not module or not db then return end
    local power=CreateFrame("Button",nil,nav)
    power:SetSize(30,nav:GetHeight())
    power:SetPoint("RIGHT")
    nav.label:SetPoint("RIGHT",power,"LEFT",-2,0)
    local icon=power:CreateTexture(nil,"ARTWORK")
    icon:SetTexture("Interface\\AddOns\\KzzRaidToolbox\\Media\\Power.tga")
    icon:SetSize(18,18)
    icon:SetPoint("CENTER")
    if icon.SetSnapToPixelGrid then
        icon:SetSnapToPixelGrid(true)
        icon:SetTexelSnappingBias(.5)
    end
    local function refresh()
        local active=db.enabled and not K:SuppressionReason(page.key)
        local color=active and theme.accent or {.50,.53,.60}
        if power.hovered then color=active and {1,.62,.66} or {.80,.82,.86} end
        icon:SetVertexColor(color[1],color[2],color[3],1)
    end
    local function tooltip()
        GameTooltip:SetOwner(power,"ANCHOR_RIGHT")
        GameTooltip:AddLine(page.switchLabel)
        GameTooltip:AddLine(K:SuppressionReason(page.key) or db.enabled and L["已开启"] or L["未开启"],1,1,1)
        GameTooltip:Show()
    end
    power:SetScript("OnEnter",function() power.hovered=true;refresh();tooltip() end)
    power:SetScript("OnLeave",function() power.hovered=false;GameTooltip:Hide();refresh() end)
    power:SetScript("OnClick",function()
        if not K:CanConfigure() then return end
        if K:SuppressionReason(page.key) then return end
        db.enabled=not db.enabled
        if page.key=="targetDebuffs" then
            module:ApplyAll()
        elseif page.key=="dbmEnhancement" then
            module:QueueAutoRole()
            module:Refresh(true)
        else
            module:Apply()
        end
        if K.Movers and K.Movers.editing then K.Movers:SyncEntries() end
        U:Refresh()
        if power.hovered then tooltip() end
    end)
    nav.refreshPower=refresh
    refresh()
end

local pages={
    {key="teamBuffs",group=L["增益与准备"],module="TeamBuffs",switchLabel=L["启用团队 Buff 监控"],name=L["团队 Buff 监控"],description=L["自身 Buff 与队友框体的缺失提示"],tabs={
        {key="self",name=L["自身 Buff"],build="BuildTeamBuffs"},
        {key="frames",name=L["Buff 团队框架"],build="BuildFrameBuffs"}}},
    {key="personalBuffs",module="PersonalBuffs",switchLabel=L["启用个人 Buff 监控"],name=L["个人 Buff 监控"],description=L["按职业提示缺失的自身增益"],tabs={
        {key="general",name=L["通用选项"],build="BuildPersonalBuffs"},
        {key="class",name=L["职业选项"],build="BuildPersonalBuffClasses"}}},
    {key="consumables",module="Consumables",switchLabel=L["启用磨刀石与药剂监控"],name=L["磨刀石与药剂"],description=L["武器涂抹与药剂 Buff"],tabs={
        {key="display",name=L["显示设置"],build="BuildConsumables"},
        {key="potions",name=L["药剂选项"],build="BuildConsumableRules"},
        {key="order",name=L["图标排序"],build="BuildConsumableOrder"}}},
    {key="preparation",module="Preparation",switchLabel=L["启用副本材料药剂清单"],name=L["副本材料药剂清单"],description=L["按职业与天赋检查随身准备"],tabs={
        {key="display",name=L["显示设置"],build="BuildPreparation"},
        {key="materials",name=L["职业材料"],build="BuildPreparationMaterials"},
        {key="general",name=L["通用药剂选项"],build="BuildPreparationGeneral"},
        {key="potions",name=L["药剂选项"],build="BuildPreparationPotions"},
        {key="custom",name=L["自定义清单"],build="BuildPreparationCustom"}}},
    {key="targetDebuffs",module="TargetDebuffs",switchLabel=L["启用目标 Debuff 监控"],name=L["目标 Debuff 监控"],description=L["怪物的输出与减伤 Debuff"],tabs={
        {key="monsters",name=L["怪物 NPC"],build="BuildTargetDebuffMonsters"},
        {key="icons",name=L["图标设置"],build="BuildTargetDebuffIcons"},
        {key="mitigationOrder",name=L["减伤排序"],build="BuildMitigationOrder"}}},
    {key="trinkets",group=L["战斗监控"],module="Trinkets",switchLabel=L["启用饰品监控"],name=L["饰品监控"],description=L["可用提示、触发发光与冷却"],tabs={
        {key="monitor",name=L["监控设置"],build="BuildTrinkets"},
        {key="gear",name=L["装备监控"],build="BuildEquipmentMonitor"},
        {key="icons",name=L["监控图标选项"],build="BuildTrinketIcons"},
        {key="rules",name=L["饰品规则"],build="BuildRules"},
        {key="swap",name=L["饰品更换"],build="BuildTrinketSwap"}}},
    {key="burstMonitor",module="BurstMonitor",switchLabel=L["启用爆发监控"],name=L["爆发监控"],description=L["种族爆发、药水与炸弹冷却"],build="BuildBurstMonitor"},
    {key="cooldownAlerts",module="CooldownAlerts",switchLabel=L["启用冷却就绪提示"],name=L["冷却就绪提示"],description=L["饰品、爆发药与种族技能冷却结束时提示"],build="BuildCooldownAlerts"},
    {key="threat",module="ThreatDisplay",switchLabel=L["启用仇恨显示"],name=L["仇恨显示"],description=L["仇恨百分比与第一／第二名差值"],tabs={
        {key="display",name=L["显示设置"],build="BuildThreat"},
        {key="bigColors",name=L["大字颜色"],build="BuildThreatBigColors"},
        {key="smallColors",name=L["小字颜色"],build="BuildThreatSmallColors"}}},
    {key="totems",module="Totems",switchLabel=L["启用图腾增益"],name=L["图腾增益"],description=L["图腾与战斗怒吼"],build="BuildTotems",
        searchTerms={"仅缺失时显示","僅缺失時顯示","只显示没吃到的","missing totem","show missing only"}},
    {key="convenience",group=L["辅助功能"],name=L["便捷性设置"],description=L["快速焦点、材料补货与战斗计时"],tabs={
        {key="frameFocus",name=L["快速焦点"],build="BuildFrameFocus"},
        {key="reagents",name=L["自动购买施法材料"],build="BuildReagents"},
        {key="combatTimer",name=L["战斗计时"],build="BuildConvenienceCombatTimer"}}},
}
if K.DBMEnhancement then
    table.insert(pages, {key="dbmEnhancement",module="DBMEnhancement",switchLabel=L["启用 DBM 增强"],name=L["DBM 增强"],description=L["组队倒计时与 DBM、BigWigs 技能计时"],tabs={
        {key="countdown",name=L["开怪与休息"],build="BuildDBMCountdown"},
        {key="timeline",name=L["竖向时间轴"],build="BuildDBMTimeline"},
        {key="full",name=L["全程计时条"],build="BuildDBMFullTimers"}}})
end
U.pageDefinitions=pages

function U:FindSettings(query)
    query=query:match("^%s*(.-)%s*$"):lower()
    if query=="" then return end
    local function matches(value) return value and value:lower():find(query,1,true) end
    for _,page in ipairs(pages) do
        if matches(page.name) or matches(page.switchLabel) then return page.key end
        for _,tab in ipairs(page.tabs or {}) do
            if matches(tab.name) then return page.key,tab.key end
        end
        for _,term in ipairs(page.searchTerms or {}) do
            if matches(term) then return page.key end
        end
    end
end

function U:CreateSettingsSearch(parent)
    local input=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
    panel(input,.03,.032,.04,1)
    input:SetSize(210,30);input:SetPoint("BOTTOMLEFT",220,13)
    input:SetFont(GameFontNormal:GetFont(),14,"OUTLINE")
    input:SetTextInsets(9,9,1,1);input:SetAutoFocus(false)
    local placeholder=font(input,14,{.55,.61,.68})
    placeholder:SetPoint("LEFT",9,0);placeholder:SetText(L["搜索设置"])
    local status=font(parent,12,{.64,.69,.76})
    status:SetPoint("LEFT",input,"RIGHT",108,0)
    local function search()
        local key,tab=self:FindSettings(input:GetText())
        input:ClearFocus()
        status:SetText(key and "" or L["未找到设置"])
        if key then self:Select(key,tab) end
    end
    input:SetScript("OnTextChanged",function(owner)
        placeholder:SetShown(owner:GetText()=="")
        status:SetText("")
    end)
    input:SetScript("OnEnterPressed",search)
    input:SetScript("OnEscapePressed",function(owner) owner:ClearFocus() end)
    local submit=button(parent,L["搜索"],82,search)
    submit:SetPoint("LEFT",input,"RIGHT",8,0)
end

function U:Create()
    if self.frame then return end
    local f=CreateFrame("Frame","KzzRaidToolboxWindow",UIParent,"BackdropTemplate")
    f:SetSize(940,700);f:SetPoint("CENTER");panel(f)
    f:SetFrameStrata("DIALOG");f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true)
    f:Hide();self.frame=f
    table.insert(UISpecialFrames,"KzzRaidToolboxWindow")
    local icon=f:CreateTexture(nil,"ARTWORK");icon:SetTexture(K.icon);icon:SetDesaturated(true);icon:SetVertexColor(unpack(theme.accent));icon:SetSize(27,27);icon:SetPoint("TOPLEFT",20,-23)
    local title=font(f,18,theme.accent);title:SetPoint("TOPLEFT",54,-26);title:SetText(L["KZZ 打本工具箱"])
    local version=font(f,12,{.55,.61,.68});version:SetPoint("TOPLEFT",54,-56);version:SetText(L["无限服  ·  "]..K.version)
    local drag=CreateFrame("Frame",nil,f);drag:SetPoint("TOPLEFT");drag:SetPoint("TOPRIGHT");drag:SetHeight(80)
    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() f:StartMoving() end)
    drag:SetScript("OnDragStop",function()
        f:StopMovingOrSizing()
        local point,_,relative,x,y=f:GetPoint()
        K.db.window={point=point,relative=relative,x=x,y=y}
    end)
    local close=button(f,"×",32,function() f:Hide() end);close:SetPoint("TOPRIGHT",-16,-16);close:SetFrameLevel(drag:GetFrameLevel()+2)
    local minimap=checkbox(f,L["显示小地图图标"],function() return K.db.minimap.shown end,
        function(v) K.db.minimap.shown=v;K.Minimap:Apply() end,118)
    minimap:SetPoint("RIGHT",close,"LEFT",-132,0)
    minimap:SetFrameLevel(close:GetFrameLevel())
    local side=CreateFrame("Frame",nil,f)
    side:SetPoint("TOPLEFT",10,-86);side:SetPoint("BOTTOMLEFT",10,50);side:SetWidth(194)
    local y=0
    for _,page in ipairs(pages) do
        if page.group then
            if y>0 then y=y+8 end
            local heading=font(side,16,theme.accent)
            heading:SetPoint("TOPLEFT",8,-y-4);heading:SetText(page.group)
            y=y+28
        end
        local nav=navigationButton(side,page.name,178,34,false,function() U:Select(page.key) end)
        nav:SetPoint("TOPLEFT",8,-y)
        if page.module then addPowerButton(nav,page) end
        self.navigation[page.key]=nav
        y=y+35
    end
    self.pageTitle=font(f,23);self.pageTitle:SetPoint("TOPLEFT",225,-26)
    self.pageDescription=font(f,14,{.64,.69,.76});self.pageDescription:SetPoint("TOPLEFT",226,-58)
    local line=f:CreateTexture(nil,"ARTWORK");line:SetColorTexture(.24,.12,.15,1)
    line:SetPoint("TOPLEFT",226,-126);line:SetPoint("TOPRIGHT",-30,-126);line:SetHeight(1)
    self.tabLine=line
    self.scroll=scrollFrame(f)
    self.scroll:SetPoint("TOPLEFT",218,-143);self.scroll:SetPoint("BOTTOMRIGHT",-38,56)
    local reload=button(f,L["重载界面"],116,function() ReloadUI() end);reload:SetPoint("BOTTOMRIGHT",-22,13)
    self.editorButton=button(f,L["UI 编辑"],178,function() K.Movers:OpenEditor() end)
    self.editorButton:SetSize(178,43);self.editorButton:SetPoint("BOTTOMLEFT",18,4)
    self:CreateSettingsSearch(f)
    local w=K.db.window
    if w.point and w.relative and type(w.x)=="number" and type(w.y)=="number" then
        f:ClearAllPoints();f:SetPoint(w.point,UIParent,w.relative,w.x,w.y)
    end
end
function U:Select(key,tabKey)
    if key=="frameFocus" or key=="reagents" or key=="combatTimer" then
        key,tabKey="convenience",key
    end
    self:Create()
    for _,page in ipairs(pages) do
        if page.key==key then
            self.current=key
            self.pageTitle:SetText(page.name);self.description=page.description
            for name,nav in pairs(self.navigation) do
                nav.selected=name==key;paintNavigation(nav)
            end
            for _,list in pairs(self.tabButtons) do for _,tab in pairs(list) do tab:Hide() end end
            self.tabButtons[key]=self.tabButtons[key] or {}
            local selected=page.tabs and (tabKey or self.selectedTabs[key] or page.tabs[1].key)
            local definition=not page.tabs and page or nil
            for i,tab in ipairs(page.tabs or {}) do
                local control=self.tabButtons[key][tab.key]
                if not control then
                    local width=math.min(150,math.floor((646-(#page.tabs-1)*10)/#page.tabs))
                    control=navigationButton(self.frame,tab.name,width,32,true,function() U:Select(key,tab.key) end)
                    control:SetPoint("TOPLEFT",226+(i-1)*(width+10),-86)
                    self.tabButtons[key][tab.key]=control
                end
                control.selected=tab.key==selected;paintNavigation(control);control:Show()
                if control.selected then definition=tab end
            end
            if not definition then return self:Select(key,page.tabs[1].key) end
            self.currentTab=page.tabs and definition.key or nil;self.selectedTabs[key]=self.currentTab
            self.tabLine:SetShown(page.tabs~=nil)
            self.scroll:ClearAllPoints()
            self.scroll:SetPoint("TOPLEFT",218,page.tabs and -143 or -94)
            self.scroll:SetPoint("BOTTOMRIGHT",-38,56)
            if self.currentContent then self.currentContent:Hide() end
            local cacheKey=key.."/"..definition.key
            local content=self.pages[cacheKey]
            if not content then
                self.refreshers={}
                content=CreateFrame("Frame",nil,self.scroll)
                content:EnableMouse(true)
                content:SetSize(676,1);content.cursor=0
                scrollableControl(content)
                self[definition.build](self,content)
                content:SetHeight(math.max(1,content.cursor+15))
                content.refreshers=self.refreshers
                self.pages[cacheKey]=content
            else self.refreshers=content.refreshers end
            self.scroll:SetScrollChild(content);self.scroll:SetVerticalScroll(0)
            self.currentContent=content;content:Show()
            self.scroll:SyncScrollBar()
            self:Refresh()
            break
        end
    end
end
function U:Rebuild()
    local key=self.current or "teamBuffs"
    local offset=self.scroll and self.scroll:GetVerticalScroll() or 0
    local tab=self.currentTab
    self.pages[key.."/"..(tab or key)]=nil
    self:Select(key,tab)
    if self.scroll then self.scroll:SetVerticalScroll(math.min(offset,self.scroll:GetVerticalScrollRange())) end
    self.scroll:SyncScrollBar()
end
function U:Refresh()
    if self.refreshing then return end
    self.refreshing=true
    if self.pageDescription then self.pageDescription:SetText(K:SuppressionReason(self.current) or self.description) end
    for _,nav in pairs(self.navigation) do
        if nav.refreshPower then nav.refreshPower() end
    end
    for _,refresh in ipairs(self.refreshers) do refresh() end
    self.refreshing=false
end
function U:Open(page)
    if K.Movers and K.Movers.euiEditing then return end
    if K.Movers and K.Movers.editing then K.Movers:CloseEditor(false) end
    if page=="editor" then page="teamBuffs" end
    self:Create()
    if not page and self.frame:IsShown() then self.frame:Hide();return end
    self.frame:Show()
    self:Select(page or self.current or "teamBuffs")
    local default=K.defaults.window
    self.frame:ClearAllPoints()
    self.frame:SetPoint(default.point or "CENTER",UIParent,default.relative or "CENTER",default.x or 0,default.y or 0)
end
K:RegisterModule("UI",function()
    K:Subscribe("SETTINGS",U,function() if U.frame and U.frame:IsShown() then U:Refresh() end end)
    K:Subscribe("TRINKET_SWAP",U,function()
        if U.frame and U.frame:IsShown() and U.current=="trinkets" and U.currentTab=="swap" then U:Refresh() end
    end)
    K:Subscribe("TRINKET_RULES",U,function()
        local page=U.pages["trinkets/rules"]
        if page then U:UpdateRules(page) end
        if U.frame and U.frame:IsShown() and U.current=="trinkets" and U.currentTab=="gear" then U:Refresh() end
    end)
end)
