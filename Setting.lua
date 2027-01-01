-- Setting.lua：AddUI 新设置界面的标签与设置项（已在 toc 中加载）
-- 本文件只负责：左侧标签项 + 各标签对应的右侧设置项
-- 页面创建 / 左右布局 / 行构建工具 均来自 Setting-Core.lua
-- 用法：ns.AddTab("标签名", function()
--     ns.AddSection("分类标题")
--     ns.AddCheck("名称", "提示", "DB字段"[, 回调(勾选状态)])
--     ns.AddSlider("名称", "提示", min, max, step, "%.0f", "DB字段")
--     ns.AddDropdown("名称", "提示", {{"选项",值},...}, "DB字段"[, 回调(值)])
--     ns.AddTexture("名称", "提示", "DB字段", 纹理表[, 回调(值)])
--     ns.AddCVarCheck("名称", "提示", "CVar名"[, 位索引, 回调])
--     ns.AddCVarSlider("名称", "提示", min, max, step, "%.0f", "CVar名"[, 回调])
--     ns.AddDep("master的DB字段", {"从属DB字段1", "从属DB字段2", ...})
-- end)
local addonName, ns = ...

-- 打开设置界面的 slash 命令（Setting-Core 会动态注册）
ns.opensetting1 = "/ad"
ns.opensetting2 = "/addui"

-- 顶部标题副标题与底部联系信息（AddUI 特有内容，注入给通用模块 Setting-Core）
ns.Subtitle = "|cff00ffd2源生界面增强|r"

-- 底部联系方式文本（核心已不内置，AddUI 直接用 ns.SettingsFrame 创建，锚定底部左侧）
local qqun = ns.SettingsFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
qqun:SetPoint("BOTTOMLEFT", ns.SettingsFrame, "BOTTOMLEFT", 0, -28)
qqun:SetJustifyH("LEFT")
qqun:SetText("简繁:|cff00FFFF32655163@qq.com|r       修改设置后重载生效")


-- ═══════ 界面 ═══════
ns.AddTab("界面", function()
	ns.AddSection("界面模块")
	ns.AddCheck("头像模块", "改变头像样式", "unitf")
	ns.AddCheck("动作条模块", "改变动作条样式", "mmb")
	ns.AddCheck("禁用动作条额外动画", "禁用动作条的施法进度+指向技能圆圈+被断变红", "mmba")
	ns.AddCheck("角色面板耐久", "C键面板装备栏下面的耐久度百分比", "syd")
	ns.AddCheck("角色面板移动速度", "C键角色面板右下显示移动速度,悬停显示奔跑/飞行/游泳速度", "movspeed")
	ns.AddCheck("小地图模块", "方形小地图", "smap")
	ns.AddCheck("小地图图标", "自动排列小地图图标,指向显示+离开时渐隐", "smapicon")
	if select(4, GetBuildInfo()) >= 120000 then
		ns.AddCheck("自身属性框体", "编辑模式拖动位置", "stat")
	end
	ns.AddCheck("右下角信息栏", "右下角显示延迟耐久", "dimi")
	local vopts = { { "中文单位", 1 }, { "英文单位", 2 }, { "暴雪默认", 3 } }
	ns.AddDropdown("数值单位", "数值单位", vopts, "value")

end)

-- ═══════ 战斗 ═══════
ns.AddTab("战斗", function()
	ns.AddSection("战斗模块")
	ns.AddCheck("进入战斗提示", "屏幕中间进入脱离战斗提示", "comb")
	ns.AddCheck("承受伤害提示", "自己承受伤害/治疗时在右侧滚动显示数字,编辑模式拖动位置,改动需/reload", "lightCT")
	ns.AddCheck("打断记录", "小队打断记录,只记录打断成功的人,持续20秒,编辑模式拖动位置", "interrupt")
	ns.AddCheck("被骗断语音提醒", "按下打断技能后没打断到目标时播放提示音", "interruptAlert")
	ns.AddCheck("聊天框战斗战复计时器", "聊天框右上角战斗战复计时器,战复在编辑模式拖动", "chatCombatTimer")
end)

