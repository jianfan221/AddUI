local _,ns = ...
local function moveQuestObjectiveItems(self)
	local a = {self:GetPoint()}
	self:ClearAllPoints()
	self:SetPoint("TOPRIGHT", a[2], "TOPLEFT", -25, 3)
	self:SetScale(1.5)
end

ns.hook(QuestObjectiveItemButtonMixin,"OnUpdate", function(self, elapsed)
	if not (AddUIDB and AddUIDB.questItemLeft) then return end
	moveQuestObjectiveItems(self)
end)

--任务追踪框的标题栏：EllesmereUIQuestTracker 换成自绘追踪框（EUI_CustomQuestTracker）时，
--暴雪 ObjectiveTrackerFrame 被设成 alpha 0（子框体跟着透明）→ 标题上的勾选框改锚到自绘追踪框的标题按钮
local function GetQuestHeader()
	local custom = _G.EUI_CustomQuestTracker
	if custom then
		--标题是自绘追踪框下唯一带文字层（.text）的按钮
		for _, child in ipairs({custom:GetChildren()}) do
			if child:IsObjectType("Button") and child.text then return child end
		end
	end
	local tracker = _G.ObjectiveTrackerFrame
	return tracker and tracker.Header
end

--标题栏上勾选框的 x 偏移：Ellesmere 自绘追踪框的标题文字靠左、标题栏默认只有 260 宽（右边是任务计数和折叠钮），
--勾选框要往左收一点；暴雪标题栏的文字居中，沿用原来的偏移
local function GetQuestCheckOffset(header, blizzardOffset, customOffset)
	local tracker = _G.ObjectiveTrackerFrame
	if tracker and header == tracker.Header then return blizzardOffset end
	return customOffset
end

--当前能不能发小队通报：12.0 起暴雪在聊天受限的地方会锁聊天消息，用 API 问游戏，别自己按 IsInInstance 一刀切
--（无限服副本里没锁聊天，别的插件照样能通报）
local function CanSendChat()
	local known = false
	--12.0.5+ 逐类型查，AddOnRestrictionType.Chat = 聊天通信受限
	local api = C_RestrictedActions
	local chatType = Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Chat
	if api and api.IsAddOnRestrictionActive and chatType then
		local ok, active = pcall(api.IsAddOnRestrictionActive, chatType)
		if ok then
			known = true
			if active then return false end
		end
	end
	--12.0.x 的聊天锁定查询（和上面是同一件事，做兜底；12.0.5 起只返回布尔）
	local ci = C_ChatInfo
	if ci and ci.InChatMessagingLockdown then
		local ok, locked = pcall(ci.InChatMessagingLockdown)
		if ok then
			known = true
			if locked then return false end
		end
	end
	if not known then return not IsInInstance() end	--两个 API 都没有的老客户端：沿用原来的按副本判断
	return true
end

--秘密值不能读/比较，拿到就跳过（无限服上可能没有这两个函数，先判空）
local function IsSecretValue(v)
	if v == nil then return false end
	if issecretvalue ~= nil and issecretvalue(v) == true then return true end
	if issecrettable ~= nil and issecrettable(v) == true then return true end
	return false
end

