local _,ns = ...
-- 无限服（1.60.1 Camelot）角色面板右侧属性栏是滚动列表版，原版没把物品等级放进列表，这里补到列表最顶部
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end
ns.tips("角色面板属性栏显示物品等级")

-- 不碰 ScrollBox 的数据（SetDataProvider 会重建所有行并重新 Init，里面比较秘密值，
-- 由插件执行就会报 "attempt to compare a secret number value (tainted by AddUI)"）。
-- 改为：把 ScrollBox 整体下移，在顶部自绘一行自己的装等文字。
-- 开关：AddUIDB.paperDollItemLevel（设置界面 → 无限服 → 角色面板，默认开）
local ROW_HEIGHT = 20
local SCROLLBOX_TOP_Y = -8				-- 原版 ScrollBox 顶部偏移（CharacterFrame.xml：TOPLEFT 10, -8）
local SCROLLBOX_TOP_Y_WITH_ROW = -6 - ROW_HEIGHT - 2	-- 装等行占了顶部后 ScrollBox 的下移偏移

local function CreateItemLevelRow(pane)
	local fs = CreateFrame("Frame", nil, pane)
	fs:SetPoint("TOPLEFT", pane, "TOPLEFT", 22, -6)
	fs:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -48, -6)
	fs:SetHeight(ROW_HEIGHT)
	fs:EnableMouse(true)

	fs.Label = fs:CreateFontString(nil, "OVERLAY")
	fs.Label:SetFont("Fonts\\ARHei.ttf", 15, "OUTLINE")
	fs.Label:SetPoint("LEFT", 0, 0)
	fs.Label:SetTextColor(1, 0.82, 0)
	fs.Label:SetText(STAT_AVERAGE_ITEM_LEVEL .. "：")

	fs.Value = fs:CreateFontString(nil, "OVERLAY")
	fs.Value:SetFont("Fonts\\ARHei.ttf", 15, "OUTLINE")
	fs.Value:SetPoint("RIGHT", 0, 0)
	fs.Value:SetTextColor(1, 1, 1)

	fs:SetScript("OnEnter", function(self)
		if not self.tooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tooltip)
		if self.tooltip2 then
			GameTooltip:AddLine(self.tooltip2, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	fs:SetScript("OnLeave", GameTooltip_Hide)

	return fs
end

-- 开关启用：显示装等行并把 ScrollBox 下移；关闭：隐藏装等行并还原 ScrollBox 位置
local function ApplyItemLevelLayout(pane, showRow)
	if showRow and not pane.itemLevelRow then
		pane.itemLevelRow = CreateItemLevelRow(pane)
	end
	if pane.itemLevelShown ~= showRow then
		pane.itemLevelShown = showRow
		local scrollBox = pane.ScrollBox
		scrollBox:ClearAllPoints()
		scrollBox:SetPoint("TOPLEFT", 10, showRow and SCROLLBOX_TOP_Y_WITH_ROW or SCROLLBOX_TOP_Y)
		scrollBox:SetPoint("BOTTOMRIGHT", -30, 30)
	end
	if pane.itemLevelRow then
		pane.itemLevelRow:SetShown(showRow)
	end
end

local function UpdateItemLevel()
	local pane = CharacterStatsPaneScrollBox
	if not pane then return end
	local enabled = AddUIDB and AddUIDB.paperDollItemLevel
	ApplyItemLevelLayout(pane, enabled)
	if not enabled then return end
	local row = pane.itemLevelRow
	if not row then return end

	local avgItemLevel, avgItemLevelEquipped = GetAverageItemLevel()
	avgItemLevel = avgItemLevel or 0
	avgItemLevelEquipped = avgItemLevelEquipped or 0

	-- 只显示当前（已装备）装等，保留三位小数
	row.Value:SetText(format("%.3f", avgItemLevelEquipped))
	row.Value:SetTextColor(GetItemLevelColor())

	local tooltip = HIGHLIGHT_FONT_COLOR_CODE .. format(PAPERDOLLFRAME_TOOLTIP_FORMAT, STAT_AVERAGE_ITEM_LEVEL) .. " " .. format("%.3f", avgItemLevel)
	if avgItemLevelEquipped ~= avgItemLevel then
		tooltip = tooltip .. "  " .. format(STAT_AVERAGE_ITEM_LEVEL_EQUIPPED, floor(avgItemLevelEquipped))
	end
	row.tooltip = tooltip .. FONT_COLOR_CODE_CLOSE
	row.tooltip2 = STAT_AVERAGE_ITEM_LEVEL_TOOLTIP
end

-- 暴雪装等缓存是异步算的：PLAYER_EQUIPMENT_CHANGED 到达时值可能还是旧的，
-- 官方真正标志装等已更新的不是它是 PLAYER_AVG_ITEM_LEVEL_UPDATE（见 PaperDollFrame_OnLoad）。
-- 两个都听，并延迟一帧再读，避免时序问题
local function QueueUpdate()
	C_Timer.After(0, UpdateItemLevel)
end

ns.event("PLAYER_LOGIN", UpdateItemLevel)
ns.event("PLAYER_AVG_ITEM_LEVEL_UPDATE", QueueUpdate)
ns.event("PLAYER_EQUIPMENT_CHANGED", QueueUpdate)
