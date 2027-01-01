local _,ns = ...

-- 无限服（Camelot）自身状态行（报按钮 / 寻求组队「申请加入」共用）：
-- 没有专精接口（GetSpecialization 是 nil），天赋走双天赋(SpecGroup) + C_Traits 新天赋树
local INFINITE_SPEC_NAMES = {
	WARRIOR = {"武器", "狂怒", "防护"},
	PALADIN = {"神圣", "防护", "惩戒"},
	HUNTER = {"野兽控制", "射击", "生存"},
	ROGUE = {"刺杀", "战斗", "敏锐"},
	PRIEST = {"戒律", "神圣", "暗影"},
	SHAMAN = {"元素", "增强", "恢复"},
	MAGE = {"奥术", "火焰", "冰霜"},
	WARLOCK = {"痛苦", "恶魔学识", "毁灭"},
	DRUID = {"平衡", "野性战斗", "恢复"},
}

-- 无限服不一定有 issecretvalue
local function IsSecretValue(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

-- 按天赋树分组读三系名称与已用点数（读法同 UI/Tip.lua）
local function ReadTalentPointsByGroup(configID, treeID)
	local infos = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
	if not infos or #infos ~= 3 then return end
	local gids = {}
	for i, info in ipairs(infos) do
		if IsSecretValue(info.groupID) or IsSecretValue(info.displayName) then return end
		gids[i] = info.groupID
	end
	local spent = {}
	local gcis = C_Traits.GetGroupCurrencyInfo(configID, gids)
	if gcis then
		for _, gci in ipairs(gcis) do
			local ci = gci.currencyInfos and gci.currencyInfos[1]
			if ci and ci.spent and not IsSecretValue(ci.spent) then
				spent[gci.traitNodeGroupID] = ci.spent
			end
		end
	end
	local names, points = {}, {}
	for i, info in ipairs(infos) do
		names[i] = info.displayName
		points[i] = spent[info.groupID] or 0
	end
	return names, points
end

-- 兜底：分组数据缺失时，按节点横坐标三等分累加点数
local function ReadTalentPointsByPosX(configID, treeID)
	local nodes = C_Traits.GetTreeNodes(treeID)
	if not nodes then return end
	local list, minX, maxX = {}, nil, nil
	for _, nodeID in ipairs(nodes) do
		local ok, node = pcall(C_Traits.GetNodeInfo, configID, nodeID)
		if ok and node then
			local x, rank = node.posX, node.currentRank
			if x and not IsSecretValue(x) and rank and not IsSecretValue(rank) then
				list[#list + 1] = {x = x, rank = rank}
				minX = minX and math.min(minX, x) or x
				maxX = maxX and math.max(maxX, x) or x
			end
		end
	end
	if not minX or maxX <= minX then return end
	local width = (maxX - minX) / 3
	local points = {0, 0, 0}
	for _, node in ipairs(list) do
		local i = math.min(3, math.floor((node.x - minX) / width) + 1)
		points[i] = points[i] + node.rank
	end
	return points
end

-- 一套天赋配置里点数最多的那棵树的名称
local function GetConfigTalentName(configID, classFile)
	if not configID or IsSecretValue(configID) then return end
	local info = C_Traits.GetConfigInfo(configID)
	local treeID = info and info.treeIDs and info.treeIDs[1]
	if not treeID or IsSecretValue(treeID) then return end
	local names, points = ReadTalentPointsByGroup(configID, treeID)
	if not points then points = ReadTalentPointsByPosX(configID, treeID) end
	if not points then return end
	local best
	for i = 1, #points do
		if points[i] > 0 and (not best or points[i] > points[best]) then best = i end
	end
	if not best then return end
	local name = names and names[best] or (INFINITE_SPEC_NAMES[classFile] and INFINITE_SPEC_NAMES[classFile][best])
	if not name or IsSecretValue(name) then return end
	return name
end

-- 双天赋：主天赋 = 当前这套点数最多的树，副天赋 = 另一套里点数最多的
local function GetInfiniteTalentText()
	if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetGroupDisplayInfoByTreeID
		and C_Traits.GetGroupCurrencyInfo and C_Traits.GetTreeNodes
		and C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup) then
		return
	end
	local classFile = select(2, UnitClass("player"))
	local numGroups = (GetNumSpecGroups and GetNumSpecGroups()) or 1
	local active = (C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup()) or 1
	local order = {active}
	for i = 1, numGroups do
		if i ~= active then order[#order + 1] = i end
	end
	local main, sub
	for _, g in ipairs(order) do
		local ok, name = pcall(function()
			return GetConfigTalentName(C_SpecializationInfo.GetCombatConfigIDForSpecGroup(g), classFile)
		end)
		if ok and name then
			if not main then
				main = name
			elseif name ~= main and not sub then
				sub = name
			end
		end
	end
	if not main then return end
	local text = "主天赋:" .. main
	if sub then text = text .. " 副天赋:" .. sub end
	return text
end

-- 无限服点「报」/「申请加入」发的那一行
function ns.GetSelfReportText()
	local text = "职业:" .. select(1, UnitClass("player")) ..
		" 装等:" .. format("%.1F", select(2, GetAverageItemLevel())) .. "/" .. format("%.1F", select(1, GetAverageItemLevel()))
	local talent = GetInfiniteTalentText()
	if talent then text = text .. " " .. talent end
	-- 报区域名（如 贫瘠之地），不是子区域（如 力量谷）；子区域只在区域名为空时兜底
	local pos = GetZoneText()
	if not pos or pos == "" then pos = GetSubZoneText() end
	return text .. " 所在位置:" .. (pos or "")
end

ns.event("PLAYER_LOGIN", function()
if not AddUIDB.chatb then return end

--JoinChannelByName("寻求组队")
local chatFrame = SELECTED_DOCK_FRAME
COLORSCHEME_BORDER = { 0.3,0.3,0.3,1 }

local chat = CreateFrame("Frame","chat",UIParent)
chat:SetWidth(23)
chat:SetHeight(23)
chat:SetPoint("BOTTOMLEFT",ChatFrame1,0,-50)

-- 创建按钮的公共函数
local offset = 0
local function CreateChatButton(name, text, color, onClick, offX)
	if offX then
		offset = offset + offX
	end
	local btn = CreateFrame("Button", name, chat)
	btn:SetWidth(25)
	btn:SetHeight(25)
	btn:SetPoint("TOPLEFT", chat, "TOPLEFT", offset*30, 0)
	offset = offset + 1
	btn:RegisterForClicks("AnyUp")
	btn:SetScript("OnClick", onClick)
	
	btn.text = btn:CreateFontString(nil, "OVERLAY")
	btn.text:SetFont("fonts\\ARHei.ttf", 15, "OUTLINE")
	btn.text:SetJustifyH("CENTER")
	btn.text:SetWidth(30)
	btn.text:SetHeight(25)
	btn.text:SetText(text)
	btn.text:SetPoint("CENTER", 0, 0)
	btn.text:SetTextColor(color[1], color[2], color[3])
	return btn
end

-- 说
local Say = CreateChatButton("ChannelSay", "说", {1, 1, 1},
	function() ChatFrame_OpenChat("/s ", chatFrame) end)

-- 喊
local Yell = CreateChatButton("ChannelYell", "喊", {255/255, 64/255, 64/255},
	function() ChatFrame_OpenChat("/y ", chatFrame) end)

-- 队伍
local Party = CreateChatButton("ChannelParty", "队", {170/255, 170/255, 255/255},
	function() ChatFrame_OpenChat("/p ", chatFrame) end)

-- 公会
local Guild = CreateChatButton("ChannelGuild", "会", {64/255, 255/255, 64/255},
	function() ChatFrame_OpenChat("/g ", chatFrame) end)

-- 团队
local Raid = CreateChatButton("ChannelRaid", "团", {255/255, 127/255, 0},
	function() ChatFrame_OpenChat("/raid ", chatFrame) end)

-- 副本
local BG = CreateChatButton("Channel_03", "副", {255/255, 127/255, 0},
	function() ChatFrame_OpenChat("/bg ", chatFrame) end)

-- 综合频道
local General = CreateChatButton("Channel_01", "综", {210/255, 180/255, 140/255},
	function()
		local jiaoyi = GetChannelName("综合")
		if jiaoyi == 0 then print("你没有综合频道") return end
		ChatFrame_OpenChat("/"..jiaoyi.." ", chatFrame)
	end)

-- 交易频道
local Trade = CreateChatButton("Channel_02", "交", {255/255, 130/255, 130/255},
	function()
		local jiaoyi = GetChannelName("交易")
		if jiaoyi == 0 then print("你不在交易频道,请去主城加入") return end
		ChatFrame_OpenChat("/"..jiaoyi.." ", chatFrame)
	end)


-- 大脚世界频道
-- 加入频道后还得挂到聊天窗口上，暴雪聊天设置「频道」页的勾选读的就是窗口频道列表，
-- 只调 JoinPermanentChannel 不会自动勾上
local function EnableWorldChannel()
	local name = "大脚世界频道"
	if GetChannelName(name) == 0 then return end
	local frame = DEFAULT_CHAT_FRAME
	local shown
	if frame.ContainsChannel then
		shown = frame:ContainsChannel(name)
	elseif ChatFrame_ContainsChannel then
		shown = ChatFrame_ContainsChannel(frame, name)
	end
	if shown then return end
	-- ⚠️ 必须经 securecallfunction 让暴雪自己的 AddChannel 在安全上下文执行。
	-- 直接在插件里调 frame:AddChannel() 会把插件污染写进 frame.channelList，
	-- 之后暴雪处理频道消息时读到该值，执行上下文变成「被 AddUI 污染」，
	-- ChatHistory_GetAccessID 索引自家的（已被秘密值标记的）表就报
	-- "attempted to index a table that cannot be accessed while tainted"
	if frame.AddChannel then
		securecallfunction(frame.AddChannel, frame, name)
	elseif ChatFrame_AddChannel then
		securecallfunction(ChatFrame_AddChannel, frame, name)
	else
		AddChatWindowChannel(frame:GetID(), name)
	end
	-- 设置窗口开着时立即刷新勾选状态
	if ChatConfigChannelSettings and ChatConfigChannelSettings:IsVisible() then
		ChatConfigChannelSettings_UpdateCheckboxes()
	end
end

local World = CreateChatButton("Channel_05", "世", {200/255, 255/255, 150/255},
	function(self, button)
	if button == "RightButton" then
		local _, channelName = GetChannelName("大脚世界频道")
		if not channelName then
			JoinPermanentChannel("大脚世界频道", nil, 1, 1)
			C_Timer.After(0.3, EnableWorldChannel)
			print("|cff00d200已加入大脚世界频道|r,右键点击>|cffC8FF96世|r<加入/离开")
		else
			LeaveChannelByName("大脚世界频道")
			print("|cffd20000已离开大脚世界频道|r")
		end
	else
		local channel, channelName = GetChannelName("大脚世界频道")
		if not channelName then
			JoinPermanentChannel("大脚世界频道", nil, 1, 1)
			C_Timer.After(0.3, function()
				EnableWorldChannel()
				local ch = GetChannelName("大脚世界频道")
				ChatFrame_OpenChat("/"..ch.." ", chatFrame)
			end)
		else
			EnableWorldChannel()
			ChatFrame_OpenChat("/"..channel.." ", chatFrame)
		end
	end
end)

-- 报告按钮
local report = CreateChatButton(nil, "报", {255/255, 255/255, 0/255},
	function()
	-- 无限服（Camelot）只报 职业 / 装等 / 天赋 / 所在位置（与寻求组队「申请加入」同一行）
	if WOW_PROJECT_ID == WOW_PROJECT_CAMELOT then
		ChatFrame_OpenChat(ns.GetSelfReportText(), chatFrame)
		return
	end
	local S_C = UnitStat("player", 1)
	local AG_C = UnitStat("player", 2)
	local IN_C = UnitStat("player", 4)
	local stat1 = "装等:" .. format("%.1F", select(2, GetAverageItemLevel())) .. "/" .. format("%.1F", select(1, GetAverageItemLevel()))
	local stat2 = "职业:" .. UnitClass("player")
	local stat3 = "天赋:" .. select(2, GetSpecializationInfo(GetSpecialization()))
	local stat4 = ""
	if S_C > AG_C and S_C > IN_C then
		stat4 = "力量:" .. S_C
	elseif AG_C > S_C and AG_C > IN_C then
		stat4 = "敏捷:" .. AG_C
	elseif IN_C > S_C and IN_C > AG_C then
		stat4 = "智力:" .. IN_C
	end
	
	local line = stat1 .. " " .. stat2 .. " " .. stat3 .. " " .. stat4 .. 
		" 爆击:" .. format("%.2F%%", GetSpellCritChance(2)) ..
		" 急速:" .. format("%.2F%%", GetHaste()) ..
		" 精通:" .. format("%.2F%%", select(1, GetMasteryEffect())) ..
		" 全能:" .. format("%.2F%%", GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE) + GetVersatilityBonus(CR_VERSATILITY_DAMAGE_DONE))
	ChatFrame_OpenChat(line, chatFrame)
end)


-- Roll 按钮
local roll = CreateFrame("Button", "rollMacro", chat)
roll:SetWidth(23)
roll:SetHeight(23)
roll:SetPoint("TOPRIGHT", chat, "TOPRIGHT", 300, -1)
roll:RegisterForClicks("AnyUp")
roll:SetScript("OnClick", function() RandomRoll(1, 100) end)
roll.texture = roll:CreateTexture("Button", nil, frame)
roll.texture:SetWidth(23)
roll.texture:SetHeight(23)
roll.texture:SetTexture("Interface\\Buttons\\UI-GroupLoot-Dice-Up")
roll.texture:SetPoint("CENTER", 0, 0)

-- 就位按钮
local ChatReady = CreateFrame("Button", "ChatReady", chat)
ChatReady:SetWidth(33)
ChatReady:SetHeight(33)
ChatReady:SetPoint("TOPRIGHT", chat, "TOPRIGHT", 338, 6)
ChatReady:RegisterForClicks("AnyUp")
ChatReady:SetScript("OnClick", function(self, button)
	if button == "RightButton" then
		if C_PartyInfo and C_PartyInfo.DoCountdown then
			C_PartyInfo.DoCountdown(10)
		end
	else
		DoReadyCheck()
	end
end)
ChatReady:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_CURSOR", 20, -20)
	GameTooltip:SetText("|cff00FF00左键就位|r |cffFFFF00右键倒数|r",1,1,1)
	GameTooltip:Show()
end)
ChatReady:SetScript("OnLeave", function(self)
	GameTooltip:Hide()
end)
ChatReady.texture = ChatReady:CreateTexture("Button", nil, frame)
ChatReady.texture:SetWidth(30)
ChatReady.texture:SetHeight(30)
ChatReady.texture:SetAtlas(READY_CHECK_READY_TEXTURE_RAID)
ChatReady.texture:SetPoint("CENTER", 0, 0)

--log记录开启和关闭
if not AddUIDB.lotbnt then return end
-- 客户端差异：正式服按难度分（大秘境 + 普通/英雄/史诗/弹性史诗团本）；无限服 1.60.1（WOW_PROJECT_CAMELOT = 18）按人数分（10/20/40 人团本）
local isRetail = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
local SceneList = isRetail and {
	{ key = "mplus", text = "大秘境" },
	{ key = "raidNormal", text = "团本 · 普通", diff = 14 },
	{ key = "raidHeroic", text = "团本 · 英雄", diff = 15 },
	{ key = "raidMythic", text = "团本 · 史诗", diff = 16 },
	{ key = "raidMythicFlex", text = "团本 · 弹性史诗", diff = 233 },
} or {
	{ key = "raid10", text = "团本 · 10 人", size = 10 },
	{ key = "raid20", text = "团本 · 20 人", size = 20 },
	{ key = "raid40", text = "团本 · 40 人", size = 40 },
}

local logbtn, menu, RefreshMenu

local function Notify(text)
	print(text)
	ns.AATEXT(text)
end

-- 场景是否勾选（未设置过视为勾选）
local function IsSceneOn(key)
	if not key then return end
	local modes = AddUIDB.AutoLogModes
	return modes == nil or modes[key] ~= false
end

-- 是否真的会自动开启（总开关开 + 至少勾了一个场景）
local function IsArmed()
	if not AddUIDB.AutoLog then return end
	for _, s in ipairs(SceneList) do
		if IsSceneOn(s.key) then return true end
	end
end

-- 当前所在场景，nil = 不在任何已支持的场景
local function GetCurrentScene()
	local inInstance, instanceType = IsInInstance()
	if not inInstance then return end
	if isRetail and C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive() then
		return "mplus"
	end
	if instanceType ~= "raid" then return end
	local _, _, difficultyID, _, maxPlayers = GetInstanceInfo()
	for _, s in ipairs(SceneList) do
		if (s.diff and s.diff == difficultyID) or (s.size and s.size == maxPlayers) then return s.key end
	end
end

local function UpdateColor()
	local color = LoggingCombat() and {0, 1, 0} or (not IsArmed() and {0.5, 0.5, 0.5} or {1, 0, 0})
	logbtn.text:SetTextColor(unpack(color))
end

-- 取消“离开场景后关日志”的待执行计时
local function CancelStopTimer()
	if logbtn.StopTimer then
		logbtn.StopTimer:Cancel()
		logbtn.StopTimer = nil
	end
end

-- 开关战斗日志（已是目标状态则什么都不做）
local function SetLog(on)
	CancelStopTimer()
	if LoggingCombat() == on then return end
	LoggingCombat(on)
	Notify(on and "|cff00d200已开启战斗日志|r" or "|cffd20000已关闭战斗日志|r")
	UpdateColor()
end

-- 按当前场景自动开/关（离开场景 10 秒后停）
local function CheckScene()
	if not AddUIDB.AutoLog then return end
	if IsSceneOn(GetCurrentScene()) then
		SetLog(true)
	elseif LoggingCombat() and not logbtn.StopTimer then
		logbtn.StopTimer = C_Timer.NewTimer(10, function()
			logbtn.StopTimer = nil
			SetLog(false)
		end)
	end
end

local sceneRows = {}
local function PlayCheckSound()
	if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
end

-- 一行 = 复选框 + 文字 + 整行可点的热区
local function CreateMenuRow(parent, text, fontSize, y, onClick, hitHeight)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", 8, y)
	cb:SetSize(20, 20)
	cb:EnableMouse(false)
	cb.Text:ClearAllPoints()
	cb.Text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
	cb.Text:SetFont("fonts\\ARHei.ttf", fontSize, "OUTLINE")
	cb.Text:SetText(text)

	local hit = CreateFrame("Button", nil, parent)
	hit:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, y + 2)
	hit:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, y + 2)
	hit:SetHeight(hitHeight or 20)

	local hl = hit:CreateTexture(nil, "BACKGROUND")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	hl:Hide()
	hit:SetScript("OnEnter", function() hl:Show() end)
	hit:SetScript("OnLeave", function() hl:Hide() end)
	hit:SetScript("OnClick", function()
		if cb.locked then return end
		local checked = not cb:GetChecked()
		cb:SetChecked(checked)
		PlayCheckSound()
		if onClick then onClick(cb, checked) end
	end)
	cb.hit = hit
	return cb
