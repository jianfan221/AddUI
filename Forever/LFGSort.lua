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
--   所以战斗中直接 return：不读任何字段、不写 results，列表保持暴雪原生顺序。
--   ⚠️ 但只要钩子被暴雪在链上调用过一次，紧跟的 UpdateResults 就会判 tainted（:209/:373），
--   所以浏览框的刷新事件在战斗中注销，脱战再注册回来（见文末）。
--   战斗中还会清空搜索结果（否则面板打开时 OnShow 照样会走 UpdateResults 比较秘密值），
--   脱限后由 RefreshClearedResults 把列表补回来。
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

-- ⚠️ 用事件维护的标志，不要读 InCombatLockdown()：
--   InCombatLockdown() 会滞后于 PLAYER_REGEN_DISABLED（BuffReminders/GameContext.lua:7 同结论）。
--   若 addon 在战斗中被按需加载，那一刻 InCombatLockdown() 可能还是 false → 会把事件注册上。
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
	-- 战斗中不碰：秘密值阶段连读带写都不做，保持暴雪原生顺序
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
local searchLost = false  -- 搜索发出后因受限（战斗/遭遇战/PvP）收不到结果，需脱限后重搜
local resultsCleared = false  -- 受限时清空过搜索结果，脱限后要把列表补回来
local UpdateRefresh  -- 前向声明，实现见下方

-- 受限时清空过搜索结果 → 脱限后把列表补回来：面板开着就重搜一次，没开则等下次打开面板（见 Install 的 OnShow 钩子）
local function RefreshClearedResults()
	if not resultsCleared or IsRestricted() then return end
	local frame = LFGBrowseFrame
	if not frame or not frame:IsShown() then return end
	-- 面板已打开：正在搜就等它回来，没在搜就补搜一次（两种情况都不用再补）
	resultsCleared = false
	if frame.searching then return end
	if LFGBrowse_DoSearch then
		LFGBrowse_DoSearch()
	end
end

-- 受限时列表被我们暂停（结果被清空、搜索事件被注销 → 一直转圈或显示“未找到队伍”），给个提示免得以为卡住了
local restrictedHint
local function UpdateRestrictedHint()
	local frame = LFGBrowseFrame
	if not frame then return end
	if not IsRestricted() then
		if restrictedHint then restrictedHint:Hide() end
		return
	end
	if not restrictedHint then
		restrictedHint = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		local spinner = frame.SearchingSpinner
		if spinner then
			restrictedHint:SetPoint("TOP", spinner, "BOTTOM", 0, -12)
		else
			restrictedHint:SetPoint("CENTER", frame, "CENTER", 0, -40)
		end
		restrictedHint:SetWidth(300)
		restrictedHint:SetJustifyH("CENTER")
		restrictedHint:SetTextColor(1, 0.82, 0)
		restrictedHint:SetText("当前为受限环境\n列表已被ADDUI的LFG排序禁用\n解除后自动恢复")
	end
	restrictedHint:Show()
end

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
				searchLost = false
				-- ⚠️ 这里只直接注册结果事件，不要调 UpdateRefresh：
				--    它带「searching 还挂着就重搜」的脱战兜底，那会在刚发完搜索的同一帧又发一次 C_LFGList.Search
				--    → 触发服务器搜索频率限制 → LFG_LIST_SEARCH_FAILED（“搜索失败。请稍后再试”）
				if IsRestricted() then
					searchLost = true
				else
					frame:RegisterEvent(RESULTS_EVENT)
				end
			end
		end)
	end
	-- 受限期间新建的行（ScrollBox 虚拟列表）也要注销它自己的刷新事件
	local box = LFGBrowseFrame and LFGBrowseFrame.ScrollBox
	if box and not ns.lfgRowEventHooked then
		ns.lfgRowEventHooked = true
		box:RegisterCallback("OnInitializedFrame", function(_, row)
			if IsRestricted() and row and row.UnregisterEvent then
				row:UnregisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
			end
		end, box)
	end
	-- 脱限后（重新）打开面板时把战斗中清空的结果补回来
	if LFGBrowseFrame and not ns.lfgShowRefreshHooked then
		ns.lfgShowRefreshHooked = true
		LFGBrowseFrame:HookScript("OnShow", function()
			UpdateRestrictedHint()
			if resultsCleared and not IsRestricted() then
				C_Timer.After(0, RefreshClearedResults)
			end
		end)
	end
end

-- 受限（战斗/遭遇战/战场）时面板能开但列表为空（见 UpdateRefresh），不再挡入口
-- 只在「不在战斗」时，才让浏览框收"刷新列表"类事件：
--   战斗中会返回秘密值，绝不能走 UpdateResultList（钩子卸不掉，一走就会让后续 UpdateResults 判 tainted）。
--   战斗中额外 ClearSearchResults()：面板若在战斗里打开（OnShow → UpdateResultList），
--   totalResults == 0 直接走"NoResults"分支，不比较秘密值。
local REFRESH_EVENTS = {
	"LFG_LIST_SEARCH_FAILED",
	"LFG_LIST_SHOW_SEARCH",
	"REPORT_PLAYER_RESULT",
}

