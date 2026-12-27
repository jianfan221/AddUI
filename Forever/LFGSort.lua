local _, ns = ...

-- 无限服：寻求组队列表排序（单独文件）
-- 顺序：自己发布的置顶 → 不在队伍时队伍优先 / 在队伍时个人优先 → 同段内活动数超过 3 个的排最后 → 同段内最新发布在前
-- 做法：hooksecurefunc 后置钩子挂在 LFGBrowseUtil_SortSearchResults 上（暴雪先按原生规则排完，我们再排）
--
-- ⚠️ 不能直接写 _G.LFGBrowseUtil_SortSearchResults（接管 / 还原都不行）：
--   被插件写过的全局变量会染脏，战斗中暴雪通过它调用原版排序时整个执行都算 tainted by 'AddUI'，
--   SortCB(:1362) 一比较秘密值 hasSelf 就报错。
--   （hooksecurefunc 是引擎做的安全包装，暴雪调它时原版排序仍是干净的——所以只能用 hooksecurefunc。）
-- ⚠️ 无限服实测：只有**战斗中**才会返回秘密值（副本里非战斗状态是明文）。
--   所以受限时直接 return：不读任何字段、不写 results，列表保持暴雪原生顺序。
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

-- ⚠️ 用事件维护的标志，不要读 InCombatLockdown()：
--   InCombatLockdown() 会滞后于 PLAYER_REGEN_DISABLED（BuffReminders/GameContext.lua:7 同结论）。
--   若 addon 在战斗中被按需加载，那一刻 InCombatLockdown() 可能还是 false → 会把 inCombat 判成 false。
local inCombat = InCombatLockdown()
local inEncounter = false
local inPvP = false

-- 战场（pvp/arena）里秘密值整局都生效，不一定在战斗中
local function UpdatePvPState()
	local inInstance, instanceType = IsInInstance()
	inPvP = inInstance and (instanceType == "pvp" or instanceType == "arena") and true or false
end
UpdatePvPState()

-- 秘密值生效条件：遭遇战 / 挑战模式 / PvP 限制生效 —— 所以遭遇战、战场也算
local function IsRestricted()
	return inCombat or inEncounter or inPvP
end

local function Plain(v)
	if v ~= nil and type(issecretvalue) == "function" and issecretvalue(v) == true then
		return nil
	end
	return v
end

local function SortResults(results)
	if not (AddUIDB and AddUIDB.lfgSort) then return end
	-- 受限时不碰：秘密值阶段连读带写都不做，保持暴雪原生顺序
	if IsRestricted() or InCombatLockdown() then return end

	if type(results) ~= "table" or #results < 2 then return end

	local inGroup = IsInGroup()
	local rows = {}
	for i = 1, #results do
		local id = results[i]
		if type(id) ~= "number" then return end
		local ok, info = pcall(C_LFGList.GetSearchResultInfo, id)
		if not ok or type(info) ~= "table" then return end

		local hasSelf = Plain(info.hasSelf)
		local numMembers = Plain(info.numMembers)
		local age = Plain(info.age)
		if hasSelf == nil or type(numMembers) ~= "number" or type(age) ~= "number" then return end

		local activityIDs = info.activityIDs
		local numActivities = 0
		if type(activityIDs) == "table" then
			local n = #activityIDs
			if type(n) == "number" then numActivities = n end
		end

		rows[i] = {
			id = id,
			index = i,
			self = hasSelf == true,
			solo = numMembers == 1,
			many = numActivities > 3,
			age = age,
		}
	end

	table.sort(rows, function(a, b)
		-- 1. 自己发布的队伍始终最前
		if a.self ~= b.self then return a.self end
		-- 2. 在队伍时个人优先，不在队伍时队伍优先
		if a.solo ~= b.solo then
			if inGroup then return a.solo end
			return not a.solo
		end
		-- 3. 同段内选了 3 个以上活动的多副本队伍排最后
		if a.many ~= b.many then return not a.many end
		-- 4. 同段内 age 越小越新
		if a.age ~= b.age then return a.age < b.age end
		return a.index < b.index
	end)

	for i = 1, #rows do results[i] = rows[i].id end
end