end

local function BuildMenu()
	menu = CreateFrame("Frame", "AddUI_LogMenu", UIParent, "BackdropTemplate")
	menu:SetWidth(210)
	menu:SetPoint("BOTTOM", logbtn, "TOP", 0, 4)
	menu:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	menu:SetBackdropColor(0.03, 0.03, 0.03, 0.95)
	menu:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)
	menu:SetClampedToScreen(true)
	menu:SetFrameStrata("DIALOG")
	menu:EnableMouse(true)
	menu:Hide()
	-- 鼠标移出菜单 1 秒后关闭，中途回来则取消
	local function MouseOverMenu()
		local foci = GetMouseFoci()
		if not foci then return end
		for _, region in ipairs(foci) do
			if region == menu then return true end
			local parent = region:GetParent()
			while parent do
				if parent == menu then return true end
				parent = parent:GetParent()
			end
		end
	end

	local ScheduleClose
	ScheduleClose = function(delay)
		if menu.HideTimer then return end
		menu.HideTimer = C_Timer.NewTimer(delay, function()
			menu.HideTimer = nil
			-- 鼠标其实还停在菜单上（点开关会导致误判离开），继续等
			if MouseOverMenu() then
				ScheduleClose(0.5)
				return
			end
			menu:Hide()
		end)
	end

	local function CancelHideTimer()
		if menu.HideTimer then
			menu.HideTimer:Cancel()
			menu.HideTimer = nil
		end
	end

	menu:SetScript("OnEnter", CancelHideTimer)
	menu:SetScript("OnLeave", function() ScheduleClose(1) end)
	menu:SetScript("OnHide", CancelHideTimer)
	table.insert(UISpecialFrames, "AddUI_LogMenu")

	-- 总开关（大字）
	menu.master = CreateMenuRow(menu, "以下场景自动开启", 16, -10, function(_, checked)
		AddUIDB.AutoLog = checked
		AddUIDB.AutoLogModes = AddUIDB.AutoLogModes or {}
		Notify(checked and "|cff00d200已启用场景自动开启战斗日志|r" or "|cffd20000已禁用场景自动开启战斗日志|r")
		-- 关掉总开关时一并关掉正在记录的战斗日志
		if not checked then SetLog(false) end
		RefreshMenu()
		UpdateColor()
		CheckScene()
	end, 24)
	menu.master:SetSize(24, 24)

	local line = menu:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(0.3, 0.3, 0.3, 1)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", 10, -38)
	line:SetPoint("TOPRIGHT", -10, -38)

	local y = -46
	for _, s in ipairs(SceneList) do
		local cb = CreateMenuRow(menu, s.text, 13, y, function(_, checked)
			AddUIDB.AutoLogModes = AddUIDB.AutoLogModes or {}
			AddUIDB.AutoLogModes[s.key] = checked
			UpdateColor()
			CheckScene()
		end)
		cb.sceneKey = s.key
		table.insert(sceneRows, cb)
		y = y - 22
	end
	menu:SetHeight(-y + 4)
