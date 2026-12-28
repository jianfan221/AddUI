local _, ns = ...

-- 背包左上角外侧的法师传送按钮（无限服 Camelot 专属）
-- 联盟：暴风城 / 铁炉堡 / 达纳苏斯；部落：奥格瑞玛 / 幽暗城 / 雷霆崖
-- 每行两个：左 = 传送自己，右 = 开传送门
-- 只给无限服的法师启用，其他职业、其他客户端不加载任何逻辑
-- 面板挂 UIParent（不能挂背包下面，见 BuildPanel 处的注释），跟着背包显隐/拖动

local _, cls = UnitClass("player")
if cls ~= "MAGE" then return end
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local IsKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown

local ICON_SIZE, GAP = 32, 4	--图标尺寸与间距

--阵营对应法术：{{传送ID, 按钮文字}, {传送门ID, 按钮文字}}
local function GetRows()
	local faction = UnitFactionGroup("player")
	if faction == "Alliance" then
		return {
			{{3561, "暴风城"}, {10059, "暴风城传送门"}},
			{{3562, "铁炉堡"}, {11416, "铁炉堡传送门"}},
			{{3565, "达纳苏斯"}, {11419, "达纳苏斯传送门"}},
		}
	elseif faction == "Horde" then
		return {
			{{3567, "奥格瑞玛"}, {11417, "奥格瑞玛传送门"}},
			{{3563, "幽暗城"}, {11418, "幽暗城传送门"}},
			{{3566, "雷霆崖"}, {11420, "雷霆崖传送门"}},
		}
	end
end

local panel
local buttonBySpell = {} 	--[法术ID] = 图标

local function SpellName(spellID)
	local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or GetSpellInfo(spellID)
	if not name then return tostring(spellID) end
	if canaccessvalue and not canaccessvalue(name) then return tostring(spellID) end	--12.x 可能返回秘密值
	if name == "" or (ns.MM and ns.MM(name)) then return tostring(spellID) end
	return name
end

local function SpellTexture(spellID)
	return (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)) or GetSpellTexture(spellID) or 134400	--134400 = 问号图标
end

--开关：AddUIDB.magePortalBtn（设置界面 → 职业 → 法师，默认开）
local function IsEnabled()
	return AddUIDB and AddUIDB.magePortalBtn
end

--只给已学会的法术建图标（没学会的不建，学会后由 SPELLS_CHANGED 补上）
local function BuildButtons()
	if not panel or InCombatLockdown() then return end
	local rows = GetRows()
	if not rows then return end
	for row, list in ipairs(rows) do
		for col, spell in ipairs(list) do
			local spellID = spell[1]
			if IsKnown(spellID) and not buttonBySpell[spellID] then
				local text = tostring(spell[2])
				--用安全按钮施法（CastSpellByName 是保护函数，插件代码直接调用施法会被拦）
				--面板本身已不挂在背包下面，这些安全按钮不会再把背包框体传染成受保护框体
				local btn = CreateFrame("Button", nil, panel, "SecureActionButtonTemplate")
				btn:SetSize(ICON_SIZE, ICON_SIZE)
				btn:SetPoint("TOPLEFT", panel, "TOPLEFT", (col - 1) * (ICON_SIZE + GAP), -(row - 1) * (ICON_SIZE + GAP))
				btn:RegisterForClicks("LeftButtonUp")
				btn:SetAttribute("useOnKeyDown", false)	--抬起时执行（默认按 CVar 走按下，只注册 Up 会没反应）
				btn:SetAttribute("type", "macro")
				btn:SetAttribute("macrotext", "/cast " .. SpellName(spellID))
				local icon = btn:CreateTexture(nil, "ARTWORK")
				icon:SetAllPoints()
				icon:SetTexture(SpellTexture(spellID))
				icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)	--裁掉原图自带的白边圆角
				local backing = btn:CreateTexture(nil, "BACKGROUND")	--1px 细黑底描边
				backing:SetColorTexture(0, 0, 0, 1)
				backing:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
				backing:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
				btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
				--冷却扫圈 + 倒数（Cooldown 自带倒数文字，默认不隐藏）
				local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
				cd:SetAllPoints(icon)
				cd:SetDrawEdge(false)
				cd:SetCountdownMillisecondsThreshold(10)	--10 秒内显示小数
				btn.cooldown = cd
				btn:SetScript("OnEnter", function(self)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:AddLine(text, 1, 1, 1)
					GameTooltip:AddLine("法术ID：" .. spellID, 1, 1, 1)
					GameTooltip:Show()
				end)
				btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
				buttonBySpell[spellID] = btn
			end
		end
	end
