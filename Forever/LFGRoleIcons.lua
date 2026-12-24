local _, ns = ...

-- 无限服（Camelot）寻求组队：职责槽位改成「职业色圆底 + 职责小图标」
-- 照正式服 Blizzard_GroupFinder/Mainline/LFGList.lua 的 showClassesByRole 分支复刻
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local ROLE_MICRO_ATLAS = {
	TANK = "groupfinder-icon-role-micro-tank",
	HEALER = "groupfinder-icon-role-micro-heal",
	DAMAGER = "groupfinder-icon-role-micro-dps",
}
-- 暴雪默认画的大职责图标 → 职责名（用来识别每个槽位已经被暴雪放成了哪种职责）
local ROLE_BY_ATLAS = {
	["groupfinder-icon-role-large-tank"] = "TANK",
	["groupfinder-icon-role-large-heal"] = "HEALER",
	["groupfinder-icon-role-large-dps"] = "DAMAGER",
}
-- 自绘圆底 / 职责小图标的尺寸（暴雪图标格是 27×27，圆底缩到 20 才跟原来大图标观感一致）
local CIRCLE_SIZE = 20
local MICRO_SIZE = 16

local atlasExists = {}
local function HasAtlas(name)
	local cached = atlasExists[name]
	if cached == nil then
		cached = (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)) and true or false
		atlasExists[name] = cached
	end
	return cached
end

-- 每个槽位挂两张叠层：圆底（在下）+ 职责小图标（在上），都居中在暴雪图标格上
local function GetOverlays(enumer, icon)
	if not icon.AddUICircle then
		local circle = enumer:CreateTexture(nil, "OVERLAY")
		circle:SetDrawLayer("OVERLAY", 0)
		circle:SetSize(CIRCLE_SIZE, CIRCLE_SIZE)
		circle:SetPoint("CENTER", icon, "CENTER", 0, 0)
		local role = enumer:CreateTexture(nil, "OVERLAY")
		role:SetDrawLayer("OVERLAY", 1)
		role:SetSize(MICRO_SIZE, MICRO_SIZE)
		role:SetPoint("CENTER", icon, "CENTER", 0, 0)
		icon.AddUICircle = circle
		icon.AddUIRole = role
	end
	return icon.AddUICircle, icon.AddUIRole
end

-- 单人流（玩家列表）：「职责：」后面的职责小图标也套上职业色圆底（用该玩家自己的职业色）
local function UpdateSoloRoleIcons(entry, dataDisplay, disabled)
	local solo = dataDisplay.Solo
	if not solo or not solo:IsShown() or not solo.Roles then return end
	local m = C_LFGList.GetSearchResultPlayerInfo(entry.resultID, 1)
	local classFilename = m and m.classFilename
	if classFilename == nil or not canaccessvalue(classFilename) then return end
	local classAtlas = "groupfinder-icon-class-color-" .. string.lower(classFilename)
	if not HasAtlas(classAtlas) then return end

	local alpha = disabled and 0.5 or 1
	for i = 1, #solo.Roles do
		local icon = solo.Roles[i]
		local circle = icon.AddUICircle
		if not circle then
			circle = solo:CreateTexture(nil, "BACKGROUND")
			circle:SetSize(CIRCLE_SIZE, CIRCLE_SIZE)
			circle:SetPoint("CENTER", icon, "CENTER", 0, 0)
			icon.AddUICircle = circle
		end
		if icon:IsShown() then
			icon:SetSize(MICRO_SIZE, MICRO_SIZE)
			circle:SetAtlas(classAtlas, false)
			circle:SetDesaturated(disabled)
			circle:SetAlpha(alpha)
			circle:Show()
		else
			circle:Hide()
		end
	end
end

local function UpdateRoleIcons(entry)
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	local info = entry.resultID and C_LFGList.GetSearchResultInfo(entry.resultID)
	if not info then return end
	local dataDisplay = entry.DataDisplay
	if not dataDisplay then return end

	-- 受限时这些字段是秘密值：读不出就保留暴雪默认显示
	local numMembers = info.numMembers
	local disabled = info.isDelisted
	if not canaccessvalue(numMembers) or not canaccessvalue(disabled) then return end

	-- 单人流走 Solo 显示
	if dataDisplay.Solo and dataDisplay.Solo:IsShown() then
		UpdateSoloRoleIcons(entry, dataDisplay, disabled)
		return
	end

	local enumer = dataDisplay.Enumerate
	if not enumer or not enumer.Icons then return end

	-- 逐成员取职业 + 职责，按职责分桶
	local classesByRole = {TANK = {}, HEALER = {}, DAMAGER = {}}
	for i = 1, numMembers do
		local m = C_LFGList.GetSearchResultPlayerInfo(entry.resultID, i)
		if not m then break end
		local classFilename, role = m.classFilename, m.assignedRole
		if classFilename == nil or role == nil then break end
		if not canaccessvalue(classFilename) or not canaccessvalue(role) then return end
		local list = classesByRole[role]
		if list then list[#list + 1] = classFilename end
	end

	-- 不重排：直接读暴雪已经放好的每个槽位是哪种职责，只把那个图标原地换成职业色圆底
	local alpha = disabled and 0.5 or 1
	local icons = enumer.Icons
	for i = 1, #icons do
		local icon = icons[i]
		local circle, micro = GetOverlays(enumer, icon)
		local role = icon:IsShown() and ROLE_BY_ATLAS[icon:GetAtlas()]
		local list = role and classesByRole[role]
		local classFilename = list and list[1]
		if classFilename then
			table.remove(list, 1)
			local classAtlas = "groupfinder-icon-class-color-" .. string.lower(classFilename)
			local microAtlas = ROLE_MICRO_ATLAS[role]
			if HasAtlas(classAtlas) and microAtlas then
				icon:Hide()
				circle:SetAtlas(classAtlas, false)
				circle:SetDesaturated(disabled)
				circle:SetAlpha(alpha)
				circle:Show()
				micro:SetAtlas(microAtlas, false)
				micro:SetDesaturated(disabled)
				micro:SetAlpha(alpha)
				micro:Show()
			else
				-- 缺职业色图集：保留暴雪的大职责图标
				circle:Hide()
				micro:Hide()
			end
		else
			circle:Hide()
			micro:Hide()
		end
	end
end

local function HookRoleIcons()
	if ns.roleIconsHooked or not LFGBrowseSearchEntry_Update then return end
	ns.roleIconsHooked = true
	ns.hook("LFGBrowseSearchEntry_Update", UpdateRoleIcons)
end

ns.event("ADDON_LOADED", function(event, addon)
	if addon == "Blizzard_GroupFinder_VanillaStyle" then
		HookRoleIcons()
	end
end)
HookRoleIcons()
