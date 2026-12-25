-- 无限服（Camelot）：战场大地图上把每个点位的名字常驻显示在图标旁边（不用鼠标悬停才看到）
-- 名字来源：AreaPOI 的 poiInfo.name（悬停提示第一行，如「沉船海湾」）
--   pin.poiInfo 由 AreaPOIPinMixin:OnAcquired 写入；pin.name 由 BaseMapPoiPinMixin:OnAcquired 写入
--   （Blizzard_SharedMapDataProviders/AreaPOIDataProvider.lua、SharedMapPoiTemplates.lua）
-- 遍历：WorldMapFrame:ExecuteOnAllPins（MapCanvasMixin，Blizzard_MapCanvas/Blizzard_MapCanvas.lua）
-- 只读：不改暴雪 pin 的字段、不 hook 暴雪函数；文本是挂在 pin 上的 FontString，跟随 pin 缩放/移动/隐藏
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local ICON_GAP = 1   -- 文字到图标边缘的基础间隙（像素）
local EXTRA_PUSH = 2 -- 按偏离中心比例额外外推的总量（像素），0 = 不额外外推

-- pin 的显示名（取不到就返回 nil）
local function GetPinName(pin)
	local info = pin.poiInfo
	if info and info.name and info.name ~= "" then return info.name end
	local name = pin.name
	if name and name ~= "" then return name end
end

local function ApplyName(pin)
	local info = pin.poiInfo
	if info and info.textureIndex == 45 then -- 旗子图标（textureIndex 45，如暗矛群岛中间的「暗矛旗帜」）不显示名字
		if pin.AddUIPointName then pin.AddUIPointName:Hide() end
		return
	end
	local name = GetPinName(pin)
	local label = pin.AddUIPointName
	if not name then
		if label then label:Hide() end
		return
	end
	if not label then
		label = pin:CreateFontString(nil, "ARTWORK")
		-- 标准字体（STANDARD_TEXT_FONT，按 locale 自动选，与设置界面其它文字一致），白色 + 描边
		label:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
		pin.AddUIPointName = label
	end
	-- 以地图中心为基准向外摆：按象限选角锚点（左上/右上/左下/右下），再按 |偏离中心| 的比例把额外外移量分到两个方向
	-- pin:GetPosition() 返回归一化坐标（0..1，y 向下），Blizzard_MapCanvas/MapCanvas_DataProviderBase.lua
	local x, y = pin:GetPosition()
	label:ClearAllPoints()
	if not x or not y then
		label:SetJustifyH("CENTER")
		label:SetPoint("TOP", pin, "BOTTOM", 0, -2)
	else
		-- pin 框体比图标大（BaseMapPoiPinTemplate 是 32x32，里面 Texture 只有 16x16），
		-- 直接贴 pin 的角会离图标太远 → 从框体角往里收到「图标边缘外 ICON_GAP」：
		-- 收进距离 = (框体-图标)/2 - ICON_GAP；框体=图标（atlas 图标）时就是往外 ICON_GAP
		local gap = -ICON_GAP
		local tex = pin.Texture
		if tex then
			local pw, tw = pin:GetWidth(), tex:GetWidth()
			if pw and tw and pw > tw then gap = (pw - tw) / 2 - ICON_GAP end
		end
		local dx, dy = x - 0.5, y - 0.5 -- 负 = 左/上，正 = 右/下
		local ax, ay = math.abs(dx), math.abs(dy)
		local ex, ey = 0, 0
		if ax + ay > 0 then
			ex, ey = EXTRA_PUSH * ax / (ax + ay), EXTRA_PUSH * ay / (ax + ay) -- 额外外移量：总 EXTRA_PUSH，按 |dx|:|dy| 比例分
		end
		local ox, oy = gap - ex, gap - ey -- 从 pin 角点往图标内收 gap，再往外推 ex/ey
		if dx < 0 and dy < 0 then -- 左上
			label:SetJustifyH("RIGHT")
			label:SetPoint("BOTTOMRIGHT", pin, "TOPLEFT", ox, -oy)
		elseif dx < 0 then -- 左下
			label:SetJustifyH("RIGHT")
			label:SetPoint("TOPRIGHT", pin, "BOTTOMLEFT", ox, oy)
		elseif dy < 0 then -- 右上
			label:SetJustifyH("LEFT")
			label:SetPoint("BOTTOMLEFT", pin, "TOPRIGHT", -ox, -oy)
		else -- 右下
			label:SetJustifyH("LEFT")
			label:SetPoint("TOPLEFT", pin, "BOTTOMRIGHT", -ox, oy)
		end
	end
	label:SetText(name)
	label:Show()
end

local function ClearLabels()
	WorldMapFrame:ExecuteOnAllPins(function(pin)
		if pin.AddUIPointName then pin.AddUIPointName:Hide() end
	end)
end

-- 只在战场里生效（IsInInstance 的 instanceType == "pvp"）；其他地图保持原样
local function Refresh()
	if not WorldMapFrame or not WorldMapFrame:IsShown() then return end
	local _, instanceType = IsInInstance()
	if not (AddUIDB and AddUIDB.battlegroundMapNames) or instanceType ~= "pvp" then
		ClearLabels()
		return
	end
	-- 奥山（奥特兰克山谷，地图 ID 1459）点位太密、名字会互相重叠，先整张图不显示
	if WorldMapFrame:GetMapID() == 1459 then
		ClearLabels()
		return
	end
	WorldMapFrame:ExecuteOnAllPins(ApplyName)
end
ns.RefreshBattlegroundMapNames = Refresh

local setupDone
local function Setup()
	if setupDone or not WorldMapFrame then return end
	setupDone = true
	-- 打开大地图 / 切图（OnShow 里也会调 SetMapID）后重新贴字；点位数据刷新（控制权变化等）也跟着重贴
	WorldMapFrame:HookScript("OnShow", function() C_Timer.After(0, Refresh) end)
	ns.hook(WorldMapFrame, "SetMapID", function() C_Timer.After(0, Refresh) end)
	local ef = CreateFrame("Frame")
	ef:RegisterEvent("AREA_POIS_UPDATED")
	ef:SetScript("OnEvent", function() C_Timer.After(0, Refresh) end)
end

-- WorldMapFrame 所在包是懒加载的，包加载完再挂（已加载则立即回调，EventUtil.ContinueOnAddOnLoaded 内部自己判断）
-- 同 Func/move.lua 的 SetMove(name, "Blizzard_xxx") 写法
EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Setup)
