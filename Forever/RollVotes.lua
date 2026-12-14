-- 组队 ROLL 界面投票人数（仅无限服 1.60.1）
-- 在需求/贪婪/放弃按钮上显示已投人数，鼠标悬停显示具体名单
-- 数据源：C_LootHistory 的掉落记录（drop.rollInfos 里有每个玩家的投票类型与名字）
-- 思路参考 SanctuaryUI_GroupLoot（作者 SanctuaryUI）RollHistory.lua / GroupLoot.lua 的 CountVotes / VoterNames
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local KIND_TEXT = {
	[0] = PASS or "放弃",
	[1] = NEED or "需求",
	[2] = GREED or "贪婪",
}

-- 三个按钮：按钮 GetID() 就是 RollOnLoot 的 rollType
local BUTTONS = {
	{key = "NeedButton", kind = 1},
	{key = "GreedButton", kind = 2},
	{key = "PassButton", kind = 0},
}

-- 投票类型 → 按钮类别（Transmog / NoRoll 不计入）
local STATES = Enum and Enum.EncounterLootDropRollState or {}
local BUCKET = {
	[STATES.NeedMainSpec or 0] = 1,
	[STATES.NeedOffSpec or 1] = 1,
	[STATES.Greed or 3] = 2,
	[STATES.Pass or 5] = 0,
}

-- 聊天兜底用的关键词（拿不到 C_LootHistory 记录时才用）
local KEY_NEED = string.lower(NEED or "need")
local KEY_GREED = string.lower(GREED or "greed")
local KEY_PASS = string.lower(PASS or "pass")

local rolls = {} -- [rollID] = {id, name, link, started, frame, drop, voters}
local debugMode = false

-- 秘密值一律当作拿不到
local function Public(value)
	if issecretvalue and issecretvalue(value) then return nil end
	if issecrettable and issecrettable(value) then return nil end
	return value
end

local function ItemIDOf(link)
	return tonumber((link or ""):match("item:(%d+)"))
end

local function LootTime()
	local api = C_LootHistory
	return api and api.GetLootHistoryTime and Public(api.GetLootHistoryTime())
end

local function IsFinal(drop)
	if not drop then return false end
	if Public(drop.allPassed) == true or Public(drop.winner) then return true end
	local infos = Public(drop.rollInfos) or {}
	for _, info in ipairs(infos) do
		if Public(info.isWinner) == true then return true end
	end
	return false
end

-- 去掉跨服后缀，保证名字去重
local function BaseName(name)
	if not name or name == "" then return nil end
	return name:match("^([^%-]+)") or name
end

-- 职业色：playerClass 可能是 classFile（WARRIOR）也可能缺失
local function ClassColorOf(class)
	if type(class) ~= "string" then return nil end
	return RAID_CLASS_COLORS[class] or RAID_CLASS_COLORS[class:upper()]
end

-- 队伍名单（名字 → 职业），掉落记录里没有职业时用来补
local function Roster()
	local map = {}
	local function add(unit)
		local name, realm = UnitFullName(unit)
		name, realm = Public(name), Public(realm)
		if not name then return end
		local _, class = UnitClass(unit)
		class = Public(class)
		map[name] = class
		-- 名字是「主名字 副名字」时，主名字也登记一份，方便匹配
		local main = name:match("^(%S+)")
		if main and main ~= name and map[main] == nil then map[main] = class end
		if realm and realm ~= "" then map[name .. "-" .. realm] = class end
	end
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do add("raid" .. i) end
	else
		add("player")
		for i = 1, GetNumSubgroupMembers() do add("party" .. i) end
	end
	return map
end

-- 聊天消息在副本/战场等限制环境下是秘密值（CHAT_MSG_LOOT 的 text / playerName
-- 没有 NeverSecret 标记），对秘密值做任何字符串操作都会报错，必须先拦掉。
-- 这种情况聊天兜底彻底失效，只能靠 C_LootHistory。
local function SafeString(value)
	if issecretvalue and issecretvalue(value) then return nil end
	if type(value) ~= "string" then return nil end
	return value
end

-- 物品信息可能还没缓存好，每次都尝试补齐
local function EnsureRoll(rollID)
	local r = rolls[rollID]
	if not r then
		r = {voters = {}, started = LootTime() or GetTime()}
		rolls[rollID] = r
	end
	if not r.id and not r.name then
		local _, itemName = GetLootRollItemInfo(rollID)
		local link = GetLootRollItemLink(rollID)
		r.name = Public(itemName)
		r.link = Public(link)
		r.id = ItemIDOf(r.link) or nil
	end
	return r