function UpdateRefresh(combat)
	local frame = LFGBrowseFrame
	if not frame then return end
	for _, event in ipairs(REFRESH_EVENTS) do
		if combat then
			frame:UnregisterEvent(event)
		else
			frame:RegisterEvent(event)
		end
	end
	-- 结果事件：非受限 + 正在等自己的搜索结果 才注册（回弹抑制，见上方说明）
	-- ⚠️ 框体还在 searching 时也保持注册：宁可多收一次事件，也不能因为注销把 searching 卡成 true
	if not combat and (waitingResults or frame.searching) then
		frame:RegisterEvent(RESULTS_EVENT)
	else
		frame:UnregisterEvent(RESULTS_EVENT)
	end
	-- 行自己的事件也注销：受限时行 Update 会拿排序写脏的 resultID 比秘密值 → :373
	local box = frame.ScrollBox
	if box then
		for _, row in box:EnumerateFrames() do
			if combat then
				row:UnregisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
			else
				row:RegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
			end
		end
	end
	-- 受限时清空当前搜索结果：面板打开会走 OnShow → UpdateResultList → UpdateResults，
	-- totalResults == 0 时走“NoResults”分支不遍历结果 → 不比较秘密值 → 不报错（面板能开，只是空列表）。
	-- ⚠️ 必须在行事件注销之后调：ClearSearchResults 会逐条派发 LFG_LIST_SEARCH_RESULT_UPDATED。
	if combat then
		if frame.searching then
			searchLost = true
		end
		pcall(C_LFGList.ClearSearchResults)
		resultsCleared = true
		-- 结果已被清空，屏幕上还挂着的行就都过期了：鼠标悬停时暴雪会拿这些旧 resultID 去取搜索数据（取不到直接报错）
		-- 所以把列表也刷掉（totalResults 置 0 → 走“未找到队伍”分支，不遍历结果、不比较秘密值）
		if not frame.searching then
			frame.totalResults = 0
			frame.searchFailed = false
			pcall(frame.UpdateResults, frame)
		end
	end
	if not combat and frame.searching and searchLost then
		-- 战斗中丢掉的"结果已返回"事件不会再补发，searching 会卡 true；
		-- 而 LFGBrowse_DoSearch 有 `if not searching` 守卫（此时正好是 true）→ 调它没用。
		-- 照它内部的做法直接发一次搜索，结果回来暴雪自己会把 searching 置 false。
		-- ⚠️ 只给「受干扰过的搜索」重搜：正常等结果时（searchLost == false）再搜一次会是双搜索 → 触发频率限制
		C_Timer.After(0, function()
			local f = LFGBrowseFrame
			if InCombatLockdown() or not f or not f.searching then return end
			local dropdown = f.CategoryDropdown
			local categoryID = dropdown and dropdown:GetValue()
			if type(categoryID) ~= "number" or categoryID <= 0 then return end
			local activityIDs = f.ActivityDropdown and f.ActivityDropdown.selectedValues
			if type(activityIDs) ~= "table" or #activityIDs == 0 then
				activityIDs = LFGUtil_GetFilteredActivities(categoryID)
			end
			waitingResults = true
			searchLost = false
			resultsCleared = false
			-- 补注册结果事件：这次重搜的结果要靠它回来（Blizzard 收到才会把 searching 置 false）
			f:RegisterEvent(RESULTS_EVENT)
			C_LFGList.Search(categoryID, 0, 0, nil, false, nil, activityIDs)
		end)
	end
	-- 脱限后把战斗中清空的结果补回来（面板正开着才立刻重搜，没开则等下次打开面板）
	if not combat and resultsCleared then
		C_Timer.After(0, RefreshClearedResults)
	end
	UpdateRestrictedHint()
end

-- 收到结果事件（由我们自己的帧收，与浏览框是否注册无关）→ 重置 0.2s 去抖计时
-- ⚠️ 受限时浏览框那边没注册这条事件（收不到、searching 不会清），此时不算「结果已到手」，保持 waitingResults 等脱限重搜
local function OnResultsReceived()
	if not waitingResults or IsRestricted() then return end
	if settleTimer then
		settleTimer:Cancel()
		settleTimer = nil
	end
	settleTimer = C_Timer.NewTimer(SETTLE_DELAY, function()
		settleTimer = nil
		-- 期间又发出了一次搜索（searching 还挂着）：不能注销，等这轮结果自己回来再结算
		local frame = LFGBrowseFrame
		if frame and frame.searching then return end
		waitingResults = false
		searchLost = false
		UpdateRefresh(IsRestricted())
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
		waitingResults = false
		searchLost = false
		UpdateRefresh(IsRestricted())
		return
	end
	if event == "ADDON_LOADED" then
		if arg1 ~= "Blizzard_GroupFinder_VanillaStyle" then return end
		Install()
		-- 用事件维护的标志而不是 InCombatLockdown()：战斗中按需加载时后者可能还是 false
		UpdateRefresh(IsRestricted())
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
	UpdateRefresh(IsRestricted())
end)
Install()
