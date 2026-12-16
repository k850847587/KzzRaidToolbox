local _,K=...
local T={blocked=false,ready=false}
K.Travel=T
function T:Refresh()
    if InCombatLockdown() then return end
    local blocked=false
    if type(UnitOnTaxi)=="function" then
        local ok,value=pcall(UnitOnTaxi,"player")
        blocked=not ok or not K.Plain(value) or value==true
    end
    local changed=self.ready and self.blocked~=blocked
    self.ready=true;self.blocked=blocked
    if changed then K:Signal("TRAVEL",blocked) end
end
K:RegisterModule("Travel",function()
    for _,event in ipairs({"PLAYER_CONTROL_LOST","PLAYER_CONTROL_GAINED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED"}) do
        K:On(event,T,function()
            T:Refresh()
            if not InCombatLockdown() then K:After("travel-settle",.2,function() T:Refresh() end) end
        end)
    end
    K:On("UNIT_FLAGS",T,function(_,unit) if K.Plain(unit) and unit=="player" then T:Refresh() end end)
end,function() T:Refresh() end)
