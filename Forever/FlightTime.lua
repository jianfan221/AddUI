-- 无限服：飞行地图节点悬停显示飞行时间，飞一次自动学习
-- 数据优先级：自己飞的实测（AddUIDB.flightTimes）> 3D 航程码数估算（ns.FlightYards）
--             > 起终点直线估算（新航点兜底）
-- 思路参考：RXPGuides Timers.lua（老 TaxiFrame 节点提示 + 起飞/落地计时）
--           Polestar Maps/FlightTimer.lua（估算兜底 + 实测自学习）
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

-- ═══════ 飞行网络数据（自动生成，勿手改）═══════
-- 数据源（wago.tools = 暴雪客户端表镜像，不是任何插件的数据）：
--   https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.70888
--   https://wago.tools/db2/TaxiPath/csv?build=1.60.1.70888
--   https://wago.tools/db2/TaxiPathNode/csv?build=1.60.1.70888
-- 生成步骤（Python 脚本，用完已删；需要重建时按下面重现）：
--   1. 下载上面三张 CSV（本机需要代理）
--   2. TaxiPathNode 按 PathID 分组，每组按 NodeIndex 升序排序
--   3. 相邻点累加 3D 距离 sqrt(dx^2 + dy^2 + dz^2)；ContinentID 变化处断开，不累加这一段
--   4. 得到 FlightYards[FromTaxiNode][ToTaxiNode] = 码数；from 或 to 为 0 的 path 跳过
--   5. FlightNodes 取 TaxiNodes 的 ID / ContinentID / Pos_0 / Pos_1，只保留被航线引用到的节点
--   6. 扁平化输出：节点每 4 个数一组、航段每 3 个数一组
-- 客户端升级后：把上面三处 build 号改成新版本，重跑脚本覆盖下面两张表
-- FlightNodes：id, 大陆, 世界 x, 世界 y
-- FlightYards：from, to, 码数（3D 航程，含海拔）
ns.FlightNodes = {
	2, 0, -8832.8, 478.6, 4, 0, -10628.9, 1036.7,
	5, 0, -9429.1, -2231.4, 6, 0, -4821.8, -1155.4,
	7, 0, -3792.3, -783.3, 8, 0, -5421.9, -2930.0,
	10, 0, 478.9, 1536.6, 11, 0, 1568.6, 268.0,
	12, 0, -10515.5, -1261.7, 13, 0, -0.1, -859.9,
	14, 0, -711.5, -515.5, 16, 0, -1240.5, -2515.1,
	17, 0, -916.3, -3496.9, 18, 0, -14444.3, 509.6,
	19, 0, -14473.0, 464.1, 20, 0, -12414.2, 146.3,
	21, 0, -6634.0, -2180.1, 22, 1, -1197.2, 29.7,
	23, 1, 1677.6, -4315.7, 24, 0, -6666.0, -2222.3,
	25, 1, -441.8, -2596.1, 26, 1, 6341.4, 557.7,
	27, 1, 8643.6, 841.0, 28, 1, 2827.3, -289.2,
	29, 1, 966.6, 1040.3, 30, 1, -5407.7, -2414.3,
	31, 1, -4491.9, -775.9, 32, 1, -3825.4, -4516.6,
	33, 1, 2681.1, 1461.7, 34, 1, -1965.2, -5824.3,
	35, 1, 1320.1, -4649.2, 36, 0, -8644.6, 433.3,
	37, 1, 139.2, 1325.8, 38, 1, -1767.6, 3263.9,
	39, 1, -7224.0, -3734.6, 40, 1, -7048.9, -3780.4,
	41, 1, -4373.8, 3338.6, 42, 1, -4419.9, 199.3,
	43, 0, 283.7, -2002.8, 44, 1, 3661.5, -4390.4,
	45, 0, -11112.2, -3435.7, 46, 0, -986.4, -547.9,
	47, 0, -12418.8, 235.4, 48, 1, 5068.4, -337.2,
	49, 1, 7458.5, -2487.2, 50, 0, 0.0, 0.0,
	51, 0, 0.0, 0.0, 52, 1, 6799.2, -4742.4,
	53, 1, 6813.1, -4611.1, 54, 1, -4203.9, 3284.0,
	55, 1, -3147.4, -2842.2, 56, 0, -10457.0, -3279.2,
	58, 1, 3374.7, 997.0, 59, 30, 574.2, -46.7,
	60, 30, -1335.4, -319.7, 61, 1, 2302.4, -2524.6,
	62, 1, 7793.6, -2403.5, 63, 1, 7787.7, -2404.1,
	64, 1, 2722.0, -3880.6, 65, 1, 6205.9, -1949.6,
	66, 0, 931.3, -1430.1, 67, 0, 2271.1, -5340.8,
	68, 0, 2327.4, -5286.9, 69, 1, 7470.4, -2123.4,
	70, 0, -7504.0, -2187.5, 71, 0, -8364.6, -2738.4,
	72, 1, -6811.4, 836.7, 73, 1, -6761.8, 772.0,
	74, 0, -6552.6, -1168.3, 75, 0, -6554.9, -1100.1,
	76, 0, -635.3, -4720.5, 77, 1, -2380.7, -1882.7,
	78, 0, 3133.3, -3399.9, 79, 1, -6113.8, -1142.7,
	80, 1, -894.6, -3773.0, 84, 0, 2998.7, -3050.1,
	85, 0, 3109.3, -4285.1, 86, 0, 2499.2, -4742.9,
	87, 0, 1857.6, -3658.5, 559, 1, 5283.2, -3306.7,
	2913, 1, -5167.3, -2788.5, 2914, 1, -5459.7, -2468.3,
	2930, 1, 7470.7, -2126.8, 3203, 0, -7923.7, -4783.0,
	3242, 1, 4393.5, -2836.4, 3260, 0, 73.1, 224.2,
	3261, 1, -5167.3, -2788.5, 3262, 1, -4491.9, -775.9,
	3276, 0, -9104.1, -4830.5, 3361, 2991, 3014.2, 134.7,
}