-- ═══════ 冷却与伤害 ═══════
ns.AddTab("冷却与伤害", function()
	ns.AddSection("冷却管理器")
	ns.AddCheck("冷却管理器美化", "冷却管理器美化", "cdset")
	ns.AddCheck("冷却管理器居中对齐", "冷却管理器居中对齐,饰品药水BUFF整合", "cdcenter")
	ns.AddButton("自身BUFF列表", "打开自身BUFF监控法术列表\n冷却管理器标题栏或编辑模式下右键自身BUFF框体也可打开", function()
		ns.OpenSelfBuffAuraList()
	end)

	ns.AddSection("伤害统计")
	ns.AddCheck("伤害统计样式美化", "伤害统计样式美化", "setdama")
	ns.AddCheck("伤害统计自动对齐", "伤害统计自动对齐", "poidama")
	ns.AddCheck("伤害统计数值简化", "伤害统计数值简化", "valueda")
	ns.AddCheck("大秘境重置伤害统计", "大秘境开始时重置伤害统计", "MDRedamage")
end)

ns.AddTab("团队框架", function()
	ns.AddSection("团队框架")
	ns.AddCheck("团队框架职责图标", "团队框架职责图标更换为自定义材质", "raidRoleIcon")
	ns.AddCheck("团队框架鼠标指向边框", "鼠标指向团队/小队框体时显示边框", "raidMouseHighlight")
	ns.AddCheck("团队框架吸收盾", "团队框架显示治疗吸奶盾和普通吸收盾", "raidabsorb")
	ns.AddCheck("团队框架减伤监控", "团队框架中间减伤使用自建,可以自定义id(插件预设),可以同时显示多个\n若要关闭使用系统自带,需要开启ESC-界面-重要防御技能居中", "raidframeDefense")
end)

-- ═══════ 职业 ═══════
ns.AddTab("职业", function()
	ns.AddSection("法师")
	ns.AddCheck("奥术涌动倒数", "奥术涌动结束提前4秒声音提醒", "mageCountdown")
	if WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then
		ns.AddCheck("取消操控按钮", "BUFF栏左侧取消操控时间的按钮", "cancelAuraBtn")
	end
	ns.AddSection("萨满")
	ns.AddCheck("升腾倒数", "萨满升腾结束提前4秒声音提醒", "shamanCountdown")
	ns.AddCheck("自然守护者冷却", "小队在队伍旁,团队在编辑模式调位置", "shamanGuardianCountdown")
	ns.AddCheck("雷霆之爪冷却", "自然守护者左侧显示雷霆之爪图标与冷却", "shamanThunderClaw")
	ns.AddDep("shamanGuardianCountdown", {"shamanThunderClaw"})
	ns.AddCheck("动作条图标切换", "施放流电炽焰把熔岩爆裂的图标替换成净化烈焰", "shamanIconSwap")
	ns.AddSection("盗贼")
	local function rogueLive()
		if ns.RogueDotGridRefresh then ns.RogueDotGridRefresh() end
	end
	ns.AddCheck("奇袭DOT网格", "监控附近敌方姓名板,锁喉+割裂双DOT齐全变红,编辑模式拖动位置\n仅奇袭天赋生效,总开关改动需/reload", "rogueDotGrid")
	ns.AddCheck("只监控战斗中的怪", "只显示已上仇恨列表 或 正在战斗的怪(含消失后DOT还在的)", "rogueDotGridThreatOnly", rogueLive)
	ns.AddCheck("最小剩余时间倒数", "格子里显示两个DOT中最早到期那个的剩余时间", "rogueDotGridTimer", rogueLive)
	ns.AddSlider("格子大小", "网格方块边长", 8, 30, 1, "%d", "rogueDotGridCell", rogueLive)
	ns.AddDep("rogueDotGrid", {"rogueDotGridThreatOnly", "rogueDotGridTimer", "rogueDotGridCell"})
end)

-- ═══════ 聊天 ═══════
ns.AddTab("聊天", function()
	ns.AddSection("聊天")
	ns.AddCheck("聊天窗模块", "聊天窗口样式,tab可以切换聊天频道", "chatm")
	ns.AddCheck("聊天频道按钮", "提供一行可以切换频道的按钮", "chatb")
	ns.AddCheck("Log快捷开关", "聊天按钮后面的log按钮", "lotbnt")
	ns.AddDep("chatb", {"lotbnt" })
	ns.AddCheck("好友列表搜索", "此功能会导致不能传送家宅好友", "Friend")

	ns.AddSection("组队")
	ns.AddCheck("密语自动邀请", "别人密你123或者.组.会自动邀请,支持战网密语", "zu")
	ns.AddCheck("LFG增强", "预创建双击申请,自动邀请,自动进组 如果你用集合石,此项自动失效", "lfgkg")
end)

