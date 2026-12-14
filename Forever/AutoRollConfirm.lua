-- ROLL 绑定确认自动点「确定」（仅无限服 1.60.1）
-- 需求/贪婪拾取绑定物品时，服务器会要求二次确认（CONFIRM_LOOT_ROLL 弹窗），
-- 这里直接调 ConfirmLootRoll 并关掉弹窗
local _, ns = ...

if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local handled = {}

ns.event("CONFIRM_LOOT_ROLL", function(_, rollID, rollType)
	if not AddUIDB.rollAutoConfirm then return end
	if type(rollID) ~= "number" or type(rollType) ~= "number" then return end
	if handled[rollID] then return end
	handled[rollID] = true
	pcall(ConfirmLootRoll, rollID, rollType)
	if StaticPopup_Hide then pcall(StaticPopup_Hide, "CONFIRM_LOOT_ROLL", rollID) end
end)

ns.event("CANCEL_LOOT_ROLL", function(_, rollID)
	handled[rollID] = nil
end)

ns.event("CANCEL_ALL_LOOT_ROLLS", function()
	wipe(handled)
end)
