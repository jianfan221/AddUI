-- 全需模式（仅无限服 1.60.1）
-- 进入 5 人本时询问「进入的是全需队吗」，点是则自动需求所有掉落，
-- 屏幕正上方贴边出现「退出全需」按钮；离开 5 人本自动取消
-- 手动触发：/allroll 弹出「全需队」询问框
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local allNeed = false -- 当前是否处于全需模式
local asked = false -- 本次进入 5 人本是否已询问过
local SetAllNeed

-- 屏幕正上方贴边的「退出全需」按钮
local exitBtn = CreateFrame("Button", "AddUIAllNeedExit", UIParent, "UIPanelButtonTemplate")
exitBtn:SetSize(110, 22)
exitBtn:SetPoint("TOP", UIParent, "TOP", 0, 0)
exitBtn:SetFrameStrata("HIGH")
exitBtn:SetText("退出全需")
exitBtn:Hide()
exitBtn:SetScript("OnClick", function() SetAllNeed(false) end)

SetAllNeed = function(on)
	allNeed = on and true or false
	exitBtn:SetShown(allNeed)
end

local function Is5Man()
	if not IsInInstance() then return false end
	local _, kind = GetInstanceInfo()
	return kind == "party"
end

local function InParty()
	return GetNumSubgroupMembers and GetNumSubgroupMembers() > 0
end

-- 进入 5 人本时的询问框（自建，不依赖可能在 1.60.1 按需加载的 StaticPopup）
local askFrame = CreateFrame("Frame", "AddUIAllNeedAsk", UIParent, "BasicFrameTemplate")
askFrame:SetSize(280, 122)
askFrame:SetPoint("TOP", UIParent, "TOP", 0, 0)
askFrame:SetFrameStrata("DIALOG")
askFrame.title = askFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
askFrame.title:SetPoint("CENTER", askFrame.TitleBg, "CENTER", 0, 0)
askFrame.title:SetText("全需队")

local askText = askFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
askText:SetPoint("TOP", askFrame, "TOP", 0, -34)
askText:SetWidth(250)
askText:SetJustifyH("CENTER")
askText:SetText("进入的是全需队吗？\n点「是」将自动需求所有掉落")

local yesBtn = CreateFrame("Button", nil, askFrame, "UIPanelButtonTemplate")
yesBtn:SetSize(90, 22)
yesBtn:SetPoint("BOTTOMRIGHT", askFrame, "BOTTOM", -12, 14)
yesBtn:SetText(YES)
yesBtn:SetScript("OnClick", function()
	askFrame:Hide()
	SetAllNeed(true)
end)

local noBtn = CreateFrame("Button", nil, askFrame, "UIPanelButtonTemplate")
noBtn:SetSize(90, 22)
noBtn:SetPoint("BOTTOMLEFT", askFrame, "BOTTOM", 12, 14)
noBtn:SetText(NO)
noBtn:SetScript("OnClick", function() askFrame:Hide() end)
askFrame:Hide()

local function Update()
	-- 总开关关闭：取消全需并收起询问
	if not AddUIDB.allNeedGroup then
		SetAllNeed(false)
		asked = false
		askFrame:Hide()
		return
	end

	if Is5Man() and InParty() then
		-- 每次进入副本只询问一次；已经是全需状态就不问
		if not allNeed and not asked then
			asked = true
			askFrame:Show()
		end
	else
		-- 不在 5 人本（或没组队）：自动取消，并允许下次进入时再次询问
		SetAllNeed(false)
		asked = false
		askFrame:Hide()
	end
end

ns.RefreshAllNeed = function(reset)
	if reset then asked = false end
	Update()
end

ns.event("ZONE_CHANGED_NEW_AREA", Update)
ns.event("PLAYER_ENTERING_WORLD", Update)
ns.event("GROUP_ROSTER_UPDATE", Update)

-- 全需模式下自动需求所有掉落
ns.event("START_LOOT_ROLL", function(_, rollID)
	if not allNeed or not AddUIDB.allNeedGroup then return end
	if type(rollID) ~= "number" then return end
	RollOnLoot(rollID, 1) -- 1 = 需求
end)

-- 需求拾取绑定物品时的二次确认，自动点确定（不依赖「自动确认ROLL绑定」开关）
ns.event("CONFIRM_LOOT_ROLL", function(_, rollID, rollType)
	if not allNeed or not AddUIDB.allNeedGroup then return end
	if type(rollID) ~= "number" then return end
	if type(rollType) ~= "number" then rollType = 1 end
	pcall(ConfirmLootRoll, rollID, rollType)
end)

-- 手动触发：/allroll 弹出「全需队」询问框
SLASH_ALLROLL1 = "/allroll"
SlashCmdList.ALLROLL = function()
	if not AddUIDB.allNeedGroup then
		print("|cff69ccf0AddUI|r 全需模式总开关已关闭，请先在设置中开启")
		return
	end
	asked = true -- 手动弹出过，本次进本不再自动询问
	askFrame:Show()
end
