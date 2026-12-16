local _,K=...
local L = K.L
local M={}
K.Minimap=M

local function applyEllesmereVisibility(button, shown)
    local db = _G._EMM_DB
    local profile = db and db.profile and db.profile.minimap
    local wanted, apply = _G._EBS_AddonVisible, _G._EMM_ApplyMinimap
    if not (profile and profile.enabled and type(wanted) == "table" and type(apply) == "function") then return false end
    -- An ungrouped EUI button still has Minimap as its parent.
    if wanted[button] ~= shown then
        wanted[button] = shown
        if not shown then button:Hide() end
        K:After("minimap-ellesmere", 0, apply)
    end
    return true
end

function M:Position()
    if not self.button or self.button:GetParent()~=Minimap then return end
    local radius=Minimap:GetWidth()/2+10
    local angle=math.rad(K.db.minimap.angle or 245)
    local x,y=math.cos(angle)*radius,math.sin(angle)*radius
    if GetMinimapShape and GetMinimapShape()=="SQUARE" then
        x=math.max(-radius,math.min(radius,x*1.414));y=math.max(-radius,math.min(radius,y*1.414))
    end
    self.button:ClearAllPoints();self.button:SetPoint("CENTER",Minimap,"CENTER",x,y)
end
function M:Apply()
    if not Minimap then return end
    if not self.button then
        local b=CreateFrame("Button","KzzRaidToolboxMinimapButton",Minimap);self.button=b
        b:SetSize(32,32);b:RegisterForClicks("LeftButtonUp","RightButtonUp");b:RegisterForDrag("LeftButton")
        b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        local icon=b:CreateTexture(nil,"ARTWORK");icon:SetTexture(K.icon)
        b.icon=icon
        icon:SetDesaturated(true);icon:SetVertexColor(unpack(K.theme.accent));icon:SetSize(30,30);icon:SetPoint("CENTER")
        b:SetScript("OnClick",function()
            if M.dragged then M.dragged=nil;return end
            K:Open()
        end)
        b:SetScript("OnEnter",function(owner)
            GameTooltip:SetOwner(owner,"ANCHOR_LEFT");GameTooltip:AddLine(L["KZZ 打本工具箱"],unpack(K.theme.accent,1,3))
            GameTooltip:AddLine(L["团队增益与副本提醒"],1,1,1);GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        b:SetScript("OnDragStart",function(owner)
            M.dragged=true;GameTooltip:Hide()
            owner:SetScript("OnUpdate",function()
                local x,y=GetCursorPosition();local cx,cy=Minimap:GetCenter()
                if not cx or not cy then return end
                local scale=Minimap:GetEffectiveScale()
                K.db.minimap.angle=math.deg(math.atan2(y/scale-cy,x/scale-cx));M:Position()
            end)
        end)
        b:SetScript("OnDragStop",function(owner)
            owner:SetScript("OnUpdate",nil);K:After("minimap-drag-end",0,function() M.dragged=nil end)
        end)
        b:SetScript("OnHide",function(owner) owner:SetScript("OnUpdate",nil) end)
    end
    if applyEllesmereVisibility(self.button, K.db.minimap.shown) then return end
    if self.button:GetParent() ~= Minimap then
        self.button:SetShown(K.db.minimap.shown)
        return
    end
    self.button:SetFrameStrata("HIGH")
    self.button:SetFrameLevel(math.max(100,self.button:GetParent():GetFrameLevel()+10))
    self:Position();self.button:SetShown(K.db.minimap.shown)
end
K:RegisterModule("Minimap",nil,function() M:Apply() end)