end

--刷新每个图标的冷却扫圈
--无限服的冷却数值是秘密值：不能读、不能比较、不能运算
--→ 用 C_Spell.GetSpellCooldownDuration 拿不透明的 DurationObject（true = 忽略公共冷却），
--   直接交给 SetCooldownFromDurationObject，扫圈与倒数文字都由引擎自己画
local GetCooldownDuration = C_Spell.GetSpellCooldownDuration
local function UpdateCooldowns()
	if not GetCooldownDuration then return end
	for spellID, btn in pairs(buttonBySpell) do
		local duration = GetCooldownDuration(spellID, true)
		if duration then
			btn.cooldown:SetCooldownFromDurationObject(duration)
			btn.cdActive = true
		elseif btn.cdActive then
			btn.cdActive = false
			btn.cooldown:Clear()
		end
	end
end

local GetShownBagFrame, PlacePanel	--声明在前，OnPanelUpdate 里要用

--面板显示时每 0.1 秒刷一次（隐藏时 OnUpdate 不触发，战斗中面板本来就是隐藏的）
local updateElapsed = 0
local function OnPanelUpdate(_, elapsed)
	updateElapsed = updateElapsed + elapsed
	if updateElapsed < 0.1 then return end
	updateElapsed = 0
	UpdateCooldowns()
	--背包被拖动后跟着挪（EllesmereUIBags 拖动时在 OnUpdate 里连续改位置，松手才走 OnMouseUp）
	local bagFrame = GetShownBagFrame()
	if bagFrame then PlacePanel(bagFrame) end
end

--EllesmereUIBags：暴雪背包框体被挪进隐藏容器（永远不显示），真正的背包窗口是 EUI_MainBagFrame
--脱钩的背包材料包 EUI_ReagentBagFrame 贴在主背包左侧，两个都在时以最左的为准
local function GetEUIBagFrame()
	local main, reagent = _G.EUI_Bags, _G.EUI_BagsReagent
	if reagent and reagent:IsShown() then return reagent end
	if main and main:IsShown() then return main end
end

--当前显示中的背包框体（EllesmereUIBags 优先，否则暴雪组合包 / 单包）
function GetShownBagFrame()
	local f = GetEUIBagFrame()
	if f then return f end
	f = ContainerFrameCombinedBags
	if f and f:IsShown() then return f end
	f = ContainerFrame1
	if f and f:IsShown() then return f end
end

--面板不能挂在背包框体下面、也不能锚到它：安全按钮会把父链/锚定链上的框体传染成受保护框体，
--背包被传染后别的插件（如 move.lua 的背包定位）改它的锚点会被 ADDON_ACTION_BLOCKED 拦下
--→ 面板挂 UIParent，按背包框体的屏幕位置手动摆过去
local placedFrame, placedLeft, placedTop
function PlacePanel(bagFrame)
	if not panel or InCombatLockdown() then return end
	local left, top = bagFrame:GetLeft(), bagFrame:GetTop()
	if not left or not top then return end
	if bagFrame == placedFrame and left == placedLeft and top == placedTop then return end	--没挪动就别重复改锚点
	placedFrame, placedLeft, placedTop = bagFrame, left, top
	--GetLeft/GetTop 是背包自己的坐标单位，乘上「背包缩放 / UIParent 缩放」换算成 UIParent 坐标
	local ratio = bagFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	panel:ClearAllPoints()
	--往下一行的高度，让第一行图标从背包第二行的位置开始
	panel:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left * ratio - 6, top * ratio - (ICON_SIZE + GAP))
end

local function SyncPanel()
	if not panel then return end
	if InCombatLockdown() then return end	--受保护框体战斗中不能显隐/移动，战斗由状态驱动隐藏
	if not IsEnabled() then
		panel:Hide()
		return
	end
	local bagFrame = GetShownBagFrame()
	if bagFrame then
		PlacePanel(bagFrame)
		panel:Show()
	else
		panel:Hide()
	end