ns.FlightYards = {
	2, 4, 2329, 2, 5, 3380, 2, 6, 7757, 2, 12, 3480,
	2, 19, 7318, 2, 45, 5282, 2, 71, 4706, 4, 2, 2443,
	4, 5, 3890, 4, 12, 2897, 4, 19, 5561, 5, 2, 3374,
	5, 4, 4003, 5, 12, 1812, 5, 71, 1825, 5, 3276, 3962,
	6, 2, 6310, 6, 7, 3861, 6, 8, 3037, 6, 14, 7938,
	6, 16, 7585, 6, 43, 8941, 6, 59, 3799, 6, 66, 8816,
	6, 67, 10440, 6, 74, 2594, 7, 6, 2658, 7, 8, 4877,
	7, 14, 3215, 7, 16, 3388, 8, 6, 3266, 8, 7, 4564,
	8, 16, 4902, 8, 3276, 5531, 10, 11, 3345, 10, 13, 2868,
	11, 10, 3180, 11, 13, 4222, 11, 17, 9014, 11, 21, 14837,
	11, 60, 482, 11, 68, 7849, 11, 76, 8530, 12, 2, 2629,
	12, 4, 2794, 12, 5, 1787, 12, 19, 5135, 12, 45, 2903,
	13, 10, 2989, 13, 11, 4172, 13, 17, 3532, 13, 76, 5840,
	14, 6, 6174, 14, 7, 3304, 14, 16, 2214, 14, 43, 2139,
	14, 66, 2418, 16, 6, 8109, 16, 7, 3776, 16, 8, 5113,
	16, 14, 2596, 16, 43, 2152, 17, 11, 7763, 17, 13, 3493,
	17, 21, 7760, 17, 76, 2705, 17, 3203, 9767, 18, 20, 3047,
	18, 21, 12190, 18, 56, 7986, 19, 2, 6585, 19, 4, 5439,
	19, 12, 5242, 20, 18, 2422, 20, 21, 9802, 20, 56, 6151,
	21, 11, 14918, 21, 17, 7881, 21, 18, 12493, 21, 20, 9376,
	21, 56, 8424, 21, 70, 2593, 21, 75, 1682, 21, 3203, 3821,
	22, 23, 6213, 22, 25, 4752, 22, 29, 5439, 22, 30, 6113,
	22, 38, 4752, 22, 40, 8693, 22, 42, 7563, 22, 44, 8070,
	22, 55, 7149, 22, 77, 2599, 23, 22, 6745, 23, 25, 3304,
	23, 40, 12500, 23, 44, 2965, 23, 48, 7558, 23, 53, 9582,
	23, 55, 6853, 23, 61, 2680, 25, 22, 5461, 25, 23, 4252,
	25, 29, 4495, 25, 30, 5532, 25, 40, 9093, 25, 42, 7547,
	25, 44, 5051, 25, 48, 7603, 25, 55, 4878, 25, 58, 6902,
	25, 61, 4871, 25, 77, 2705, 25, 80, 1545, 26, 27, 2525,
	26, 28, 5270, 26, 32, 20225, 26, 33, 5432, 26, 37, 8723,
	26, 41, 14168, 26, 49, 4525, 26, 64, 8981, 26, 65, 5682,
	27, 26, 2551, 28, 26, 4426, 28, 33, 4599, 28, 64, 4428,
	29, 22, 5227, 29, 25, 4477, 29, 38, 4297, 30, 22, 6764,
	30, 25, 5810, 30, 40, 2782, 30, 42, 3685, 30, 77, 4111,
	31, 32, 4780, 31, 39, 5122, 31, 41, 5335, 32, 26, 18633,
	32, 31, 4887, 32, 37, 10017, 32, 39, 4694, 32, 64, 7052,
	32, 80, 3446, 33, 26, 5304, 33, 28, 4613, 33, 37, 3803,
	34, 35, 5832, 35, 20, 18650, 35, 24, 5689, 36, 24, 738,
	37, 26, 8458, 37, 32, 9202, 37, 33, 3581, 37, 41, 6949,
	38, 22, 5331, 38, 29, 5966, 38, 42, 5873, 39, 31, 5304,
	39, 32, 4606, 39, 73, 5907, 39, 79, 3115, 40, 22, 9107,
	40, 23, 10495, 40, 25, 9008, 40, 30, 2602, 40, 42, 5973,
	40, 55, 6647, 40, 72, 6976, 40, 79, 3218, 41, 26, 14014,
	41, 31, 4635, 41, 37, 6797, 41, 73, 4774, 42, 22, 7777,
	42, 25, 7915, 42, 30, 3215, 42, 38, 6016, 42, 40, 6024,
	42, 72, 3897, 43, 6, 7658, 43, 14, 2039, 43, 16, 2267,
	43, 66, 1590, 43, 67, 4922, 44, 22, 7700, 44, 23, 3622,
	44, 25, 5163, 44, 48, 6955, 44, 53, 3905, 44, 61, 2795,
	45, 2, 5672, 45, 12, 2748, 45, 71, 6251, 46, 7, 6250,
	47, 35, 4045, 48, 23, 7747, 48, 25, 7227, 48, 44, 7221,
	48, 53, 5700, 48, 69, 4947, 49, 26, 4247, 49, 52, 3900,
	49, 65, 1840, 50, 36, 4977, 50, 51, 3924, 51, 50, 4500,
	52, 49, 3639, 52, 64, 5265, 52, 65, 3670, 52, 3242, 4057,
	53, 23, 9115, 53, 44, 4078, 53, 48, 5853, 53, 69, 4016,
	53, 3242, 4078, 54, 24, 4487, 55, 22, 6729, 55, 23, 6496,
	55, 25, 4848, 55, 40, 6660, 56, 18, 7798, 56, 20, 5646,
	56, 21, 8555, 56, 70, 5916, 56, 3203, 5085, 58, 25, 6827,
	58, 61, 5013, 59, 6, 3800, 60, 11, 482, 61, 23, 2869,
	61, 25, 4806, 61, 44, 2870, 61, 58, 4995, 62, 27, 4559,
	63, 22, 16313, 64, 26, 9038, 64, 28, 4578, 64, 32, 7242,
	64, 52, 5355, 64, 65, 8502, 64, 80, 4062, 65, 26, 5622,
	65, 49, 2005, 65, 52, 3601, 65, 64, 8465, 66, 6, 7782,
	66, 14, 2559, 66, 43, 1958, 66, 67, 4390, 67, 6, 11024,
	67, 43, 4871, 67, 66, 4484, 68, 11, 7837, 68, 76, 4232,
	69, 48, 4713, 69, 53, 4256, 70, 21, 2994, 70, 56, 6376,
	70, 75, 2154, 70, 3203, 4113, 71, 2, 4528, 71, 5, 1884,
	71, 45, 6288, 71, 74, 3090, 71, 3276, 3936, 72, 40, 7224,
	72, 42, 3895, 72, 79, 2896, 73, 39, 5652, 73, 41, 5239,
	73, 79, 2745, 74, 6, 2802, 74, 71, 2865, 75, 21, 2090,
	75, 70, 2297, 76, 11, 8538, 76, 13, 4767, 76, 17, 2785,
	76, 68, 4159, 77, 22, 3407, 77, 25, 2380, 77, 30, 3750,
	78, 24, 1367, 79, 39, 3100, 79, 40, 3396, 79, 72, 3003,
	79, 73, 2823, 80, 25, 2041, 80, 32, 3149, 80, 64, 3960,
	84, 85, 1478, 84, 86, 1897, 84, 87, 1539, 559, 3242, 1866,
	2913, 2913, 1207, 2914, 2914, 1238, 2930, 2930, 10852, 3203, 17, 9845,
	3203, 21, 3607, 3203, 56, 4624, 3203, 70, 3993, 3242, 52, 3745,
	3242, 53, 3967, 3242, 559, 1849, 3260, 3260, 71, 3261, 3261, 2824,
	3262, 3262, 2625, 3276, 5, 3917, 3276, 8, 5193, 3276, 71, 3676,
	3361, 3361, 132,
}