end

RefreshMenu = function()
	local on = AddUIDB.AutoLog
	menu.master:SetChecked(on)
	if on then
		menu.master.Text:SetTextColor(1, 0.82, 0)
	else
		menu.master.Text:SetTextColor(0.55, 0.45, 0.3)
	end
	for _, cb in ipairs(sceneRows) do
		cb:SetChecked(IsSceneOn(cb.sceneKey))
		cb.locked = not on
		cb:SetAlpha(on and 1 or 0.4)
	end
end

logbtn = CreateChatButton("Channel_02", "Log",
	LoggingCombat() and {0,1,0} or (not IsArmed() and {0.5, 0.5, 0.5} or {1,0,0}),
	function(self, button)
		if button == "RightButton" then
			if menu:IsShown() then
				menu:Hide()
			else
				RefreshMenu()
				menu:Show()
			end
			return
		end
		SetLog(not LoggingCombat())
	end,2.2)
BuildMenu()
logbtn:RegisterEvent("PLAYER_ENTERING_WORLD")
logbtn:RegisterEvent("ZONE_CHANGED_NEW_AREA")
logbtn:RegisterEvent("CHALLENGE_MODE_START")
logbtn:RegisterEvent("CHALLENGE_MODE_COMPLETED")
logbtn:SetScript("OnEvent", CheckScene)



end)
