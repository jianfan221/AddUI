-- 「全部打开」期间，边收边删已经取完内容的空邮件（只剩信件的那些）。
-- 删除受服务器节流限制，逐封发送并等待上一条命令完成（与暴雪「全部打开」同一套做法，双方的命令靠 IsCommandPending 自然串行）。
local _, ns = ...

local MIN_DELAY = 0.15

local cleaning = false
local opening = false
local elapsed = 0
local deletedCount = 0
local canceled = false

local driver = CreateFrame("Frame")
driver:Hide()

local function IsEmptyDeletable(index)
	if InboxFrame.openMailID == index then return false end
	local _, _, _, _, money, cod, _, itemCount, _, _, _, _, isGM = GetInboxHeaderInfo(index)
	if isGM then return false end
	if (money or 0) > 0 or (cod or 0) > 0 then return false end
	if (itemCount or 0) > 0 then return false end
	return true
end

local function FindNextEmptyDeletable()
	for i = 1, GetInboxNumItems() do
		if IsEmptyDeletable(i) then return i end
	end
end

local function StopCleaning()
	if not cleaning then return end
	cleaning = false
	opening = false
	driver:Hide()
	if deletedCount > 0 then
		local maxPage = math.max(1, math.ceil(GetInboxNumItems() / INBOXITEMS_TO_DISPLAY))
		if InboxFrame.pageNum > maxPage then InboxFrame.pageNum = maxPage end
		InboxFrame:Update()
	end
end

local function StartCleaning()
	if cleaning then return end
	cleaning = true
	elapsed = 0
	deletedCount = 0
	driver:Show()
end

driver:SetScript("OnUpdate", function(self, dt)
	if not MailFrame or not MailFrame:IsShown() then
		StopCleaning()
		return
	end
	elapsed = elapsed + dt
	if elapsed < MIN_DELAY then return end
	if C_Mail.IsCommandPending() then return end
	elapsed = 0
	local index = FindNextEmptyDeletable()
	if not index then
		if not opening then StopCleaning() end
		return
	end
	if InboxItemCanDelete(index) then
		DeleteInboxItem(index)
	else
		ReturnInboxItem(index)
	end
	deletedCount = deletedCount + 1
end)

local cancelEvent = CreateFrame("Frame")
cancelEvent:RegisterEvent("MAIL_OPEN_ALL_CANCELED")
cancelEvent:SetScript("OnEvent", function() canceled = true end)

ns.event("PLAYER_LOGIN", function()
	EventUtil.ContinueOnAddOnLoaded("Blizzard_MailFrame", function()
		hooksecurefunc(OpenAllMail, "StartOpening", function()
			if not (AddUIDB and AddUIDB.mailClean) then return end
			canceled = false
			opening = true
			StartCleaning()
		end)
		hooksecurefunc(OpenAllMail, "StopOpening", function()
			local wasCanceled = canceled
			canceled = false
			opening = false
			if wasCanceled then StopCleaning() end
		end)
		if MailFrame then
			MailFrame:HookScript("OnHide", StopCleaning)
		end
	end)
end)
