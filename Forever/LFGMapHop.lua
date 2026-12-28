local _, ns = ...

-- 无限服（Camelot）寻求组队：标题栏右上角「求位面」按钮 —— 本地图求切位面（只做求切方）
-- 走「互助切位面(HuZhuLayer)」的图频求切协议：注册同一插件消息前缀 HZL，把 Q 发到「互助位面+地图名+规则类型」自建频道。
-- 装了那个插件的同图玩家收到 Q 会自动组你；进队后发 D 让其他候选人停手，3 秒后自动退队。没有冷却。
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local ADDON_PREFIX = "HZL"       -- 对方的插件消息前缀
local PROTO_VERSION = "1.1.533"  -- Q 第 2 段版本号（对方只记账，不拦）
local CHANNEL_PREFIX = "互助位面"
local LEAVE_AFTER = 3            -- 进队后自动退队延迟（秒）
local WAIT_NONE = 60             -- 没人组最长等待（秒）
local JOIN_POLL = 0.15           -- 加入频道后隔多久查一次频道列表（秒）
local JOIN_WAIT = 5              -- 一个频道名最多等多久进好（秒）

-- 地图号 → 频道用地名（与互助切位面的 MAP_CHANNEL_ZONES 保持一致，频道名才对得上）
local ZONE_NAMES = {
	[1411] = "杜隆塔尔", [1412] = "莫高雷", [1413] = "贫瘠之地",
	[1416] = "奥特兰克山脉", [1417] = "阿拉希高地", [1418] = "荒芜之地",
	[1419] = "诅咒之地", [1420] = "提瑞斯法林地", [1421] = "银松森林",
	[1422] = "西瘟疫之地", [1423] = "东瘟疫之地", [1424] = "希尔斯布莱德丘陵",
	[1425] = "辛特兰", [1426] = "丹莫罗", [1427] = "灼热峡谷",
	[1428] = "燃烧平原", [1429] = "艾尔文森林", [1430] = "逆风小径",
	[1431] = "暮色森林", [1432] = "洛克莫丹", [1433] = "赤脊山",
	[1434] = "荆棘谷", [1435] = "悲伤沼泽", [1436] = "西部荒野",
	[1437] = "湿地", [1438] = "泰达希尔", [1439] = "黑海岸",
	[1440] = "灰谷", [1441] = "千针石林", [1442] = "石爪山脉",
	[1443] = "凄凉之地", [1444] = "菲拉斯", [1445] = "尘泥沼泽",
	[1446] = "塔纳利斯", [1447] = "艾萨拉", [1448] = "费伍德森林",
	[1449] = "安戈洛环形山", [1450] = "月光林地", [1451] = "希利苏斯",
	[1452] = "冬泉谷", [1453] = "暴风城", [1454] = "奥格瑞玛",
	[1455] = "铁炉堡", [1456] = "雷霆崖", [1457] = "达纳苏斯",
	[1458] = "幽暗城",
	-- 无限服新增地图（与互助切位面插件 TradePack.lua 的 TRADE_PACK_MAP 一致）
	[2482] = "海加尔山", [2521] = "泽风岛", [2548] = "河林",
	[2652] = "辛德拉",
}
local CAPITAL_MAP_IDS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }

-- 提示同时走聊天框和屏幕中间黄字（UIErrorsFrame）
local function Print(msg)
	print("|cff69ccf0AddUI|r " .. msg)
	pcall(function()
		UIErrorsFrame:AddExternalWarningMessage(msg)
	end)
end

local function strHash(s)
	local h = 5381
	s = tostring(s or "")
	for i = 1, #s do
		h = (h * 33 + s:byte(i)) % 2147483647
	end
	return h
end

-- 普通可读字符串（受限时的秘密值不能拿来 substr/比较）
local function Readable(v)
	if type(v) ~= "string" or v == "" then return false end
	local secret = false
	pcall(function()
		if issecretvalue and issecretvalue(v) then secret = true end
	end)
	return not secret
end

