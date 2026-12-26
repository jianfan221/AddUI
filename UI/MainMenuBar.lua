local _,ns = ...

--无限服竖版背包栏：钥匙链按钮的框体材质没绕按钮中心旋转、钥匙图片也没跟着转，编辑模式背包「方位」= 垂直时统一摆正
if WOW_PROJECT_ID == WOW_PROJECT_CAMELOT and KeyRingButton then
	local function FixKeyring()
		if not BagsBar:DoesSettingValueEqual(Enum.EditModeBagsSetting.Orientation, Enum.BagsOrientation.Vertical) then return end
		local preW, preH = KeyRingButton:GetHeight(), KeyRingButton:GetWidth()
		for _, tex in ipairs({ KeyRingButton:GetNormalTexture(), KeyRingButton:GetPushedTexture(), KeyRingButton:GetHighlightTexture(), KeyRingButton.icon }) do
			tex:ClearAllPoints()
			tex:SetPoint("CENTER", KeyRingButton, "CENTER")
			tex:SetSize(preW, preH)
			tex:SetRotation(math.pi / 2)
		end
	end
	--背包更新/BagsBar重排都会把材质锚点重设回左上角，挂上钩子保持摆正
	hooksecurefunc(KeyRingButton, "UpdateTextures", FixKeyring)
	hooksecurefunc(BagsBar, "Layout", FixKeyring)
	FixKeyring()
end

ns.event("PLAYER_ENTERING_WORLD", function()
if C_AddOns.IsAddOnLoaded("Dominos") then return end
if C_AddOns.IsAddOnLoaded("Bartender4") then return end
if C_AddOns.IsAddOnLoaded("ElvUI") then	return end
if C_AddOns.IsAddOnLoaded("BigFoot") then return end
if C_AddOns.IsAddOnLoaded("NDui") then return end

if AddUIDB.mmb ==  false  then return end

-- 无限服微菜单和背包栏装饰跟随主动作条编辑模式的“隐藏动作条装饰”设置
local microMenu = _G.MicroMenu
local bagsBar = _G.BagsBar
if microMenu or bagsBar then
	local actionBarSystem = Enum and Enum.EditModeSystem and Enum.EditModeSystem.ActionBar
	local mainBarIndex = Enum and Enum.EditModeActionBarSystemIndices and Enum.EditModeActionBarSystemIndices.MainBar
	local hideBarArtSetting = Enum and Enum.EditModeActionBarSetting and Enum.EditModeActionBarSetting.HideBarArt
	if EditModeManagerFrame and EditModeManagerFrame.GetSettingValueBool and actionBarSystem and mainBarIndex and hideBarArtSetting then
		local function UpdateMicroMenuArt()
			local hideBarArt = EditModeManagerFrame:GetSettingValueBool(actionBarSystem, mainBarIndex, hideBarArtSetting)
			if microMenu and microMenu.BackgroundArt then microMenu.BackgroundArt:SetShown(not hideBarArt) end
			if microMenu and microMenu.BorderArt then microMenu.BorderArt:SetShown(not hideBarArt) end
			if bagsBar and bagsBar.BorderArt then bagsBar.BorderArt:SetShown(not hideBarArt) end
		end

		if MainActionBar and MainActionBar.UpdateSystemSettingHideBarArt then
			-- 主动作条设置变化后立即同步微菜单装饰显隐
			ns.hook(MainActionBar, "UpdateSystemSettingHideBarArt", UpdateMicroMenuArt)
		end
		-- 按当前布局初始化微菜单装饰显隐
		UpdateMicroMenuArt()
	end
end

--动作条按键范围着色
local function UpdateRangeIcon(self, checksRange, inRange)
	local icon = self.icon or self.Icon or _G[self:GetName().."Icon"]
	if not icon then return end

	local isOutOfRange = checksRange and not inRange
	if isOutOfRange then
		icon:SetVertexColor(0.5, 0.1, 0.1)
	elseif self.action then
		local isUsable, notEnoughMana = C_ActionBar.IsUsableAction(self.action)
		if isUsable ~= true or notEnoughMana == true then
			icon:SetVertexColor(0.4, 0.4, 0.4)
		else
			icon:SetVertexColor(1, 1, 1)
		end
	else
		icon:SetVertexColor(1, 1, 1)
	end
end
ns.hook("ActionButton_UpdateRangeIndicator", UpdateRangeIcon)
ActionBarButtonEventsFrame:ForEachFrame(function(button)
	if not button.UpdateUsable then return end
	ns.hook(button, "UpdateUsable", function(self)
		if not self.action then return end
		local inRange = C_ActionBar.IsActionInRange(self.action)
		if inRange ~= nil then UpdateRangeIcon(self, true, inRange) end
	end)
end)


--宏颜色--
ActionBarButtonEventsFrame:ForEachFrame(function(button)
	local nameText = _G[button:GetName().."Name"]
	if nameText then nameText:SetVertexColor(0, 255, 255) end
end)

--经验条
StatusTrackingBarManager:SetScale(.73)

--队伍查找器（那个眼睛按钮）
local function UpdateQueueStatusPoint()
	QueueStatusButton:ClearAllPoints()
	QueueStatusButton:SetPoint("TOPRIGHT", Minimap,"BOTTOMLEFT", -5, 10)
end
UpdateQueueStatusPoint()
-- 重设锚点的是 UpdateDefaultAnchor：编辑模式退出、微菜单布局变化、小地图缩放变化都会走它，
-- 而且 IsInDefaultPosition() 只看编辑模式存档（我们改锚点不影响它）→ 每次都会 ClearAllPoints 把按钮搬回默认位置
-- ⚠️ 原来 hook 的 UpdatePosition 是 QueueStatusFrame（鼠标悬停提示框）的方法，不是这个按钮的，hook 它没用
if QueueStatusButton.UpdateDefaultAnchor then
	ns.hook(QueueStatusButton, "UpdateDefaultAnchor", UpdateQueueStatusPoint)
end



end)
--EditModeSettingDisplayInfoManager.systemSettingDisplayInfo[Enum.EditModeSystem.ActionBar][3]["minValue"] = 3