local floor = math.floor
local format = string.format

local SPEED = 30.5        -- 码/秒；对 RXP 257 条实测拟合（数据里是含海拔的 3D 航程）
local STOP = 2            -- 整趟起降秒数（转机不下鸟，一条样条飞到底，只加一次）
local FAST_SPEED = 49     -- 海加尔相关航线实测约 49 码/秒
local FAST_NODES = { [3242] = true, [559] = true } -- Tainted Foothills / Summit of Eternity
local CALIB_START = 1.3   -- 直线距离 → 航程的初始绕路系数，飞过之后自动校准
local CALIB_MIN, CALIB_MAX = 0.8, 3
local MIN_SEC, MAX_SEC = 15, 900
local BOARD_WINDOW = 5    -- 点节点后多少秒内起飞算同一次

local times, nodes, calib
local hashToNode, currentNode = {}, nil
local pending, flight, cancelled
local hooked

local seedNodes, seedYards = {}, {}

---------------------------------------------------------------------------
-- 工具
---------------------------------------------------------------------------

-- 把数据段建成索引
local function BuildSeed()
	for i = 1, #(ns.FlightNodes or {}), 4 do
		local d = ns.FlightNodes
		seedNodes[d[i]] = { c = d[i + 1], wx = d[i + 2], wy = d[i + 3] }
	end
	for i = 1, #(ns.FlightYards or {}), 3 do
		local d = ns.FlightYards
		local from, to = d[i], d[i + 1]
		seedYards[from] = seedYards[from] or {}
		seedYards[from][to] = d[i + 2]
	end