-- 频道列表里的名字可能带「5. 」序号前缀
local function BareName(name)
	if type(name) ~= "string" or name == "" then return nil end
	return (name:gsub("^%d+%.%s*", ""))
end

local function MyFullName()
	local out
	pcall(function()
		local real = GetRealmName and GetRealmName() or nil
		local function join(a, b)
			if not Readable(a) then return nil end
			if a:find(" ", 1, true) then return a end
			if not Readable(b) or b == real then return nil end
			return a .. " " .. b
		end
		if UnitFullName then out = join(UnitFullName("player")) end
		if not out and UnitName then out = join(UnitName("player")) end
		if not out and GetUnitName then
			local g = GetUnitName("player", false)
			if Readable(g) and g:find(" ", 1, true) then out = g end
		end
	end)
	return out or ""
end

-- 规则类型标签（PVE/PVP/RP/...），结果要与对方的 HopRulesetTag 一致
local function RulesetTag()
	local hc, pvp, rp
	pcall(function()
		if not (C_GameRules and C_GameRules.IsGameRuleActive and Enum and Enum.GameRule) then return end
		local ev = Enum.GameRule
		local function on(rule)
			if rule == nil then return nil end
			local ok, v = pcall(C_GameRules.IsGameRuleActive, rule)
			if not ok then return nil end
			if v == true then return true end
			if v == false then return false end
			return nil
		end
		hc = on(ev.HardcoreRuleset)
		pvp = on(ev.PvPRuleset)
		rp = on(ev.RPRuleset)
	end)
	if hc == nil or pvp == nil or rp == nil then return "" end
	if hc then
		if pvp and rp then return "HCRPPVP" end
		if pvp then return "HCPVP" end
		if rp then return "HCRP" end
		return "HC"
	end
	if pvp and rp then return "RPPVP" end
	if pvp then return "PVP" end
	if rp then return "RP" end
	return "PVE"
end

-- 户外大地图（Zone 级）的规范化地图号；帮手拿 Q 第 4 段和它自己的这个比「是不是同一张图」
local function CanonMapId(mapId)
	mapId = tonumber(mapId) or 0
	if mapId <= 0 then return 0 end
	if CAPITAL_MAP_IDS[mapId] then return mapId end
	local zone = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
	local continent = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2
	local cur = mapId
	for _ = 1, 8 do
		local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(cur)
		if not info then break end
		local mt = tonumber(info.mapType)
		if mt == zone then return cur end
		if mt and mt <= continent then break end
		local parent = tonumber(info.parentMapID) or 0
		if parent <= 0 then
			if mt and mt > continent then return cur end
			break
		end
		cur = parent
	end
	return 0
end

local function ChannelNameFor(canon, rulesetTag)
	local zname = ZONE_NAMES[canon]
	if not zname then
		-- 表外地图：先看地图信息里的名字，再退回当前区域文字
		pcall(function()
			local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(canon)
			if info and Readable(info.name) then
				zname = info.name
			end
		end)
	end
	if not zname then
		local text
		pcall(function()
			text = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText())
		end)
		if Readable(text) then
			zname = text
		end
	end
	if zname and zname ~= "" then
		zname = zname:gsub("[%s%-　]", "")
	end
	if not zname or zname == "" then return nil end
	return CHANNEL_PREFIX .. zname .. (rulesetTag or "")
end

local function CurChannelName()
	local mapId = C_Map and C_Map.GetBestMapForUnit and tonumber(C_Map.GetBestMapForUnit("player")) or 0
	local canon = CanonMapId(mapId)
	if canon <= 0 then return nil end
	return ChannelNameFor(canon, RulesetTag())
end

local function FindChannelId(want)
	if not want then return 0 end
	local found = 0
	pcall(function()
		local list = { GetChannelList() }
		local i = 1
		while i <= #list do
			local id, name, third = list[i], list[i + 1], list[i + 2]
			if type(id) == "number" and type(name) == "string" then
				-- 第三段如果是布尔值，true = 灰频道（不能发）；灰的不算可用
				if BareName(name) == want and third ~= true then
					found = id
					break
				end
				-- 每个频道 2 段（id,名）或 3 段（id,名,其它），第三段是数字说明已是下一个频道的 id
				if type(third) == "number" then
					i = i + 2
				else
					i = i + 3
				end
			else
				i = i + 1
			end
		end
	end)
	return found