--通报
local function OnQuestEvent(event, ...)
	if not (AddUIDB and AddUIDB.autoQuestMaster) then return end
	if event == "PLAYER_ENTERING_WORLD" then
		SetCVar("autoQuestWatch", 1)--屏幕中间的任务进度
		SetCVar("showQuestTrackingTooltips", 1)--任务进度鼠标提示
		if not ADDUIQuestCheck then 
			local header = GetQuestHeader()
			if header then
				local ADDUIQuestCheck = CreateFrame("CheckButton", "ADDUIQuestCheck", header, "InterfaceOptionsCheckButtonTemplate")
				ADDUIQuestCheck:SetPoint("LEFT", header, "LEFT", GetQuestCheckOffset(header, 85, 60), 0)
				ADDUIQuestCheck:SetChecked(AddUIDB.QuestCheck)
				ADDUIQuestCheck.text:SetText("通报")
				ADDUIQuestCheck:SetScale(0.9)
				ADDUIQuestCheck:SetScript("OnClick", function (self)
					AddUIDB.QuestCheck = self:GetChecked()
				end)
				ADDUIQuestCheck:SetScript("OnEnter",function(self) 
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:AddLine("|cffFFFFFF通报任务进度至|r".."小队") 
					GameTooltip:Show()
				end)
				ADDUIQuestCheck:SetScript("OnLeave", function(self)    
					GameTooltip:Hide()
				end)
			end
		end
	end
	
	if not AddUIDB.QuestCheck then return end
	if not IsInGroup() then return end
	if not CanSendChat() then return end
	if event == "QUEST_WATCH_UPDATE" then
        local questID = ...
		C_Timer.After(0.3,function()
			local complete, link = C_QuestLog.IsComplete(questID), GetQuestLink(questID)
			if IsSecretValue(complete) or IsSecretValue(link) then return end
			if complete and link then
				C_ChatInfo.SendChatMessage(link.."任务完成", "PARTY")
			end
		end)
	end
	if event == "UI_INFO_MESSAGE" then
		local id, text = ...
		local info = GetGameMessageInfo(id)
		if IsSecretValue(info) or IsSecretValue(text) then return end
		if info and string.find(info, "ERR_QUEST_ADD") and text then
			C_ChatInfo.SendChatMessage(text, "PARTY")
		end
	end
	if event == "QUEST_ACCEPTED" then
        local questID = ...
		local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
		if not logIndex then return end
		local info = C_QuestLog.GetInfo(logIndex)
		if IsSecretValue(info) or not info or info.isHeader or not (info.isTask or not info.isHidden) then return end
		local link = GetQuestLink(questID)
		if IsSecretValue(link) or not link then return end
		C_ChatInfo.SendChatMessage("接受任务"..link, "PARTY")
	end
end

ns.event("PLAYER_ENTERING_WORLD", OnQuestEvent)
ns.event("QUEST_WATCH_UPDATE", OnQuestEvent)
ns.event("UI_INFO_MESSAGE", OnQuestEvent)
--ns.event("QUEST_ACCEPTED", OnQuestEvent)

--接受任务时屏幕中间黄字提示（和退队提示同一个UIErrorsFrame框体）
ns.event("QUEST_ACCEPTED", function(_, questID)
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	if not logIndex then return end
	local info = C_QuestLog.GetInfo(logIndex)
	if not info or info.isHeader or (info.isHidden and not info.isTask) then return end
	local title = info.title
	if not title or (issecretvalue and issecretvalue(title)) then return end
	--ERR_QUEST_ACCEPTED_S = "接受任务：%s"（GlobalStrings 全局字符串，老客户端兜底）
	UIErrorsFrame:AddExternalWarningMessage((ERR_QUEST_ACCEPTED_S or "接受任务：%s"):format(title))
end)


--核心逻辑来源 AutoQuests 3.1.0（unverz06）
--https://github.com/unverz06/AutoQuests
--多任务连续处理为本插件扩展
local ADDUIAutoQuestCheck
local questHandled = {}--本次对话已尝试过的 questID，防止同一个任务反复重试
local questSkipped = {}--本次对话中物品不足、已取消跳过的 questID
local skipReturning--从"物品不足取消"返回列表时为 true，避免清掉 questSkipped
local autoLoops = 0--本次对话自动处理次数，防止死循环
local nextScheduled

