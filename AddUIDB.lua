local AddonName,ns = ...
ns.Defaults = {
	Gname = nil, -- 存放插件名（内部字段）

	-- ═══════ 第一列 ═══════
	unitf = true, -- 头像模块
	mmb = true, -- 动作条模块
	mmba = true, -- 禁用动作条额外动画
	syd = true, -- 角色面板耐久
	smap = true, -- 小地图模块
	smapicon = true, -- 小地图图标
	chatm = true, -- 聊天窗模块
	chatb = true, -- 聊天频道按钮
	Friend = false, -- 好友列表搜索
	mh = true, -- 自动卖灰
	sq = true, -- 快速拾取
	cast = true, -- 施法条模块
	SCastTexture = true, -- 自定义施法条材质

	-- ═══════ 第二列 ═══════
	comb = true, -- 进入战斗提示
	zu = true, -- 密语自动邀请
	lfgkg = true, -- LFG增强
	whoWhisperText = "有空组个,求跨个位面,谢谢", -- 谁列表一键私聊的密语内容（可修改）
	lfgMessageText = "", -- 寻找组队一键私聊的密语内容（可修改）
	raidRoleIcon = true, -- 团队框架职责图标
	raidMouseHighlight = true, -- 团队框架鼠标指向边框
	raidabsorb = true, -- 团队框架吸收盾
	raidframeDefense = true, -- 团队框架减伤监控
	stat = true, -- 自身属性框体
	cdset = true, -- 冷却管理器美化
	cdcenter = true, -- 冷却管理器居中对齐
	MDRedamage = true, -- 大秘境重置伤害统计
	setdama = true, -- 伤害统计样式美化
	poidama = true, -- 伤害统计自动对齐
	valueda = true, -- 伤害统计数值简化

	-- ═══════ 第三列 ═══════
	cvar = true, -- CVAR自动设置
	repair = true, -- 自动修理
	dimi = true, -- 右下角信息栏
	autoloot = true, -- 装备一键选择器(仅正式服)
	rollVotes = true, -- 组队ROLL界面显示需求/贪婪/放弃人数(仅无限服)
	rollAutoConfirm = true, -- ROLL绑定确认自动点确定(仅无限服)
	allNeedGroup = true, -- 全需模式(仅无限服)
	lfgEnhance = true, -- 无限服寻求组队增强(备注/密语/退队按钮/职责图标/鼠标提示成员排序等)
	lfgMapHop = true, -- 无限服寻求组队标题栏「求位面」按钮(本地图求切位面,进队后3秒自动退队)
	lfgSort = true, -- 无限服寻求组队列表排序(受限时注销刷新事件并清空列表,脱限后自动恢复)
	lfgBrowseCategory = 0, -- 无限服寻求组队-浏览面板上次选中的分类ID(0=未选过)
	lfgBrowseActivity = {}, -- 无限服寻求组队-浏览面板上次选中的活动过滤ID列表
	itemLevelTip = true, -- 无限服物品鼠标提示第二行显示物品等级
	paperDollItemLevel = true, -- 无限服角色面板属性栏显示物品等级
	friendCard = true, -- 无限服好友列表(SocialUI)卡片重新布局
	chatDedup = true, -- 无限服聊天刷屏去重(屏蔽短时间内同一玩家重复刷屏)
	chatAdFilter = true, -- 无限服聊天广告过滤(含关键词直接屏蔽)
	lotbnt = true, -- Log快捷开关
	chatCombatTimer = true, -- 聊天框战斗战复计时器
	interrupt = true, -- 打断记录
	interruptAlert = true, -- 被骗断语音提醒
	pvpQueueTimer = true, -- 战场/竞技场确认入场弹窗倒计时
	battlegroundMapNames = true, -- 战场大地图点位名称常显(仅无限服)
	movspeed = true, -- 角色面板移动速度
	wcl = true, -- 右键菜单显示 WCL 链接
	rio = true, -- 右键菜单显示 Raider.IO 链接
	fishingSound = true, -- 钓鱼音效增强
	mountTrinket = true, -- 上坐骑自动换饰品(11122 替换14栏位)
	flightTimeMap = true, -- 飞行地图节点悬停显示飞行时间(仅无限服，飞一次自动学习)
	flightTimeBar = true, -- 飞行中屏幕显示到达倒计时进度条(仅无限服)

	-- ═══════ 下拉菜单 & 滑条 ═══════
	CastTexture = "Rainbow", -- 施法条材质（下拉菜单选择）
	castWidth = 260, -- 施法条宽度
	castHeight = 20, -- 施法条高度
	SpellQ = 200, -- 施法序列延迟
	ftip = 1, -- 鼠标提示跟随方式（下拉菜单）
	value = 3, -- 数值单位（下拉菜单）

	-- ═══════ 其他辅助功能（未在界面中直接暴露）═══════
	unitbt = true, -- 头像buff
	itembuff = true, -- 伪饰品BUFF监控
	dbm = true, -- DBM相关
	exrt = true, -- ExRT相关
	skada = true, -- Skada相关
	tiny = true, -- TinyDPS相关
	ui = true, -- 系统UI增强
	chat = true, -- 聊天增强
	jbtext = true, -- 职业条文本
	SAT = 10, -- 通用延迟设置
	icon = true, -- 图标模块
	ct = true, -- 计时条模块
	ctp = false, -- 计时条插件选项
	lightCT = false, -- 承受伤害/治疗浮动提示（默认关闭）
	quest = true, -- 任务相关
	minimb = true, -- 小地图迷你按钮
	chatp = true, -- 聊天浮动面板
	stop = true, -- 停止指示器
	sf = true, -- 额外功能开关
	lfgautoinv = true, -- LFG自动邀请
	debuff = false, -- 目标减益显示
	buffcall = true, -- BUFF提醒
	iconcall = true, -- 图标提醒
	sayfocus = false, -- 关注说话
	hpUnits = 1, -- 单位数量
	DungeonBossKill = {}, -- 地城BOSS击杀时间记录（保留，不随恢复默认清除）
	AutoQuestCheck = false, -- 自动交接
	autoQuestMaster = true, -- 任务功能总开关(控制任务通报与自动交接)
	questItemLeft = true, -- 任务物品放左边
	QuestCheck = true, -- 任务进度通报
	AutoLog = false, -- 场景自动开启战斗记录（总开关）
	AutoLogModes = {}, -- 自动开启战斗记录的场景勾选
	AHFavoritesDB = {}, -- 拍卖行收藏夹
	CooldownDate = {}, -- 冷却管理器布局存储
	OpenTalentScale = false, -- 天赋界面小窗缩放

	-- ═══════ 职业 ═══════
	mageCountdown = true, -- 奥术涌动倒数提醒(法师)
	magePortalBtn = true, -- 无限服法师背包旁传送/传送门按钮
	shamanCountdown = true, -- 萨满技能倒数提醒
	shamanGuardianCountdown = true, -- 萨满自然守护者冷却倒数
	shamanThunderClaw = true, -- 萨满雷霆之爪图标（依赖自然守护者）
	shamanIconSwap = true, -- 萨满动作条图标切换
	shamanStormstrikeAlert = true, -- 萨满强化风暴打击重置提醒（仅无限服）
	cancelAuraBtn = true, -- 取消操控按钮(法师)
	rogueDotGrid = true, -- 奇袭DOT网格(盗贼)
	rogueDotGridThreatOnly = true, -- 奇袭DOT网格只监控仇恨列表内的姓名板
	rogueDotGridTimer = true, -- 奇袭DOT网格显示最小剩余时间倒数
	rogueDotGridCell = 20, -- 奇袭DOT网格格子大小
}

