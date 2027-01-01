local _, ns = ...

-- 无限服（Camelot）寻求组队：在游戏风格后面显示队伍备注（正式服同类做法见 Func/LFG.lua 的 LFGList 部分）
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local DELISTED_COLOR = CreateColor(0.3, 0.3, 0.3)
local NORMAL_COLOR = CreateColor(0.9, 0.9, 0.9)
local DIM_COLOR = CreateColor(0.7, 0.7, 0.7)
local AREA_COLOR = CreateColor(0.5, 0.95, 0.5)

local commentTexts = setmetatable({}, {__mode = "k"})
local ageTexts = setmetatable({}, {__mode = "k"})
local areaTexts = setmetatable({}, {__mode = "k"})
local whisperButtons = setmetatable({}, {__mode = "k"})
local leaveButtons = setmetatable({}, {__mode = "k"})

-- age = 距发布已过去的秒数（越大越旧）
local function FormatAge(age)
	if type(age) ~= "number" then return "" end
	if age > 1e9 then age = GetServerTime() - age end   -- 万一给的是时间戳
	if age < 0 then age = 0 end
	if age < 60 then return string.format("%d秒前", age) end
	if age < 3600 then return string.format("%d分钟前", math.floor(age / 60)) end
	if age < 86400 then return string.format("%d小时前", math.floor(age / 3600)) end
	return string.format("%d天前", math.floor(age / 86400))
end

local function ShowComment(entry)
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	local info = entry.resultID and C_LFGList.GetSearchResultInfo(entry.resultID)

	-- 右下角：发布时间（受限时 age 是秘密值，读不出就留空）
	local ageText = ageTexts[entry]
	if not ageText then
		ageText = entry:CreateFontString(nil, "ARTWORK")
		ageText:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
		ageText:SetPoint("BOTTOMRIGHT", entry, "BOTTOMRIGHT", -8, 8)
		ageTexts[entry] = ageText
	end
	local age = info and info.age
	if age ~= nil and not (type(issecretvalue) == "function" and issecretvalue(age)) then
		ageText:SetText(FormatAge(age))
	else
		ageText:SetText("")
	end
	-- 队伍已解散/过期（isDelisted）时一起变灰
	if info then
		ageText:SetVertexColorFromBoolean(info.isDelisted, DELISTED_COLOR, DIM_COLOR)
	else
		ageText:SetVertexColor(0.7, 0.7, 0.7)
	end

	-- 右上角：队长当前所在区域（GetSearchResultLeaderInfo 的 areaName）
	local areaText = areaTexts[entry]
	if not areaText then
		areaText = entry:CreateFontString(nil, "ARTWORK")
		areaText:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
		areaText:SetPoint("TOPRIGHT", entry, "TOPRIGHT", -8, -8)
		areaText:SetJustifyH("RIGHT")
		areaTexts[entry] = areaText
	end
	local leaderInfo = entry.resultID and C_LFGList.GetSearchResultLeaderInfo(entry.resultID)
	local area = leaderInfo and leaderInfo.areaName
	if area == nil then area = "" end
	areaText:SetText(area)
	if info then
		areaText:SetVertexColorFromBoolean(info.isDelisted, DELISTED_COLOR, AREA_COLOR)
	else
		areaText:SetVertexColor(AREA_COLOR.r, AREA_COLOR.g, AREA_COLOR.b)
	end

	local label = entry.PlaystyleLabel
	if not label then return end
	-- 不要暴雪的游戏风格文本（“仅限专家”/“认真娱乐”…），备注直接占它的位置
	label:SetText("")
	local comment = info and info.comment
	-- 受限时 comment 是秘密值：只能和 nil 比较，不能 `comment or ""`
	if comment == nil then comment = "" end
	local text = commentTexts[entry]
	if not text then
		text = entry:CreateFontString(nil, "ARTWORK")
		text:SetFont(STANDARD_TEXT_FONT, 15, "OUTLINE")
		text:SetWordWrap(false)
		commentTexts[entry] = text
	end
	text:ClearAllPoints()
	text:SetPoint("TOPLEFT", label, "TOPLEFT")
	text:SetText(comment)
	if info then
		text:SetVertexColorFromBoolean(info.isDelisted, DELISTED_COLOR, NORMAL_COLOR)
	else
		text:SetVertexColor(1, 1, 1)
	end