end

local function BuildPanel()
	if panel or InCombatLockdown() then return end	--战斗中开背包本来就受限，不用管
	if not IsEnabled() then return end
	local bagFrame = GetShownBagFrame()
	local rows = GetRows()
	if not bagFrame or not rows then return end

	panel = CreateFrame("Frame", "AddUIMageTeleportPanel", UIParent)
	panel:SetSize(ICON_SIZE * 2 + GAP, ICON_SIZE * #rows + GAP * (#rows - 1))
	--跟背包同为 MEDIUM，只把框体层级抬到背包之上，不整体抢到 HIGH 层
	panel:SetFrameStrata("MEDIUM")
	panel:SetFrameLevel(100)
	panel:Hide()
	--进入战斗立即隐藏：面板含安全按钮属于受保护框体，插件代码战斗中改不了显隐，必须用状态驱动
	--条件故意不写 else 分支 → 脱战后保持隐藏，等下次背包打开再由 SyncPanel 显示
	RegisterStateDriver(panel, "visibility", "[combat] hide")
	panel:SetScript("OnUpdate", OnPanelUpdate)
	BuildButtons()

	--跟着背包显隐 / 拖动后跟着挪
	bagFrame:HookScript("OnShow", SyncPanel)
	bagFrame:HookScript("OnHide", SyncPanel)
	bagFrame:HookScript("OnMouseUp", SyncPanel)
	SyncPanel()
end

--学新法术/升级后补建新学会的图标
local function Refresh()
	BuildButtons()
end

--设置开关变化后立刻建面板/显隐
ns.MagePortalRefresh = function()
	if InCombatLockdown() then return end
	BuildPanel()
	SyncPanel()
end

ns.event("BAG_OPEN", function()
	BuildPanel()
	if not panel then C_Timer.After(0, BuildPanel) end	--帧刚被创建时可能晚一帧
	C_Timer.After(0, SyncPanel)						--背包 Show 之后才拿得到位置
end)
ns.event("BAG_CLOSED", SyncPanel)
ns.event("BAG_UPDATE", BuildPanel)
ns.event("SPELLS_CHANGED", Refresh)

--下一帧对齐：move.lua 也在 UpdateContainerFrameAnchors 的 hook 里把组合背包强制定到右侧，
--而它注册 hook 比本文件晚（move.lua 在 toc 里靠后）→ 在 hook 里立刻取坐标会拿到被挪动之前的旧位置，
--面板就停在旧背包旁边。必须等这一帧所有 hook 跑完再摆一次。
local syncQueued
local function QueueSync()
	if syncQueued then return end
	syncQueued = true
	C_Timer.After(0, function()
		syncQueued = false
		SyncPanel()
	end)
end

--EllesmereUIBags 的背包窗口（EUI_MainBagFrame / EUI_ReagentBagFrame）不走暴雪那套，
--BAG_OPEN 也不一定会触发 → 直接挂在它窗口的显隐上建面板、同步位置
local euiBagHooked
local function HookEUIBags()
	if euiBagHooked then return end
	local main, reagent = _G.EUI_Bags, _G.EUI_BagsReagent
	if not main then return end
	euiBagHooked = true
	for _, f in ipairs({ main, reagent }) do
		f:HookScript("OnShow", function()
			BuildPanel()
			QueueSync()
		end)
		f:HookScript("OnHide", SyncPanel)
	end
end

--背包每次显隐/重新排版都会走暴雪这个函数，在这里补一次同步最稳（不依赖 BAG_OPEN 是否真的触发）
ns.event("PLAYER_LOGIN", function()
	HookEUIBags()
	if type(UpdateContainerFrameAnchors) ~= "function" then return end
	hooksecurefunc("UpdateContainerFrameAnchors", function()
		BuildPanel()
		SyncPanel()
		QueueSync()
	end)
end)

--战斗中背包打开时建不了面板（BuildPanel 被战斗锁拦下），脱战后补一次
ns.event("PLAYER_REGEN_ENABLED", function()
	if not GetShownBagFrame() then return end
	BuildPanel()
	SyncPanel()
end)