end

local function InitDB()
	if type(AddUIDB) ~= "table" then return false end
	-- 旧版单一开关 flightTime 迁移到两个分开关
	if AddUIDB.flightTime ~= nil then
		if AddUIDB.flightTime == false then
			AddUIDB.flightTimeMap = false
			AddUIDB.flightTimeBar = false
		end
		AddUIDB.flightTime = nil
	end
	AddUIDB.flightTimes = AddUIDB.flightTimes or {}
	AddUIDB.flightNodes = AddUIDB.flightNodes or {}
	AddUIDB.flightCalib = AddUIDB.flightCalib or CALIB_START
	times, nodes, calib = AddUIDB.flightTimes, AddUIDB.flightNodes, AddUIDB.flightCalib
	BuildSeed()
	return true
end

local function MapEnabled()
	return AddUIDB and AddUIDB.flightTimeMap and times ~= nil
end

local function BarEnabled()
	return AddUIDB and AddUIDB.flightTimeBar and times ~= nil
end

-- 任一开关开启就需要收集节点/钩子/计时学习
local function Enabled()
	return AddUIDB and (AddUIDB.flightTimeMap or AddUIDB.flightTimeBar) and times ~= nil
end

-- 服务器时间戳：/reload 后 GetTime() 会归零，只有它跨重载稳定
local function Now()
	local gst = _G.GetServerTime
	if type(gst) == "function" then return gst() end
	local t = _G.time
	if type(t) == "function" then return t() end
	return nil
