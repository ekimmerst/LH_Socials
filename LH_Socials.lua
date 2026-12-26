local addonName = ...
local Addon = {}
LH_Socials = Addon

local PANEL_WIDTH = 310
local ROW_HEIGHT = 20
local MAX_ROWS = 20
local EDGE_LENGTH = 104
local EDGE_THICKNESS = 4
local PANEL_GAP = 10
local HEADER_HEIGHT = 77
local GAP_HIDE_DELAY = 2
local AWAY_HIDE_DELAY = 0.35
local DEFAULT_COLOR = { r = 0.75, g = 0.56, b = 0.16 }
local guildMembers, friends, filteredMembers, rows = {}, {}, {}, {}
local members = guildMembers
local activeTab = "guild"
local offset = 0
local bar, panel, filterBox, upArrow, downArrow
local debugWindow
local tabs = {}
local headerButtons = {}
local dragging, gapElapsed, awayElapsed = false, 0, 0

local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffc65bLH Socials|r: " .. message)
end

local function Accessible(value)
    return value ~= nil and (not canaccessvalue or canaccessvalue(value))
end

local function SortMembers(list)
    local key = LH_SocialsDB.sortKey
    local ascending = LH_SocialsDB.sortAscending
    table.sort(list, function(a, b)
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

local function MouseOver(frame)
    if not frame or not frame:IsShown() then return false end
    if frame.IsMouseOver then
        local ok, over = pcall(frame.IsMouseOver, frame)
        if ok and over then return true end
    end
    if MouseIsOver then
        local ok, over = pcall(MouseIsOver, frame)
        if ok and over then return true end
    end
    local focus = GetMouseFocus and GetMouseFocus()
    while focus do
        if focus == frame then return true end
        focus = focus.GetParent and focus:GetParent()
    end
    return false
end

local function CursorInsideDockArea()
    if not panel:IsShown() then return false, false, false end
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    x, y = x / scale, y / scale
    local barLeft, barRight, barBottom, barTop = bar:GetLeft(), bar:GetRight(), bar:GetBottom(), bar:GetTop()
    local panelLeft, panelRight, panelBottom, panelTop = panel:GetLeft(), panel:GetRight(), panel:GetBottom(), panel:GetTop()
    local insideHandle, insidePanel = MouseOver(bar), MouseOver(panel)
    if not (barLeft and barRight and barBottom and barTop and panelLeft and panelRight and panelBottom and panelTop) then
        return insideHandle, insidePanel, false
    end
    local edge = LH_SocialsDB.edge
    local handleBounds
    -- At the screen edge, WoW can report the cursor just beyond the handle frame.
    if edge == "TOP" then
        handleBounds = x >= barLeft and x <= barRight and y >= barBottom
    elseif edge == "BOTTOM" then
        handleBounds = x >= barLeft and x <= barRight and y <= barTop
    elseif edge == "LEFT" then
        handleBounds = y >= barBottom and y <= barTop and x <= barRight
    else
        handleBounds = y >= barBottom and y <= barTop and x >= barLeft
    end
    insideHandle = insideHandle or handleBounds
    insidePanel = insidePanel or (x >= panelLeft and x <= panelRight and y >= panelBottom and y <= panelTop)
    local insideDock = x >= math.min(barLeft, panelLeft) and x <= math.max(barRight, panelRight)
        and y >= math.min(barBottom, panelBottom) and y <= math.max(barTop, panelTop)
    return insideHandle, insidePanel, insideDock
end

local function ShowMemberTooltip(row)
    local member = row.member
    if not member or not GameTooltip then return end
    GameTooltip:SetOwner(row, LH_SocialsDB.edge == "RIGHT" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:AddLine(member.name)
    if member.rank then GameTooltip:AddLine(member.rank) end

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
        panel:SetPoint("TOP", bar, "BOTTOM", 0, -PANEL_GAP)
    elseif edge == "BOTTOM" then
        panel:SetPoint("BOTTOM", bar, "TOP", 0, PANEL_GAP)
    elseif edge == "LEFT" then
        panel:SetPoint("LEFT", bar, "RIGHT", PANEL_GAP, 0)
    else
        panel:SetPoint("RIGHT", bar, "LEFT", -PANEL_GAP, 0)
    end
    -- Keep the open roster on screen near corners without moving the docked handle.
    local inset = EDGE_THICKNESS + PANEL_GAP
    local px = horizontal and position or (edge == "LEFT" and inset + PANEL_WIDTH / 2 or width - inset - PANEL_WIDTH / 2)
    local py = horizontal and (edge == "TOP" and height - inset - panel:GetHeight() / 2 or inset + panel:GetHeight() / 2) or position
    local dx = Clamp(px, PANEL_WIDTH / 2, width - PANEL_WIDTH / 2) - px
    local dy = Clamp(py, panel:GetHeight() / 2, height - panel:GetHeight() / 2) - py
    if dx ~= 0 or dy ~= 0 then
        local point, relative, relativePoint, x, y = panel:GetPoint(1)
        panel:SetPoint(point, relative, relativePoint, x + dx, y + dy)
    end
end

local function MatchesFilter(member, search)
    return search == "" or member.name:lower():find(search, 1, true) ~= nil
end

local function FilterMembers()
    wipe(filteredMembers)
    local search = filterBox and filterBox:GetText():lower() or ""
    for _, member in ipairs(members) do
        if MatchesFilter(member, search) then
            filteredMembers[#filteredMembers + 1] = member
        end
    end
end

local function PanelRowCount()
    local count = #filteredMembers
    local otherMembers = activeTab == "guild" and friends or guildMembers
    local search = filterBox and filterBox:GetText():lower() or ""
    if search == "" then
        count = math.max(count, #otherMembers)
    else
        local otherCount = 0
        for _, member in ipairs(otherMembers) do
            if MatchesFilter(member, search) then otherCount = otherCount + 1 end
        end
        count = math.max(count, otherCount)
    end
    return math.max(1, math.min(count, MAX_ROWS))
end

local function UpdateTabs()
    local guildName = IsInGuild() and GetGuildInfo("player") or nil
    tabs.guild.text:SetText(string.format("%s (%d)", guildName or "Guild", #guildMembers))
    tabs.friends.text:SetText(string.format("Friends (%d)", #friends))
    for key, tab in pairs(tabs) do
        local selected = key == activeTab
        tab.text:SetTextColor(selected and 1 or 0.7, selected and 0.82 or 0.7, selected and 0.38 or 0.7)
        tab.underline:SetShown(selected)
    end
end

local function PaintRows()
    local visible = math.min(#filteredMembers, MAX_ROWS)
    offset = Clamp(offset, 0, math.max(0, #filteredMembers - MAX_ROWS))
    panel:SetHeight(HEADER_HEIGHT + PanelRowCount() * ROW_HEIGHT + 24)
    upArrow:SetShown(offset > 0)
    downArrow:SetShown(offset + MAX_ROWS < #filteredMembers)
    UpdateTabs()
    UpdateHeaders()
    for index, row in ipairs(rows) do
        local member = filteredMembers[index + offset]
        if index <= visible and member then
            row.member = member
            row.level:SetText(member.level or "")
            row.name:SetText(member.name)
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[member.classFile]
            if not color and CLASS_COLOR_BY_LOCALIZED_NAME then color = CLASS_COLOR_BY_LOCALIZED_NAME[member.className] end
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

local function UpdateGuildRoster()
    wipe(guildMembers)
    if IsInGuild() then
        local total = GetNumGuildMembers() or 0
        for index = 1, total do
            local name, rank, _, level, className, zone, note, _, online, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(index)
            if Accessible(online) and online and Accessible(name) and name ~= "" then
                guildMembers[#guildMembers + 1] = {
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
        SortMembers(guildMembers)
    end
    FilterMembers()
    PaintRows()
end

local function UpdateFriends()
    wipe(friends)
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        local total = C_FriendList.GetNumFriends() or 0
        -- The WoW friends list keeps online characters at the front.
        local onlineCount = C_FriendList.GetNumOnlineFriends and C_FriendList.GetNumOnlineFriends()
        for index = 1, total do
            local info = C_FriendList.GetFriendInfoByIndex(index)
            local online = onlineCount ~= nil and index <= onlineCount
            if onlineCount == nil then online = info and Accessible(info.connected) and info.connected end
            if info and online and Accessible(info.name) and info.name ~= "" then
                local className, classFile
                if Accessible(info.guid) and info.guid and GetPlayerInfoByGUID then
                    local name, file = GetPlayerInfoByGUID(info.guid)
                    if Accessible(name) then className = name end
                    if Accessible(file) then classFile = file end
                end
                friends[#friends + 1] = {
                    name = info.name,
                    level = Accessible(info.level) and info.level or nil,
                    className = className or (Accessible(info.className) and info.className or nil),
                    classFile = classFile,
                    zone = Accessible(info.area) and info.area or nil,
                    note = Accessible(info.notes) and info.notes or nil,
                    guid = Accessible(info.guid) and info.guid or nil,
                }
            end
        end
    end
    -- Some Classic clients still expose the character friends through the
    -- legacy API even when the namespaced list has no usable entries.
    if #friends == 0 and type(GetNumFriends) == "function" and type(GetFriendInfo) == "function" then
        local total, onlineCount = GetNumFriends()
        for index = 1, total or 0 do
            local name, level, className, zone, connected, _, note, _, guid = GetFriendInfo(index)
            local online = onlineCount ~= nil and index <= onlineCount or (Accessible(connected) and connected)
            if online and Accessible(name) and name ~= "" then
                local classFile
                if Accessible(guid) and guid and GetPlayerInfoByGUID then
                    local guidClass, guidFile = GetPlayerInfoByGUID(guid)
                    if Accessible(guidClass) then className = guidClass end
                    if Accessible(guidFile) then classFile = guidFile end
                end
                friends[#friends + 1] = {
                    name = name,
                    level = Accessible(level) and level or nil,
                    className = Accessible(className) and className or nil,
                    classFile = classFile,
                    zone = Accessible(zone) and zone or nil,
                    note = Accessible(note) and note or nil,
                    guid = Accessible(guid) and guid or nil,
                }
            end
        end
    end
    -- Battle.net friends live in a separate roster from character friends.
    if type(BNGetNumFriends) == "function" then
        local total, onlineCount = BNGetNumFriends()
        for index = 1, total or 0 do
            local account, game, online
            if C_BattleNet and type(C_BattleNet.GetFriendAccountInfo) == "function" then
                account = C_BattleNet.GetFriendAccountInfo(index)
                game = account and account.gameAccountInfo
                online = game and Accessible(game.isOnline) and game.isOnline
            end
            if not account and type(BNGetFriendInfo) == "function" then
                local id, accountName, _, _, characterName, _, client, connected = BNGetFriendInfo(index)
                account = { bnetAccountID = id, accountName = accountName }
                game = { characterName = characterName, clientProgram = client }
                online = Accessible(connected) and connected
            end
            if onlineCount ~= nil then online = online or index <= onlineCount end
            if account and online then
                local inWoW = game and Accessible(game.clientProgram) and game.clientProgram == (BNET_CLIENT_WOW or "WoW")
                local characterName = inWoW and Accessible(game.characterName) and game.characterName or nil
                local name = characterName or (Accessible(account.accountName) and account.accountName or nil)
                if name and name ~= "" then
                    local duplicate = false
                    for _, friend in ipairs(friends) do
                        if friend.name == name then duplicate = true; break end
                    end
                    if not duplicate then
                        friends[#friends + 1] = {
                            name = name,
                            level = inWoW and Accessible(game.characterLevel) and game.characterLevel or nil,
                            className = inWoW and Accessible(game.className) and game.className or nil,
                            zone = inWoW and Accessible(game.areaName) and game.areaName or (Accessible(game.clientProgram) and game.clientProgram or nil),
                            note = Accessible(account.note) and account.note or nil,
                            guid = inWoW and Accessible(game.playerGuid) and game.playerGuid or nil,
                            bnetAccountID = Accessible(account.bnetAccountID) and account.bnetAccountID or nil,
                        }
                    end
                end
            end
        end
    end
    SortMembers(friends)
    FilterMembers()
    PaintRows()
end

local function SelectTab(key)
    if activeTab == key then return end
    activeTab = key
    members = key == "guild" and guildMembers or friends
    offset = 0
    FilterMembers()
    PaintRows()
    if key == "friends" and C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
end

local function Open()
    if dragging then return end
    gapElapsed, awayElapsed = 0, 0
    panel:Show()
    -- Request fresh rosters on every hover. The update events repaint again
    -- when the server's guild and friend data arrives.
    if IsInGuild() and GuildRoster then GuildRoster() end
    if C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
    UpdateGuildRoster()
    UpdateFriends()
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
        local insideHandle, insidePanel, insideDock = CursorInsideDockArea()
        if insideHandle or insidePanel then
            gapElapsed, awayElapsed = 0, 0
            return
        end
        if insideDock then
            gapElapsed = gapElapsed + elapsed
            awayElapsed = 0
            if gapElapsed >= GAP_HIDE_DELAY then panel:Hide() end
        else
            gapElapsed = 0
            awayElapsed = awayElapsed + elapsed
            if awayElapsed >= AWAY_HIDE_DELAY then panel:Hide() end
        end
    end)
    panel:SetScript("OnHide", function()
        if filterBox then
            filterBox:ClearFocus()
            filterBox:SetText("")
        end
    end)
    for _, item in ipairs({ { key = "guild", left = 8 }, { key = "friends", left = 155 } }) do
        local tab = CreateFrame("Button", nil, panel)
        tab:SetSize(147, 26)
        tab:SetPoint("TOPLEFT", item.left, -3)
        tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tab.text:SetPoint("LEFT", 4, 0)
        tab.text:SetPoint("RIGHT", -4, 0)
        tab.text:SetWordWrap(false)
        tab.underline = tab:CreateTexture(nil, "ARTWORK")
        tab.underline:SetColorTexture(0.75, 0.56, 0.16, 1)
        tab.underline:SetPoint("BOTTOMLEFT", 2, 0)
        tab.underline:SetPoint("BOTTOMRIGHT", -2, 0)
        tab.underline:SetHeight(2)
        local key = item.key
        tab:SetScript("OnClick", function() SelectTab(key) end)
        tabs[key] = tab
    end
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
    filterBox:SetScript("OnTabPressed", function() SelectTab(activeTab == "guild" and "friends" or "guild") end)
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
            SortMembers(members)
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
            if not self.member then return end
            if self.member.bnetAccountID and ChatFrame_SendBNetTell then
                ChatFrame_SendBNetTell(self.member.bnetAccountID)
            elseif ChatFrame_SendTell then
                ChatFrame_SendTell(self.member.name)
            end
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

local function ShowDebugWindow(lines)
    if not debugWindow then
        debugWindow = CreateFrame("Frame", "LH_SocialsDebugWindow", UIParent, "BackdropTemplate")
        debugWindow:SetSize(530, 165)
        debugWindow:SetPoint("CENTER")
        debugWindow:SetFrameStrata("DIALOG")
        debugWindow:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        debugWindow:SetBackdropColor(0.02, 0.025, 0.03, 0.96)
        debugWindow:SetBackdropBorderColor(0.65, 0.59, 0.45, 1)
        debugWindow:EnableMouse(true)
        debugWindow:SetMovable(true)
        debugWindow:SetClampedToScreen(true)
        debugWindow:RegisterForDrag("LeftButton")
        debugWindow:SetScript("OnDragStart", function(self) self:StartMoving() end)
        debugWindow:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        local title = debugWindow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 16, -12)
        title:SetText("LH Socials diagnostics")
        local close = CreateFrame("Button", nil, debugWindow, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
        local edit = CreateFrame("EditBox", nil, debugWindow, "BackdropTemplate")
        edit:SetPoint("TOPLEFT", 16, -38)
        edit:SetPoint("BOTTOMRIGHT", -16, 24)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
        edit:SetTextInsets(8, 8, 8, 8)
        edit:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        edit:SetBackdropColor(0.08, 0.08, 0.09, 1)
        edit:SetScript("OnEscapePressed", function() debugWindow:Hide() end)
        debugWindow.edit = edit
        local hint = debugWindow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("BOTTOMLEFT", 16, 8)
        hint:SetText("Ctrl+C to copy • Esc to close")
    end
    debugWindow.edit:SetText(table.concat(lines, "\n"))
    debugWindow:Show()
    debugWindow.edit:SetFocus()
    debugWindow.edit:HighlightText()
end

function Addon:DebugFriends()
    local lines = {}
    local function ReadCounts(getter)
        if type(getter) ~= "function" then return "unavailable" end
        local ok, total, online = pcall(getter)
        if not ok then return "error" end
        if not Accessible(total) then return "no result" end
        return tostring(total) .. "/" .. (Accessible(online) and tostring(online) or "?")
    end
    local api = C_FriendList
    lines[#lines + 1] = "Friend counts (total/online): C_FriendList=" .. ReadCounts(api and api.GetNumFriends)
        .. ", C online=" .. ReadCounts(api and api.GetNumOnlineFriends)
    if api and type(api.GetFriendInfoByIndex) == "function" then
        local ok, info = pcall(api.GetFriendInfoByIndex, 1)
        lines[#lines + 1] = "First C entry: " .. (not ok and "error" or not info and "none"
            or ("name=" .. tostring(Accessible(info.name)) .. ", connected=" .. tostring(Accessible(info.connected) and info.connected)))
    end
    lines[#lines + 1] = "Legacy=" .. ReadCounts(GetNumFriends) .. ", Battle.net=" .. ReadCounts(BNGetNumFriends)
        .. ", displayed=" .. #friends
    ShowDebugWindow(lines)
end

SLASH_LH_SOCIALS1 = "/lh_socials"
SlashCmdList.LH_SOCIALS = function(message)
    if message == "reset" then Addon:ResetPosition(); Print("Dock position reset.")
    elseif message == "debug" then Addon:DebugFriends()
    else Print("Unlock the handle in LH Tweaks settings to drag it to a screen edge. Mouse over to open the roster; use the Guild and Friends tabs to switch lists. /lh_socials reset restores the position.") end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("FRIENDLIST_UPDATE")
events:RegisterEvent("BN_FRIEND_INFO_CHANGED")
events:RegisterEvent("BN_FRIEND_ACCOUNT_ONLINE")
events:RegisterEvent("BN_FRIEND_ACCOUNT_OFFLINE")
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
        if C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
    elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" then
        if event == "PLAYER_GUILD_UPDATE" and IsInGuild() and GuildRoster then GuildRoster() end
        if panel then UpdateGuildRoster() end
    elseif event == "FRIENDLIST_UPDATE" or event == "BN_FRIEND_INFO_CHANGED"
        or event == "BN_FRIEND_ACCOUNT_ONLINE" or event == "BN_FRIEND_ACCOUNT_OFFLINE" then
        if panel then UpdateFriends() end
    elseif panel then
        Layout()
    end
end)