end

-- 掉落缓存：实时靠 LOOT_HISTORY_UPDATE_DROP / UPDATE_ENCOUNTER 事件补充，
-- 进游戏时用 GetAllEncounterInfos 补一次历史（进行中的战斗不一定在历史列表里）
local dropCache = {} -- ["encounterID:lootListKey"] = {id = 物品ID, drop = drop}
local hydrated = false

local function StoreDrop(encounterID, lootListKey, rawDrop)
	local drop = Public(rawDrop)
	local id = drop and ItemIDOf(Public(drop.itemHyperlink))
	if not id or type(encounterID) ~= "number" or type(lootListKey) ~= "number" then return end
	dropCache[encounterID .. ":" .. lootListKey] = {id = id, drop = drop}
end

local function UpdateDrop(encounterID, lootListKey)
	local api = C_LootHistory
	encounterID, lootListKey = Public(encounterID), Public(lootListKey)
	if type(encounterID) ~= "number" or type(lootListKey) ~= "number" then return end
	StoreDrop(encounterID, lootListKey, api.GetSortedInfoForDrop(encounterID, lootListKey))
end

local function UpdateEncounter(encounterID)
	encounterID = Public(encounterID)
	if type(encounterID) ~= "number" then return end
	local drops = Public(C_LootHistory.GetSortedDropsForEncounter(encounterID))
	for _, drop in ipairs(drops or {}) do
		StoreDrop(encounterID, Public(drop.lootListKey), drop)
	end
end

local function Hydrate()
	if hydrated then return end
	hydrated = true
	local api = C_LootHistory
	if not (api and api.GetAllEncounterInfos) then return end
	for _, encounter in ipairs(Public(api.GetAllEncounterInfos()) or {}) do
		UpdateEncounter(Public(encounter.encounterID))
	end
end

-- 把缓存的掉落按物品 ID 分桶，再把每个 rollID 绑到最可能的那个 drop
local usedDrops = {}
local function BindDrops()
	Hydrate()

	local buckets = {} -- [物品ID] = {drop, ...}
	local valid = {}
	for _, entry in pairs(dropCache) do
		valid[entry.drop] = true
		local list = buckets[entry.id]
		if not list then
			list = {}
			buckets[entry.id] = list
		end
		table.insert(list, entry.drop)
	end

	-- 已被替换掉的旧 drop 要解绑
	usedDrops = {}
	for _, r in pairs(rolls) do
		if r.drop and not valid[r.drop] then r.drop = nil end
		if r.drop then usedDrops[r.drop] = true end
	end

	for _, r in pairs(rolls) do
		if not r.drop and r.id then
			local list = buckets[r.id]
			local best, bestScore
			for _, drop in ipairs(list or {}) do
				if not usedDrops[drop] then
					local started = Public(drop.startTime)
					local score
					if type(started) == "number" and type(r.started) == "number" then
						local diff = math.abs(r.started - started)
						if diff <= 30 then score = 30 - diff end
					elseif type(started) == "number" then
						score = 1
					end
					if score then
						if not IsFinal(drop) then score = score + 5 end
						if not bestScore or score > bestScore then
							best, bestScore = drop, score
						end
					end
				end
			end
			if best then
				r.drop = best
				usedDrops[best] = true
			end
		end
	end
end

-- 某个 roll 当前的票数与人名：优先用掉落记录，其次用聊天消息兜底
local function VoteData(r)
	local count = {[0] = 0, [1] = 0, [2] = 0}
	local names = {[0] = {}, [1] = {}, [2] = {}}
	local drop = r.drop
	local infos = drop and Public(drop.rollInfos)
	if type(infos) == "table" and #infos > 0 then
		for _, info in ipairs(infos) do
			local kind = BUCKET[Public(info.state)]
			local name = Public(info.playerName)
			if kind and count[kind] and type(name) == "string" then
				count[kind] = count[kind] + 1
				local class = Public(info.playerClass) or Public(info.classFilename)
				table.insert(names[kind], {name = name, class = class})
			end
		end
	else
		-- 兜底：聊天消息累计（没有职业信息，显示时用队伍名单补）
		for name, kind in pairs(r.voters) do
			if count[kind] then
				count[kind] = count[kind] + 1
				table.insert(names[kind], {name = name})
			end
		end
	end
	return count, names