end

-- 同图频道族：主名本身，或主名后接数字的备用名（主频道变灰时换 主名1、主名2…）
local function IsSameMapFamily(name, base)
	if not name or not base then return false end
	if name == base then return true end
	if name:sub(1, #base) ~= base then return false end
	local digits = name:sub(#base + 1)
	return #digits > 0 and digits:match("^%d+$") ~= nil
end

-- 找本图的互助频道：亮的（可用；主名优先，其次同图备用名，比如主名灰了在用的 互助位面河林PVP3）
-- 以及灰的（GetChannelList 的 disabled=true；游戏在聊天设置里把它勾灰）
-- 返回 可用id, 可用名, 灰id, 灰名
local function FindUsableChannel(cname)
	if not cname then return 0, nil, 0, nil end
	local exactId, famId, famName = 0, 0, nil
	local greyId, greyName = 0, nil
	pcall(function()
		local list = { GetChannelList() }
		local i = 1
		while i <= #list do
			local id, name, third = list[i], list[i + 1], list[i + 2]
			if type(id) == "number" and type(name) == "string" then
				local b = BareName(name)
				if b and (b == cname or IsSameMapFamily(b, cname)) then
					if third ~= true then
						if b == cname then
							exactId = id
						elseif famId == 0 then
							famId, famName = id, b
						end
					elseif greyId == 0 or b == cname then
						greyId, greyName = id, b
					end
				end
				if type(third) == "number" then
					i = i + 2
				else
					i = i + 3
				end
			else
				i = i + 1
			end
		end
	end)
	if exactId > 0 then return exactId, cname, greyId, greyName end
	return famId, famName, greyId, greyName
end

local uncheckedChannels = {}
local function UncheckChannel(name)
	if uncheckedChannels[name] then return end
	uncheckedChannels[name] = true
	C_Timer.After(0.5, function()
		local cf = _G.ChatFrame1 or DEFAULT_CHAT_FRAME
		pcall(function()
			if cf and cf.SetChannelEnabled then
				cf:SetChannelEnabled(name, false)
			elseif cf and cf.RemoveChannel then
				cf:RemoveChannel(name)
			elseif ChatFrame_RemoveChannel and cf then
				ChatFrame_RemoveChannel(cf, name)
			end
		end)
	end)
end

local joinedByUs = {}
-- 返回 成功, 游戏实际用的频道名（可能和传入名不同）
local function JoinChannel(name)
	local frameId = 1
	local cf = _G.ChatFrame1 or DEFAULT_CHAT_FRAME
	if cf and cf.GetID then frameId = cf:GetID() or 1 end
	local ok = false
	local kind, returned
	pcall(function()
		if JoinPermanentChannel then
			kind, returned = JoinPermanentChannel(name, nil, frameId)
			ok = true
		elseif JoinChannelByName then
			kind, returned = JoinChannelByName(name, nil, frameId)
			ok = true
		end
	end)
	-- 互助切位面插件里记的经验：JoinPermanentChannel 第一个返回值是 0 = 频道名被拒、不会进列表
	if ok and kind == 0 then
		ok = false
	end
	if ok then
		joinedByUs[name] = true
		UncheckChannel(name)
	end
	return ok, (Readable(returned) and returned) or nil
end

-- 退频道：优先走 C_ChatInfo.LeaveChannelByName（无限服里它不受保护，定时器里也能调）
local function LeaveChannelByNameSafe(name)
	local done = false
	pcall(function()
		if C_ChatInfo and C_ChatInfo.LeaveChannelByName then
			C_ChatInfo.LeaveChannelByName(name)
			done = true
		end
	end)
	if not done then
		pcall(function()
			if LeaveChannelByName then
				LeaveChannelByName(name)
			end
		end)
	end
end

-- 灰频道清理：/chatlist 同款 ListChannelByName（无限服里对坏频道问一次列表，提示无效后它就从列表消失）
-- 定时器里调可能被拦，挂 StaticPopup_Show 看是否弹了 ADDON_ACTION_BLOCKED；被拦后只走点击里清
local listBlocked = false
local listCallUntil = 0
local greyListAt = {}
local GREY_LIST_GAP = 15

local function ListChannelByNameSafe(name)
	local fn = ListChannelByName
	if not fn and C_ChatInfo and C_ChatInfo.ListChannelByName then
		fn = C_ChatInfo.ListChannelByName
	end
	if not fn then return false end
	local ok = pcall(fn, name)
	if not ok then
		listBlocked = true
	end
	return ok
end

local function TryCleanGreyChannel(name, force)
	if not name then return end
	if listBlocked and not force then return end
	local t = GetTime()
	if greyListAt[name] and t - greyListAt[name] < GREY_LIST_GAP and not force then return end
	greyListAt[name] = t
	listCallUntil = t + 0.5
	ListChannelByNameSafe(name)
end

-- 清灰时 /chatlist 会往聊天框刷频道成员列表：含「互助位面」的直接不显示
local function InstallChannelListFilter()
	if _G.__AddUILFGMapHopChanFilter then return end
	_G.__AddUILFGMapHopChanFilter = true
	if not ChatFrame_AddMessageEventFilter then return end
	local function HasPrefix(v)
		return type(v) == "string" and not (issecretvalue and issecretvalue(v)) and v:find(CHANNEL_PREFIX, 1, true) ~= nil
	end
	pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_CHANNEL_LIST", function(_, _, text, ...)
		local hide = false
		local args = { ... }
		pcall(function()
			if HasPrefix(text) then
				hide = true
				return
			end
			for i = 1, #args do
				if HasPrefix(args[i]) then
					hide = true
					return
				end
			end
		end)
		return hide
	end)
end
InstallChannelListFilter()

if hooksecurefunc and StaticPopup_Show then
	pcall(function()
		hooksecurefunc("StaticPopup_Show", function(which)
			if GetTime() < listCallUntil and (which == "ADDON_ACTION_BLOCKED" or which == "ADDON_ACTION_FORBIDDEN") then
				listBlocked = true
			end
		end)
	end)
end

-- pending = 正在进行中的求切（等待被组 / 已进组等退队）
local pending
local leaveStaleChannels = function() end -- 退别的图遗留频道，定义在后面；只在点按钮（硬件事件）里调

local function SendChanHop(state, channelId, silentFail)
	local me = MyFullName()
	local ticket = tostring(time() % 1000000) .. string.format("%04d", math.random(0, 9999)) .. string.format("%02d", strHash(me) % 100)
	local fac = "?"
	pcall(function()
		local f = UnitFactionGroup and UnitFactionGroup("player")
		if f == "Alliance" then
			fac = "A"
		elseif f == "Horde" then
			fac = "H"
		end
	end)
	local gtag = ""
	pcall(function()
		local g = GetGuildInfo and GetGuildInfo("player")
		if Readable(g) then
			gtag = "g" .. tostring(strHash(g) % 1000000)
		end
	end)
	-- Q|版本|单号|地图号|阵营|公会tag|最近帮过(空)|规则类型tag|层号(空，认不了层号)
	local msg = table.concat({
		"Q",
		PROTO_VERSION,
		ticket,
		tostring(state.mapId),
		fac,
		gtag,
		"",
		state.rulesetTag or "",
		"",
	}, "|")
	local result
	local ok = pcall(function()
		result = C_ChatInfo.SendAddonMessage(ADDON_PREFIX, msg, "CHANNEL", channelId)
	end)
	if not ok or (result ~= nil and result ~= 0) then
		if not silentFail then
			if pending == state then pending = nil end
			Print("求切消息没发出去（" .. (ok and tostring(result) or "出错") .. "），稍后再试")
		end
		return false
	end
	state.ticket = ticket
	state.channelId = channelId
	Print("已在本图互助频道求切位面，等同图的人组你…")
	return true
end

local function StartHop()
	if not (AddUIDB and AddUIDB.lfgMapHop) then return end
	-- 在按钮点击（硬件事件）里顺手退掉别的图遗留的互助频道：LeaveChannelByName 是受保护函数，
	-- 在定时器/事件回调里调会被 ADDON_ACTION_BLOCKED，只有在玩家点击时调才允许
	leaveStaleChannels()
	if pending then
		Print("正在求切位面，请稍候")
		return
	end
	if IsInGroup and IsInGroup() then
		Print("请先离队再求切位面")
		return
	end
	if IsInInstance and select(2, IsInInstance()) ~= "none" then
		Print("副本里不能求切")
		return
	end
	if UnitOnTaxi and UnitOnTaxi("player") then
		Print("飞行中不能求切")
		return
	end
	local mapId = C_Map and C_Map.GetBestMapForUnit and tonumber(C_Map.GetBestMapForUnit("player")) or 0
	local canon = CanonMapId(mapId)
	local tag = RulesetTag()
	local cname = canon > 0 and ChannelNameFor(canon, tag) or nil
	if not cname then
		Print("当前地图不能求切位面")
		return
	end

	local state = { mapId = canon, rulesetTag = tag, channelName = cname }
	pending = state

	local names = { cname, cname .. "1", cname .. "2" }
	local function tryJoin(i)
		if pending ~= state then return end
		-- 已经在本图某个可用的互助频道里（主名，或主名灰了换的备用名）就直接发
		local id0, nm0, idGrey, nmGrey = FindUsableChannel(cname)
		if id0 > 0 then
			state.channelName = nm0 or cname
			SendChanHop(state, id0)
			return
		end
		-- 只有灰频道（disabled=true）时也先在上面试发一次：发得出去就不用再加频道
		if idGrey > 0 and not state.greyTried then
			state.greyTried = true
			state.channelName = nmGrey
			if SendChanHop(state, idGrey, true) then
				return
			end
		end
		local name = names[i]
		if not name then
			pending = nil
			Print("本图互助频道暂时加不上，稍后再试")
			return
		end
		local okJoin, retName = JoinChannel(name)
		if not okJoin then
			tryJoin(i + 1)
			return
		end
		-- 进频道可能要一两秒：先给个立刻的提示，再 0.15 秒查一次，频道一进好马上发 Q
		Print("正在进入本图互助频道…")
		local want = retName or name
		local tried = 0
		local maxTries = math.floor(JOIN_WAIT / JOIN_POLL + 0.5)
		local function poll()
			if pending ~= state then return end
			local id2, nm2 = FindUsableChannel(cname)
			if id2 == 0 and want ~= cname then
				local idw = FindChannelId(want)
				if idw > 0 then
					id2, nm2 = idw, want
				end
			end
			if id2 > 0 then
				state.channelName = nm2 or want
				SendChanHop(state, id2)
				return
			end
			tried = tried + 1
			if tried >= maxTries then
				tryJoin(i + 1)
				return
			end
			C_Timer.After(JOIN_POLL, poll)
		end
		C_Timer.After(JOIN_POLL, poll)
	end
	tryJoin(1)

	C_Timer.After(WAIT_NONE, function()
		if pending == state and not state.joined then
			pending = nil
			Print("本图互助频道暂时没人接，稍后再试")
		end
	end)
end

local function DismissInvitePopup()
	pcall(function()
		if StaticPopup_Hide then
			StaticPopup_Hide("PARTY_INVITE")
			StaticPopup_Hide("PARTY_INVITE_XREALM")
		end
	end)
	pcall(function()
		local n = _G.STATICPOPUP_NUMDIALOGS or 4
		for i = 1, n do
			local f = _G["StaticPopup" .. i]
			if f and f.IsShown and f:IsShown() then
				local which = f.which
				if which == "PARTY_INVITE" or which == "PARTY_INVITE_XREALM" then
					f:Hide()
				end
			end
		end
	end)
end

-- 对方认领（C|单号|求切人|帮手）时提示一声
ns.event("CHAT_MSG_ADDON", function(_, prefix, msg, channel)
	local p = pending
	if not p or not p.ticket or p.claimed then return end
	if prefix ~= ADDON_PREFIX or channel ~= "CHANNEL" then return end
	if type(msg) ~= "string" or msg:sub(1, 2) ~= "C|" then return end
	local tk = string.match(msg, "^C|([^|]*)|")
	if tk == p.ticket then
		p.claimed = true
		Print("有人接单了，正在组你…")
	end
end)

-- 求切中来的邀请：先在事件里同步接，AcceptGroup 在事件外可能被拦
ns.event("PARTY_INVITE_REQUEST", function(_, inviter)
	local p = pending
	if not p or p.joined then return end
	if IsInGroup and IsInGroup() then return end
	p.inviteAccepted = true
	if type(inviter) == "string" then p.inviter = inviter end
	local function accept()
		if pending ~= p or p.joined then return end
		if IsInGroup and IsInGroup() then
			DismissInvitePopup()
			return
		end
		pcall(AcceptGroup)
		DismissInvitePopup()
	end
	accept()
	for i = 1, 6 do
		C_Timer.After(i * 0.15, accept)
	end
end)

local function SendDone(state)
	local id = state.channelId or FindChannelId(state.channelName)
	if not id or id <= 0 then return end
	-- D|单号|自己全名|邀请人，让同图其他候选人停手
	local msg = "D|" .. tostring(state.ticket or "") .. "|" .. MyFullName() .. "|" .. (state.inviter or "")
	pcall(function()
		C_ChatInfo.SendAddonMessage(ADDON_PREFIX, msg, "CHANNEL", id)
	end)
end

local function OnGroupChanged()
	local p = pending
	if not p or p.joined then return end
	if not (IsInGroup and IsInGroup()) then return end
	if not p.inviteAccepted then
		-- 自己进了别的队伍：取消本次求切，不动别人的队伍
		pending = nil
		return
	end
	p.joined = true
	SendDone(p)
	Print("已进组，3 秒后自动退队")
	C_Timer.After(LEAVE_AFTER, function()
		if pending == p then pending = nil end
		if IsInGroup and IsInGroup() then
			if C_PartyInfo and C_PartyInfo.LeaveParty then
				pcall(C_PartyInfo.LeaveParty)
			elseif LeaveParty then
				pcall(LeaveParty)
			end
		end
	end)
end
ns.event("GROUP_ROSTER_UPDATE", OnGroupChanged)

-- 只退别的图遗留的「互助位面*」频道；同图频道（含对方插件加的备用名）不动。
-- 全局 LeaveChannelByName 是受保护函数，只能在硬件事件（玩家点击）里调；优先走 C_ChatInfo.LeaveChannelByName
local function LeaveStaleChannels()
	if InCombatLockdown and InCombatLockdown() then return end
	if IsInInstance and select(2, IsInInstance()) ~= "none" then return end
	local cname = CurChannelName()
	if not cname then return end
	local toLeave = {}
	pcall(function()
		local list = { GetChannelList() }
		local i = 1
		while i <= #list do
			local id, name, third = list[i], list[i + 1], list[i + 2]
			if type(id) == "number" and type(name) == "string" then
				local b = BareName(name)
				if b and b:sub(1, #CHANNEL_PREFIX) == CHANNEL_PREFIX and not IsSameMapFamily(b, cname) then
					toLeave[#toLeave + 1] = { name = b, disabled = (third == true) }
				end
				if type(third) == "number" then
					i = i + 2
				else
					i = i + 3
				end
			else
				i = i + 1
			end
		end
	end)
	for _, w in ipairs(toLeave) do
		LeaveChannelByNameSafe(w.name)
		joinedByUs[w.name] = nil
		if w.disabled then
			TryCleanGreyChannel(w.name, true)
		end
	end
	for name in pairs(joinedByUs) do
		if not IsSameMapFamily(name, cname) then
			LeaveChannelByNameSafe(name)
			joinedByUs[name] = nil
		end
	end
end
leaveStaleChannels = LeaveStaleChannels

-- ===== 照 HuZhuLayer 的频道进出逻辑：换图/登录后对账 =====
-- 1) 别的图遗留的「互助位面*」全退掉（同图含备用名不动）；
-- 2) 本图有亮频道就留着用；没有就加本图频道（主名，灰了就换 主名1、主名2…）；
-- 3) 灰的（disabled=true）记成坏名、试着退，再换下一个编号。
local RECONCILE_SETTLE = 1.5
local BAD_NAME_TTL = 600
local badChannelUntil = {}
local joinWait
local reconcileToken = 0
local ScheduleReconcile

