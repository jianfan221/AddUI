-- 上坐骑自动换速度装（仅无限服 1.60.1）
-- 管理栏位：14 饰品（胡萝卜）、13 饰品（沙漠玫瑰）、10 手套（冬泉谷 284266 / 附魔 #930）、8 鞋子（附魔 #464）
-- 换速度装前把该栏位原装备存进变量；下坐骑时变量有值就直接换回，
-- 没有值才扫背包挑同部位最高装等装备换上，并把挑中的存进变量
-- 骑乘中目标变为敌对时也换回正常装备
-- 战斗/施法时挂起：脱战、施法结束事件再执行；其余时候直接执行
-- 思路参考 AutoCarrotForever（kebabstorm / AdamTogether）Engine.lua 的 Busy 守卫
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

-- 沙漠区域（中英双写，按区域名匹配；来源参考 AutoCarrotForever 的 desert 区域组，可自行增删）
local DESERT_ZONES = {
	"塔纳利斯", "Tanaris",
	"希利苏斯", "Silithus",
	"凄凉之地", "Desolace",
	"西部荒野", "Westfall",
	"祖尔法拉克", "Zul'Farrak",
	"千针石林", "Thousand Needles",
	"贫瘠之地", "The Barrens",
	"杜隆塔尔", "Durotar",
	"奥格瑞玛", "Orgrimmar",
	"荒芜之地", "Badlands",
	"诅咒之地", "Blasted Lands",
}

-- 冬泉谷（中英双写，冬泉谷手套 284266 只在冬泉谷有坐骑速度）
local WINTERSPRING_ZONES = {
	"冬泉谷", "Winterspring",
}

-- 管理的栏位
--   speed：速度装候选，从上往下取第一个「当前区域命中且背包里有或正戴着」的
--          item = 物品 ID；enchant = 附魔 ID（经典附魔在 link 第 2 段）
--   restoreLocs：下坐骑时从背包挑普通装备的部位
local SLOTS = {
	{
		slot = 14,
		speed = {{item = 11122}}, -- 棍子上的胡萝卜：不限区域，固定 14 号
		restoreLocs = {INVTYPE_TRINKET = true},
	},
	{
		slot = 13,
		speed = {{item = 274648, zones = DESERT_ZONES}}, -- The Desert Rose：沙漠区域坐骑速度，固定 13 号
		restoreLocs = {INVTYPE_TRINKET = true},
	},
	{
		slot = 10,
		speed = {
			{item = 284266, zones = WINTERSPRING_ZONES}, -- Wintersaber Hide Lined Gloves：冬泉谷坐骑速度
			{enchant = 930},                             -- Riding Skill：坐骑速度 +2%
		},
		restoreLocs = {INVTYPE_HAND = true},
	},
	{
		slot = 8,
		speed = {{enchant = 464}}, -- Mithril Spurs：坐骑速度
		restoreLocs = {INVTYPE_FEET = true},
	},
}

local EquipByName = (C_Item and C_Item.EquipItemByName) or EquipItemByName
local PickupBagItem = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem

local state = {}            -- [slot] = {saved = 原装备link, active = 当前该戴的速度装}
local CFG_BY_SLOT = {}      -- [slot] = cfg
for _, cfg in ipairs(SLOTS) do
	state[cfg.slot] = {}
	CFG_BY_SLOT[cfg.slot] = cfg
end

-- link -> {id, enchant, link}
local function ParseLink(link)
	if not link then return nil end
	local itemID, enchantID = link:match("item:(%d+):(%-?%d*)")
	itemID = tonumber(itemID)
	if not itemID then return nil end
	return {id = itemID, enchant = tonumber(enchantID) or 0, link = link}
end

local function CurrentItem(slot)
	return ParseLink(GetInventoryItemLink("player", slot))
end

-- 背包缓存：只在背包/装备变化时失效，避免每 0.5 秒全量扫描
local bagCache
local function InvalidateBags() bagCache = nil end

