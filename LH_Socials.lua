local addonName = ...
local Addon = {}
LH_Socials = Addon

local PANEL_WIDTH = 310
local ROW_HEIGHT = 20
local MAX_ROWS = 20
local EDGE_LENGTH = 104
local EDGE_THICKNESS = 4
local HEADER_HEIGHT = 77
local DEFAULT_COLOR = { r = 0.75, g = 0.56, b = 0.16 }
local members, filteredMembers, rows = {}, {}, {}
local offset = 0
local bar, panel, header, countText, filterBox, upArrow, downArrow
local headerButtons = {}
local dragging, mouseClock = false, 0
local lastMouseX, lastMouseY

local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffc65bLH Socials|r: " .. message)
end

local function Accessible(value)
    return value ~= nil and (not canaccessvalue or canaccessvalue(value))
end

local function SortMembers()
    local key = LH_SocialsDB.sortKey
    local ascending = LH_SocialsDB.sortAscending
    table.sort(members, function(a, b)
        local first, second
        if key == "level" then
            first, second = a.level or -1, b.level or -1
        elseif key == "zone" then
            first, second = (a.zone or ""):lower(), (b.zone or ""):lower()
        else
            first, second = a.name:lower(), b.name:lower()
        end
        if first == second then return a.name:lower() < b.name:lower() end
        if ascending then return first < second end
        return first > second
    end)
end

local function UpdateHeaders()
    for key, button in pairs(headerButtons) do
        button.text:SetText(button.label .. (LH_SocialsDB.sortKey == key and (LH_SocialsDB.sortAscending and " ^" or " v") or ""))
    end
end

local function CursorInside(frame)
    if not frame or not frame:IsShown() then return false end
    local x, y = GetCursorPosition()
    local scale = frame:GetEffectiveScale()
    x, y = x / scale, y / scale
    local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    return left and right and bottom and top and x >= left and x <= right and y >= bottom and y <= top
end

local function ShowMemberTooltip(row)
    local member = row.member
    if not member or not GameTooltip then return end
    GameTooltip:SetOwner(row, LH_SocialsDB.edge == "RIGHT" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:AddLine(member.name)
    GameTooltip:AddLine(member.rank or "")

    local className, raceName = member.className, nil
    if member.guid and GetPlayerInfoByGUID then
        local guidClass, _, guidRace = GetPlayerInfoByGUID(member.guid)
        if Accessible(guidClass) then className = guidClass end
        if Accessible(guidRace) then raceName = guidRace end
    end
    local highlight = HIGHLIGHT_FONT_COLOR
    local hr, hg, hb = highlight and highlight.r or 1, highlight and highlight.g or 1, highlight and highlight.b or 1
    if member.level and className then
        local description
        if raceName and COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT then
            description = COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT:format(member.level, raceName, className)
        elseif raceName then
            description = string.format("%s %s %s", member.level, raceName, className)
        else
            description = string.format("%s %s", member.level, className)
        end
        GameTooltip:AddLine(description, hr, hg, hb, true)
    end
    if member.zone and member.zone ~= "" then GameTooltip:AddLine(member.zone, hr, hg, hb, true) end
    if member.note and member.note ~= "" then
        local normal = NORMAL_FONT_COLOR
        local nr, ng, nb = normal and normal.r or 1, normal and normal.g or 0.82, normal and normal.b or 0
        local note = COMMUNITY_MEMBER_NOTE_FORMAT and COMMUNITY_MEMBER_NOTE_FORMAT:format(member.note) or ("Note: " .. member.note)
        GameTooltip:AddLine(note, nr, ng, nb, true)
    end
    GameTooltip:Show()
end

local function Layout()
    if not bar or not panel then return end
    local edge = LH_SocialsDB.edge
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local horizontal = edge == "TOP" or edge == "BOTTOM"
    bar:SetSize(horizontal and EDGE_LENGTH or EDGE_THICKNESS, horizontal and EDGE_THICKNESS or EDGE_LENGTH)
    bar:ClearAllPoints()
    local span = horizontal and width or height
    local half = EDGE_LENGTH / 2
    local position = Clamp((LH_SocialsDB.position or 0.5) * span, half, span - half)
    if edge == "TOP" then
        bar:SetPoint("TOP", UIParent, "TOPLEFT", position, 0)
    elseif edge == "BOTTOM" then
        bar:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", position, 0)
    elseif edge == "LEFT" then
        bar:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, position)
    else
        bar:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, position)
    end
    panel:ClearAllPoints()
    if edge == "TOP" then
        panel:SetPoint("TOP", bar, "BOTTOM", 0, 0)
    elseif edge == "BOTTOM" then
        panel:SetPoint("BOTTOM", bar, "TOP", 0, 0)
    elseif edge == "LEFT" then
        panel:SetPoint("LEFT", bar, "RIGHT", 0, 0)
    else
        panel:SetPoint("RIGHT", bar, "LEFT", 0, 0)
    end
    -- Keep the open roster on screen near corners without moving the docked handle.
    local px = horizontal and position or (edge == "LEFT" and PANEL_WIDTH / 2 or width - PANEL_WIDTH / 2)
    local py = horizontal and (edge == "TOP" and height - panel:GetHeight() / 2 or panel:GetHeight() / 2) or position
    local dx = Clamp(px, PANEL_WIDTH / 2, width - PANEL_WIDTH / 2) - px
    local dy = Clamp(py, panel:GetHeight() / 2, height - panel:GetHeight() / 2) - py
    if dx ~= 0 or dy ~= 0 then
        local point, relative, relativePoint, x, y = panel:GetPoint(1)
        panel:SetPoint(point, relative, relativePoint, x + dx, y + dy)
    end
