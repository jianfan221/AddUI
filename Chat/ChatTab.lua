local _,ns = ...
-------------------------------------
-- 聊天框Tab键切換頻道
-------------------------------------

local IncludeKeywords = {"大脚世界",}
local function checkChannel(id)
    local chanId, chanName = GetChannelName(id)
    if (chanId < 1) then return false end
    if (#IncludeKeywords == 0) then return true end
    for _, word in ipairs(IncludeKeywords) do
        if (strfind(chanName,word)) then return true end
    end
end

local TabChannels = {
    { TypeInfoKey = "SAY", check = false },
	{ TypeInfoKey = "GUILD", check = IsInGuild },					---公会频道
--  { TypeInfoKey = "OFFICER", check = CanEditOfficerNote },		---公会官员频道
    { TypeInfoKey = "PARTY", check = function() return IsInGroup(LE_PARTY_CATEGORY_HOME) end },
    { TypeInfoKey = "RAID", check = function() return IsInRaid(LE_PARTY_CATEGORY_HOME) end },
    { TypeInfoKey = "INSTANCE_CHAT", check = function() return IsInGroup(LE_PARTY_CATEGORY_INSTANCE) end },
    { TypeInfoKey = "CHANNEL1", check = function() return checkChannel(1) end },
    { TypeInfoKey = "CHANNEL2", check = function() return checkChannel(2) end },
    { TypeInfoKey = "CHANNEL3", check = function() return checkChannel(3) end },
    { TypeInfoKey = "CHANNEL4", check = function() return checkChannel(4) end },
    { TypeInfoKey = "CHANNEL5", check = function() return checkChannel(5) end },
    { TypeInfoKey = "CHANNEL6", check = function() return checkChannel(6) end },
    { TypeInfoKey = "CHANNEL7", check = function() return checkChannel(7) end },
    { TypeInfoKey = "CHANNEL8", check = function() return checkChannel(8) end },
    { TypeInfoKey = "CHANNEL9", check = function() return checkChannel(9) end },
}

local function MatchChannel(m, n)
    for i = m, n do
        if (not TabChannels[i].check or TabChannels[i].check()) then
            return i
        end
    end
end

local origCustomTabPressed = ChatEdit_CustomTabPressed

-- 12.0：暴雪 ChatFrameEditBoxMixin:UpdateHeader 收尾要读输入框/标题的 GetRight()/GetLeft() 算宽度再
-- 比较、除 2。控件被标上「秘密锚点」后这些几何 getter 对被污染的插件代码返回秘密值，插件调它必报
-- "attempt to perform arithmetic on a secret number value"。所以几何可读时走暴雪原函数，
-- 几何是秘密值时走下面这份不读几何的替代实现。
local headerMeasure = UIParent:CreateFontString(nil, "BACKGROUND")
headerMeasure:Hide()

local function MeasureTextWidth(header, text)
    local font, size, flags = header:GetFont()
    if not font then
        font, size, flags = ChatFontNormal:GetFont()
    end
    headerMeasure:SetFont(font, size, flags)
    headerMeasure:SetText(text)
    return headerMeasure:GetStringWidth() or 0
end

local function UpdateHeaderWithoutGeometry(self)
    local chatType = self:GetAttribute("chatType")
    if not chatType then return end

    local header = _G[self:GetName().."Header"]
    local headerSuffix = _G[self:GetName().."HeaderSuffix"]
    if not header then return end

    local info, text
    if chatType == "CHANNEL" then
        local localID, channelName, instanceID = GetChannelName(self:GetAttribute("channelTarget") or 0)
        if not channelName then return end
        if instanceID and instanceID > 0 then
            channelName = channelName.." "..instanceID
        end
        info = ChatTypeInfo["CHANNEL"..localID]
        text = format(CHAT_CHANNEL_SEND, localID, channelName)
    else
        info = ChatTypeInfo[chatType]
        text = _G["CHAT_"..chatType.."_SEND"]
    end
    if not info or not text then return end

    header:SetWidth(0)
    header:SetText(text)
    header:SetTextColor(info.r, info.g, info.b)
    if headerSuffix then
        headerSuffix:Hide()
        headerSuffix:SetTextColor(info.r, info.g, info.b)
    end
    self:SetTextColor(info.r, info.g, info.b)
    if self.SetFocusRegionVertexColors then
        self:SetFocusRegionVertexColors(info)
    end
    if self.languageHeader then
        self.languageHeader:Hide()
    end
    self:SetTextInsets(15 + MeasureTextWidth(header, text), 13, 0, 0)
end

local function UpdateHeaderIfPossible(self)
    local left = self:GetLeft()
    if left ~= nil and issecretvalue and issecretvalue(left) then
        UpdateHeaderWithoutGeometry(self)
    elseif type(ChatEdit_UpdateHeader) == "function" then
        securecallfunction(ChatEdit_UpdateHeader, self)
    end
end

-- 覆盖全局而非 hooksecurefunc：OnTabPressed 用 securecall 调它并看返回值决定是否短路暴雪默认逻辑，
-- hooksecurefunc 改不了返回值，会导致 SecureTabPressed 又跑一遍（把以 / 开头的文本当命令补全覆盖掉）
function ChatEdit_CustomTabPressed(self)

    local attr = self:GetAttribute("chatType")
    local cid = self:GetAttribute("channelTarget")
    local pos = 0
    
    -- 处理频道属性
    if (attr == "CHANNEL" and cid) then 
        attr = attr .. cid 
    end
    
    -- 查找当前位置
    for i, v in ipairs(TabChannels) do
        if (v.TypeInfoKey == attr) then 
            pos = i 
            break
        end
    end
	
    -- 查找下一个可用频道
    local idx = MatchChannel(pos + 1, #TabChannels)
    if (not idx) then
        idx = MatchChannel(1, pos - 1)
    end
    
    -- 切换到找到的频道
    if (idx) then
        local channelType = TabChannels[idx].TypeInfoKey
        local i, j = string.find(channelType, "CHANNEL")
        
        if (i) then
            local channelNum = string.sub(channelType, j + 1)
            securecallfunction(self.SetAttribute, self, "channelTarget", tonumber(channelNum))
            securecallfunction(self.SetAttribute, self, "chatType", "CHANNEL")
        else
            securecallfunction(self.SetAttribute, self, "chatType", channelType)
            securecallfunction(self.SetAttribute, self, "channelTarget", nil)
        end
        
        UpdateHeaderIfPossible(self)
        return true
    end

    if (origCustomTabPressed) then
        return origCustomTabPressed(self)
    end
end