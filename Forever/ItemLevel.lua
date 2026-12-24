-- 物品鼠标提示第二行显示物品等级（仅无限服 1.60.1）
-- 暴雪把「物品等级 XX」画在提示框最后一行，这里改成自己画在物品名下方（第二行）
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

-- 开关：AddUIDB.itemLevelTip（设置界面 → 无限服 → 鼠标提示，默认开）
-- ITEM_LEVEL 是带 %d 的本地化格式串（如「物品等级 %d」），缺了就用中文兜底
local formatString = (ITEM_LEVEL and string.find(ITEM_LEVEL, "%%d")) and ITEM_LEVEL or "物品等级 %d"

-- 品质颜色向白色混合的比例（越大越淡），让第二行比第一行淡一点
local LIGHTEN = 0.3

local function GetFadedQualityColor(quality)
	local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if not qc then return 1, 1, 1 end
	local r, g, b = qc.r, qc.g, qc.b
	return r + (1 - r) * LIGHTEN, g + (1 - g) * LIGHTEN, b + (1 - b) * LIGHTEN
end

-- 记下当前提示框对应物品的 ID / 链接（提示框预回调先于逐行处理执行）
TooltipDataProcessor.AddTooltipPreCall(Enum.TooltipDataType.Item, function(tooltip, data)
	tooltip.adItemLevelShown = nil
	if not (AddUIDB and AddUIDB.itemLevelTip) then
		tooltip.adItemKey = nil
		return
	end
	local key = data and data.id
	if key and not ns.MM(key) then
		tooltip.adItemKey = key
	elseif data and data.hyperlink and not ns.MM(data.hyperlink) then
		tooltip.adItemKey = data.hyperlink
	else
		tooltip.adItemKey = nil
	end
end)

-- 提示框处理完就清掉，避免串到别的提示框
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
	tooltip.adItemKey = nil
	tooltip.adItemLevelShown = nil
end)

-- 物品名那一行加完紧接着插自己的行 → 正好是第二行
TooltipDataProcessor.AddLinePostCall(Enum.TooltipDataLineType.ItemName, function(tooltip)
	if not (AddUIDB and AddUIDB.itemLevelTip) then return end
	local key = tooltip.adItemKey
	if not key then return end
	local _, _, quality, ilvl = C_Item.GetItemInfo(key)
	if not ilvl or ns.MM(ilvl) or ilvl <= 0 then return end
	local q = (quality and not ns.MM(quality)) and quality or nil
	local r, g, b = GetFadedQualityColor(q)
	tooltip:AddLine(format(formatString, ilvl), r, g, b)
	tooltip.adItemLevelShown = true
end)

-- 已经在第二行画过，就把暴雪原本放在最后一行的那行吃掉（返回 true = 不显示该行）
TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.ItemLevel, function(tooltip)
	if not (AddUIDB and AddUIDB.itemLevelTip) then return end
	if tooltip.adItemLevelShown then
		tooltip.adItemLevelShown = nil
		return true
	end
end)
