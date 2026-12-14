local _,ns = ...

SetCVar("overrideArchive", 0) --和谐国服  1:开启      0:关闭
--[重载命令] 
ns.tips("重载快捷命令/rl或/aa")
SlashCmdList["RELOADUI"] = function() ReloadUI() end 
SLASH_RELOADUI1 = "/rl"
SLASH_RELOADUI2 = "/aa"


ns.tips("倒计时置顶防止被钥匙框体遮挡")
ns.event('START_TIMER', function()
	if InCombatLockdown() then return end
	if not TimerTrackerTimer1 then return end
	TimerTrackerTimer1:SetFrameStrata("TOOLTIP")
end)
ns.tips("就位确认置顶防止被钥匙框体遮挡")
ns.event('READY_CHECK', function()
	if InCombatLockdown() then return end
	ReadyCheckFrame:SetFrameStrata("TOOLTIP")
end)

ns.tips("区域文字鼠标穿透(大秘境开门快速选怪会碍事)")
--会自己消失的提示(区域文字等)一律穿透;不会自动消失、要玩家手动点的提示(积分板/点击展开的场景横幅)
--整棵保留鼠标,否则它和它下面那个大 CLOSE 都点不动
--⚠️ 别改成用 IsObjectType/GetObjectType/GetName 判断类型(返回值可能是秘密值,插件里 if 会报错),
--  frame.Click 这类鸭子类型也不行(widget 方法表共用,非按钮也索引得到,会导致全部跳过、穿透失效)
local function SetToastMousePassthrough(frame)
	if not frame then return end
	if frame == EventToastManagerFrame.HideButton then return end
	if frame.hideAutomatically == false then return end
	frame:EnableMouse(false)
	for i = 1, frame:GetNumChildren() do
		SetToastMousePassthrough(select(i, frame:GetChildren()))
	end
end
if EventToastManagerFrame then
	SetToastMousePassthrough(EventToastManagerFrame)
	hooksecurefunc(EventToastManagerFrame, "DisplayToast", function(self)
		SetToastMousePassthrough(self)
	end)
end


ns.tips("聊天反和谐")
local function fuckyou()
--ConsoleExec("portal TW")
ConsoleExec("profanityFilter 0")
end
ns.event("ADDON_LOADED", fuckyou)

--9.1反和谐好友不能组队https://bbs.nga.cn/read.php?&tid=27432996
--⚠️ 新版好友列表（SocialUI）客户端禁用：往 C_BattleNet 命名空间写字段会把整张 API 表染脏（taint），
--   暴雪自己的 FriendsListSocialViewMixin:Refresh → C_BattleNet.SearchFriends
--   （HasRestrictions 保护函数）就会在污染执行下被拦，报 ADDON_ACTION_FORBIDDEN 并栽赃 AddUI。
--   要恢复跨区域好友组队只能改 UI 层（hook 卡片按钮），不能改 API 表。
--⚠️ 判定用 SocialUIFrame 是否存在，不要用构建号：无限服 1.60.x（70338）和正式服 12.1.5（120105）
--   都是新好友列表，构建号一个小于 120000、一个大于，按版本判断会漏掉无限服。
if not SocialUIFrame then
	local pre = C_BattleNet.GetFriendGameAccountInfo
	C_BattleNet.GetFriendGameAccountInfo = function(...)
		local gameAccountInfo = pre(...)
		gameAccountInfo.isInCurrentRegion = true
		return gameAccountInfo;
	end
end

ns.tips("重置喊话")
ns.event('CHAT_MSG_SYSTEM', function(event, msg)
	if ns.MM(msg) then return end
	if (msg:lower():match("无法重置") or msg:lower():match("已被重置")) and IsInGroup() and UnitIsGroupLeader("player") then
		C_ChatInfo.SendChatMessage(msg,'PARTY')
	end
end)

--就位声音
ns.event('READY_CHECK', function()
	PlaySoundFile(567478, "Master")
	--PlaySoundFile("Interface\\AddOns\\AddUI\\Func\\call\\准备好了吗.mp3", "Master")
end)

ns.tips("/cd或者/cd 10倒数,/cdd停止倒数")
--倒数/cd默认10秒
SlashCmdList["COUNTDOWN"] = function(msg)
	local num1 = gsub(msg, "(%s*)(%d+)", "%2");
	local number = tonumber(num1);
	if not number then number = 10 end
	if(number and number <= MAX_COUNTDOWN_SECONDS) then
		C_PartyInfo.DoCountdown(number);
	end
end
--停止倒数
SlashCmdList["COUNTDOWNSTOP"] = function()
	C_PartyInfo.DoCountdown(0);
