local _, ns = ...

-- 交易窗口下方「放水」按钮（魔法师交易送水用）
-- 只给无限服（Camelot 1.60）学会了 10140 的法师用：左键 = 放 1 组水（每次 20 瓶），右键 = 给交易对象刷 10157 + 放 6 组水
-- 点击：左键只放水，右键先给交易对象刷 buff 再放水
-- 交易对象在客户端里是单位 "NPC"（暴雪 TradeFrame 用 UnitName("NPC") 显示对方名字）
-- 但 [@NPC] 在部分客户端不认，因此宏改为 /target 对方名字 → 施法（无限服名字是两段，中间空格拼接）
-- 放入方式：拾起背包物品 → ClickTradeButton(槽位)，与暴雪 TradeFrame_OnMouseUp 的做法一致
local _, cls = UnitClass("player")
if cls ~= "MAGE" then return end
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local ITEM_ID = 8079	--魔法晶水
local STACK_SIZE = 20	--兜底：取不到物品最大堆叠时按 20 算
local WATER_BOTTLES = 20	--左键每次放入瓶数 = 1 组
local BUFF_BOTTLES = 120	--右键放入瓶数 = 6 组 × 20
local BUFF_SPELL_ID = 10157	--交易时给对方的 buff（奥术智慧）
local REQUIRE_SPELL_ID = 10140	--必须学会这个才启用「放水」按钮

local IsKnown = C_SpellBook and C_SpellBook.IsSpellKnown

local PickupBagItem = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
local SplitBagItem = (C_Container and C_Container.SplitContainerItem) or SplitContainerItem
local BagItemID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
local BagNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local BagItemInfo = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo

local button
local filling	--正在放入：等服务器把槽位状态同步回来
local pending = {}	--filling 期间又点的请求（暂存瓶数），这一轮放完后自动继续
local FillWater
local fillGeneration = 0

--交易栏槽位以服务器物品信息为准；控件 hasItem 会比 TRADE_UPDATE 更早变动或仍保留旧状态
local function HasFreeSlot(index)
	return GetTradePlayerItemInfo(index) == nil
end

local function FinishFillRound()
	if not filling then return end
	fillGeneration = fillGeneration + 1
	filling = nil
	local nextBottles = tremove(pending, 1)
	if nextBottles then FillWater(nextBottles) end
end

--魔法晶水每组瓶数 = 物品最大堆叠（无限服是 20，取不到时兜底 STACK_SIZE）
local cachedStackSize
local function MaxStackSize()
	if cachedStackSize then return cachedStackSize end
	local gii = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not gii then return STACK_SIZE end
	local maxStack = select(8, gii(ITEM_ID))	--第 8 个返回值 = itemStackCount
	if type(maxStack) == "number" and maxStack > 1 then
		cachedStackSize = maxStack
		return maxStack
	end
	return STACK_SIZE
end

--收集背包里的魔法晶水（跳过被锁定/暂时动不了的格子）
local function GatherStacks()
	local stacks = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, BagNumSlots(bag) or 0 do
			local info = BagItemInfo(bag, slot)
			local id = info and info.itemID
			if not id then id = BagItemID(bag, slot) end	--表里没有 itemID 时回退
			if id == ITEM_ID and info and not info.isLocked and (info.stackCount or 1) > 0 then
				tinsert(stacks, {bag = bag, slot = slot, count = info.stackCount or 1})
			end
		end
	end
	return stacks
end

FillWater = function(maxBottles)
	maxBottles = maxBottles or BUFF_BOTTLES
	if not TradeFrame or not TradeFrame:IsShown() then return end
	if filling then
		--连点：排队等这一轮放完再放，避免快速点击被直接丢掉（限个上限防狂点堆积）
		if #pending < 20 then tinsert(pending, maxBottles) end
		return
	end

	--按堆大小从大到小依次取水
	local stacks = GatherStacks()
	if #stacks == 0 then return end
	table.sort(stacks, function(a, b) return a.count > b.count end)

	filling = true
	fillGeneration = fillGeneration + 1
	local generation = fillGeneration
	--槽位服务器确认后立即结束本轮；超时兜底可防 TRADE_UPDATE 丢失时永久卡住
	C_Timer.After(0.4, function()
		if filling and fillGeneration == generation then FinishFillRound() end
	end)

	local placed = 0
	local stackSize = MaxStackSize()
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		if placed >= maxBottles or #stacks == 0 then break end
		if HasFreeSlot(i) then
			--不先在背包里合并：逐块拾起/拆出，直接 ClickTradeButton 让它并进这个交易槽
			local left = math.min(maxBottles - placed, stackSize)
			while left > 0 and #stacks > 0 do
				local s = tremove(stacks, 1)
				local take = math.min(s.count, left)
				if take >= s.count then
					PickupBagItem(s.bag, s.slot)
				else
					SplitBagItem(s.bag, s.slot, take)
				end
				if not CursorHasItem() then break end
				ClickTradeButton(i)
				if CursorHasItem() then ClearCursor() break end	--放不进去（已绑定/不可交易），还回背包并停止
				left = left - take
				placed = placed + take
				if s.count > take then
					--这堆还有剩：按剩余数量放回待用列表
					s.count = s.count - take
					tinsert(stacks, s)
					table.sort(stacks, function(a, b) return a.count > b.count end)
				end
			end
		end
	end

	--一个都没放进（没有空槽 / 物品不可交易失败）：立刻收尾，别白等 TRADE_UPDATE 或超时
	if placed == 0 then
		wipe(pending)
		FinishFillRound()
	end