-- ═══════ 任务 ═══════
ns.AddTab("任务", function()
	ns.AddSection("任务")
	ns.AddCheck("任务功能总开关", "关闭后任务通报与自动交接都不生效，任务追踪框标题栏对应勾选框也不会创建", "autoQuestMaster")
	ns.AddCheck("任务物品放左边", "把任务追踪里的任务物品图标移到左侧并放大", "questItemLeft")
end)

-- ═══════ 其他 ═══════
ns.AddTab("其他", function()
	ns.AddSection("其他功能")
	ns.AddCheck("CVAR自动设置", "自动配置部分CVAR,大部分已移动至/sd命令", "cvar")
	ns.AddCheck("自动卖灰", "自动卖垃圾", "mh")
	ns.AddCheck("自动修理", "打开商人时自动修理装备,优先使用公会修理", "repair")
	ns.AddCheck("快速拾取", "增加拾取速度", "sq")
	if WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then
		ns.AddCheck("装备一键选择器", "一键需求/贪婪/放弃全部装备", "autoloot")
	end

	ns.AddSection("右键菜单")
	ns.AddCheck("Warcraft Logs", "玩家右键菜单里显示 WCL 链接,关闭后不显示", "wcl")
	ns.AddCheck("Raider.IO", "玩家右键菜单里显示 Raider.IO 链接,关闭后不显示", "rio")

	ns.AddSection("钓鱼")
	ns.AddCheck("钓鱼音效增强", "钓鱼时将音效音量临时提升至100%，结束后恢复", "fishingSound", function()
		if ns.UpdateFishingSounds then ns.UpdateFishingSounds() end
	end)

	ns.AddSection("邮箱")
	ns.AddCheck("全部打开时清理空邮件", "点击「全部打开」收附件时，顺手删掉已经取空、只剩信件的邮件", "mailClean")

	ns.AddSection("鼠标提示")
	local fopts = { { "鼠标提示:跟随", 1 }, { "鼠标提示:不跟随", 0 }, { "鼠标提示:非战斗跟随", 2 }, { "鼠标提示:禁用", 3 } }
	ns.AddDropdown("鼠标提示跟随方式", "鼠标提示跟随方式", fopts, "ftip")
end)

-- ═══════ 施法条 ═══════
ns.AddTab("施法条", function()
	ns.AddSection("施法条")
	ns.AddCheck("施法条模块", "改变施法条样式", "cast")
	ns.AddCheck("自定义施法条材质", "需启用施法条模块", "SCastTexture")
	ns.AddTexture("施法条材质", "施法条材质选择", "CastTexture", ns.CastBarTextrue)
	ns.AddSlider("施法条宽度", "施法条宽度", 200, 400, 1, "%d", "castWidth")
	ns.AddSlider("施法条高度", "施法条高度", 10, 40, 1, "%d", "castHeight")
	ns.AddSlider("施法序列延迟", "施法序列延迟", 0, 400, 1, "%d", "SpellQ", function(v)
		SetCVar("SpellQueueWindow", v)
	end)
	-- 施法条模块关闭时，以下从属项禁用
	ns.AddDep("cast", { "SCastTexture", "CastTexture", "castWidth", "castHeight", "SpellQ" })
	ns.AddDep("SCastTexture", { "CastTexture" })
end)