end

local function HookComment()
	ns.hook("LFGBrowseSearchEntry_Update", ShowComment)
end

local function HookVanillaLFG()
	if ns.vanillaLFGHooked or not LFGBrowseSearchEntry_Update then return end
	ns.vanillaLFGHooked = true
	HookComment()
end

-- 谁列表：每行加一键私聊求跨位面按钮
local DEFAULT_WHISPER = "有空组个,求跨个位面,谢谢"
local whispered = {}  -- 已密语过的人，本次登录内不再显示按钮

local function GetWhisperText()
	local text = AddUIDB and AddUIDB.whoWhisperText
	if not text or text == "" then return DEFAULT_WHISPER end
	return text
end

local function InitWhoRow(self, elementData)
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	local btn = whisperButtons[self]
	if not btn then
		btn = CreateFrame("Button", nil, self, "UIPanelButtonTemplate")
		btn:SetSize(60, 22)
		btn:SetPoint("TOPRIGHT", self, "TOPRIGHT", -80, -23)
		btn:SetText("密语")
		btn:SetScript("OnClick", function(button)
			if not button.whoName then return end
			C_ChatInfo.SendChatMessage(GetWhisperText(), "WHISPER", nil, button.whoName)
			-- 记下来，之后刷新列表也不再对这个人生成按钮
			whispered[button.whoName] = true
			button:Hide()
		end)
		btn:SetScript("OnEnter", function(button)
			if not button.whoName then return end
			GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
			GameTooltip:SetText("私聊 " .. button.whoName)
			GameTooltip:AddLine(GetWhisperText(), 1, 1, 1)
			GameTooltip:Show()
		end)
		btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
		whisperButtons[self] = btn
	end
	local info = elementData.info
	local whoName = info and info.fullName
	-- 查询到的每一行都显示按钮（排除自己、已密语过的）；名字若是秘密值则无法比较，直接不显示
	btn.whoName = whoName
	btn:SetShown(whoName ~= nil and not issecretvalue(whoName) and whoName ~= GetUnitName("player") and not whispered[whoName])
end

-- 打开谁列表时输入框默认填本区域（主区域名，如尘泥沼泽）
local function FillWhoZone()
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	if not WhoFrameEditBox then return end
	local zone = GetZoneText()
	if zone and zone ~= "" then
		WhoFrameEditBox:SetText(zone)
	end
end

local function HookWhoList()
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	if ns.whoListHooked or not LFGWhoListButtonMixin or not LFGWhoListFrame then return end
	ns.whoListHooked = true
	ns.hook(LFGWhoListButtonMixin, "InitButton", InitWhoRow)
	-- 帧的 OnShow 是注册到 C 侧的回调，hooksecurefunc 改字段无效，必须 HookScript
	LFGWhoListFrame:HookScript("OnShow", FillWhoZone)
	-- 关面板时本来就停在这一页的话子页不会重新 OnShow，这里兜一层
	if LFGParentFrame then
		LFGParentFrame:HookScript("OnShow", FillWhoZone)
	end
	-- 窗口底部：密语内容编辑框（改完立即写入 DB，点按钮时读 DB）
	local eb = CreateFrame("EditBox", "AddUIWhoWhisperBox", LFGWhoListFrame, "InputBoxTemplate")
	eb:SetHeight(20)
	eb:SetPoint("BOTTOMLEFT", LFGWhoListFrame, "BOTTOMLEFT", 84, 10)
	eb:SetPoint("RIGHT", LFGWhoListFrame, "RIGHT", -110, 0)
	eb:SetAutoFocus(false)
	eb:SetMaxLetters(120)
	eb:SetText(GetWhisperText())
	eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	eb:SetScript("OnTextChanged", function(self, userInput)
		if not userInput or not AddUIDB then return end
		AddUIDB.whoWhisperText = self:GetText()
	end)
	eb:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("点“密语”按钮时发送这段话，可直接修改")
		GameTooltip:Show()
	end)
	eb:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local title = LFGWhoListFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("RIGHT", eb, "LEFT", -6, 0)
	title:SetText("密语内容")
	-- 人数统计挪到右下，给底部的密语框让位
	if LFGWhoListFrame.WhoFrameTotals then
		LFGWhoListFrame.WhoFrameTotals:ClearAllPoints()
		LFGWhoListFrame.WhoFrameTotals:SetPoint("BOTTOMRIGHT", LFGWhoListFrame, "BOTTOMRIGHT", -14, 12)
	end