local function IsBadChannelName(name)
	local untilAt = badChannelUntil[name]
	if not untilAt then return false end
	if GetTime() >= untilAt then
		badChannelUntil[name] = nil
		return false
	end
	return true
end

local function MarkBadChannelName(name)
	if name then
		badChannelUntil[name] = GetTime() + BAD_NAME_TTL
	end
end

local function CandidateChannelName(cname)
	for i = 0, 9 do
		local n = (i == 0) and cname or (cname .. tostring(i))
		if not IsBadChannelName(n) then
			return n
		end
	end
	return nil
end

local function ScanMapChannels(cname)
	local res = { wrong = {}, greyFamily = {} }
	local list = {}
	pcall(function()
		list = { GetChannelList() }
	end)
	local i = 1
	while i <= #list do
		local id, name, third = list[i], list[i + 1], list[i + 2]
		if type(id) == "number" and type(name) == "string" then
			local b = BareName(name)
			if b and b:sub(1, #CHANNEL_PREFIX) == CHANNEL_PREFIX then
				local disabled = (third == true)
				if b == cname then
					res.have = { id = id, name = b, disabled = disabled }
				elseif IsSameMapFamily(b, cname) then
					if disabled then
						res.greyFamily[#res.greyFamily + 1] = { id = id, name = b }
					elseif not res.keep then
						res.keep = { id = id, name = b }
					end
				else
					res.wrong[#res.wrong + 1] = { name = b, disabled = disabled }
				end
			end
			if type(third) == "number" then
				i = i + 2
			else
				i = i + 3
			end
		else
			i = i + 1
		end
	end
	return res
end

local function ReconcileChannel()
	if not (AddUIDB and AddUIDB.lfgMapHop) then return end
	if pending then return end
	if IsInInstance and select(2, IsInInstance()) ~= "none" then return end
	if UnitOnTaxi and UnitOnTaxi("player") then
		ScheduleReconcile(RECONCILE_SETTLE)
		return
	end
	local cname = CurChannelName()
	if not cname then return end
	local res = ScanMapChannels(cname)
	if #res.wrong > 0 then
		for _, w in ipairs(res.wrong) do
			LeaveChannelByNameSafe(w.name)
			joinedByUs[w.name] = nil
			if w.disabled then
				local nm = w.name
				C_Timer.After(1.2, function()
					if not pending then TryCleanGreyChannel(nm) end
				end)
			end
		end
		ScheduleReconcile(0.5)
		return
	end
	if (res.have and not res.have.disabled) or res.keep then
		joinWait = nil
		return
	end
	local grey = (res.have and res.have.disabled) and res.have or res.greyFamily[1]
	if grey then
		MarkBadChannelName(grey.name)
		LeaveChannelByNameSafe(grey.name)
		joinWait = nil
		local nm = grey.name
		C_Timer.After(1.2, function()
			if not pending then TryCleanGreyChannel(nm) end
		end)
		ScheduleReconcile(RECONCILE_SETTLE)
		return
	end
	if joinWait then
		if GetTime() - joinWait.at < 3 then
			ScheduleReconcile(1)
			return
		end
		MarkBadChannelName(joinWait.name)
		LeaveChannelByNameSafe(joinWait.name)
		joinWait = nil
	end
	local want = CandidateChannelName(cname)
	if not want then return end
	joinWait = { name = want, at = GetTime() }
	JoinChannel(want)
	ScheduleReconcile(2)
end

ScheduleReconcile = function(delay)
	reconcileToken = reconcileToken + 1
	local token = reconcileToken
	C_Timer.After(delay or RECONCILE_SETTLE, function()
		if token ~= reconcileToken then return end
		pcall(ReconcileChannel)
	end)
end

ns.event("PLAYER_ENTERING_WORLD", function()
	joinWait = nil
	ScheduleReconcile(3)
end)
ns.event("ZONE_CHANGED_NEW_AREA", function()
	pending = nil
	joinWait = nil
	ScheduleReconcile(RECONCILE_SETTLE)
end)
ns.event("CHAT_MSG_CHANNEL_NOTICE", function()
	ScheduleReconcile(0.3)
end)

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
	pcall(C_ChatInfo.RegisterAddonMessagePrefix, ADDON_PREFIX)
end

local hopButtons = {}

-- 标题栏风格的细金边小按钮（深色半透明底 + 1px 金边 + 金字，悬停提亮），不用 UIPanelButtonTemplate 那套厚重按钮框
local function NewHopButton(parent)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(64, 18)

	local border = btn:CreateTexture(nil, "BORDER")
	border:SetColorTexture(0.72, 0.56, 0.24, 0.85)
	border:SetPoint("TOPLEFT")
	border:SetPoint("BOTTOMRIGHT")

	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetColorTexture(0.09, 0.06, 0.03, 0.85)
	bg:SetPoint("TOPLEFT", 1, -1)
	bg:SetPoint("BOTTOMRIGHT", -1, 1)

	local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetColorTexture(1, 0.82, 0.35, 0.16)
	highlight:SetPoint("TOPLEFT", 1, -1)
	highlight:SetPoint("BOTTOMRIGHT", -1, 1)

	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER", 0, 0)
	label:SetText("切位面")

	local function Paint(hover, down)
		if down then
			bg:SetColorTexture(0.04, 0.03, 0.01, 0.95)
		elseif hover then
			bg:SetColorTexture(0.20, 0.14, 0.06, 0.9)
		else
			bg:SetColorTexture(0.09, 0.06, 0.03, 0.85)
		end
		local br, bgc, bb = 0.72, 0.56, 0.24
		if hover then
			br, bgc, bb = 1, 0.84, 0.42
		end
		border:SetColorTexture(br, bgc, bb, hover and 1 or 0.85)
		if hover then
			label:SetTextColor(1, 0.95, 0.68)
		else
			label:SetTextColor(1, 0.85, 0.42)
		end
	end

	btn:SetScript("OnEnter", function(self) Paint(true, false) end)
	btn:SetScript("OnLeave", function(self) Paint(false, false) end)
	btn:SetScript("OnMouseDown", function(self) Paint(true, true) end)
	btn:SetScript("OnMouseUp", function(self) Paint(self:IsMouseOver(), false) end)

	return btn
end

local function AddHopButton()
	for _, page in pairs({ LFGListingFrame, LFGBrowseFrame, LFGWhoListFrame }) do
		if page and page.TitleContainer and not hopButtons[page] then
			local btn = NewHopButton(page.TitleContainer)
			-- 别贴着右上角关闭按钮：从 TitleContainer 右缘往左让出关闭按钮的位置
			btn:SetPoint("RIGHT", page.TitleContainer, "RIGHT", -50, 0)
			btn:SetScript("OnClick", StartHop)
			btn:SetShown(AddUIDB and AddUIDB.lfgMapHop and true or false)
			hopButtons[page] = btn
		end
	end
end

ns.RefreshLFGMapHop = function()
	local on = AddUIDB and AddUIDB.lfgMapHop and true or false
	for _, btn in pairs(hopButtons) do
		btn:SetShown(on)
	end
end

ns.event("ADDON_LOADED", function(_, addon)
	if addon == "Blizzard_GroupFinder_VanillaStyle" then
		AddHopButton()
	end
end)
AddHopButton()