end

local function RollIDOfButton(button)
	local container = button:GetParent()
	local frame = container and container:GetParent()
	return frame and frame.rollID
end

-- 构建某个按钮的投票名单提示（鼠标不动时也会被 Refresh 重新调用）
local function ShowVoters(button, kind)
	local rollID = RollIDOfButton(button)
	local r = rollID and rolls[rollID]
	local list = r and r.names and r.names[kind]
	if not list or #list == 0 then return end
	-- 用「需求 (2)」直接替换掉暴雪原来的标题，避免重复两行
	GameTooltip:ClearLines()
	GameTooltip:AddLine(format("%s (%d)", KIND_TEXT[kind], #list), 1, 0.82, 0)
	if not button:IsEnabled() and button.reason then
		GameTooltip:AddLine(button.reason, 1, 0.1, 0.1, true)
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	local roster = Roster()
	for _, entry in ipairs(list) do
		local color = ClassColorOf(entry.class) or ClassColorOf(roster[entry.name]) or ClassColorOf(roster[BaseName(entry.name)])
		if not color then
			local main = entry.name:match("^(%S+)")
			color = main and ClassColorOf(roster[main])
		end
		if color then
			GameTooltip:AddLine(entry.name, color.r, color.g, color.b)
		else
			GameTooltip:AddLine(entry.name, 0.87, 0.85, 0.80)
		end
	end
	GameTooltip:Show()
end

-- 按钮右上角的人数角标（挂在容器上，不受按钮变灰影响）
local function BadgeFor(button)
	local badge = button.rollVoteBadge
	if not badge then
		badge = CreateFrame("Frame", nil, button:GetParent())
		badge:SetSize(20, 16)
		badge:SetPoint("TOPRIGHT", button, "TOPRIGHT", 4, 4)
		badge:SetFrameLevel(button:GetFrameLevel() + 2)
		badge:EnableMouse(false)
		local text = badge:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		text:SetPoint("CENTER")
		text:SetTextColor(1, 0.9, 0.65)
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
		local font, _, flags = text:GetFont()
		text:SetFont(font, 15, flags and (flags .. ",OUTLINE") or "OUTLINE")
		badge.text = text
		button.rollVoteBadge = badge
	end
	return badge
end

local function Refresh(r)
	local container = r.frame and r.frame.LootButtonContainer
	if not container then return end
	local count, names = VoteData(r)
	r.names = names
	for _, e in ipairs(BUTTONS) do
		local button = container[e.key]
		if button then
			local badge = BadgeFor(button)
			if count[e.kind] > 0 then
				badge.text:SetFormattedText("%d", count[e.kind])
				badge:Show()
			else
				badge:Hide()
			end
			-- 鼠标正停在这个按钮上：实时重建名单，不用移开再移回来
			if GameTooltip:IsOwned(button) then
				ShowVoters(button, e.kind)
			end
		end
	end
end

local function RefreshAll()
	BindDrops()
	for _, r in pairs(rolls) do
		if r.frame then Refresh(r) end
	end
end

local function HookButton(button, kind)
	if button.rollVoteHooked then return end
	button.rollVoteHooked = true
	button:HookScript("OnEnter", function(self)
		ShowVoters(self, kind)
	end)
	-- 自己点按钮时立即记一笔兜底数据，并刷新
	button:HookScript("OnClick", function(self)
		local rollID = RollIDOfButton(self)
		local r = rollID and rolls[rollID]
		if not r then return end
		local me = BaseName(UnitName("player"))
		if me then
			r.voters[me] = self:GetID()
			Refresh(r)
		end
	end)
end

local function AttachFrame(frame)
	local rollID = frame and frame.rollID
	local container = frame and frame.LootButtonContainer
	if not rollID or not container then return end
	local r = EnsureRoll(rollID)
	r.frame = frame
	for _, e in ipairs(BUTTONS) do
		local button = container[e.key]
		if button then
			BadgeFor(button)
			HookButton(button, e.kind)
		end
	end
	Refresh(r)
end

local function ClearRoll(rollID)
	local r = rolls[rollID]
	if not r then return end
	rolls[rollID] = nil
	local container = r.frame and r.frame.LootButtonContainer
	if container then
		for _, e in ipairs(BUTTONS) do
			local badge = container[e.key] and container[e.key].rollVoteBadge
			if badge then badge:Hide() end
		end
	end
end

local function KindOf(text)
	if text:find(KEY_GREED, 1, true) then return 2 end
	if text:find(KEY_NEED, 1, true) then return 1 end
	if text:find(KEY_PASS, 1, true) then return 0 end
end

-- 聊天兜底：只在没有掉落记录时才有意义
local function ParseMessage(rawMsg, rawSender)
	local msg = SafeString(rawMsg)
	if not msg then return end
	if debugMode then print("|cff00ffffROLL消息|r", msg) end
	if next(rolls) == nil then return end
	local kind = KindOf(msg:lower())
	if not kind then return end
	-- 无限服的角色名是「主名字 副名字」（中间有空格），不能用 %s 截断
	local name = BaseName(msg:match("|Hplayer:([^:|]+)")) or BaseName(SafeString(rawSender))
	if not name then return end
	local itemID = tonumber(msg:match("item:(%d+)"))
	local itemName = msg:match("%[(.-)%]")
	local rollID
	for id in pairs(rolls) do
		local r = EnsureRoll(id)
		if (itemID and r.id == itemID) or (itemName and r.name == itemName) then
			rollID = id
			break
		end
	end
	local r = rollID and rolls[rollID]
	if not r then return end
	if r.drop then return end -- 官方数据已经有了，不用聊天猜
	r.voters[name] = kind
	Refresh(r)
end

ns.event("CHAT_MSG_LOOT", function(_, msg, sender) ParseMessage(msg, sender) end)
ns.event("CHAT_MSG_SYSTEM", function(_, msg) ParseMessage(msg, nil) end)

local queued
local function Queue()
	if queued then return end
	queued = true
	C_Timer.After(0, function()
		queued = nil
		RefreshAll()
	end)
end

ns.event("LOOT_HISTORY_UPDATE_DROP", function(_, encounterID, lootListKey)
	UpdateDrop(encounterID, lootListKey)
	Queue()
end)

ns.event("LOOT_HISTORY_UPDATE_ENCOUNTER", function(_, encounterID)
	UpdateEncounter(encounterID)
	Queue()
end)

ns.event("LOOT_HISTORY_CLEAR_HISTORY", function()
	dropCache, hydrated, usedDrops = {}, false, {}
	for _, r in pairs(rolls) do r.drop = nil end
	Queue()
end)

-- 换地图/进副本后历史数据可能重新下发，允许再补一次
-- （AddUI-API 的 ns.event 把 PLAYER_ENTERING_WORLD 当一次性事件，这里用换区域事件）
ns.event("ZONE_CHANGED_NEW_AREA", function()
	hydrated = false
end)

ns.event("START_LOOT_ROLL", function(_, rollID)
	if not AddUIDB.rollVotes then return end
	EnsureRoll(rollID)
	C_Timer.After(0, function()
		local r = rolls[rollID]
		if not r then return end
		if not r.frame then
			for i = 1, 4 do
				local frame = _G["GroupLootFrame" .. i]
				if frame and frame.rollID == rollID then
					AttachFrame(frame)
					break
				end
			end
		end
		Queue()
	end)
end)

ns.event("CANCEL_LOOT_ROLL", function(_, rollID)
	ClearRoll(rollID)
end)

ns.event("CANCEL_ALL_LOOT_ROLLS", function()
	for rollID in pairs(rolls) do ClearRoll(rollID) end
end)

-- 框体显示的第一时间挂 UI
if type(GroupLootFrame_OnShow) == "function" then
	ns.hook("GroupLootFrame_OnShow", function(frame)
		if not AddUIDB.rollVotes then return end
		AttachFrame(frame)
		Queue()
	end)
end

-- 调试：/run AddUI_RollVoteDebug()
function ns.RollVoteDebug()
	debugMode = not debugMode
	print("ROLL 投票调试:", debugMode and "开启（聊天框打印 ROLL 消息原文）" or "关闭")
	BindDrops()
	for rollID, r in pairs(rolls) do
		print(format("rollID=%s 物品=%s(%s) drop=%s 票数=%s", rollID, tostring(r.name), tostring(r.id), tostring(r.drop ~= nil),
			tostring(VoteData(r))))
	end
end
_G.AddUI_RollVoteDebug = ns.RollVoteDebug