local function GetBags()
	if bagCache then return bagCache end
	local list = {}
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
			local isTable = type(info) == "table"
			local item = ParseLink((isTable and info.hyperlink) or C_Container.GetContainerItemLink(bag, slot))
			if item then
				item.bag, item.slot = bag, slot
				item.bound = isTable and info.isBound
				item.locked = isTable and info.isLocked
				list[#list + 1] = item
			end
		end
	end
	bagCache = list
	return list
end

local function NormalizeZone(name)
	if not name then return nil end
	return (name:lower():gsub("^the%s+", ""))
end

-- 当前是否在列表里的区域（含子区域与副本名）
local function InZones(zones)
	local names = {GetZoneText(), GetSubZoneText(), GetRealZoneText()}
	for _, name in ipairs(names) do
		local current = NormalizeZone(name)
		if current then
			for _, zone in ipairs(zones) do
				if current == NormalizeZone(zone) then return true end
			end
		end
	end
	return false
end

local function MatchesEntry(item, entry)
	if not item or not entry then return false end
	if entry.item then return item.id == entry.item end
	if entry.enchant then return entry.enchant ~= 0 and item.enchant == entry.enchant end
	return false
end

local function EntryFor(cfg, item)
	for _, entry in ipairs(cfg.speed) do
		if MatchesEntry(item, entry) then return entry end
	end
end

-- 副本掉落的装备在一段时间内可以交易给队友，tooltip 会多出一行
-- “你可以在接下来的…将这个物品交易给同样拥有资格拾取它的其他玩家”，
-- 这一行的类型固定是 TradeTimeRemaining，与语言无关。
-- 这类物品虽然 isBound 已是 true，但玩家很可能还要交易出去，插件一律不碰。
local TRADE_TIME_LINE = (Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.TradeTimeRemaining) or 36

local function InTradeWindow(item)
	if not item.bag or not C_TooltipInfo or not C_TooltipInfo.GetBagItem then return false end
	local ok, data = pcall(C_TooltipInfo.GetBagItem, item.bag, item.slot)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false end
	for _, line in ipairs(data.lines) do
		if line.type == TRADE_TIME_LINE then return true end
	end
	return false
end

-- 只自动穿【已经绑定、且不在可交易窗口内】的装备：
-- 未绑定的装绑/使用绑定一律跳过，避免弹“是否确认绑定”并替玩家绑上；
-- 刚拾取、还能交易给队友的副本掉落也跳过，免得把你准备交易的东西穿上。
local function CanAutoEquip(item)
	if item.bound ~= true then return false end
	if InTradeWindow(item) then return false end
	return true
end

-- 是否真的能穿（职业/护甲类型/等级）；未缓存返回 nil 时宁可不穿，等缓存好再来
-- 之前用「~= false」放过 nil，结果会拿无法使用的装备去穿，刷“你不会使用这种物品”
local function UsableItem(item)
	if C_Item.IsEquippableItem(item.id) ~= true then
		if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item.id) end
		return false
	end
	local minLevel = select(5, C_Item.GetItemInfo(item.id))
	return minLevel == nil or minLevel <= UnitLevel("player")
end

local function FindBagSpeed(cfg, entry)
	for _, item in ipairs(GetBags()) do
		if not item.locked and MatchesEntry(item, entry)
			and CanAutoEquip(item) and UsableItem(item) then
			return item
		end
	end
end

-- 背包里该部位等级最高的普通装备（排除速度装、已戴的、锁定的、未绑定的装绑）
local function FindBagRestore(cfg)
	local equipped = {}
	for s = 1, 19 do equipped[s] = GetInventoryItemID("player", s) end
	local best, bestILvl
	for _, item in ipairs(GetBags()) do
		if not item.locked and not EntryFor(cfg, item)
			and cfg.restoreLocs[select(4, C_Item.GetItemInfoInstant(item.id))]
			and CanAutoEquip(item) and UsableItem(item)
			and item.id ~= equipped[cfg.slot] and item.id ~= equipped[13] and item.id ~= equipped[14] then
			local _, _, _, ilvl = C_Item.GetItemInfo(item.id)
			ilvl = ilvl or 0
			if not best or ilvl > bestILvl then
				best, bestILvl = item, ilvl
			end
		end
	end
	return best
end

local function HasItem(cfg, entry)
	if MatchesEntry(CurrentItem(cfg.slot), entry) then return true end
	return FindBagSpeed(cfg, entry) ~= nil
end

-- 该栏位现在该戴哪件速度装：命中区域且有的优先；没有（区域不符/物品没有）返回 nil
local function DesiredEntry(cfg)
	for _, entry in ipairs(cfg.speed) do
		if (not entry.zones or InZones(entry.zones)) and HasItem(cfg, entry) then
			return entry
		end
	end
	return nil
end

-- 换上一件背包物品：有背包坐标时走光标路径（能精确指定目标栏位），否则按 link 换
local function EquipBagItem(item, slot)
	if item.bag and PickupBagItem and EquipCursorItem then
		pcall(ClearCursor)
		if pcall(PickupBagItem, item.bag, item.slot) and CursorHasItem() then
			local kind, cursorID = GetCursorInfo()
			-- 背包坐标可能已过期：拿到的不是目标物品就放下，避免把别的东西塞进装备栏
			if kind == "item" and cursorID == item.id then
				local ok = pcall(EquipCursorItem, slot)
				if CursorHasItem() then pcall(ClearCursor) end
				if ok and not CursorHasItem() then return true end
			else
				pcall(ClearCursor)
			end
		end
	end
	if item.link then
		-- EquipItemByName 失败时返回 false 而不抛错，不能只看 pcall 是否成功
		local ok, equipped = pcall(EquipByName, item.link, slot)
		if ok and equipped ~= false then return true end
	end
	return false
end

local Evaluate -- 前置声明

-- 从正常装备换成速度装时，记录该栏位原来的装备（link）
local function SaveOriginal(st, current)
	if st.saved ~= nil then return end
	st.saved = current and current.link or false
