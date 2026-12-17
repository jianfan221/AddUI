-- 无限服（Camelot）：战场/竞技场确认入场弹窗（PVPReadyDialog）里副本名下方显示入场倒计时秒数
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

-- 弹窗：Blizzard_LFGUtil/Mainline/PVPHelper.lua → PVPReadyDialog_Update 在 GetBattlefieldStatus 返回 "confirm" 时调 PVPReadyDialog_Display
--      （PVPHelper.xml 里的 DIALOG 级弹窗；不是 StaticPopup 的 CONFIRM_BATTLEFIELD_ENTRY，不弹那个）
-- 倒计时：GetBattlefieldPortExpiration(index)，单位秒（暴雪 PVPTimerFrame_OnUpdate 同源，Blizzard_UIPanels_Game/Cata/PVPFrame.lua:1032）
-- 触发：UPDATE_BATTLEFIELD_STATUS（弹窗出现/消失都会触发）；弹窗期间用 0.25 秒 ticker 刷数字，弹窗消失即取消
-- 污染注意：
--   · 全程只读：不 hook 暴雪函数、不改暴雪弹窗的任何文本/透明/字段/子级，只读 PVPReadyDialog:IsShown() / .activeIndex 和只读 API
--   · 自己的 frame 父级 UIParent，只 SetPoint 锚到弹窗里的副本名/标题下面，不 SetParent 到弹窗
--   · 返回值若被 secret 化（ns.MM），直接不显示，不参与比较和运算

-- 弹窗是 DIALOG 层；倒计时写在弹窗里面，层级得高于弹窗，否则被弹窗盖住
-- （实测 DIALOG 层抬 frame level 仍被盖住，改 FULLSCREEN_DIALOG + 高 level）
local frame = CreateFrame("Frame", nil, UIParent)
frame:SetFrameStrata("FULLSCREEN_DIALOG")
frame:SetFrameLevel(1000)
frame:SetSize(200, 30)
frame:Hide()

local timerText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
timerText:SetPoint("TOP", 0, 0)
timerText:SetFont(timerText:GetFont(), 24, "OUTLINE")

local anchorDialog
local lastSec
local ticker

local function FindConfirm()
	if not PVPReadyDialog or not PVPReadyDialog:IsShown() then return end
	local index = PVPReadyDialog.activeIndex
	if type(index) ~= "number" then return end
	local remain = GetBattlefieldPortExpiration(index)
	if remain and not ns.MM(remain) and remain > 0 then
		return PVPReadyDialog, remain
	end
end

local function Tick()
	local dialog, remain
	if AddUIDB and AddUIDB.pvpQueueTimer then
		dialog, remain = FindConfirm()
	end
	if not dialog then
		anchorDialog = nil
		lastSec = nil
		if frame:IsShown() then frame:Hide() end
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
		return
	end

	if dialog ~= anchorDialog then
		anchorDialog = dialog
		frame:ClearAllPoints()
		-- 放在副本名（阿拉希盆地）下面；竞技场这类没有副本名的（instanceInfo 被隐藏）改放标题下面
		local info = dialog.instanceInfo
		if info and info:IsShown() and info.name then
			frame:SetPoint("TOP", info.name, "BOTTOM", 0, -8)
		else
			frame:SetPoint("TOP", dialog.label, "BOTTOM", 0, -8)
		end
	end
	if not frame:IsShown() then frame:Show() end

	local sec = math.ceil(remain)
	if sec ~= lastSec then
		lastSec = sec
		local color = sec > 20 and "20ff20" or sec > 10 and "ffff00" or "ff0000"
		timerText:SetText("|cff" .. color .. SecondsToTime(sec) .. "|r")
	end

	if not ticker then
		ticker = C_Timer.NewTicker(0.25, Tick)
	end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
eventFrame:SetScript("OnEvent", function()
	-- 弹窗是客户端处理这次状态更新时才弹出的，延后一帧再查
	C_Timer.After(0, Tick)
end)