end

local function FilterMembers()
    wipe(filteredMembers)
    local search = filterBox and filterBox:GetText():lower() or ""
    for _, member in ipairs(members) do
        if search == "" or member.name:lower():find(search, 1, true) then
            filteredMembers[#filteredMembers + 1] = member
        end
    end
end

local function PaintRows()
    local visible = math.min(#filteredMembers, MAX_ROWS)
    offset = Clamp(offset, 0, math.max(0, #filteredMembers - MAX_ROWS))
    panel:SetHeight(HEADER_HEIGHT + math.max(1, visible) * ROW_HEIGHT + 24)
    upArrow:SetShown(offset > 0)
    downArrow:SetShown(offset + MAX_ROWS < #filteredMembers)
    countText:SetText(filterBox and filterBox:GetText() ~= "" and string.format("%d / %d online", #filteredMembers, #members) or string.format("%d online", #members))
    header:SetText(#members == 0 and (IsInGuild() and "No guild members online" or "Not in a guild") or "Guild")
    UpdateHeaders()
    for index, row in ipairs(rows) do
        local member = filteredMembers[index + offset]
        if index <= visible and member then
            row.member = member
            row.level:SetText(member.level or "")
            row.name:SetText(member.name)
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[member.classFile]
            row.name:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
            row.zone:SetText(member.zone or "")
            row:Show()
        else
            row.member = nil
            row:Hide()
        end
        if GameTooltip and GameTooltip:GetOwner() == row then
            if row.member then ShowMemberTooltip(row) else GameTooltip:Hide() end
        end
    end
    Layout()
end

local function UpdateRoster()
    wipe(members)
    if IsInGuild() then
        local total = GetNumGuildMembers() or 0
        for index = 1, total do
            local name, rank, _, level, className, zone, note, _, online, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(index)
            if Accessible(online) and online and Accessible(name) and name ~= "" then
                members[#members + 1] = {
                    name = name,
                    rank = Accessible(rank) and rank or nil,
                    level = Accessible(level) and level or nil,
                    className = Accessible(className) and className or nil,
                    zone = Accessible(zone) and zone or nil,
                    note = Accessible(note) and note or nil,
                    classFile = Accessible(classFile) and classFile or nil,
                    guid = Accessible(guid) and guid or nil,
                }
            end
        end
        SortMembers()
    end
    FilterMembers()
    PaintRows()
end

local function Open()
    if dragging then return end
    lastMouseX, lastMouseY = GetCursorPosition()
    panel:Show()
    UpdateRoster()
    filterBox:SetFocus()
end

local function StopDrag()
    if not dragging then return end
    dragging = false
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    x, y = x / scale, y / scale
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    x, y = Clamp(x, 0, width), Clamp(y, 0, height)
    local nearest = math.min(x, width - x, y, height - y)
    if nearest == x then LH_SocialsDB.edge = "LEFT"
    elseif nearest == width - x then LH_SocialsDB.edge = "RIGHT"
    elseif nearest == y then LH_SocialsDB.edge = "BOTTOM"
    else LH_SocialsDB.edge = "TOP" end
    LH_SocialsDB.position = (LH_SocialsDB.edge == "TOP" or LH_SocialsDB.edge == "BOTTOM") and x / width or y / height
    bar:StopMovingOrSizing()
    Layout()
    Addon:RefreshSettings()
end

local function CreateScrollArrow(parent, direction)
    local arrow = CreateFrame("Frame", nil, parent)
    arrow:SetSize(10, 10)
    if direction == "UP" then
        arrow:SetPoint("TOP", parent, "TOP", 0, -10)
    else
        arrow:SetPoint("BOTTOM", parent, "BOTTOM", 0, 10)
    end
    for row = 1, 5 do
        local strip = arrow:CreateTexture(nil, "OVERLAY")
        strip:SetSize(row * 2, 2)
        strip:SetPoint("TOP", arrow, "TOP", 0, -(direction == "UP" and row - 1 or 5 - row) * 2)
        strip:SetColorTexture(0.9, 0.72, 0.31, 1)
    end
    return arrow
end

local function CreateUI()
    bar = CreateFrame("Frame", "LH_SocialsHandle", UIParent)
    bar:SetFrameStrata("HIGH")
    bar.color = bar:CreateTexture(nil, "BACKGROUND")
    bar.color:SetAllPoints(bar)
    bar.color:SetColorTexture(LH_SocialsDB.color.r, LH_SocialsDB.color.g, LH_SocialsDB.color.b, 1)
    bar:EnableMouse(true)
    bar:SetMovable(not LH_SocialsDB.locked)
    bar:RegisterForDrag("LeftButton")
    bar:SetClampedToScreen(true)
    bar:SetScript("OnEnter", Open)
    bar:SetScript("OnDragStart", function(self)
        if LH_SocialsDB.locked then return end
        dragging = true
        panel:Hide()
        self:StartMoving()
    end)
    bar:SetScript("OnDragStop", StopDrag)

    panel = CreateFrame("Frame", "LH_SocialsPanel", UIParent, "BackdropTemplate")
    panel:SetFrameStrata("LOW")
    panel:SetWidth(PANEL_WIDTH)
    panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    panel:SetBackdropColor(0.02, 0.025, 0.03, 0.88)
    panel:SetBackdropBorderColor(0.65, 0.59, 0.45, 1)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta)
        if #filteredMembers <= MAX_ROWS then return end
        offset = Clamp(offset - delta * 3, 0, #filteredMembers - MAX_ROWS)
        PaintRows()
    end)
    panel:SetScript("OnUpdate", function(_, elapsed)
        mouseClock = mouseClock + elapsed
        if mouseClock < 0.1 then return end
        mouseClock = 0
        local x, y = GetCursorPosition()
        local moved = x ~= lastMouseX or y ~= lastMouseY
        lastMouseX, lastMouseY = x, y
        -- Filtering can shrink the panel away from a stationary cursor.
        if moved and not CursorInside(panel) and not CursorInside(bar) then panel:Hide() end
    end)
    panel:SetScript("OnHide", function()
        if filterBox then
            filterBox:ClearFocus()
            filterBox:SetText("")
        end
    end)
    header = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", 12, -8)
    countText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    countText:SetPoint("TOPRIGHT", -12, -9)
    local filterLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    filterLabel:SetPoint("TOPLEFT", 12, -34)
    filterLabel:SetText("Filter:")
    filterBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    filterBox:SetSize(244, 20)
    filterBox:SetPoint("LEFT", filterLabel, "RIGHT", 12, 0)
    filterBox:SetAutoFocus(false)
    filterBox:SetMaxLetters(100)
    filterBox:SetScript("OnTextChanged", function()
        offset = 0
        FilterMembers()
        PaintRows()
    end)
    filterBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    filterBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    upArrow = CreateScrollArrow(panel, "UP")
    downArrow = CreateScrollArrow(panel, "DOWN")

    for _, item in ipairs({
        { key = "level", label = "Level", left = 8, width = 33, justify = "RIGHT" },
        { key = "name", label = "Name", left = 49, width = 119, justify = "LEFT" },
        { key = "zone", label = "Zone", right = -13, width = 116, justify = "RIGHT" },
    }) do
        local button = CreateFrame("Button", nil, panel)
        button:SetSize(item.width, 20)
        if item.left then button:SetPoint("TOPLEFT", item.left, -54)
        else button:SetPoint("TOPRIGHT", item.right, -54) end
        button.label = item.label
        button.text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        button.text:SetAllPoints(button)
        button.text:SetJustifyH(item.justify)
        local highlight = button:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints(button)
        highlight:SetColorTexture(0.76, 0.62, 0.32, 0.18)
        local key = item.key
        button:SetScript("OnClick", function()
            if LH_SocialsDB.sortKey == key then
                LH_SocialsDB.sortAscending = not LH_SocialsDB.sortAscending
            else
                LH_SocialsDB.sortKey = key
                LH_SocialsDB.sortAscending = key ~= "level"
            end
            offset = 0
            SortMembers()
            FilterMembers()
            PaintRows()
        end)
        headerButtons[key] = button
    end

    for index = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, panel)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 8, -HEADER_HEIGHT - (index - 1) * ROW_HEIGHT)
        row:SetPoint("RIGHT", -8, 0)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta)
            local handler = panel:GetScript("OnMouseWheel")
            if handler then handler(panel, delta) end
        end)
        local highlight = row:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints(row)
        highlight:SetColorTexture(0.76, 0.62, 0.32, 0.18)
        row.level = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.level:SetPoint("LEFT", 5, 0)
        row.level:SetWidth(24)
        row.level:SetJustifyH("RIGHT")
        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", row.level, "RIGHT", 9, 0)
        row.name:SetPoint("RIGHT", row, "RIGHT", -128, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.zone = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.zone:SetPoint("RIGHT", -5, 0)
        row.zone:SetWidth(116)
        row.zone:SetJustifyH("RIGHT")
        row.zone:SetTextColor(0.8, 0.8, 0.8)
        row.zone:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            if self.member and ChatFrame_SendTell then ChatFrame_SendTell(self.member.name) end
        end)
        row:SetScript("OnEnter", ShowMemberTooltip)
        row:SetScript("OnLeave", function(self)
            if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
        end)
        row:SetScript("OnHide", function(self)
            if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
        end)
        rows[index] = row
    end
    PaintRows()
    panel:Hide()
end

function Addon:ResetPosition()
    LH_SocialsDB.edge, LH_SocialsDB.position = "RIGHT", 0.5
    if panel then panel:Hide(); Layout() end
    self:RefreshSettings()
end

function Addon:SetLocked(locked)
    LH_SocialsDB.locked = locked == true
    if bar then bar:SetMovable(not LH_SocialsDB.locked) end
    self:RefreshSettings()
end

function Addon:SetHandleColor(r, g, b)
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
    LH_SocialsDB.color = { r = Clamp(r, 0, 1), g = Clamp(g, 0, 1), b = Clamp(b, 0, 1) }
    if bar then bar.color:SetColorTexture(LH_SocialsDB.color.r, LH_SocialsDB.color.g, LH_SocialsDB.color.b, 1) end
    self:RefreshSettings()
end

function Addon:ResetColor()
    self:SetHandleColor(DEFAULT_COLOR.r, DEFAULT_COLOR.g, DEFAULT_COLOR.b)
end

SLASH_LH_SOCIALS1 = "/lh_socials"
SlashCmdList.LH_SOCIALS = function(message)
    if message == "reset" then Addon:ResetPosition(); Print("Dock position reset.")
    else Print("Unlock the handle in LH Tweaks settings to drag it to a screen edge. Mouse over to open the guild roster; use the wheel to scroll. /lh_socials reset restores the position.") end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        if type(LH_SocialsDB) ~= "table" then LH_SocialsDB = {} end
        if LH_SocialsDB.edge ~= "TOP" and LH_SocialsDB.edge ~= "BOTTOM" and LH_SocialsDB.edge ~= "LEFT" and LH_SocialsDB.edge ~= "RIGHT" then
            LH_SocialsDB.edge = "RIGHT"
        end
        if type(LH_SocialsDB.position) ~= "number" or LH_SocialsDB.position ~= LH_SocialsDB.position then LH_SocialsDB.position = 0.5 end
        LH_SocialsDB.position = Clamp(LH_SocialsDB.position, 0, 1)
        LH_SocialsDB.locked = LH_SocialsDB.locked == true
        if LH_SocialsDB.sortKey ~= "level" and LH_SocialsDB.sortKey ~= "name" and LH_SocialsDB.sortKey ~= "zone" then LH_SocialsDB.sortKey = "name" end
        if type(LH_SocialsDB.sortAscending) ~= "boolean" then LH_SocialsDB.sortAscending = true end
        local color = LH_SocialsDB.color
        if type(color) ~= "table" or type(color.r) ~= "number" or type(color.g) ~= "number" or type(color.b) ~= "number" then
            color = DEFAULT_COLOR
        end
        LH_SocialsDB.color = { r = Clamp(color.r, 0, 1), g = Clamp(color.g, 0, 1), b = Clamp(color.b, 0, 1) }
    elseif event == "PLAYER_LOGIN" then
        CreateUI()
    elseif event == "PLAYER_ENTERING_WORLD" then
        if IsInGuild() and GuildRoster then GuildRoster() end
    elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" then
        if event == "PLAYER_GUILD_UPDATE" and IsInGuild() and GuildRoster then GuildRoster() end
        if panel then UpdateRoster() end
    elseif panel then
        Layout()
    end
end)