end
SLASH_COUNTDOWNSTOP1 = "/cdd"

ns.tips("地下城页面添加按钮查看低保按钮")
if PVEFrame then
	local clear = CreateFrame("Button", "AddUISaveButton", PVEFrame.NineSlice, "UIPanelButtonTemplate")
	clear:SetText("宏伟宝库奖励")
	clear:SetWidth(110)
	clear:SetHeight(22)
	clear:SetPoint("TOPLEFT", 57, 0)
	clear:SetScript("OnClick", function()
		if (WeeklyRewardsFrame and WeeklyRewardsFrame:IsShown()) then
			HideUIPanel(WeeklyRewardsFrame);
		else
		C_AddOns.LoadAddOn("Blizzard_WeeklyRewards"); WeeklyRewardsFrame:Show()
		end
	end)
end
ns.tips("角色界面创建离开队伍按钮")
local CHLP = CreateFrame("Button", "离开队伍", PaperDollItemsFrame, "UIPanelButtonTemplate")
CHLP:SetText("退队")
CHLP:SetWidth(50)
CHLP:SetHeight(22)
CHLP:SetPoint("BOTTOMLEFT", 7, 9)
CHLP:SetScript("OnClick", function()
	if IsInGroup() then
		UIErrorsFrame:AddExternalWarningMessage(ERR_LEFT_GROUP_YOU)--https://wowpedia.fandom.com/wiki/UI_ERROR_MESSAGE
	end
	C_PartyInfo.LeaveParty()
end)

ns.tips("地下城页面创建离开队伍按钮")
if PVEFrame then
	local LFGLP = CreateFrame("Button", "离开队伍", PVEFrame, "UIPanelButtonTemplate")
	LFGLP:SetText("退队")
	LFGLP:SetWidth(50)
	LFGLP:SetHeight(22)
	LFGLP:SetPoint("BOTTOMLEFT", 10, 10)
	LFGLP:SetScript("OnClick", function()
		if IsInGroup() then
			UIErrorsFrame:AddExternalWarningMessage(ERR_LEFT_GROUP_YOU)--https://wowpedia.fandom.com/wiki/UI_ERROR_MESSAGE
		end
		C_PartyInfo.LeaveParty()
	end)
end

ns.tips("删除自动输入DELETE")--exwind
local DELETE_STR = DELETE_ITEM_CONFIRM_STRING or "DELETE"
local deletePopups = {
    DELETE_GOOD_ITEM        = true,
    DELETE_GOOD_QUEST_ITEM  = true,
    DELETE_QUEST_ITEM       = true,
}
local function FillDeleteText(dialog)
    local editBox = dialog and dialog.GetEditBox and dialog:GetEditBox()
    if editBox then
        editBox:SetText(DELETE_STR)
        editBox:ClearFocus()
    end
end

ns.hook("StaticPopup_Show", function(which, text, text_arg2, data)
	if deletePopups[which] then
		C_Timer.After(0, function()
				FillDeleteText(StaticPopup_FindVisible(which, text))
		end)
	end
end)

--隐藏中间团队拾取框,鼠标会点不动
GroupLootContainer:Hide()

--始终显示额外能量条的数值
ns.hook("UnitPowerBarAlt_SetUp", function(self)
	local statusFrame = self.statusFrame
	if statusFrame.enabled then
		statusFrame:Show()
		statusFrame.Hide = statusFrame.Show
	end
end)

--[网格界面校正] 
SLASH_EA1 = "/ab" 

local f

SlashCmdList["EA"] = function()
	if f then
		f:Hide()
		f = nil		
	else
		f = CreateFrame('Frame', nil, UIParent) 
		f:SetAllPoints(UIParent)
		local w = GetScreenWidth() / 64
		local h = GetScreenHeight() / 36
		for i = 0, 64 do
			local t = f:CreateTexture(nil, 'BACKGROUND')
			if i == 32 then
				t:SetColorTexture(1, 0, 0, 0.5)
			else
				t:SetColorTexture(0, 0, 0, 0.5)
			end
			t:SetPoint('TOPLEFT', f, 'TOPLEFT', i * w - 1, 0)
			t:SetPoint('BOTTOMRIGHT', f, 'BOTTOMLEFT', i * w + 1, 0)
		end
		for i = 0, 36 do
			local t = f:CreateTexture(nil, 'BACKGROUND')
			if i == 18 then
				t:SetColorTexture(1, 0, 0, 0.5)
			else
				t:SetColorTexture(0, 0, 0, 0.5)
			end
			t:SetPoint('TOPLEFT', f, 'TOPLEFT', 0, -i * h + 1)
			t:SetPoint('BOTTOMRIGHT', f, 'TOPRIGHT', 0, -i * h - 1)
		end	
	end