end

local function EnsureButton()
	if button or not TradeFrame or InCombatLockdown() then return end
	if not IsKnown or not IsKnown(REQUIRE_SPELL_ID) then return end	--没学会 10140 就不建按钮
	--安全按钮：点一下就按宏施法，宏内容由 UpdateBuffMacro 按交易对象名字刷新
	button = CreateFrame("Button", "AddUITradeWaterButton", TradeFrame, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	button:SetSize(85, 22)	--与暴雪 TradeFrameTradeButton 同尺寸（85×22）
	--放在交易栏底部中间（交易栏宽 344，「交易」按钮占右侧 174~259，左侧空闲区中间约 x=87）
	button:SetPoint("BOTTOM", TradeFrame, "BOTTOM", -85, 5)
	button:SetText("放水")
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("左键：放 20 瓶水（一组）", 1, 1, 1)
		GameTooltip:AddLine("右键：放 120 瓶水 + buff", 1, 1, 1)
		local total = 0
		for _, s in ipairs(GatherStacks()) do total = total + s.count end
		GameTooltip:AddLine(("背包剩余：%d 瓶"):format(total), 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	--关键：安全按钮默认按 CVar ActionButtonUseKeyDown 决定在按下还是抬起时执行动作，
	--默认值下只注册 Up 会导致抬起时什么都不做（宏永远不执行），所以显式指定按抬起执行
	button:SetAttribute("useOnKeyDown", false)
	--只给右键挂宏（左键不设安全动作 = 只跑下面的放水逻辑）
	button:SetAttribute("*type2", "macro")
	--宏由安全按钮自己施放，这里只挂放水逻辑（HookScript 不会顶掉安全按钮的 OnClick）
	--左键 1 组，右键 6 组
	button:HookScript("OnClick", function(self, mouseButton)
		FillWater(mouseButton == "RightButton" and BUFF_BOTTLES or WATER_BOTTLES)
	end)
end

--把交易对象名字写进宏：/target 名字 → 施法
--（属性只能在战斗外改，交易本身也只能在战斗外开）
--无限服交易对象的名字是 UnitName("NPC") 返回的两段，中间用空格拼起来才是完整的 /target 名字
--技能优先用名字施法（/cast 技能名 会自动放已学的最高等级，避免 ID 对应等级没学导致放不出来）
local function SpellText()
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(BUFF_SPELL_ID)
	if not name then return tostring(BUFF_SPELL_ID) end
	if canaccessvalue and not canaccessvalue(name) then return tostring(BUFF_SPELL_ID) end	--12.x 可能返回秘密值
	if name == "" or (ns.MM and ns.MM(name)) then return tostring(BUFF_SPELL_ID) end
	return name
end

local lastMacro
local function UpdateBuffMacro()
	if not button or InCombatLockdown() then return end
	local name, part2 = UnitName("NPC")
	if not name then return end
	if canaccessvalue and not canaccessvalue(name) then return end	--12.x 可能返回秘密值
	if name == "" or (ns.MM and ns.MM(name)) then return end
	if part2 then
		if canaccessvalue and not canaccessvalue(part2) then return end
		if part2 ~= "" and not (ns.MM and ns.MM(part2)) then
			name = name .. " " .. part2
		end
	end
	local text = "/target " .. name .. "\n/cast " .. SpellText()
	if text == lastMacro then return end	--宏内容没变就不重复写安全按钮属性
	lastMacro = text
	button:SetAttribute("*macrotext2", text)
end

local function OnTradeUpdate()
	EnsureButton()
	UpdateBuffMacro()
end

--交易栏刷新才结束本轮；其它事件只建按钮/刷宏，不误触发放水轮次
local function OnTradeUpdateFill()
	OnTradeUpdate()
	FinishFillRound()
end

--交易窗口延迟加载：显示/信息刷新时建按钮并更新宏
ns.event("TRADE_SHOW", OnTradeUpdate)
ns.event("TRADE_UPDATE", OnTradeUpdateFill)
ns.event("PLAYER_REGEN_ENABLED", OnTradeUpdate)
ns.event("ADDON_LOADED", function(event, addonName)
	if addonName == "Blizzard_UIPanels_Game" then
		OnTradeUpdate()
	end
end)

--交易关闭：清掉排队点击与进行中标记，避免残留点击在下次交易被补放
ns.event("TRADE_CLOSED", function()
	wipe(pending)
	fillGeneration = fillGeneration + 1
	filling = nil
end)