end

-- 账号级存档里区分角色（无限服 UnitName 会带第二个返回值，用空格拼起来）
local function CharKey()
	local name, realm = UnitName("player")
	if not name then return nil end
	if realm and realm ~= "" then return name .. " " .. realm end
	return name
end

-- 老 TaxiFrame 的按钮 index 与 C_TaxiMap 的 slotIndex 不是同一套编号，只能用坐标互相匹配
local function Hash(index)
	local x, y = TaxiNodePosition(index)
	if not x or not y then return nil end
	return floor(x * 4096) * 4096 + floor(y * 4096)
end

-- 两点直线距离（码）；不同大陆无法直接相减，返回 nil
local function StraightYards(from, to)
	local a, b = seedNodes[from], seedNodes[to]
	if a and b then
		if a.c ~= b.c then return nil end
		local dx, dy = b.wx - a.wx, b.wy - a.wy
		return math.sqrt(dx * dx + dy * dy)
	end
	-- 种子表没有的新节点：用打开飞行地图时收集的地图坐标
	local na, nb = nodes[from], nodes[to]
	if not (na and nb and na.map == nb.map and C_Map.GetWorldPosFromMapPos) then return nil end
	local ca, pa = C_Map.GetWorldPosFromMapPos(na.map, CreateVector2D(na.x, na.y))
	local cb, pb = C_Map.GetWorldPosFromMapPos(nb.map, CreateVector2D(nb.x, nb.y))
	if not (pa and pb) or ca ~= cb then return nil end
	local ax, ay = pa:GetXY()
	local bx, by = pb:GetXY()
	local dx, dy = bx - ax, by - ay
	return math.sqrt(dx * dx + dy * dy)
end

-- 按钮 index -> 节点 id：先按名字匹配（坐标 hash 在部分客户端会串位），hash 作兜底
local function NodeByIndex(index)
	local name = TaxiNodeName and TaxiNodeName(index)
	if name and name ~= "" then
		for id, n in pairs(nodes) do
			if n.name == name or n.name:find(name, 1, true) == 1 then
				return id
			end
		end
	end
	return hashToNode[Hash(index)]
end

-- 秒, 是否估算, 是否已含起降（实测含起降，估算的纯飞行时间在 NodeSeconds 里统一加一次）
local function Estimate(from, to)
	if not (from and to) then return nil end
	local known = times[from .. ">" .. to]
	if known then return known, false, true end
	-- 种子表的真实航程码数
	local list = seedYards[from]
	local yards = list and list[to]
	local speed = (FAST_NODES[from] or FAST_NODES[to]) and FAST_SPEED or SPEED
	if yards then return yards / speed, true, false end
	-- 表里没有的新航点：直线距离 × 绕路系数
	yards = StraightYards(from, to)
	if not yards or yards <= 0 then return nil end
	return yards * calib / speed, true, false
end