-- 回弹抑制（用户方案）：`LFG_LIST_SEARCH_RESULTS_RECEIVED` 只在「我们刚发起搜索、正在等结果」时才让浏览框接收，
-- 结果返回后（0.2s 去抖）立刻注销；下次点刷新/换筛选（LFGBrowse_DoSearch）再注册回去。
--   → 服务器后续的自动推送不再触发 UpdateResultList（RemoveDataProvider → 滚回顶部），列表不会突然回弹。
-- ⚠️ 必须「先注册再发搜索」：Blizzard 收到该事件时才把 searching 置 false，
--    漏收一次 → searching 永远 true → 刷新按钮变灰、DoSearch 被 `if not searching` 挡住。
-- ⚠️ 用 0.2s 去抖而非收到即注销：该事件语义是「结果集合已变化」，一次搜索的结果可能分多批返回。
local RESULTS_EVENT = "LFG_LIST_SEARCH_RESULTS_RECEIVED"
local SETTLE_DELAY = 0.2
local waitingResults = false
local settleTimer = nil

local function Install()
	if not (AddUIDB and AddUIDB.lfgSort) then return end
	if type(LFGBrowseUtil_SortSearchResults) ~= "function" then return end
	if not ns.lfgSortHooked then
		ns.lfgSortHooked = true
		hooksecurefunc("LFGBrowseUtil_SortSearchResults", SortResults)
	end
	-- 发起搜索时重新注册结果事件（回弹抑制，见下方说明）
	if type(LFGBrowse_DoSearch) == "function" and not ns.lfgDoSearchHooked then
		ns.lfgDoSearchHooked = true
		hooksecurefunc("LFGBrowse_DoSearch", function()
			-- 只有真的发出了搜索（DoSearch 内部会把 searching 置 true）才注册
			local frame = LFGBrowseFrame
			if frame and frame.searching then
				-- 取消上一轮残留的去抖计时：否则它到期会把这一轮的注册撤掉 → 结果收不到 → searching 卡 true
				if settleTimer then
					settleTimer:Cancel()
					settleTimer = nil
				end
				waitingResults = true
				frame:RegisterEvent(RESULTS_EVENT)
			end
		end)
	end
end

-- 等待结束：把浏览框的结果事件注销掉（回弹抑制），服务器后续推送就不会再触发 UpdateResultList
local function FinishWaiting()
	waitingResults = false
	local frame = LFGBrowseFrame
	if frame then
		frame:UnregisterEvent(RESULTS_EVENT)
	end
end

-- 收到结果事件（由我们自己的帧收，与浏览框是否注册无关）→ 重置 0.2s 去抖计时
local function OnResultsReceived()
	if not waitingResults then return end
	if settleTimer then
		settleTimer:Cancel()
		settleTimer = nil
	end
	settleTimer = C_Timer.NewTimer(SETTLE_DELAY, function()
		settleTimer = nil
		-- 期间又发出了一次搜索（searching 还挂着）：不能注销，等这轮结果自己回来再结算
		local frame = LFGBrowseFrame
		if frame and frame.searching then return end
		FinishWaiting()
	end)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent(RESULTS_EVENT)
eventFrame:RegisterEvent("LFG_LIST_SEARCH_FAILED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("ENCOUNTER_START")
eventFrame:RegisterEvent("ENCOUNTER_END")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
	if not (AddUIDB and AddUIDB.lfgSort) then return end
	if event == RESULTS_EVENT then
		OnResultsReceived()
		return
	end
	if event == "LFG_LIST_SEARCH_FAILED" then
		-- 搜索失败（如频率限制）：不会再来结果事件，直接结算掉，别把结果事件留在注册状态
		if settleTimer then
			settleTimer:Cancel()
			settleTimer = nil
		end
		FinishWaiting()
		return
	end
	if event == "ADDON_LOADED" then
		if arg1 ~= "Blizzard_GroupFinder_VanillaStyle" then return end
		Install()
		return
	end
	-- ⚠️ 状态一律由事件维护（InCombatLockdown() 会滞后于 PLAYER_REGEN_DISABLED / ENCOUNTER_START）
	if event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = inEncounter
	elseif event == "ENCOUNTER_START" then
		inEncounter = true
	elseif event == "ENCOUNTER_END" then
		inEncounter = false
		inCombat = inCombat and InCombatLockdown()
	elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		UpdatePvPState()
	end
end)
Install()