ns.CastBarTextrue = {
	["Rainbow"] = "Interface\\Addons\\AddUI\\UI\\Textures\\colorbar.tga",
	["Class-EvokerEbon"] = "Unit_Evoker_EbonMight_Fill",
	["Class-DemonHunter"] = "Unit_DemonHunter_Fury_Fill",
	["Class-Priest"] = "Unit_Priest_Insanity_Fill",
	["Class-Druid"] = "Unit_Druid_AstralPower_Fill",
	["Class-Shaman"] = "Unit_Shaman_Maelstrom_Fill",
	["Class-MonkGreen"] = "Unit_Monk_Stagger_Fill_Green",
	["Class-MonkYellow"] = "Unit_Monk_Stagger_Fill_Yellow",
	["Class-MonkRed"] = "Unit_Monk_Stagger_Fill_Red",

	["!Rurutia01"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia01.tga",
	["!Rurutia02"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia02.tga",
	["!Rurutia03"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia03.tga",
	["!Rurutia04"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia04.tga",
	["!Rurutia05"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia05.tga",
	["!Rurutia06"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia06.tga",
	["!Rurutia07"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia07.tga",
	["!Rurutia08"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia08.tga",
	["!Rurutia09"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia09.tga",
	["!Rurutia10"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia10.tga",
	["!Rurutia11"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia11.tga",
	["!Rurutia12"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia12.tga",
	["!Rurutia13"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia13.tga",
	["!Rurutia14"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia14.tga",
	["!Rurutia15"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia15.tga",
	["!Rurutia16"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia16.tga",
	["!Rurutia17"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia17.tga",
	["!Rurutia18"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia18.tga",
	["!Rurutia19"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia19.tga",
	["!Rurutia20"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia20.tga",
	["!Rurutia21"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia21.tga",
	["!Rurutia22"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia22.tga",
	["!Rurutia23"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia23.tga",
	["!Rurutia24"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia24.tga",
	["!Rurutia25"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia25.tga",
	["!Rurutia26"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia26.tga",
	["!Rurutia27"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia27.tga",
	["!Rurutia28"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia28.tga",
	["!Rurutia29"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\!Rurutia29.tga",
	["BlueDuo"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\BlueDuo.blp",
	["BlueGreeHalf"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\BlueGreeHalf.blp",
	["BlueLavender"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\BlueLavender.blp",
	["BluredRainbow"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\BluredRainbow.blp",
	["MaUI5"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\MaUI5.tga",
	["MaUI6"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\MaUI6.tga",
	["MaUI7"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\MaUI7.tga",
	["Rainbow1"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\Rainbow1.tga",
	["Rainbow2"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\Rainbow2.tga",
	["RedWarning"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\RedWarning.blp",
	["StopLight"] = "Interface\\Addons\\AddUI\\UI\\StatusBar\\StopLight.blp",

	["随机使用材质"] = "",
	--["Hunter"] = "_DemonHunter-DemonicPainBar",
	--["Mana"] = "UI-HUD-UnitFrame-Player-PortraitOff-Bar-Mana",
	--["Rage"] = "UI-HUD-UnitFrame-Player-PortraitOff-Bar-Rage",
	--["Focus"] = "UI-HUD-UnitFrame-Player-PortraitOff-Bar-Focus",
	--["Energy"] = "UI-HUD-UnitFrame-Player-PortraitOff-Bar-Energy",
	--["RunicPower"] = "UI-HUD-UnitFrame-Player-PortraitOff-Bar-RunicPower",
	--["PortraitOn"] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-TempHPLoss",--斜
}
ns.RerollTextrue = {}
for key in pairs(ns.CastBarTextrue) do
	if key ~= "随机使用材质" then
		table.insert(ns.RerollTextrue, key)
	end
end

----------ONLOAD EVENT---------
local loadFrame = CreateFrame("FRAME"); 
loadFrame:RegisterEvent("ADDON_LOADED"); 
loadFrame:SetScript("OnEvent", function(_, _, addon)
	if addon ~= AddonName then return end
	if type(AddUIDB) ~= "table" then AddUIDB = {} end
	for i, j in pairs(ns.Defaults) do
		if type(j) == "table" then
			if AddUIDB[i] == nil then AddUIDB[i] = {} end
			for k, v in pairs(j) do
				if AddUIDB[i][k] == nil then
					AddUIDB[i][k] = v
				end
			end
		else
			if AddUIDB[i] == nil then AddUIDB[i] = j end
		end
	end
	ns.DB = AddUIDB
end)
----------------------------------