end

--预创建报错http://bbs.ngacn.cc/read.php?&tid=12561149&pid=245895632&to=1
if GetLocale() == "zhCN" then 
StaticPopupDialogs["LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS"] = { 
text = "针对此项活动，你的队伍人数已满，将被移出列表。", 
button1 = OKAY, 
timeout = 0, 
whileDead = 1, 
preferredIndex = 3 
} 
end
--社区报错--eke提供
GuildControlUIRankSettingsFrameRosterLabel = CreateFrame("Frame")
GuildControlUIRankSettingsFrameRosterLabel:Hide()
ns.tips("隐藏系统自带的界面NPC对话框")
-- TalkingHeadUI 属于 Blizzard_FrameXML 常驻加载,直接取消事件即可
if TalkingHeadFrame then
	TalkingHeadFrame:UnregisterAllEvents()
end


local sessionGuildRepair = 0                                  -- 本次登录已使用的公修总额
ns.event("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloading)
	if isInitialLogin or isReloading then
		sessionGuildRepair = 0
	end
	if IsInGuild() then
		QueryGuildBankTab(1)
		local cost = GetRepairAllCost()                      -- 修理总费用
		local gbwm = GetGuildBankWithdrawMoney()             -- 公会银行每日可取上限
		local gbk = GetGuildBankMoney()                      -- 公会银行总金额
		local canGuildRepair = CanGuildBankRepair()          -- 是否允许公会修理
	end
end)
ns.event("MERCHANT_SHOW", function()
	if not ns.DB or not ns.DB.repair then return end
	if not CanMerchantRepair() then return end
	local cost = GetRepairAllCost()                          -- 修理总费用
	if not cost or cost <= 0 then return end

	local canGuildRepair = IsInGuild() and CanGuildBankRepair() -- 是否允许公会修理
	local gbk, gbwm
	-- 优先公会修理
	if canGuildRepair then
		QueryGuildBankTab(1)                                 -- 确保公会银行数据是最新的
		gbwm = GetGuildBankWithdrawMoney()                   -- 公会银行每日可取上限（固定值，不会减少）
		gbk = GetGuildBankMoney()                            -- 公会银行总金额（真空或数据未到都返回 0）
		local dailyRemaining = math.max(0, gbwm - sessionGuildRepair)
		-- gbk 为 0 时无法区分"公会银行真的没钱"和"数据还没到"，都先试公修；
		-- 公修失败客户端不报错、也不修理，所以要靠修完后的剩余费用来判定是否真的成功
		if dailyRemaining >= cost and (gbk == 0 or gbk >= cost) then
			RepairAllItems(true)
			C_Timer.After(0.5, function()
				local left = GetRepairAllCost()              -- 剩余修理费
				if left and left <= 0 then
					-- 公修成功
					PlaySound("7994")
					sessionGuildRepair = sessionGuildRepair + cost
					print("|cff00FFFF本次使用公会维修：|r"..C_CurrencyInfo.GetCoinTextureString(cost))
					local newGbk = GetGuildBankMoney()
					local newDailyRemaining = math.max(0, gbwm - sessionGuildRepair)
					local remaining = newGbk > 0 and math.min(newGbk, newDailyRemaining) or newDailyRemaining
					print("剩余可用公修：".. C_CurrencyInfo.GetCoinTextureString(remaining))
					return
				end
				-- 公修没生效（公会银行没钱 / 每日限额已被用掉），改为自费
				if GetMoney() > left then
					PlaySound("7994")
					RepairAllItems()
					print("|cffFF9900未使用公会修理: |r公会银行余额不足")
					print("|cffFF0000自费修理：|r"..C_CurrencyInfo.GetCoinTextureString(left))
				else
					print("|cff99CCFF".."没钱修装备了。".."|r")
				end
			end)
			return
		end
	end

	-- 公会修理不可用时，自费修理
	local money = GetMoney()                                 -- 玩家当前的金钱
	if money > cost then
		PlaySound("7994")
		RepairAllItems()
		local reason
		if not IsInGuild() then
			reason = "未加入公会"
		elseif not canGuildRepair then
			reason = "无权限"
		elseif gbk and gbk > 0 and gbk < cost then
			reason = "公会银行余额不足"
		else
			reason = "公会每日修理限额不足"
		end
		print("|cffFF9900未使用公会修理: |r"..reason)
		print("|cffFF0000自费修理：|r"..C_CurrencyInfo.GetCoinTextureString(cost))
	else
		print("|cff99CCFF".."没钱修装备了。".."|r")
	end
end)