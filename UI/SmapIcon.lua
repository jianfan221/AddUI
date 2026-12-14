local _,ns = ...
local inited = false--只初始化一次，避免每次进图重复挂 OnEnter 和重复建轮询框
ns.event("PLAYER_ENTERING_WORLD", function()
	if inited then return end
	if not AddUIDB.smap then return end
	if not AddUIDB.smapicon  then return end
	if not Minimap then return end
	inited = true

	--不想控制LibDBIcon10框架
	local notbuttons = {
		["PlumberLandingPageMinimapButton"] = true,--Plumber 主界面入口
		["Minimap.ZoomIn"] = true,--小地图放大
		["Minimap.ZoomOut"] = true,--小地图缩小
	}
	local needbuttons = {
		["MythicPlusCountMinimapButton"] = true,--MythicPlusCount
	}

	local maxindex = 6--最大显示数量，超过则换行
	local offset = 32--间隔
	local MinimapButtons = {}--当前接管的按钮（按 Minimap:GetChildren 顺序）
	local processed = {}--已处理过的按钮：已禁止拖动、已挂 OnEnter/OnLeave
	local inList = {}--上一轮扫描时在列表里的按钮
	local fadeshown = false--当前是否处于悬停显示状态

	-- 按当前顺序重新排布所有按钮
	local function ApplyLayout()
		local index = 1
		for _, child in ipairs(MinimapButtons) do
			child:ClearAllPoints()
			if index < maxindex then	--左下往上
				child:SetPoint("CENTER", Minimap, "BOTTOMLEFT", 0, offset * index)
			elseif index < maxindex + 3 then	--左下开始往右只留3个
				child:SetPoint("CENTER", Minimap, "BOTTOMLEFT", offset * (index - maxindex), 0)
			elseif index < maxindex * 2 + 2 then	--左上往右因为左下是3个但是第一个要占位,所以这里是maxindex*2+2
				child:SetPoint("CENTER", Minimap, "TOPLEFT", offset * (index - maxindex - 2), 0)	--应该-3,但是需要空出邮箱
			else	--剩下的全部右上往下跟上面一样的逻辑
				child:SetPoint("CENTER", Minimap, "TOPRIGHT", 0, -offset * (index - maxindex * 2 - 2))
			end
			index = index + 1
		end
	end

	local function FadeAll(display)
		fadeshown = display
		for _, button in ipairs(MinimapButtons) do
			if display then
				UIFrameFadeIn(button, 0.3, button:GetAlpha(), 1)	--鼠标进入小地图出现小地图按钮
			else
				UIFrameFadeOut(button, 2, button:GetAlpha(), 0)	--鼠标离开小地图渐隐
			end
		end
	end

	-- 禁止拖动：尝试取消注册拖拽并移除拖拽脚本（用 pcall 避免受保护/报错）
	local function DisableDrag(child)
		if child.RegisterForDrag then
			pcall(function() child:RegisterForDrag() end)	--无参数尝试清除注册
		end
		if child.SetScript then
			pcall(function()
				child:SetScript("OnDragStart", nil)
				child:SetScript("OnDragStop", nil)
				if child.SetMovable then child:SetMovable(false) end
			end)
		end
	end

	local function HookHover(child)
		child:HookScript('OnEnter', function()
			FadeAll(true)
		end)
		child:HookScript('OnLeave', function()
			FadeAll(false)
		end)
	end

	local function Match(child)
		-- 暴雪小地图放大/缩小按钮是无名 Button，只能按引用排除
		if child == Minimap.ZoomIn or child == Minimap.ZoomOut then return false end
		local name = child:GetName()
		if name and notbuttons[name] then return false end
		if not child:IsShown() then return false end
		if name and needbuttons[name] then return true end
		if name and string.match(name, "LibDBIcon10") then return true end
		-- 暴雪挂在 Minimap 上的子级只有 HybridMinimap（Frame），所以 Minimap 下的 Button 基本都是插件图标
		--（如 ProfCooldowns 的 ProfCooldownsMinimapButton，名字不带 LibDBIcon10，只能按类型收）
		return child.GetObjectType ~= nil and child:GetObjectType() == "Button"
	end

	-- 扫描一次：把新出现的按钮收进来，有变化则重排；已处理过的不重复 hook
	local function Scan()
		local changed = false
		MinimapButtons = {}
		for _, child in ipairs({Minimap:GetChildren()}) do
			if Match(child) then
				if not processed[child] then
					processed[child] = true
					DisableDrag(child)
					HookHover(child)
				end
				if not inList[child] then
					inList[child] = true
					changed = true
					child:SetAlpha(fadeshown and 1 or 0)--新收进来的先按当前状态隐藏/显示
				end
				table.insert(MinimapButtons, child)
			elseif inList[child] then
				inList[child] = nil
				changed = true
			end
		end
		if changed then ApplyLayout() end
	end

	Scan()--先立刻收一遍，已有的图标不用等
	Minimap:HookScript('OnEnter', function()
		FadeAll(true)
	end)
	Minimap:HookScript('OnLeave', function()
		FadeAll(false)
	end)

	-- 主路径 1：LibDBIcon 登记图标后重扫（不同版本的库方法名不同，哪个在就 hook 哪个）
	local ldbHooked = false
	local function HookLDBIcon()
		if ldbHooked then return end
		local lib = LibStub and LibStub("LibDBIcon-1.0", true)
		if not lib then return end
		local method = type(lib.Register) == "function" and "Register" or (type(lib.AddButton) == "function" and "AddButton")
		if not method then return end
		ldbHooked = true
		hooksecurefunc(lib, method, function()
			C_Timer.After(0, Scan)
		end)
	end

	-- 主路径 2：绝不能 hook 全局 CreateFrame
	-- 被 hook 后的 CreateFrame 执行带 AddUI 污染，此后（含暴雪）新建的每个框体都被判脏，
	-- 受限内容里暴雪自己比较秘密值（血量/距离/施法进度）就报 "tainted by 'AddUI'"。
	-- 改为进游戏后 10 秒内每秒扫描一次（覆盖插件陆续建图标的窗口期），之后靠 LibDBIcon hook 与下方事件兜底
	C_Timer.NewTicker(1, function()
		HookLDBIcon()
		Scan()
	end, 10)

	-- 兜底：这类插件可能在其它时机建图标/改显示状态
	local ticker = CreateFrame("Frame")
	ticker:RegisterEvent("ADDON_LOADED")
	ticker:RegisterEvent("PLAYER_ENTERING_WORLD")
	ticker:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	ticker:SetScript("OnEvent", function()
		HookLDBIcon()
		Scan()
	end)

end)