end

-- 寻求组队三个分页标题栏左侧各加“退队”按钮（角色图标与标题之间）
local function AddLeaveButton()
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	-- 用 pairs：某个全局还没定义时 ipairs 会提前中断
	for _, page in pairs({LFGListingFrame, LFGBrowseFrame, LFGWhoListFrame}) do
		if page and page.TitleContainer and not leaveButtons[page] then
			local btn = CreateFrame("Button", nil, page.TitleContainer, "UIPanelButtonTemplate")
			btn:SetSize(50, 20)
			btn:SetText("退队")
			btn:SetPoint("LEFT", page.TitleContainer, "LEFT", 0, 0)
			btn:SetScript("OnClick", function()
				if IsInGroup() then
					UIErrorsFrame:AddExternalWarningMessage(ERR_LEFT_GROUP_YOU)
				end
				C_PartyInfo.LeaveParty()
			end)
			leaveButtons[page] = btn
		end
	end
end

-- 创建队伍时自动把「游戏风格」选为仅限专家
local function AutoSelectPlaystyle(view)
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	local dropdown = view and view.PlayStyleDropdown
	if not dropdown then return end
	if view.generalPlaystyle == Enum.LFGEntryGeneralPlaystyle.Expert then return end
	view.generalPlaystyle = Enum.LFGEntryGeneralPlaystyle.Expert
	-- 下拉框文本靠菜单描述的 IsSelected 反射，重建菜单再刷新一次才显示出来
	if dropdown.GenerateMenu then
		dropdown:GenerateMenu()
	end
	dropdown:SignalUpdate()
	-- 原逻辑只在手动选风格时刷新“列出自己”按钮，这里补上
	local parent = view:GetParent()
	if parent and parent.UpdatePostButtonEnableState then
		parent:UpdatePostButtonEnableState()
	end
end

-- ⚠️ ActivityView 的 OnShow 是 XML <OnShow function="LFGListingActivityView_OnShow"/> 绑定到框体上的，
-- hooksecurefunc 改全局函数抓不到它，必须用 HookScript 挂到框体 OnShow 上
local function HookListingPlaystyle()
	if ns.listingPlaystyleHooked then return end
	local view = LFGListingFrame and LFGListingFrame.ActivityView
	if not view then return end
	ns.listingPlaystyleHooked = true
	view:HookScript("OnShow", AutoSelectPlaystyle)
end

-- 浏览面板的两个下拉框（分类 / 活动过滤）记住上次选择：存 DB，下次打开自动选回
-- 分类 ID 2 = 地下城（见 LFGVanilla_Constants.lua 的 LFGLISTING_DUNGEON_CATEGORY_ID）
local DUNGEON_CATEGORY_ID = 2
local restoringBrowseFilters = false