-- ═══════ 无限服 ═══════（仅无限服客户端显示）
if WOW_PROJECT_ID == WOW_PROJECT_CAMELOT then
	ns.AddTab("无限服", function()
		ns.AddSection("角色面板")
		ns.AddCheck("角色面板显示物品等级", "在右侧属性栏顶部显示当前装备等级", "paperDollItemLevel")

		ns.AddSection("好友列表")
		ns.AddCheck("好友列表卡片重新布局", "战网名+角色名一行,等级/职业/种族/阵营一行,位置-服务器一行\n可邀请的好友按钮变绿,不同游戏版本整卡变暗", "friendCard")

		ns.AddSection("寻求组队")
		ns.AddCheck("LFG增强", "备注显示/一键密语/退队按钮/职责图标/成员排序等", "lfgEnhance")
		ns.AddCheck("LFG列表排序", "自己发布的置顶、队伍/个人优先等\n|cffff4040注意|r:战斗中/遭遇战/战场的数据是秘密值,排序会导致报错,届时会暂停列表刷新并清空结果(脱战后自动恢复)\n|cff00ff00介意请关闭|r", "lfgSort")
		ns.AddCheck("本地图求切位面", "寻求组队标题栏右上角「求位面」按钮\n向同图装了「互助切位面」插件的玩家求切位面,对方会自动组你\n进队后3秒自动退队,无冷却", "lfgMapHop", function()
			if ns.RefreshLFGMapHop then ns.RefreshLFGMapHop() end
		end)

		ns.AddSection("战场与坐骑")
		ns.AddCheck("战场入场倒计时", "战场/竞技场弹窗里显示进入战场的剩余秒数", "pvpQueueTimer")
		ns.AddCheck("战场地图点位名称", "大地图里在每个点位图标旁常驻显示名字(不用悬停)\n仅在战场里生效", "battlegroundMapNames", function()
			if ns.RefreshBattlegroundMapNames then ns.RefreshBattlegroundMapNames() end
		end)
		ns.AddCheck("上坐骑自动换速度装", "上坐骑换速度装,下坐骑换回原装备,战斗中脱战后处理\n饰品:胡萝卜固定14号,沙漠玫瑰固定13号;手套:附魔 #930;鞋子:附魔 #464\n不会自动穿未绑定的装绑装备", "mountTrinket", function()
			if ns.UpdateMountTrinket then ns.UpdateMountTrinket() end
		end)

		ns.AddSection("组队拾取")
		ns.AddCheck("ROLL投票人数", "组队ROLL时在需求/贪婪/放弃按钮上显示已投人数,悬停显示具体名字", "rollVotes")
		ns.AddCheck("自动确认ROLL绑定", "需求/贪婪拾取绑定物品时不再弹「拾取后会绑定」确认框,直接确认", "rollAutoConfirm")
		ns.AddCheck("全需模式", "进入5人本时询问是否全需队\n点「是」则自动需求所有掉落,屏幕顶部出现「退出全需」按钮\n离开5人本自动关闭,也可输入 /allroll 手动弹出询问框", "allNeedGroup", function()
			if ns.RefreshAllNeed then ns.RefreshAllNeed(true) end
		end)

		ns.AddSection("飞行")
		ns.AddCheck("飞行地图显示飞行时间", "飞行地图悬停飞行点显示到达时间\n飞过一次后按实测时长显示,未飞过的按航程估算", "flightTimeMap")
		ns.AddCheck("飞行中显示倒计时", "飞行途中屏幕上方显示到达目的地倒计时进度条", "flightTimeBar", function()
			if ns.RefreshFlightBar then ns.RefreshFlightBar() end
		end)

		ns.AddSection("职业")
		ns.AddCheck("传送按钮", "背包左上角外侧显示传送/传送门按钮", "magePortalBtn", ns.MagePortalRefresh)
		ns.AddCheck("强化风暴打击提醒", "躲闪或招架重置风暴打击冷却时高亮按钮+音效", "shamanStormstrikeAlert")

		ns.AddSection("鼠标提示")
		ns.AddCheck("物品鼠标提示显示装等", "在物品名下方第二行显示物品等级", "itemLevelTip")

		ns.AddSection("聊天")
		ns.AddCheck("聊天刷屏去重", "屏蔽短时间内同一玩家重复刷的同一句话(跨频道)", "chatDedup")
		ns.AddCheck("聊天广告过滤", "消息包含广告关键词时直接屏蔽(关键词表在 Forever/ChatFilter.lua 顶部)", "chatAdFilter")
	end)
end

-- ═══════ 小功能 ═══════
ns.AddTab("小功能", function()
-- 没开关的功能列表（原 Options.lua 的"其他功能"提示）
	if ns.TIPTEXTS and #ns.TIPTEXTS > 0 then
		ns.AddLog(table.concat(ns.TIPTEXTS, "\n"))
	end
end)