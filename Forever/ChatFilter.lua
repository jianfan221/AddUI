-- 无限服（Camelot / 永恒服）专属：屏蔽短时间内同一玩家重复的刷屏（跨频道）
-- 只影响聊天框显示，其他插件注册的 CHAT_MSG_* 事件照常收到
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local WINDOW = 66 -- 秒：同一句在这段时间内只放行一次
local PREFIX_BYTES = 24 -- 只比前 24 字节（≈ 8 个汉字 / 24 个英文字符），改尾巴规避重复检测的刷屏也能拦

-- 综合 / 交易 / 大脚世界频道 都是 CHAT_MSG_CHANNEL，一次注册全包；含 SAY（说）、YELL（喊）与 EMOTE（表情）
local eventList = {
	"CHAT_MSG_CHANNEL",
	"CHAT_MSG_YELL",
	"CHAT_MSG_SAY",
	"CHAT_MSG_EMOTE",
}

-- 广告过滤关键词（消息里只要包含其中任意一个就整条屏蔽）。
-- 开关：AddUIDB.chatAdFilter（设置界面 → 无限服 → 聊天）。直接往这个表里加字符串即可
local AD_KEYWORDS = {
	"附魔",
	"FM",
	"全图",
	"打手满",
	"打工满",
	"想提升",
	"1g6",
	"55法",
	"65法",
	"100法",
	"欢迎",
	"马宏",
}

-- 过滤回调是 per-chatframe 的（同一条消息每个聊天框各过一遍），
-- 状态必须按聊天框分开存，否则第二个聊天框会把本该正常显示的这条也吞掉
local state = setmetatable({}, { __mode = "k" }) -- [chatFrame] = { [去重键] = 上次时间 }

-- 不走 ns.MM：AddUI-API 里的 ns.MM 没对 issecretvalue 做 nil 保护，无限服上没有这个函数
local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value) == true
end

local calls = 0 -- 定时清理过期记录，避免长期在线越积越多

local function Filter(chatFrame, event, ...)
	local text, sender, guid = select(1, ...), select(2, ...), select(12, ...)
	if type(text) ~= "string" or type(sender) ~= "string" then return end
	if IsSecret(text) or IsSecret(sender) then return end -- 秘密值不能比较（无限服本来也没有）
	-- 自己说的话不拦：按 GUID 判断（跨服名字带 "-服务器"、重名都不受影响）；拿不到 GUID 就按"不是自己"处理
	if UnitGUID and not IsSecret(guid) and guid and guid ~= "" and guid == UnitGUID("player") then return end

	-- 广告过滤：命中关键词整条丢弃（开关 AddUIDB.chatAdFilter）。两边转小写，不区分大小写
	if AddUIDB and AddUIDB.chatAdFilter then
		local lower = string.lower(text)
		for _, kw in ipairs(AD_KEYWORDS) do
			if string.find(lower, string.lower(kw), 1, true) then
				return true
			end
		end
	end

	-- 刷屏去重（开关 AddUIDB.chatDedup）
	if not (AddUIDB and AddUIDB.chatDedup) then return end

	local cache = state[chatFrame]
	if not cache then
		cache = {}
		state[chatFrame] = cache
	end
	-- 同一玩家 + 前 24 字节前缀相同：不分频道（综合/交易/世界/喊话互通），不同玩家互不影响
	local key = sender .. "|" .. strsub(text, 1, PREFIX_BYTES)
	local now = GetTime()
	if cache[key] and now - cache[key] < WINDOW then
		return true -- 第一返回值为 true = 整条消息丢弃
	end
	cache[key] = now

	calls = calls + 1
	if calls % 500 == 0 then
		for _, c in pairs(state) do
			for k, t in pairs(c) do
				if now - t >= WINDOW then c[k] = nil end
			end
		end
	end
end

for _, event in ipairs(eventList) do
	ChatFrameUtil.AddMessageEventFilter(event, Filter)
end