local function OnAutoQuestEvent(event, ...)
	if not (AddUIDB and AddUIDB.autoQuestMaster) then return end
	
	if event == "PLAYER_ENTERING_WORLD" then
		if not ADDUIAutoQuestCheck then
			--AddUIDB.AutoQuestCheck = false
			local header = GetQuestHeader()
			if header then
				ADDUIAutoQuestCheck = CreateFrame("CheckButton", "ADDUIAutoQuestCheck", header, "InterfaceOptionsCheckButtonTemplate")
				ADDUIAutoQuestCheck:SetPoint("LEFT", header, "LEFT", GetQuestCheckOffset(header, 150, 125), 0)
				ADDUIAutoQuestCheck:SetChecked(AddUIDB.AutoQuestCheck)
				ADDUIAutoQuestCheck.text:SetText("自动交接")
				ADDUIAutoQuestCheck:SetScale(0.9)
				ADDUIAutoQuestCheck:SetScript("OnClick", function (self)
					AddUIDB.AutoQuestCheck = self:GetChecked()
				end)
				ADDUIAutoQuestCheck:SetScript("OnEnter",function(self) 
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:AddLine("|cffFFFFFF按|r".."Ctrl".."|cffFFFFFF或|r".."Shift".."|cffFFFFFF或|r".."Alt".."|cffFFFFFF可以临时关闭|r") 
					GameTooltip:Show()
				end)
				ADDUIAutoQuestCheck:SetScript("OnLeave", function(self)    
					GameTooltip:Hide()
				end)
			end
		end
	end

    if not AddUIDB.AutoQuestCheck or IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then return end
    
	if event == "GOSSIP_SHOW" then
		local returning = skipReturning
		skipReturning = nil
		for k in pairs(questHandled) do questHandled[k] = nil end
		if not returning then
			for k in pairs(questSkipped) do questSkipped[k] = nil end
			autoLoops = 0
		end

		--从任务框退回来时不再重复点对话选项，直接处理任务列表
		if not returning then
			local gossipOptions = C_GossipInfo.GetOptions()

			if #gossipOptions == 1 and bit.band(gossipOptions[1].flags, Enum.GossipOptionRecFlags.QuestLabelPrepend) ~= 0 then
				C_GossipInfo.SelectOption(gossipOptions[1].gossipOptionID)
			else
				local questOptionsCount = 0
				local firstQuestOption = nil
				for _, option in ipairs(gossipOptions) do
					if bit.band(option.flags, Enum.GossipOptionRecFlags.QuestLabelPrepend) ~= 0 then
						questOptionsCount = questOptionsCount + 1
						if firstQuestOption == nil then
							firstQuestOption = option
						end
					end
				end
				if questOptionsCount > 0 then
					--多个任务选项时只点第一个，并提示需要手动选择
					if questOptionsCount > 1 then
						PlaySound(5274, "master")
					end
					if firstQuestOption then
						C_GossipInfo.SelectOption(firstQuestOption.gossipOptionID)
					end
				end
			end
		end

		--对话选项会改变界面，等它生效后再读任务列表，否则拿到的是旧数据
		C_Timer.After(0.2, function()
			if not AddUIDB.AutoQuestCheck then return end
			if not (GossipFrame and GossipFrame:IsShown()) then return end
			if autoLoops >= 200 then return end
			autoLoops = autoLoops + 1
			--优先交已完成的任务，没有再按顺序接可接任务
			for _, quest in ipairs(C_GossipInfo.GetActiveQuests()) do
				if quest.isComplete and not questHandled[quest.questID] and not questSkipped[quest.questID] then
					questHandled[quest.questID] = true
					C_GossipInfo.SelectActiveQuest(quest.questID)
					return
				end
			end
			for _, quest in ipairs(C_GossipInfo.GetAvailableQuests()) do
				if not questHandled[quest.questID] and not questSkipped[quest.questID] then
					questHandled[quest.questID] = true
					C_GossipInfo.SelectAvailableQuest(quest.questID)
					return
				end
			end
		end)
	elseif event == "QUEST_GREETING" then
		for k in pairs(questHandled) do questHandled[k] = nil end
		if not skipReturning then
			for k in pairs(questSkipped) do questSkipped[k] = nil end
			autoLoops = 0
		end
		skipReturning = nil
		--旧全局 API，参数是列表序号（见暴雪 QuestFrame.lua）
		for i = 1, GetNumActiveQuests() do
			local questID = GetActiveQuestID(i)
			local _, isComplete = GetActiveTitle(i)
			if isComplete and questID and not questHandled[questID] and not questSkipped[questID] then
				questHandled[questID] = true
				SelectActiveQuest(i)
				return
			end
		end
		for i = 1, GetNumAvailableQuests() do
			local _, _, _, _, questID = GetAvailableQuestInfo(i)
			if questID and not questHandled[questID] and not questSkipped[questID] then
				questHandled[questID] = true
				SelectAvailableQuest(i)
				return
			end
		end
	elseif event == "QUEST_DETAIL" then
		local questID = GetQuestID()
		skipReturning = true
		AcceptQuest()
		--接受失败时会停在详情页（如任务日志已满），退出去换个任务
		C_Timer.After(1, function()
			if not AddUIDB.AutoQuestCheck then return end
			if QuestFrameDetailPanel and QuestFrameDetailPanel:IsShown() and GetQuestID() == questID then
				questSkipped[questID] = true
				skipReturning = true
				HideUIPanel(QuestFrame)
			end
		end)
	elseif event == "QUEST_PROGRESS" then
		if IsQuestCompletable() then
			skipReturning = true
			CompleteQuest()
		else
			--物品不够：记下跳过并取消任务框回到列表，稍后自动尝试下一个任务
			questSkipped[GetQuestID()] = true
			skipReturning = true
			HideUIPanel(QuestFrame)
		end
	elseif event == "QUEST_COMPLETE" then
		if GetNumQuestChoices() > 1 then
			--选择奖励
			PlaySound(5274, "master")
		else
			GetQuestReward(1)
		end
	elseif event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" then
		--处理完一个后等界面刷新，再继续下一个
		if nextScheduled then return end
		nextScheduled = true
		C_Timer.After(0.3, function()
			nextScheduled = false
			if not AddUIDB.AutoQuestCheck then return end
			if autoLoops >= 200 then return end
			autoLoops = autoLoops + 1
			if QuestFrameGreetingPanel and QuestFrameGreetingPanel:IsShown() then
				for i = 1, GetNumActiveQuests() do
					local questID = GetActiveQuestID(i)
					local _, isComplete = GetActiveTitle(i)
					if isComplete and questID and not questHandled[questID] and not questSkipped[questID] then
						questHandled[questID] = true
						SelectActiveQuest(i)
						return
					end
				end
				for i = 1, GetNumAvailableQuests() do
					local _, _, _, _, questID = GetAvailableQuestInfo(i)
					if questID and not questHandled[questID] and not questSkipped[questID] then
						questHandled[questID] = true
						SelectAvailableQuest(i)
						return
					end
				end
			elseif GossipFrame and GossipFrame:IsShown() then
				for _, quest in ipairs(C_GossipInfo.GetActiveQuests()) do
					if quest.isComplete and not questHandled[quest.questID] and not questSkipped[quest.questID] then
						questHandled[quest.questID] = true
						C_GossipInfo.SelectActiveQuest(quest.questID)
						return
					end
				end
				for _, quest in ipairs(C_GossipInfo.GetAvailableQuests()) do
					if not questHandled[quest.questID] and not questSkipped[quest.questID] then
						questHandled[quest.questID] = true
						C_GossipInfo.SelectAvailableQuest(quest.questID)
						return
					end
				end
			end
		end)
	end
end

ns.event("PLAYER_ENTERING_WORLD", OnAutoQuestEvent)
ns.event("MODIFIER_STATE_CHANGED", OnAutoQuestEvent)
ns.event("GOSSIP_SHOW", OnAutoQuestEvent)
ns.event("QUEST_PROGRESS", OnAutoQuestEvent)
ns.event("QUEST_DETAIL", OnAutoQuestEvent)
ns.event("QUEST_COMPLETE", OnAutoQuestEvent)
ns.event("QUEST_GREETING", OnAutoQuestEvent)
ns.event("QUEST_ACCEPTED", OnAutoQuestEvent)--接完后继续处理下一个
ns.event("QUEST_TURNED_IN", OnAutoQuestEvent)--交完后继续处理下一个