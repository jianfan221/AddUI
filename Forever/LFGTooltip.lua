local _, ns = ...

-- 无限服（Camelot）寻求组队：鼠标提示里成员行按「职责 > 职业」排序列出
-- 暴雪原版：人数 <=10 才逐个列成员（API 原顺序）。这里改成 >5 就按我们的规则排序列出，最多列到 40 人
if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end

local MIN_MEMBERS = 5     -- 超过这个人数就按我们的规则排序（<=5 保留暴雪原样）
local MAX_MEMBERS = 40    -- 超过这个人数就不列成员

local ROLE_LARGE_ATLAS = {
	TANK = "groupfinder-icon-role-large-tank",
	HEALER = "groupfinder-icon-role-large-heal",
	DAMAGER = "groupfinder-icon-role-large-dps",
}

-- 排序：先按职责（坦 > 奶 > DPS），同职责内按职业归类
local roleRank = {TANK = 1, HEALER = 2, DAMAGER = 3}

local function MemberRowLevelAndRoleWidth(frame)
	local roleWidth = 0
	for _, icon in ipairs(frame.Roles) do
		if icon:IsShown() then roleWidth = roleWidth + icon:GetWidth() end
	end
	return frame.Level:GetWidth() + 4 + roleWidth
end

local function ExtendTooltipMembers(self, resultID)
	if not (AddUIDB and AddUIDB.lfgEnhance) then return end
	local info = C_LFGList.GetSearchResultInfo(resultID)
	if not info then return end
	local numMembers = info.numMembers
	if not canaccessvalue(numMembers) then return end
	if numMembers <= MIN_MEMBERS or numMembers > MAX_MEMBERS then return end

	-- 收集非队长成员（队长在上面已经单独画了）；受限时是秘密值，读不出就放弃不改
	local members = {}
	for i = 1, numMembers do
		local m = C_LFGList.GetSearchResultPlayerInfo(resultID, i)
		if m then
			local name, classFilename, level, role, isLeader = m.name, m.classFilename, m.level, m.assignedRole, m.isLeader
			if not canaccessvalue(name) or not canaccessvalue(classFilename) or not canaccessvalue(level) or not canaccessvalue(role) or not canaccessvalue(isLeader) then
				return
			end
			if name and not isLeader then
				members[#members + 1] = {name = name, class = classFilename, level = level, role = role}
			end
		end
	end
	if #members == 0 then return end

	table.sort(members, function(a, b)
		local ar, br = a.role, b.role
		if not canaccessvalue(ar) or not canaccessvalue(br) then return false end
		local ra, rb = roleRank[ar] or 99, roleRank[br] or 99
		if ra ~= rb then return ra < rb end
		local ac, bc = a.class, b.class
		if not canaccessvalue(ac) or not canaccessvalue(bc) then return false end
		return ac < bc
	end)

	-- 暴雪在 <=10 时已按 API 顺序画过成员行，先记下它们的总高度再清掉，然后按我们的顺序重画
	local oldHeight = 0
	for frame in self.memberPool:EnumerateActive() do
		oldHeight = oldHeight + frame:GetHeight()
	end
	self.memberPool:ReleaseAll()

	local lastFrame = self.Leader
	local maxNameWidth = self.Leader:IsShown() and self.Leader.Name:GetWidth() or 0
	local maxLevelRoleWidth = 0
	local addedHeight = 0
	local frames = {}
	for _, m in ipairs(members) do
		local mName, mClass, mLevel, mRole = m.name, m.class, m.level, m.role
		if not canaccessvalue(mName) or not canaccessvalue(mClass) or not canaccessvalue(mLevel) or not canaccessvalue(mRole) then
			return
		end
		local frame = self.memberPool:Acquire()
		local classColor = RAID_CLASS_COLORS[mClass] or NORMAL_FONT_COLOR
		frame.Name:SetWidth(0)
		frame.Name:SetText(mName)
		frame.Name:SetTextColor(classColor.r, classColor.g, classColor.b)
		frame.Level:SetText(LEVEL_ABBR .. " " .. mLevel)
		local roleAtlas = ROLE_LARGE_ATLAS[mRole]
		if roleAtlas then frame.Role:SetAtlas(roleAtlas, false) end
		frame:SetPoint("TOPLEFT", lastFrame, "BOTTOMLEFT", 0, 0)
		frame:Show()
		lastFrame = frame
		frames[#frames + 1] = frame
		maxNameWidth = math.max(maxNameWidth, frame.Name:GetWidth())
		maxLevelRoleWidth = math.max(maxLevelRoleWidth, MemberRowLevelAndRoleWidth(frame))
		addedHeight = addedHeight + frame:GetHeight()
	end

	-- 名字统一宽度，让职责图标对齐
	if maxNameWidth > 0 then
		self.Leader.Name:SetWidth(maxNameWidth)
		for _, frame in ipairs(frames) do frame.Name:SetWidth(maxNameWidth) end
	end

	-- Comment 重新锚到最后一个成员行，下面的成员数/语音/活动等会跟着下移
	self.Comment:SetPoint("TOP", lastFrame, "BOTTOM", 0, -8)
	self:SetHeight(self:GetHeight() + addedHeight - oldHeight)

	-- 成员行更宽时把提示框加宽
	local rowWidth = maxNameWidth + 4 + maxLevelRoleWidth
	if self.LeaderIcon:IsShown() then rowWidth = rowWidth + self.LeaderIcon:GetWidth() end
	if rowWidth > self:GetWidth() - 22 then
		self:SetWidth(rowWidth + 22)
	end
end

local function HookTooltip()
	if ns.lfgTooltipHooked or not LFGBrowseSearchEntryTooltip_UpdateAndShow then return end
	ns.lfgTooltipHooked = true
	ns.hook("LFGBrowseSearchEntryTooltip_UpdateAndShow", ExtendTooltipMembers)
end

ns.event("ADDON_LOADED", function(event, addon)
	if addon == "Blizzard_GroupFinder_VanillaStyle" then
		HookTooltip()
	end
end)
HookTooltip()