-- 一个节点按钮的总时长：学到的整段实测优先，否则按航段折线累加
-- （用 520 条 RXP 实测验证过：逐段折线中位误差 5 秒，直线估算会差 60% 以上）
local function NodeSeconds(index)
	local hops = GetNumRoutes and GetNumRoutes(index) or 1
	if hops > 1 then
		local last = index
		if TaxiGetNodeSlot then last = TaxiGetNodeSlot(index, hops, false) end
		local dest = last and last > 0 and NodeByIndex(last)
		local known = dest and times[currentNode .. ">" .. dest]
		if known then return known, false end
	end
	local from, total, estimated, withStop = currentNode, 0, false, false
	for i = 1, hops do
		local slot = index
		if hops > 1 and TaxiGetNodeSlot then
			slot = TaxiGetNodeSlot(index, i, false)
		end
		local dest = slot and slot > 0 and NodeByIndex(slot)
		if not dest then return nil end
		local sec, est, done = Estimate(from, dest)
		if not sec then return nil end
		total, from = total + sec, dest
		estimated = estimated or est
		withStop = withStop or done
	end
	if not withStop then total = total + STOP end
	return floor(total + 0.5), estimated
end

local function Learn(from, to, sec)
	if not (from and to) or from == 0 or to == 0 or sec < MIN_SEC or sec > MAX_SEC then return end
	-- 明显短于估算的，多半是跨图误判或半程数据，不学
	local est = Estimate(from, to)
	if est and sec < est * 0.6 then return end
	times[from .. ">" .. to] = floor(sec + 0.5)
	-- 用实测反推绕路系数，取滑动平均（海加尔快飞航线不参与，免得污染系数）
	local yards = StraightYards(from, to)
	if yards and yards > 0 and not (FAST_NODES[from] or FAST_NODES[to]) then
		local ratio = (sec - STOP) * SPEED / yards
		if ratio > CALIB_MIN and ratio < CALIB_MAX then
			calib = calib * 0.8 + ratio * 0.2
			AddUIDB.flightCalib = calib
		end
	end
end

---------------------------------------------------------------------------
-- 飞行地图
---------------------------------------------------------------------------

