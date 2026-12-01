local _,ns = ...

local _, cls = UnitClass("player")

-- 法师：奥术涌动倒数提醒（设置-职业 开关 mageCountdown）
if cls == "MAGE" then
	ns.event("PLAYER_LOGIN", function()
		if not (AddUIDB and AddUIDB.mageCountdown) then return end
		EventRegistry:RegisterFrameEventAndCallback("UNIT_SPELLCAST_SUCCEEDED",function(_,unit,_,spellID)
			if unit ~= "player" then return end
			if spellID ~= 365350 then return end
			if not C_SpellBook.IsSpellKnown(449619) then return end
			local s = C_SpellBook.IsSpellKnown(449412) and 17.4 or 15
			C_Timer.After(s-4.1, function()
				if UnitIsDead("player") then return end
				PlaySoundFile("Interface\\AddOns\\AddUI\\UI\\media\\568154.mp3", "Master")
			end)
		end)
	end)
-- 萨满：技能倒数提醒（设置-职业 开关 shamanCountdown）
elseif cls == "SHAMAN" then
	ns.event("PLAYER_LOGIN", function()
		if not (AddUIDB and AddUIDB.shamanCountdown) then return end
		EventRegistry:RegisterFrameEventAndCallback("UNIT_SPELLCAST_SUCCEEDED",function(_,unit,_,spellID)
			if unit ~= "player" then return end
			if spellID ~= 114050 then return end
			local s = 15
			C_Timer.After(s-4.1, function()
				if UnitIsDead("player") then return end
				PlaySoundFile("Interface\\AddOns\\AddUI\\UI\\media\\568154.mp3", "Master")
			end)
		end)
	end)
end


local needcancel = [[
/cancelAura 操控时间
]]

local button

-- 法术警示动画交给暴雪的 ActionButtonSpellAlertManager：首次 ShowAlert 时自动创建模板框架并播放
local function HideAura()
	if not button then return end
	button.text:Hide()
	button.text:SetText("")
	button.T:Hide()
	button.T:SetTexture(nil)
	button.Cooldown:SetCooldown(0, 0)
	if ActionButtonSpellAlertManager then
		ActionButtonSpellAlertManager:HideAlert(button)
	end
end

local function ShowAura()
	if not button then return end
	button.text:Show()
	button.text:SetText(string.format("%d%%", UnitHealthPercent("player", true, CurveConstants.ScaleTo100)))
	button.T:Show()
	button.T:SetTexture(985088)
	button.Cooldown:SetCooldown(GetTime(), 10)
	if ActionButtonSpellAlertManager then
		ActionButtonSpellAlertManager:ShowAlert(button)
	end
	PlaySoundFile("Interface\\AddOns\\AddUI\\UI\\media\\342247.mp3", "Master")
end

local function CreateFrames()
	if button then return end

	-- 主框架
	local f = CreateFrame("Frame", "ADDUIcancelAuraButton", UIParent)
	f:SetSize(60, 60)
	f:SetPoint("TOP", UIParent, "TOP", 300, -10)
	ns.AddEdit(f, "取消\n操控")
	button = f

	-- 背景
	f.Background = f:CreateTexture(nil, "BACKGROUND")
	f.Background:SetTexture(130937)
	f.Background:SetAllPoints(f)
	f.Background:SetColorTexture(0, 0, 0, 0)

	-- 悬停提示
	f.tiptext = f:CreateFontString(nil, "BACKGROUND")
	f.tiptext:SetFont(SystemFont_Outline_Small:GetFont(), 20, "OUTLINE")
	f.tiptext:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.tiptext:SetText("取消\n操控")
	f.tiptext:SetTextColor(0.5, 0.5, 0.5)
	f.tiptext:Hide()

	-- 安全取消按钮
	local btn = CreateFrame("CheckButton", "ADcancelAuraButton", f, "SecureActionButtonTemplate")
	btn:SetAttribute("type", "macro")
	btn:SetAttribute("macrotext", needcancel)
	btn:SetAllPoints(f)
	btn:RegisterForClicks("AnyDown", "AnyUp")
	btn:SetScript("OnEnter", function()
		f.Background:SetColorTexture(0, 0, 0, .5)
		f.tiptext:Show()
	end)
	btn:SetScript("OnLeave", function()
		f.Background:SetColorTexture(0, 0, 0, 0)
		f.tiptext:Hide()
	end)
	btn:HookScript("OnClick", HideAura)  -- 保留模板安全 OnClick 执行取消宏，再隐藏按钮

	-- 子按钮覆盖父框架拦截拖动 → 编辑模式下让子按钮也响应拖动
	local function ToggleChildDrag()
		if InCombatLockdown() then return end
		local inEditMode = EditModeManagerFrame and EditModeManagerFrame:IsShown()
		if inEditMode then
			btn:RegisterForDrag("LeftButton")
			btn:SetScript("OnDragStart", function()
				f:StartMoving()
			end)
			btn:SetScript("OnDragStop", function()
				f:StopMovingOrSizing()
				if not AddUIDB then AddUIDB = {} end
				local left, bottom = f:GetLeft(), f:GetBottom()
				AddUIDB["ADDUIcancelAuraButton_Edit"] = {"BOTTOMLEFT", "UIParent", "BOTTOMLEFT", left, bottom}
			end)
		else
			btn:RegisterForDrag()
			btn:SetScript("OnDragStart", nil)
			btn:SetScript("OnDragStop", nil)
		end
	end
	EditModeManagerFrame:HookScript("OnShow", ToggleChildDrag)
	EditModeManagerFrame:HookScript("OnHide", ToggleChildDrag)
	ToggleChildDrag()

	-- 操控时间图标
	f.T = f:CreateTexture()
	f.T:SetAllPoints(f)
	f.T:SetTexture(985088)
	f.T:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.T:Hide()

	-- 血量百分比
	f.text = f:CreateFontString(nil)
	f.text:SetFont(SystemFont_Outline_Small:GetFont(), 30, "OUTLINE")
	f.text:SetPoint("TOP", f, "BOTTOM", 0, 0)
	f.text:Hide()

	-- 冷却（10 秒转圈）
	f.Cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	f.Cooldown:SetAllPoints(f.T)
	f.Cooldown:SetHideCountdownNumbers(false)
	f.Cooldown:SetUseCircularEdge(true)
	f.Cooldown:SetReverse(true)
	f.Cooldown:SetScript("OnCooldownDone", function()
		HideAura()
	end)
	-- 用 GetCountdownFontString() 取倒计时 FontString，别用 GetRegions()[1]（第一项可能是 cooldown 自带贴图，会静默跳过）
	local cdText = f.Cooldown:GetCountdownFontString()
	if cdText then
		cdText:SetFont(STANDARD_TEXT_FONT, 30, "OUTLINE")
	end
end

local function OnCancelAuraEvent(event, unit, _, spellId)
	if not (AddUIDB and AddUIDB.cancelAuraBtn) then return end
	if event == "PLAYER_ENTERING_WORLD" then
		CreateFrames()
		return
	end
	if unit ~= "player" then return end

	if spellId == 342245 then      -- 施放操控时间 → 显示
		ShowAura()
	elseif spellId == 342247 then  -- 操控时间结束 → 隐藏
		HideAura()
	end
end

-- 取消操控（操控时间）仅正式服有该技能
if cls == "MAGE" and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then
	ns.event('PLAYER_ENTERING_WORLD', OnCancelAuraEvent)
	ns.event('UNIT_SPELLCAST_SUCCEEDED', OnCancelAuraEvent)
end



