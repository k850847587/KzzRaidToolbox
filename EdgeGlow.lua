local _,K=...
-- Native animation equivalent of the user's first Swipe subglow:
-- Pixel, 8 lines, 0.15 rotations/sec, length 10, thickness 1, no border.
-- Mask asset/technique used by LibCustomGlow-1.0 (MIT, see Licenses).
local G={canvasSize=40,settings={lines=8,frequency=.15,length=10,thickness=1,
    color={1,210/255,153/255,1}}}
K.EdgeGlow=G
-- The ready indicator uses pre-rendered perimeter phases. One sheet cycle
-- advances the eight identical lines by one spacing, matching the Path
-- effect's speed without asking Path to move eight masked textures.
G.ready={frameSize=64,rows=8,columns=8,frames=64,
    texture="Interface\\AddOns\\KzzRaidToolbox\\Media\\TrinketReadyGlow.tga"}
function G:CreateReady(parent)
    local sheet=self.ready
    local holder=CreateFrame("Frame",nil,parent)
    holder:SetSize(sheet.frameSize,sheet.frameSize);holder:SetPoint("CENTER",parent,"CENTER")
    holder:EnableMouse(false);holder:SetFrameLevel(parent:GetFrameLevel()+2)
    holder.texture=holder:CreateTexture(nil,"OVERLAY");holder.texture:SetAllPoints(holder)
    holder.texture:SetTexture(sheet.texture);holder.texture:SetVertexColor(unpack(self.settings.color))
    local group=parent:CreateAnimationGroup();group:SetLooping("REPEAT")
    local flip=group:CreateAnimation("FlipBook")
    assert(flip:SetTarget(holder.texture),"Cannot bind ready glow animation")
    flip:SetOrder(1);flip:SetDuration(1/(self.settings.frequency*self.settings.lines))
    flip:SetFlipBookRows(sheet.rows);flip:SetFlipBookColumns(sheet.columns);flip:SetFlipBookFrames(sheet.frames)
    flip:SetFlipBookFrameWidth(0);flip:SetFlipBookFrameHeight(0)
    holder.flip=flip
    return holder,group
end
function G:Create(parent)
    local size,settings=self.canvasSize,self.settings
    local holder=CreateFrame("Frame",nil,parent)
    holder:SetSize(size,size);holder:SetPoint("CENTER",parent,"CENTER");holder:EnableMouse(false)
    holder:SetFrameLevel(parent:GetFrameLevel()+2)
    holder:SetClipsChildren(true)
    local canvas=CreateFrame("Frame",nil,holder);canvas:SetAllPoints(holder);canvas:EnableMouse(false)
    local mask=canvas:CreateMaskTexture(nil,"ARTWORK")
    mask:SetTexture("Interface\\AdventureMap\\BrokenIsles\\AM_29","CLAMPTOWHITE","CLAMPTOWHITE")
    mask:SetPoint("TOPLEFT",canvas,"TOPLEFT",settings.thickness,-settings.thickness)
    mask:SetPoint("BOTTOMRIGHT",canvas,"BOTTOMRIGHT",-settings.thickness,settings.thickness);mask:Show()
    -- The inner mask and outer clip leave only a one-pixel perimeter. A small
    -- square follows that perimeter; at a corner it naturally forms an L.
    local positions={{0,0},{0,size/2},{0,size},{size/2,size},{size,size},{size,size/2},{size,0},{size/2,0}}
    local group=parent:CreateAnimationGroup();group:SetLooping("REPEAT")
    holder.lines={};holder.mask=mask
    for i=1,settings.lines do
        local start=positions[i]
        local texture=canvas:CreateTexture(nil,"OVERLAY")
        texture:SetColorTexture(unpack(settings.color));texture:SetSize(settings.length,settings.length)
        texture:SetPoint("CENTER",canvas,"BOTTOMLEFT",start[1],start[2]);texture:AddMaskTexture(mask)
        local path=group:CreateAnimation("Path")
        assert(path:SetTarget(texture),"Cannot bind pixel glow animation")
        path:SetOrder(1);path:SetDuration(1/settings.frequency);path:SetCurveType("NONE")
        for step=0,8 do
            local position=positions[(i-1+step)%8+1]
            local point=path:CreateControlPoint(nil,nil,step+1)
            point:SetOffset(position[1]-start[1],position[2]-start[2])
        end
        holder.lines[i]={texture=texture,path=path}
    end
    -- The native aura button owns start/stop, including for secret auras.
    -- Geometry is built once before adoption: no Lua OnUpdate or aura polling.
    return holder,group
end