local function CollectNodes()
	wipe(hashToNode)
	currentNode = nil
	local mapID = C_Map.GetBestMapForUnit("player")
	if not (mapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return end
	local list = C_TaxiMap.GetAllTaxiNodes(mapID)
	for _, n in ipairs(list or {}) do
		if n.position then
			local x, y = n.position:GetXY()
			nodes[n.nodeID] = { name = n.name, map = mapID, x = x, y = y }
		end
		local hash = n.slotIndex and Hash(n.slotIndex)
		if hash then hashToNode[hash] = n.nodeID end
		if n.state == Enum.FlightPathState.Current then currentNode = n.nodeID end
	end
	-- 部分客户端不报 Current：退回老 API 找"你在这里"那个按钮
	if not currentNode and NumTaxiNodes then
		for i = 1, NumTaxiNodes() or 0 do
			if TaxiNodeGetType(i) == "CURRENT" then
				currentNode = hashToNode[Hash(i)]
				break
			end
		end
	end
end

local function OnNodeEnter(button)
	if not (MapEnabled() and currentNode and button) then return end
	local index = button:GetID()
	if not index then return end
	local kind = TaxiNodeGetType(index)
	if kind ~= "REACHABLE" and kind ~= "DISTANT" then return end
	local sec, estimated = NodeSeconds(index)
	if not sec or sec <= 0 then return end
	if GameTooltip:IsForbidden() then return end
	local text = format("%d:%02d", floor(sec / 60), sec % 60)
	if estimated then text = "≈ " .. text end
	GameTooltip:AddLine(text, 0.55, 0.8, 1)
	GameTooltip:Show()
end

local function OnTake(index)
	if not (Enabled() and currentNode and index) then return end
	local hops = GetNumRoutes and GetNumRoutes(index) or 1
	local slot = index
	if hops > 1 and TaxiGetNodeSlot then
		slot = TaxiGetNodeSlot(index, hops, false)
	end
	local dest = slot and slot > 0 and NodeByIndex(slot)
	if not dest then return end
	local name = (TaxiNodeName and TaxiNodeName(index)) or (nodes[dest] and nodes[dest].name)
	pending = { from = currentNode, to = dest, at = GetTime(), total = (NodeSeconds(index)), name = name }
end

-- 是否还在飞行中；秘密值/受限环境下判断失败就返回 nil（当作未知）
local function OnTaxi()
	if type(UnitOnTaxi) ~= "function" then return nil end
	local ok, flying = pcall(function() return UnitOnTaxi("player") and true or false end)
	return ok and flying or nil
end

local function HookTaxi()
	if hooked then return end
	if type(_G.TaxiNodeOnButtonEnter) == "function" then
		hooksecurefunc("TaxiNodeOnButtonEnter", OnNodeEnter)
	end
	if type(_G.TakeTaxiNode) == "function" then
		hooksecurefunc("TakeTaxiNode", OnTake)
	end
	-- 中途提前降落：这一次不算数
	if type(_G.TaxiRequestEarlyLanding) == "function" then
		hooksecurefunc("TaxiRequestEarlyLanding", function() cancelled = true end)
	end
	hooked = true
end

---------------------------------------------------------------------------
-- 飞行进度条
---------------------------------------------------------------------------

local bar, barText, barFill, barName

local BAR_Y = -300 -- 固定位置：屏幕上方往下 300 像素

local function BuildBar()
	if bar then return end
	bar = CreateFrame("Frame", "AddUIFlightTimeBar", UIParent)
	bar:SetSize(300, 30)
	bar:SetPoint("TOP", UIParent, "TOP", 0, BAR_Y)

	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.04, 0.05, 0.08, 0.85)

	-- 目的地：左对齐，留出内边距
	barName = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	barName:SetPoint("LEFT", bar, "LEFT", 10, 2)
	barName:SetPoint("RIGHT", bar, "RIGHT", -56, 2)
	barName:SetJustifyH("LEFT")
	barName:SetWordWrap(false)
	barName:SetShadowColor(0, 0, 0, 1)
	barName:SetShadowOffset(1, -1)

	-- 剩余时间：靠右
	barText = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	barText:SetPoint("RIGHT", bar, "RIGHT", -10, 2)
	barText:SetJustifyH("RIGHT")
	barText:SetShadowColor(0, 0, 0, 1)
	barText:SetShadowOffset(1, -1)

	-- 底部细进度线
	barFill = bar:CreateTexture(nil, "ARTWORK")
	barFill:SetPoint("BOTTOMLEFT", 1, 1)
	barFill:SetHeight(2)
	barFill:SetWidth(1)
	barFill:SetColorTexture(1, 0.78, 0.25, 0.95)

	local acc = 0
	bar:SetScript("OnUpdate", function(self, dt)
		if not flight then return end
		if not flight.fake and not BarEnabled() then self:Hide() return end
		acc = acc + dt
		if acc < 0.2 then return end
		acc = 0
		local now = GetTime() - flight.start
		local total = flight.total
		-- 兜底：超过预计时长还没收到落地事件就收起来（调试用的假飞行也靠它结束）
		if total and now > total + 5 then
			flight = nil
			AddUIDB.flightNow = nil
			self:Hide()
			return
		end
		if total and total > 0 then
			local left = total - now
			if left < 0 then left = 0 end
			local w = math.max(1, (self:GetWidth() - 2) * math.min(1, now / total))
			barFill:SetWidth(w)
			barText:SetText(format("%d:%02d", floor(left / 60), floor(left) % 60))
		else
			barFill:SetWidth(1)
			barText:SetText(format("+%d:%02d", floor(now / 60), floor(now) % 60))
		end
	end)
	bar:Hide()
end

local function ShowBar()
	BuildBar()
	barName:SetText(flight and flight.name or "")
	barText:SetText("")
	barFill:SetWidth(1)
	bar:Show()
end

local function HideBar()
	if bar then bar:Hide() end
end

-- 设置面板切换"飞行中显示"时即时生效
function ns.RefreshFlightBar()
	if not BarEnabled() then
		HideBar()
	elseif flight then
		ShowBar()
	end
end

-- 结束一次飞行：收条、清存档、记时长
local function FinishFlight()
	if not flight then return end
	HideBar()
	AddUIDB.flightNow = nil
	if not cancelled and not flight.fake then
		Learn(flight.from, flight.to, GetTime() - flight.start)
	end
	flight, cancelled = nil, nil