local function SaveBrowseFilters()
	if restoringBrowseFilters then return end
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	local frame = LFGBrowseFrame
	if not frame or not frame.CategoryDropdown or not frame.ActivityDropdown then return end
	local category = frame.CategoryDropdown:GetValue() or 0
	-- 分类为 0 是暴雪自己的 Reset（面板打开时 ActivityDropdown 的菜单生成器在没选分类时会调 ValueReset），
	-- 不是用户选择，绝不能覆盖已保存的值，否则还原前就被清空了
	if category <= 0 then return end
	AddUIDB.lfgBrowseCategory = category
	local activities = {}
	local selected = frame.ActivityDropdown.selectedValues
	if type(selected) == "table" then
		for i = 1, #selected do
			activities[i] = selected[i]
		end
	end
	AddUIDB.lfgBrowseActivity = activities
end

local function ActivitiesMatch(a, b)
	if #a ~= #b then return false end
	if #a == 0 then return true end
	local set = {}
	for i = 1, #a do
		set[a[i]] = true
	end
	for i = 1, #b do
		if not set[b[i]] then return false end
	end
	return true
end

local function RestoreBrowseFilters(frame)
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	local categoryDropdown = frame and frame.CategoryDropdown
	local activityDropdown = frame and frame.ActivityDropdown
	if not categoryDropdown or not activityDropdown then return end

	-- 当前真正可选的分类（该分类下要有活动，否则下拉框里根本不会列出它）
	local availableCategories = {}
	for _, id in ipairs(C_LFGList.GetAvailableCategories() or {}) do
		if LFGUtil_GetFilteredActivities and #LFGUtil_GetFilteredActivities(id) > 0 then
			availableCategories[id] = true
		end
	end

	restoringBrowseFilters = true

	-- 用上次保存的分类；没保存过（或已不可选）时退回旧行为：没选过就默认选地下城
	local category = tonumber(AddUIDB.lfgBrowseCategory)
	if not (category and availableCategories[category]) then
		category = nil
	end
	if not category and categoryDropdown:GetValue() == 0 and availableCategories[DUNGEON_CATEGORY_ID] then
		category = DUNGEON_CATEGORY_ID
	end
	if category and categoryDropdown:GetValue() ~= category then
		categoryDropdown:SetValue(category)
	end

	-- 还原该分类下仍然存在的活动过滤
	local currentCategory = categoryDropdown:GetValue()
	local desiredActivities = {}
	if currentCategory and currentCategory > 0 then
		local valid = {}
		for _, id in ipairs(LFGUtil_GetFilteredActivities(currentCategory) or {}) do
			valid[id] = true
		end
		local saved = AddUIDB.lfgBrowseActivity
		if type(saved) == "table" then
			for i = 1, #saved do
				if valid[saved[i]] then
					desiredActivities[#desiredActivities + 1] = saved[i]
				end
			end
		end
	end
	if not ActivitiesMatch(desiredActivities, activityDropdown.selectedValues or {}) then
		activityDropdown:ValueReset()
		for _, id in ipairs(desiredActivities) do
			activityDropdown:ValueSetSelected(id, true)
		end
	end
	activityDropdown:SetEnabled(currentCategory ~= nil and currentCategory > 0)
	restoringBrowseFilters = false
	-- 只还原筛选，不主动发起搜索（否则打开面板会自动刷一次，暴雪原生不会）
end

local function HookBrowseFilters()
	if ns.browseFiltersHooked then return end
	local frame = LFGBrowseFrame
	if not frame or not frame.CategoryDropdown or not frame.ActivityDropdown then return end
	ns.browseFiltersHooked = true
	local activityDropdown = frame.ActivityDropdown
	if type(activityDropdown.ValueSetSelected) == "function" then
		ns.hook(activityDropdown, "ValueSetSelected", SaveBrowseFilters)
	end
	if type(activityDropdown.ValueReset) == "function" then
		ns.hook(activityDropdown, "ValueReset", SaveBrowseFilters)
	end
	if type(LFGBrowseCategoryButton_OnClick) == "function" then
		ns.hook("LFGBrowseCategoryButton_OnClick", SaveBrowseFilters)
	end
	frame:HookScript("OnShow", RestoreBrowseFilters)
end

-- 搜索结果右键菜单里加一项「申请加入」：直接把自己的状态密语给队长（职业/装等/主天赋/副天赋/所在位置，同聊天栏「报」按钮）
-- 这个菜单是 LFGBrowseMixin:CreateSearchEntryMenu 用 MenuUtil.CreateContextMenu(LFGBrowseFrame.SearchEntryDropDown, ...) 建的，
-- 那个字段其实不存在（owner 传的是 nil），菜单也没有 tag，Menu.ModifyMenu 挂不上；
-- 只能 hook MenuUtil.CreateContextMenu，把生成器包一层，在原菜单项后面追加我们的按钮
local recreatingEntryMenu = false

-- 右键点中的那条搜索结果：此刻鼠标还在条目上，暴雪自己的代码也是用 GetMouseFoci 找悬停条目（LFGBrowseSearchEntry_Update）
local function FindSearchEntryUnderCursor()
	for _, frame in ipairs(GetMouseFoci() or {}) do
		if frame.resultID ~= nil then return frame end
	end
end

local function HookSearchEntryMenu()
	if ns.searchEntryMenuHooked then return end
	if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then return end
	ns.searchEntryMenuHooked = true
	ns.hook(MenuUtil, "CreateContextMenu", function(owner, generator, ...)
		if recreatingEntryMenu or owner ~= nil then return end	-- 只有搜索结果这条菜单的 owner 是 nil
		if not (AddUIDB and AddUIDB.lfgEnhance) then return end
		if not (LFGBrowseFrame and LFGBrowseFrame:IsShown()) then return end
		local entry = FindSearchEntryUnderCursor()
		if not entry then return end
		local info = C_LFGList.GetSearchResultInfo(entry.resultID)
		local leaderName = info and info.leaderName
		if leaderName == nil then return end	-- 受限时是秘密值：只能和 nil 比较
		if type(issecretvalue) == "function" and issecretvalue(leaderName) then return end

		local function SendApply()
			-- 发自己的状态：职业/装等/主天赋/副天赋/所在位置（同聊天栏「报」按钮那一行）
			local text = ns.GetSelfReportText and ns.GetSelfReportText()
			if not text or text == "" then
				ChatFrameUtil.SendTell(leaderName)	-- 拿不到内容：跟「发送信息」一样，只打开密语框
				return
			end
			C_ChatInfo.SendChatMessage(text, "WHISPER", nil, leaderName)
		end

		recreatingEntryMenu = true
		MenuUtil.CreateContextMenu(owner, function(ownerInner, rootDescription)
			generator(ownerInner, rootDescription)
			-- 插在「发送信息」后面（文案就是全局字符串 SEND_MESSAGE）；找不到就追加到菜单末尾
			local insertAt
			for index, description in rootDescription:EnumerateElementDescriptions() do
				local text = MenuUtil.GetElementText(description)
				if text ~= nil and text == SEND_MESSAGE then
					insertAt = index + 1
					break
				end
			end
			if insertAt then
				rootDescription:Insert(MenuUtil.CreateButton("申请加入", SendApply), insertAt)
			else
				rootDescription:CreateButton("申请加入", SendApply)
			end
		end, ...)
		recreatingEntryMenu = false
	end)
end

ns.event("ADDON_LOADED", function(event, addon)
	if addon == "Blizzard_GroupFinder_VanillaStyle" then
		HookVanillaLFG()
		HookWhoList()
		AddLeaveButton()
		HookListingPlaystyle()
		HookBrowseFilters()
		HookSearchEntryMenu()
	end
end)
HookVanillaLFG()
HookWhoList()
AddLeaveButton()
HookListingPlaystyle()
HookBrowseFilters()
HookSearchEntryMenu()
