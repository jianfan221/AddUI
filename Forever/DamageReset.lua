-- 无限服（Camelot）：进副本自动重置伤害统计
-- 同一个队长进同一个本 → 不重置；登录/重载时已在本里 → 不重置；其他情况 → 重置
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

-- 无限服 UnitName 有两个返回值，用空格拼起来才是完整名字（同 FlightTime.lua 的 CharKey）
local function FullName(unit)
	local name, part2 = UnitName(unit)
	if not name then return nil end
	if part2 and part2 ~= "" then return name .. " " .. part2 end
	return name
end

-- 当前队伍队长名；单人就是自己
local function GetLeaderName()
	if UnitIsGroupLeader("player") then return FullName("player") end
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			if UnitIsGroupLeader("raid" .. i) then return FullName("raid" .. i) end
		end
	else
		for i = 1, GetNumSubgroupMembers() do
			if UnitIsGroupLeader("party" .. i) then return FullName("party" .. i) end
		end
	end
	return FullName("player")
end

local firstEnter = true -- 登录/重载后的第一次进入世界

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function()
	local isLogin = firstEnter
	firstEnter = false
	if not IsInInstance() then return end
	local instanceID = select(8, GetInstanceInfo())
	if not instanceID then return end

	C_Timer.After(0.5, function() -- 等队伍信息同步再判队长
		if not IsInInstance() then return end
		local leader = GetLeaderName()
		local saved = AddUIDB.insDamageResetData
		AddUIDB.insDamageResetData = { leader = leader, instanceID = instanceID }

		if isLogin then return end -- 登录/重载时就在本里：不重置
		if saved and saved.instanceID == instanceID and saved.leader == leader then return end -- 同一个队长进同一个本

		if C_CVar.GetCVar("damageMeterEnabled") == "0" then return end
		if C_DamageMeter and C_DamageMeter.ResetAllCombatSessions then
			C_DamageMeter.ResetAllCombatSessions()
			print("|cffb044a2ADDUI:|r 已重置伤害统计")
		end
	end)
end)