end

-- 飞行途中 /reload 或掉线重连：按服务器时间戳接着倒计时
local function ResumeFlight()
	if not Enabled() then return end
	local saved = AddUIDB and AddUIDB.flightNow
	if type(saved) ~= "table" or flight then return end
	-- 不属于当前角色：丢弃
	if saved.who ~= CharKey() then
		AddUIDB.flightNow = nil
		return
	end
	-- 状态拿不准就保留数据，不恢复也不删（便于 /ftnow 诊断）
	if OnTaxi() ~= true then
		-- 不在飞行：多半是上次异常退出残留的，超过 10 分钟就清掉
		if type(saved.started) == "number" and (Now() or 0) - saved.started > 600 then
			AddUIDB.flightNow = nil
		end
		return
	end
	if type(saved.started) ~= "number" then return end
	local elapsed = Now() - saved.started
	if elapsed < 0 or (saved.total and elapsed > saved.total + 120) then return end
	flight = {
		from = saved.from, to = saved.to, name = saved.name,
		total = saved.total, start = GetTime() - elapsed,
	}
	if BarEnabled() then ShowBar() end
end

---------------------------------------------------------------------------
-- 事件
---------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("TAXIMAP_OPENED")
f:RegisterEvent("PLAYER_CONTROL_LOST")
f:RegisterEvent("PLAYER_CONTROL_GAINED")

f:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		if not InitDB() then return end
		HookTaxi()
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- 进世界后单位/移动状态才准确，稍等一下再判断是否在飞行中
		if C_Timer and C_Timer.After then
			C_Timer.After(1, ResumeFlight)
		end
	elseif event == "TAXIMAP_OPENED" then
		if not Enabled() then return end
		HookTaxi()
		CollectNodes()
	elseif event == "PLAYER_CONTROL_LOST" then
		if pending and GetTime() - pending.at <= BOARD_WINDOW then
			flight = { from = pending.from, to = pending.to, start = GetTime(), total = pending.total, name = pending.name }
			cancelled = nil
			pending = nil
			AddUIDB.flightNow = {
				from = flight.from, to = flight.to, name = flight.name, total = flight.total,
				started = Now(), who = CharKey(),
			}
			if BarEnabled() then ShowBar() end
		end
	elseif event == "PLAYER_CONTROL_GAINED" then
		-- 控制权恢复可能是落地，也可能是跨图的中转：等 0.5 秒让飞行标志落定再判断
		if not flight then return end
		if C_Timer and C_Timer.After then
			C_Timer.After(0.5, function()
				if flight and OnTaxi() ~= true then FinishFlight() end
			end)
		else
			FinishFlight()
		end
	end
end)

---------------------------------------------------------------------------
-- 调试命令：/fttest [秒] 预览进度条，/ftnow 打印状态（测完可删）
---------------------------------------------------------------------------

SLASH_ADDUIFLIGHTNOW1 = "/ftnow"
SlashCmdList.ADDUIFLIGHTNOW = function()
	if not InitDB() then return end
	print("|cff69ccf0FlightTime 诊断|r")
	print("  Now() =", tostring(Now()))
	print("  CharKey() =", tostring(CharKey()))
	print("  OnTaxi() =", tostring(OnTaxi()))
	print("  flight =", tostring(flight and (tostring(flight.from) .. ">" .. tostring(flight.to))))
	local saved = AddUIDB.flightNow
	if type(saved) == "table" then
		for k, v in pairs(saved) do
			print("  flightNow." .. k .. " =", tostring(v))
		end
	else
		print("  flightNow =", tostring(saved))
	end
end

SLASH_ADDUIFLIGHTTEST1 = "/fttest"
SlashCmdList.ADDUIFLIGHTTEST = function(msg)
	if not InitDB() then return end
	if flight then
		flight = nil
		HideBar()
		return
	end
	local total = tonumber(msg) or 120
	flight = { from = 0, to = 0, start = GetTime(), total = total, name = "测试", fake = true }
	ShowBar()
end