end

-- 要换回的那件：有记录直接用记录；没有记录就扫背包挑同部位最高装等，并把结果记下
local function TakeOriginal(cfg, st)
	if st.saved then return {link = st.saved} end
	local item = FindBagRestore(cfg)
	if item then st.saved = item.link end
	return item
end

local function EvaluateSlot(cfg)
	local st = state[cfg.slot]
	local current = CurrentItem(cfg.slot)
	-- 飞行点（taxi）途中 IsMounted 仍为 true，但已不需要速度装，按未骑乘处理
	local mounted = IsMounted() and AddUIDB.mountTrinket and not UnitOnTaxi("player")
	-- 在坐骑上且目标是敌对：也换回正常装备
	local hostile = mounted and UnitExists("target") and UnitCanAttack("player", "target")
	local want = (mounted and not hostile) and DesiredEntry(cfg) or nil

	if want == st.active then
		-- 状态没变：只有“上次换装没落地”时才继续重试，否则什么都不做
		if not st.needRetry then return end
		local ok
		if want then
			ok = MatchesEntry(current, want)
		else
			ok = not (current and EntryFor(cfg, current))
		end
		if ok then
			st.needRetry = nil -- 核对通过：槽位已经是目标装备
			return
		end
		-- 槽位不对：继续往下重新发起换装
	else
		st.active = want
		st.needRetry = nil
	end

	if want then
		if MatchesEntry(current, want) then
			st.needRetry = nil
			return
		end
		local item = FindBagSpeed(cfg, want)
		if not item then return end
		SaveOriginal(st, current) -- 换之前先记录原装备
		EquipBagItem(item, cfg.slot)
		st.needRetry = true -- 发起了换装：等装备变化事件核对，没落地就在下次事件重试
		InvalidateBags()
	else
		-- 不需要速度装：当前不是速度装就什么都不做
		if not (current and EntryFor(cfg, current)) then
			st.needRetry = nil
			return
		end
		local item = TakeOriginal(cfg, st) -- 有记录用记录，没记录扫背包挑最高装等并记录
		if not item then return end
		EquipBagItem(item, cfg.slot)
		st.needRetry = true
		InvalidateBags()
	end
end

function Evaluate()
	if not AddUIDB then return end
	-- 战斗/施法/死亡/光标占用：先不动，等下一次事件（脱战、施法结束等）再来
	if InCombatLockdown() or UnitAffectingCombat("player")
		or UnitIsDeadOrGhost("player") or GetCursorInfo()
		or UnitCastingInfo("player") or UnitChannelInfo("player") then
		return
	end
	InvalidateBags() -- 背包可能变过，评估前刷新缓存
	for _, cfg in ipairs(SLOTS) do
		EvaluateSlot(cfg)
	end
end
ns.UpdateMountTrinket = Evaluate

local function OnEvent() Evaluate() end

-- 所有能触发的时机都会重新核对：状态变了就换；上次没换成也会重试
ns.event("PLAYER_MOUNT_DISPLAY_CHANGED", OnEvent) -- 上/下坐骑
ns.event("PLAYER_TARGET_CHANGED", function() -- 切目标只在坐骑上处理
	if IsMounted() then Evaluate() end
end)
ns.event("ZONE_CHANGED", OnEvent) -- 区域限定速度装
ns.event("ZONE_CHANGED_NEW_AREA", OnEvent)
ns.event("ZONE_CHANGED_INDOORS", OnEvent)
ns.event("PLAYER_REGEN_ENABLED", OnEvent) -- 脱战：补做战斗中被拦的换装
ns.event("PLAYER_CONTROL_LOST", OnEvent) -- 上飞行点
ns.event("PLAYER_CONTROL_GAINED", OnEvent) -- 下飞行点
ns.event("UNIT_SPELLCAST_STOP", OnEvent) -- 施法结束（含施法下坐骑那次）
ns.event("UNIT_SPELLCAST_SUCCEEDED", OnEvent)
ns.event("UNIT_SPELLCAST_INTERRUPTED", OnEvent)
ns.event("UNIT_SPELLCAST_FAILED", OnEvent)
ns.event("UNIT_SPELLCAST_CHANNEL_STOP", OnEvent)
ns.event("PLAYER_ALIVE", OnEvent)
ns.event("PLAYER_UNGHOST", OnEvent)
ns.event("ITEM_LOCK_CHANGED", OnEvent) -- 物品解锁后重试

-- 装备变化：更新“原装备”记录；若正在等换装确认，顺便核对一次
ns.event("PLAYER_EQUIPMENT_CHANGED", function(_, slot)
	local cfg = CFG_BY_SLOT[slot]
	if not cfg then return end
	local current = CurrentItem(slot)
	if not (current and EntryFor(cfg, current)) then
		state[slot].saved = current and current.link or false -- 玩家手动换了普通装备：记录下来
	end
	if state[slot].needRetry then Evaluate() end
end)
