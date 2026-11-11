-- The BugSack and BugGrabber team is:
-- Current Developer: Rabbit
-- Past Developers: Rowne, Ramble, industrial, Fritti, kergoth
-- Testers: Ramble, Sariash
--
-- Credits to AceGUI & LuaPad for the scrollbar knowledge.
--[[

This program is free software; you can redistribute it and/or
modify it under the terms of the GNU General Public License
as published by the Free Software Foundation; either version 2
of the License, or (at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program; if not, write to the Free Software
Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

]]

if not LibStub then
	print("BugSack requires LibStub.")
	return
end
local AL = LibStub:GetLibrary("AceLocale-3.0", true)
if not AL then
	print("BugSack requires AceLocale-3.0.")
	return
end
local BugGrabber = BugGrabber
if not BugGrabber then
	local msg = "|cffff4411BugSack requires the |r|cff44ff44!BugGrabber|r|cffff4411 addon, which you can download from the same place you got BugSack. Happy bug hunting!|r"
	local f = CreateFrame("Frame")
	f:SetScript("OnEvent", function()
		RaidNotice_AddMessage(RaidWarningFrame, msg, {r=1, g=0.3, b=0.1})
		print(msg)
		f:UnregisterEvent("PLAYER_ENTERING_WORLD")
		f:SetScript("OnEvent", nil)
		f = nil
	end)
	f:RegisterEvent("PLAYER_ENTERING_WORLD")
	return
end

local L = AL:GetLocale("BugSack"); AL = nil
local media = LibStub("LibSharedMedia-3.0", true)

BugSack = CreateFrame("Frame")
local BugSack = BugSack

-- Frame state variables
local sackCurrent = nil
local currentSackContents = nil
local currentSackSession = nil
local viewInitialized = false
local searchActive = false
local searchSourceSession = nil
local searchResults = {}
local diagnosticFrame = nil
local diagnosticEditBox = nil

local function getErrorMessage(err)
	if type(err) ~= "table" then return "" end
	local message = err.message
	if type(message) == "table" then
		message = table.concat(message, "")
	end
	if type(message) ~= "string" then return "" end
	return message
end

local function getErrorSignature(err)
	local message = getErrorMessage(err)
	message = message:gsub("\nLocals:.*$", "")
	return tostring(err and err.type or "error") .. "\n" .. message
end

local function getIgnoreHash(signature)
	local hash = 5381
	for i = 1, #signature do
		hash = (hash * 33 + string.byte(signature, i)) % 4294967296
	end
	return string.format("%08x", hash)
end

local show = nil
do
	local function findPreviousSessionWithBugs(current)
		for i = (current - 1), 0, -1 do
			local bugs = BugSack:GetErrors(i)
			if #bugs > 0 then
				return i, bugs
			end
		end
	end

	local tabs = nil
	local countLabel, sessionLabel, textArea = nil, nil, nil
	local nextButton, prevButton, sendButton, ignoreButton = nil, nil, nil, nil
	local navigationMenu, navigationScroll, navigationContent = nil, nil, nil
	local navigationRows = {}
	local searchButton, searchLabel, searchBox, reportButton = nil, nil, nil, nil
	local function setActiveMethod(tab)
		viewInitialized = true
		searchActive = false
		searchSourceSession = nil
		wipe(searchResults)
		if searchBox then searchBox:SetText(""); searchBox:Hide(); searchBox:ClearFocus() end
		if searchLabel then searchLabel:Hide() end
		if sessionLabel then sessionLabel:Show() end
		if searchButton then searchButton:SetText(L["Search"]) end
		if not tab.bugs then
			currentSackContents = BugSack:GetErrors()
			currentSackSession = nil
		elseif tab.bugs == 0 then
			local session = BugGrabber:GetSessionId()
			currentSackContents = BugSack:GetErrors(session)
			currentSackSession = session
		else
			local session = tab.bugs == -1 and BugGrabber:GetSessionId() or tab.bugs
			local s, b = findPreviousSessionWithBugs(session)
			if not s or not b or #b == 0 then
				print("no earlier sessions found, looping over again")
				tab.bugs = -1
				currentSackSession = BugGrabber:GetSessionId()
				currentSackContents = BugSack:GetErrors(currentSackSession)
				for i, t in next, tabs do
					t:SetNormalFontObject(t == tabs[2] and GameFontHighlight or GameFontNormal)
				end
				sackCurrent = nil
				BugSack:OpenSack()
				return
			end
			tab.bugs, currentSackContents = s, b
			currentSackSession = s
		end

		for i, t in next, tabs do
			if t == tab then
				t:SetNormalFontObject(GameFontHighlight)
			else
				t:SetNormalFontObject(GameFontNormal)
			end
		end
		
		sackCurrent = nil
		BugSack:OpenSack()
	end

	local sessionFormat = "%s - |cffff4411%s|r - |cff44ff44%d|r" -- <date> - <sent by> - <session id>
	local countFormat = "%d/%d" -- 1/10
	local sourceFormat = L["Sent by %s (%s)"]
	local localFormat = L["Local (%s)"]
	local function updateSack()
		local eo = currentSackContents and currentSackContents[sackCurrent]
		local size = currentSackContents and #currentSackContents or 0
		if not eo then return end
		local source = nil
		if eo.source then source = sourceFormat:format(eo.source, eo.type)
		else source = localFormat:format(eo.type) end
		if eo.session == BugGrabber:GetSessionId() then
			sessionLabel:SetText(sessionFormat:format(L["Today"], source, eo.session))
		else
			sessionLabel:SetText(sessionFormat:format(eo.time, source, eo.session))
		end
		countLabel:SetText(countFormat:format(sackCurrent, size))
		textArea:SetText(BugSack:FormatError(eo))
		if sackCurrent >= size then
			nextButton:Disable()
		else
			nextButton:Enable()
		end
		if sackCurrent <= 1 then
			prevButton:Disable()
		else
			prevButton:Enable()
		end
		if ignoreButton then ignoreButton:Enable() end
		if reportButton then reportButton:Enable() end
	end

	local function errorSummary(err)
		local message = getErrorMessage(err)
		local first = message:match("^([^\n]*)") or message
		first = first:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		if first == "" then first = "(empty error message)" end
		if #first > 44 then first = first:sub(1, 41) .. "..." end
		return first
	end

	local function searchTextForError(err)
		local parts = {}
		local message = getErrorMessage(err)
		if message ~= "" then parts[#parts + 1] = message end
		if type(err.stack) == "string" and err.stack ~= "" then parts[#parts + 1] = err.stack end
		if type(err.locals) == "string" and err.locals ~= "" then parts[#parts + 1] = err.locals end
		return table.concat(parts, "\n")
	end

	local function rebuildSearchResults()
		if not searchActive then return end
		local previous = currentSackContents and currentSackContents[sackCurrent]
		local query = searchBox and searchBox:GetText() or ""
		query = tostring(query):gsub("^%s+", ""):gsub("%s+$", "")
		local needle = string.lower(query)
		wipe(searchResults)
		local source = BugSack:GetErrors(searchSourceSession)
		for i = 1, #source do
			local err = source[i]
			if needle == "" or string.find(string.lower(searchTextForError(err)), needle, 1, true) then
				searchResults[#searchResults + 1] = err
			end
		end
		currentSackContents = searchResults
		currentSackSession = searchSourceSession
		if #searchResults > 0 then
			local selected
			if previous then
				for i = 1, #searchResults do
					if searchResults[i] == previous then selected = i; break end
				end
			end
			sackCurrent = selected or #searchResults
			updateSack()
		else
			sackCurrent = nil
			show()
		end
	end

	local function toggleSearch()
		if searchActive then
			searchActive = false
			local restoreSession = searchSourceSession
			searchSourceSession = nil
			if searchBox then searchBox:SetText(""); searchBox:Hide(); searchBox:ClearFocus() end
			if searchLabel then searchLabel:Hide() end
			if sessionLabel then sessionLabel:Show() end
			if searchButton then searchButton:SetText(L["Search"]) end
			currentSackSession = restoreSession
			currentSackContents = BugSack:GetErrors(currentSackSession)
			if #currentSackContents > 0 then
				sackCurrent = #currentSackContents
				updateSack()
			else
				show()
			end
		else
			searchActive = true
			searchSourceSession = currentSackSession
			if sessionLabel then sessionLabel:Hide() end
			if searchLabel then searchLabel:Show() end
			if searchBox then searchBox:Show(); searchBox:SetText(""); searchBox:SetFocus() end
			if searchButton then searchButton:SetText(L["Close"]) end
			rebuildSearchResults()
		end
	end

	local function openNavigationMenu(anchor)
		if not navigationMenu then
			navigationMenu = CreateFrame("Frame", "BugSackNavigationMenu", UIParent)
			navigationMenu:SetFrameStrata("DIALOG")
			navigationMenu:SetWidth(330)
			navigationMenu:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 16,
				insets = {left = 4, right = 4, top = 4, bottom = 4}
			})
			navigationMenu:SetBackdropColor(0, 0, 0, 0.96)
			navigationScroll = CreateFrame("ScrollFrame", "BugSackNavigationScroll", navigationMenu, "UIPanelScrollFrameTemplate")
			navigationScroll:SetPoint("TOPLEFT", navigationMenu, "TOPLEFT", 10, -10)
			navigationScroll:SetPoint("BOTTOMRIGHT", navigationMenu, "BOTTOMRIGHT", -30, 10)
			navigationContent = CreateFrame("Frame", nil, navigationScroll)
			navigationContent:SetWidth(288)
			navigationScroll:SetScrollChild(navigationContent)
			if navigationMenu.SetClampedToScreen then navigationMenu:SetClampedToScreen(true) end
		end

		local size = currentSackContents and #currentSackContents or 0
		if size == 0 then return end
		local rowHeight = 24
		local contentHeight = size * rowHeight
		local menuHeight = math.min(300, contentHeight + 20)
		navigationMenu:SetHeight(menuHeight)
		navigationContent:SetHeight(contentHeight)
		navigationContent:SetWidth(288)
		for i = 1, size do
			local row = navigationRows[i]
			if not row then
				row = CreateFrame("Button", nil, navigationContent)
				row:SetHeight(rowHeight)
				row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
				row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				row.label:SetPoint("LEFT", row, "LEFT", 5, 0)
				row.label:SetPoint("RIGHT", row, "RIGHT", -5, 0)
				row.label:SetJustifyH("LEFT")
				row.selectedTexture = row:CreateTexture(nil, "BACKGROUND")
				row.selectedTexture:SetAllPoints(row)
				row.selectedTexture:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
				row.selectedTexture:SetAlpha(0.35)
				row:SetScript("OnClick", function(self)
					sackCurrent = self.errorIndex
					updateSack()
					navigationMenu:Hide()
				end)
				navigationRows[i] = row
			end
			local rowIndex = i
			local err = currentSackContents[rowIndex]
			row.errorIndex = rowIndex
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", navigationContent, "TOPLEFT", 0, -((rowIndex - 1) * rowHeight))
			row:SetWidth(288)
			local marker = rowIndex == sackCurrent and "|cffffd100> |r" or "   "
			row.label:SetText(marker .. string.format("%d. %s (x%d)", rowIndex, errorSummary(err), tonumber(err.counter) or 1))
			if rowIndex == sackCurrent then
				row.selectedTexture:Show()
				row.label:SetTextColor(1, 0.82, 0.1, 1)
			else
				row.selectedTexture:Hide()
				row.label:SetTextColor(1, 1, 1, 1)
			end
			row:Show()
		end
		for i = size + 1, #navigationRows do navigationRows[i]:Hide() end
		local visibleHeight = math.max(1, menuHeight - 20)
		local maxScroll = math.max(0, contentHeight - visibleHeight)
		local selectedScroll = ((sackCurrent or 1) - 1) * rowHeight - (visibleHeight / 2)
		navigationScroll:SetVerticalScroll(math.max(0, math.min(maxScroll, selectedScroll)))
		navigationMenu:ClearAllPoints()
		local screenWidth = UIParent:GetWidth()
		local alignRight = anchor:GetRight() + 330 > screenWidth
		local openAbove = anchor:GetBottom() - menuHeight < 0
		if openAbove then
			if alignRight then navigationMenu:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 4)
			else navigationMenu:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4) end
		else
			if alignRight then navigationMenu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
			else navigationMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4) end
		end
		navigationMenu:Show()
	end

	local function createBugSack()
		local window = CreateFrame("Frame", "BugSackFrame", UIParent)
		UIPanelWindows["BugSackFrame"] = { area = "center", pushable = 0, whileDead = 1 }
		HideUIPanel(BugSackFrame)

		window:SetFrameStrata("FULLSCREEN_DIALOG")
		window:SetWidth(500)
		window:SetHeight(500 / 1.618)
		window:SetPoint("CENTER")
		window:SetMovable(true)
		window:EnableMouse(true)
		window:RegisterForDrag("LeftButton")
		window:SetScript("OnDragStart", window.StartMoving)
		window:SetScript("OnDragStop", window.StopMovingOrSizing)
		window:SetScript("OnShow", function()
			PlaySound("igQuestLogOpen")
		end)
		window:SetScript("OnHide", function()
			PlaySound("igQuestLogClose")
		end)

		local titlebg = window:CreateTexture(nil, "BORDER")
		titlebg:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Title-Background")
		titlebg:SetPoint("TOPLEFT", 9, -6)
		titlebg:SetPoint("BOTTOMRIGHT", window, "TOPRIGHT", -28, -24)

		local dialogbg = window:CreateTexture(nil, "BACKGROUND")
		dialogbg:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-CharacterTab-L1")
		dialogbg:SetPoint("TOPLEFT", 8, -12)
		dialogbg:SetPoint("BOTTOMRIGHT", -6, 8)
		dialogbg:SetTexCoord(0.255, 1, 0.29, 1)

		local topleft = window:CreateTexture(nil, "BORDER")
		topleft:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		topleft:SetWidth(64)
		topleft:SetHeight(64)
		topleft:SetPoint("TOPLEFT")
		topleft:SetTexCoord(0.501953125, 0.625, 0, 1)

		local topright = window:CreateTexture(nil, "BORDER")
		topright:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		topright:SetWidth(64)
		topright:SetHeight(64)
		topright:SetPoint("TOPRIGHT")
		topright:SetTexCoord(0.625, 0.75, 0, 1)

		local top = window:CreateTexture(nil, "BORDER")
		top:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		top:SetHeight(64)
		top:SetPoint("TOPLEFT", topleft, "TOPRIGHT")
		top:SetPoint("TOPRIGHT", topright, "TOPLEFT")
		top:SetTexCoord(0.25, 0.369140625, 0, 1)

		local bottomleft = window:CreateTexture(nil, "BORDER")
		bottomleft:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		bottomleft:SetWidth(64)
		bottomleft:SetHeight(64)
		bottomleft:SetPoint("BOTTOMLEFT")
		bottomleft:SetTexCoord(0.751953125, 0.875, 0, 1)

		local bottomright = window:CreateTexture(nil, "BORDER")
		bottomright:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		bottomright:SetWidth(64)
		bottomright:SetHeight(64)
		bottomright:SetPoint("BOTTOMRIGHT")
		bottomright:SetTexCoord(0.875, 1, 0, 1)

		local bottom = window:CreateTexture(nil, "BORDER")
		bottom:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		bottom:SetHeight(64)
		bottom:SetPoint("BOTTOMLEFT", bottomleft, "BOTTOMRIGHT")
		bottom:SetPoint("BOTTOMRIGHT", bottomright, "BOTTOMLEFT")
		bottom:SetTexCoord(0.376953125, 0.498046875, 0, 1)

		local left = window:CreateTexture(nil, "BORDER")
		left:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		left:SetWidth(64)
		left:SetPoint("TOPLEFT", topleft, "BOTTOMLEFT")
		left:SetPoint("BOTTOMLEFT", bottomleft, "TOPLEFT")
		left:SetTexCoord(0.001953125, 0.125, 0, 1)

		local right = window:CreateTexture(nil, "BORDER")
		right:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		right:SetWidth(64)
		right:SetPoint("TOPRIGHT", topright, "BOTTOMRIGHT")
		right:SetPoint("BOTTOMRIGHT", bottomright, "TOPRIGHT")
		right:SetTexCoord(0.1171875, 0.2421875, 0, 1)

		local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 2, 1)
		close:SetScript("OnClick", BugSack.CloseSack)

		sessionLabel = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		sessionLabel:SetJustifyH("LEFT")
		sessionLabel:SetPoint("TOPLEFT", titlebg, 6, -3)
		sessionLabel:SetTextColor(1, 1, 1, 1)

		sessionLabel:SetWidth(225)
		if sessionLabel.SetWordWrap then sessionLabel:SetWordWrap(false) end

		searchButton = CreateFrame("Button", "BugSackSearchButton", window, "UIPanelButtonTemplate2")
		searchButton:SetSize(62, 20)
		searchButton:SetPoint("RIGHT", titlebg, "RIGHT", -36, 0)
		searchButton:SetText(L["Search"])
		searchButton:SetScript("OnClick", toggleSearch)
		searchButton.tooltipText = L["Search"]
		searchButton.tooltipRequirement = L["Search current section"]
		searchButton:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(self.tooltipText)
			GameTooltip:AddLine(self.tooltipRequirement, 1, 1, 1, 1)
			GameTooltip:Show()
		end)
		searchButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

		reportButton = CreateFrame("Button", "BugSackReportButton", window, "UIPanelButtonTemplate2")
		reportButton:SetSize(66, 20)
		reportButton:SetPoint("RIGHT", searchButton, "LEFT", -4, 0)
		reportButton:SetText(L["Report"])
		reportButton:SetScript("OnClick", function()
			local err = currentSackContents and currentSackContents[sackCurrent]
			if err then BugSack:ShowDiagnosticReport(err) end
		end)
		reportButton.tooltipText = L["Diagnostic report"]
		reportButton.tooltipRequirement = L["Diagnostic report tooltip"]
		reportButton:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(self.tooltipText)
			GameTooltip:AddLine(self.tooltipRequirement, 1, 1, 1, 1)
			GameTooltip:Show()
		end)
		reportButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

		countLabel = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		countLabel:SetPoint("RIGHT", reportButton, "LEFT", -5, 0)
		countLabel:SetWidth(50)
		countLabel:SetJustifyH("RIGHT")
		countLabel:SetTextColor(1, 1, 1, 1)

		searchLabel = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		searchLabel:SetPoint("TOPLEFT", titlebg, 6, -3)
		searchLabel:SetText(L["Search"] .. ":")
		searchLabel:SetJustifyH("LEFT")
		searchLabel:SetTextColor(1, 1, 1, 1)
		searchLabel:Hide()

		searchBox = CreateFrame("EditBox", "BugSackSearchBox", window)
		searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 5, 0)
		searchBox:SetWidth(170)
		searchBox:SetHeight(18)
		searchBox:SetAutoFocus(false)
		searchBox:SetMaxLetters(120)
		searchBox:SetFontObject(ChatFontNormal)
		searchBox:SetTextInsets(4, 4, 0, 0)
		searchBox:SetBackdrop({
			bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
			edgeFile = nil,
			insets = {left = 2, right = 2, top = 2, bottom = 2},
			tile = true, tileSize = 16, edgeSize = 1
		})
		searchBox:SetBackdropColor(0, 0, 0, 0.65)
		searchBox:SetScript("OnTextChanged", rebuildSearchResults)
		searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		searchBox:SetScript("OnEscapePressed", toggleSearch)
		searchBox:Hide()

		nextButton = CreateFrame("Button", "BugSackNextButton", window, "UIPanelButtonTemplate2")
		nextButton:SetPoint("BOTTOMRIGHT", window, -11, 16)
		nextButton:SetWidth(105)
		nextButton:SetText(L["Next >"])
		nextButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		nextButton:SetScript("OnClick", function(self, button)
			if button == "RightButton" then
				openNavigationMenu(self)
				return
			end
			if IsShiftKeyDown() then
				sackCurrent = #currentSackContents
			else
				sackCurrent = math.min(#currentSackContents, sackCurrent + 1)
			end
			updateSack()
		end)

		prevButton = CreateFrame("Button", "BugSackPrevButton", window, "UIPanelButtonTemplate2")
		prevButton:SetPoint("BOTTOMLEFT", window, 14, 16)
		prevButton:SetWidth(105)
		prevButton:SetText(L["< Previous"])
		prevButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		prevButton:SetScript("OnClick", function(self, button)
			if button == "RightButton" then
				openNavigationMenu(self)
				return
			end
			if IsShiftKeyDown() then
				sackCurrent = 1
			else
				sackCurrent = math.max(1, sackCurrent - 1)
			end
			updateSack()
		end)

		ignoreButton = CreateFrame("Button", "BugSackIgnoreButton", window, "UIPanelButtonTemplate2")
		ignoreButton:SetPoint("LEFT", prevButton, "RIGHT", 5, 0)
		ignoreButton:SetWidth(105)
		ignoreButton:SetText(L["Ignore error"])
		ignoreButton:SetScript("OnClick", function()
			local err = currentSackContents and currentSackContents[sackCurrent]
			if not err then return end
			BugSack:IgnoreError(err)
			currentSackContents = BugSack:GetErrors(currentSackSession)
			if #currentSackContents > 0 then
				sackCurrent = math.min(sackCurrent, #currentSackContents)
				updateSack()
			else
				show()
			end
			if BugSackLDB then BugSackLDB:Update() end
		end)

		if BugSack.Serialize then
			sendButton = CreateFrame("Button", "BugSackSendButton", window, "UIPanelButtonTemplate2")
			sendButton:SetPoint("LEFT", ignoreButton, "RIGHT", 5, 0)
			sendButton:SetPoint("RIGHT", nextButton, "LEFT", -5, 0)
			sendButton:SetText(L["Send bugs"])
			sendButton:SetScript("OnClick", function()
				local eo = currentSackContents[sackCurrent]
				local popup = StaticPopup_Show("BugSackSendBugs", eo.session)
				popup.data = eo.session
				window:Hide()
			end)
		end

		local scroll = CreateFrame("ScrollFrame", "BugSackFrameScroll", window, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", window, 16, -36)
		scroll:SetPoint("BOTTOMRIGHT", nextButton, "TOPRIGHT", -24, 8)

		textArea = CreateFrame("EditBox", "BugSackFrameScrollText", scroll)
		textArea:SetAutoFocus(false)
		textArea:SetMultiLine(true)
		textArea:SetFontObject(ChatFontNormal) --GameFontHighlightSmall)
		textArea:SetMaxLetters(99999)
		textArea:EnableMouse(true)
		textArea:SetScript("OnEscapePressed", textArea.ClearFocus)
		-- XXX why the fuck doesn't SetPoint work on the editbox?
		textArea:SetWidth(450)

		scroll:SetScrollChild(textArea)

		local all = CreateFrame("Button", "BugSackTabAll", window, "CharacterFrameTabButtonTemplate")
		all:SetFrameStrata("FULLSCREEN")
		all:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 0, 8)
		all:SetText(L["All bugs"])
		all:SetScript("OnLoad", nil)
		all:SetScript("OnShow", nil)
		all:SetScript("OnClick", setActiveMethod)
		all:SetNormalFontObject(GameFontHighlight)
		all.bugs = nil

		local session = CreateFrame("Button", "BugSackTabSession", window, "CharacterFrameTabButtonTemplate")
		session:SetFrameStrata("FULLSCREEN")
		session:SetPoint("LEFT", all, "RIGHT")
		session:SetText(L["Current session"])
		session:SetScript("OnLoad", nil)
		session:SetScript("OnShow", nil)
		session:SetScript("OnClick", setActiveMethod)
		session:SetNormalFontObject(GameFontNormal)
		session.bugs = 0

		local last = CreateFrame("Button", "BugSackTabLast", window, "CharacterFrameTabButtonTemplate")
		last:SetFrameStrata("FULLSCREEN")
		last:SetPoint("LEFT", session, "RIGHT")
		last:SetText(L["Previous session"])
		last:SetScript("OnLoad", nil)
		last:SetScript("OnShow", nil)
		last:SetScript("OnClick", setActiveMethod)
		last:SetNormalFontObject(GameFontNormal)
		last.bugs = -1
		
		tabs = {all, session, last}
		local size = 500 / 3
		for i, t in next, tabs do
			PanelTemplates_TabResize(t, nil, size, size)
			PanelTemplates_DeselectTab(t)
			t:SetNormalFontObject(t == session and GameFontHighlight or GameFontNormal)
		end
	end

	-- Called when the sack is supposed to be opened or refreshed,
	-- and can only be called by :OpenSack or something that is available
	-- from the sack window, so we know that currentSackContents is set.
	function show()
		if createBugSack then
			createBugSack()
			createBugSack = nil
		end
		local size = #currentSackContents
		if size == 0 then
			countLabel:SetText()
			sessionLabel:SetText(("%s (%d)"):format(L["Today"], BugGrabber:GetSessionId()))
			textArea:SetText(searchActive and L["No matching errors found."] or L["You have no bugs, yay!"])
			nextButton:Disable()
			prevButton:Disable()
			if ignoreButton then ignoreButton:Disable() end
			if sendButton then sendButton:Disable() end
			if reportButton then reportButton:Disable() end
		else
			sackCurrent = size
			updateSack()
			if sendButton then sendButton:Enable() end
			if reportButton then reportButton:Enable() end
		end
		ShowUIPanel(BugSackFrame)
	end

	function BugSack:RefreshCurrentView()
		if not viewInitialized then return end
		if searchActive then
			rebuildSearchResults()
			return
		end
		local previouslySelected = currentSackContents and currentSackContents[sackCurrent]
		currentSackContents = self:GetErrors(currentSackSession)
		if BugSackFrame and BugSackFrame:IsShown() then
			if #currentSackContents > 0 then
				local selectedIndex
				if previouslySelected then
					for i = 1, #currentSackContents do
						if currentSackContents[i] == previouslySelected then selectedIndex = i; break end
					end
				end
				sackCurrent = selectedIndex or math.min(sackCurrent or #currentSackContents, #currentSackContents)
				updateSack()
			else
				show()
			end
		end
	end
end

local function print(t)
	DEFAULT_CHAT_FRAME:AddMessage("BugSack: " .. t)
end

function BugSack:Taint(addon)
	if type(addon) ~= "string" then return end
	local printer = AceLibrary("AceConsole-2.0")
	local result = {}
	for k,v in pairs(_G) do
		local secure, tainter = issecurevariable(k)
		if not secure and tainter and tainter:find(addon) then
			result[#result + 1] = tostring(k)
		end
	end
	if #result > 0 then
		table.sort(result)
		printer:Print("Globals found for " .. addon .. ":")
		printer:Print(table.concat(result, ", "))
	else
		printer:Print("No taint found for " .. addon .. ".")
	end
end

function BugSack:GetErrors(sessionId, includeIgnored)
	local indexed = {}
	local db = BugGrabber:GetDB()
	for i, err in ipairs(db) do
		if type(err) == "table" and (sessionId == nil or sessionId == err.session) and (includeIgnored or not self:IsIgnored(err)) then
			local lastSeen = tonumber(err.lastSeenTimestamp) or i
			indexed[#indexed + 1] = {error = err, order = i, lastSeen = lastSeen}
		end
	end
	-- A repeated error is moved toward the end of the visible history so the
	-- newest/recently recurring problem is the one opened by default.
	table.sort(indexed, function(a, b)
		if a.lastSeen == b.lastSeen then return a.order < b.order end
		return a.lastSeen < b.lastSeen
	end)
	local result = {}
	for i = 1, #indexed do result[i] = indexed[i].error end
	return result
end

function BugSack:IsIgnored(err)
	if type(self.db) ~= "table" or type(self.db.ignoredErrors) ~= "table" or not next(self.db.ignoredErrors) then return false end
	local signature = getErrorSignature(err)
	local base = getIgnoreHash(signature)
	local entry = self.db.ignoredErrors[base]
	if type(entry) == "table" and entry.signature == signature then return true end
	local suffix = 1
	while true do
		entry = self.db.ignoredErrors[base .. "-" .. suffix]
		if not entry then return false end
		if type(entry) == "table" and entry.signature == signature then return true end
		suffix = suffix + 1
	end
end

function BugSack:IgnoreError(err)
	if type(err) ~= "table" then return false end
	if type(self.db.ignoredErrors) ~= "table" then self.db.ignoredErrors = {} end
	local signature = getErrorSignature(err)
	local base = getIgnoreHash(signature)
	local key = base
	local suffix = 1
	while self.db.ignoredErrors[key] and (type(self.db.ignoredErrors[key]) ~= "table" or self.db.ignoredErrors[key].signature ~= signature) do
		key = base .. "-" .. suffix
		suffix = suffix + 1
	end
	if self.db.ignoredErrors[key] then return false end
	local label = (getErrorMessage(err):match("^([^\n]*)") or "Ignored error")
	label = label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	if #label > 140 then label = label:sub(1, 137) .. "..." end
	self.db.ignoredErrors[key] = {signature = signature, label = label, added = date("%Y/%m/%d %H:%M:%S")}
	return true
end

function BugSack:GetIgnoredErrors()
	local result = {}
	if type(self.db.ignoredErrors) ~= "table" then return result end
	for key, entry in pairs(self.db.ignoredErrors) do
		if type(entry) == "table" and type(entry.signature) == "string" then
			result[#result + 1] = {key = key, label = tostring(entry.label or "Ignored error"), added = tostring(entry.added or "")}
		end
	end
	table.sort(result, function(a, b) return a.label:lower() < b.label:lower() end)
	return result
end

function BugSack:RemoveIgnoredError(key)
	if type(key) ~= "string" or type(self.db.ignoredErrors) ~= "table" then return false end
	self.db.ignoredErrors[key] = nil
	self:RefreshCurrentView()
	if BugSackLDB then BugSackLDB:Update() end
	return true
end

function BugSack:GetFilter()
	return self.db.filterAddonMistakes
end

function BugSack:SetFilter(value)
	self.db.filterAddonMistakes = value and true or false
	if BugGrabber.SetAddonActionEventsEnabled then
		BugGrabber:SetAddonActionEventsEnabled(not self.db.filterAddonMistakes)
	elseif self.db.filterAddonMistakes then
		BugGrabber:UnregisterAddonActionEvents()
	else
		BugGrabber:RegisterAddonActionEvents()
	end
end

function BugSack:ToggleFilter()
	self:SetFilter(not self.db.filterAddonMistakes)
end

function BugSack:CloseSack()
	HideUIPanel(BugSackFrame)
end

function BugSack:OpenSack()
	if not viewInitialized then
		currentSackSession = BugGrabber:GetSessionId()
		currentSackContents = self:GetErrors(currentSackSession)
		viewInitialized = true
	elseif not currentSackContents then
		currentSackContents = self:GetErrors(currentSackSession)
	end
	show()
end

--local errorFormat = [[|cff999999[%s-x%d@%s]|r: %s]]
local errorFormat = [[|cff999999%dx|r %s]]
function BugSack:FormatError(err)
	local m = err.message
	if type(m) == "table" then
		m = table.concat(m, "")
	end
	if type(m) ~= "string" then m = tostring(m or "(missing error message)") end
	return errorFormat:format(err.counter or -1, self:ColorError(m))
	--return errorFormat:format(err.time or "unknown", err.counter or -1, err.source or "local", self:ColorError(m or ""))
end

function BugSack:ColorError(err)
	local ret = err
	ret = ret:gsub("|([^chHr])", "||%1") -- pipe char
	ret = ret:gsub("|$", "||") -- pipe char
	ret = ret:gsub("\nLocals:|r\n", "\n|cFFFFFFFFLocals:|r\n")
	ret = ret:gsub("\nLocals:\n", "\n|cFFFFFFFFLocals:|r\n")
	ret = ret:gsub("[Ii][Nn][Tt][Ee][Rr][Ff][Aa][Cc][Ee]\\[Aa][Dd][Dd][Oo][Nn][Ss]\\", "")
	ret = ret:gsub("%{\n +%}", "{}") -- locals: empty table spanning lines
	ret = ret:gsub("([ ]-)([%a_][%a_%d]+) = ", "%1|cffffff80%2|r = ") -- local
	ret = ret:gsub("= (%d+)\n", "= |cffff7fff%1|r\n") -- locals: number
	ret = ret:gsub("<function>", "|cffffea00<function>|r") -- locals: function
	ret = ret:gsub("<table>", "|cffffea00<table>|r") -- locals: table
	ret = ret:gsub("= nil\n", "= |cffff7f7fnil|r\n") -- locals: nil
	ret = ret:gsub("= true\n", "= |cffff9100true|r\n") -- locals: true
	ret = ret:gsub("= false\n", "= |cffff9100false|r\n") -- locals: false
	ret = ret:gsub("= \"([^\n]+)\"\n", "= |cff8888ff\"%1\"|r\n") -- locals: string
	ret = ret:gsub("defined %@(.-):(%d+)", "@ |cffeda55f%1|r:|cff00ff00%2|r:") -- Files/Line Numbers of locals
	ret = ret:gsub("([%w_%.%-]+%.lua):(%d+):", "|cffeda55f%1|r:|cff00ff00%2|r:") -- File/line references, including first line
	ret = ret:gsub("\n(.-):(%d+):", "\n|cffeda55f%1|r:|cff00ff00%2|r:") -- Remaining file/line references
	ret = ret:gsub("(%b())", "|cff999999%1|r") -- Balanced parenthetical sections
	ret = ret:gsub("([`'])(.-)([`'])", "|cff8888ff%1%2%3|r") -- Other quotes
	return ret
end

function BugSack:BuildDiagnosticReport(err)
	if type(err) ~= "table" then return "No error selected." end
	local version, build, buildDate, interface = GetBuildInfo()
	local function metadata(addon, field)
		if not GetAddOnMetadata then return "unknown" end
		return GetAddOnMetadata(addon, field) or "unknown"
	end
	local message = getErrorMessage(err)
	local mainAndStack, locals = message:match("^(.-)\nLocals:|r\n(.*)$")
	if not mainAndStack then mainAndStack, locals = message:match("^(.-)\nLocals:\n(.*)$") end
	mainAndStack = mainAndStack or message
	mainAndStack = mainAndStack:gsub("\n%s*%-%-%-$", "")
	local firstLine, stack = mainAndStack:match("^([^\n]*)\n(.*)$")
	if not firstLine then firstLine = mainAndStack end
	if type(err.stack) == "string" and err.stack ~= "" then stack = err.stack end
	if type(err.locals) == "string" and err.locals ~= "" then locals = err.locals end
	if locals then locals = locals:gsub("\n%s*%-%-%-$", "") end
	local lines = {
		"BugSack Diagnostic Report",
		"Generated: " .. date("%Y/%m/%d %H:%M:%S"),
		"Client: " .. tostring(version or "unknown") .. " (build " .. tostring(build or "unknown") .. ")",
		"Build date: " .. tostring(buildDate or "unknown"),
		"Interface: " .. tostring(interface or "unknown"),
		"Locale: " .. tostring(GetLocale and GetLocale() or "unknown"),
		"BugSack fork: " .. metadata("BugSack", "X-Fork-Version") .. " (original " .. metadata("BugSack", "Version") .. ")",
		"BugGrabber fork: " .. metadata("!BugGrabber", "X-Fork-Version") .. " (original " .. metadata("!BugGrabber", "Version") .. ")",
		"Session: " .. tostring(err.session or "unknown"),
		"First recorded: " .. tostring(err.time or "unknown"),
		"Last occurrence: " .. tostring(err.lastSeen or err.time or "unknown"),
		"Occurrences: " .. tostring(err.counter or 1),
		"Error type: " .. tostring(err.type or "error"),
		"Received from: " .. tostring(err.source or "local"),
		"",
		"Error:",
		tostring(firstLine or "(no message)")
	}
	if stack and stack ~= "" then
		lines[#lines + 1] = ""
		lines[#lines + 1] = "Stack trace:"
		lines[#lines + 1] = stack
	end
	if locals and locals ~= "" then
		lines[#lines + 1] = ""
		lines[#lines + 1] = "Captured locals:"
		lines[#lines + 1] = locals
	end
	return table.concat(lines, "\n")
end

function BugSack:ShowDiagnosticReport(err)
	if type(err) ~= "table" then return end
	if not diagnosticFrame then
		diagnosticFrame = CreateFrame("Frame", "BugSackDiagnosticReportFrame", UIParent)
		diagnosticFrame:SetWidth(620)
		diagnosticFrame:SetHeight(440)
		diagnosticFrame:SetPoint("CENTER")
		diagnosticFrame:SetFrameStrata("DIALOG")
		diagnosticFrame:SetMovable(true)
		diagnosticFrame:EnableMouse(true)
		diagnosticFrame:RegisterForDrag("LeftButton")
		diagnosticFrame:SetScript("OnDragStart", diagnosticFrame.StartMoving)
		diagnosticFrame:SetScript("OnDragStop", diagnosticFrame.StopMovingOrSizing)
		if diagnosticFrame.SetClampedToScreen then diagnosticFrame:SetClampedToScreen(true) end
		diagnosticFrame:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16,
			insets = {left = 4, right = 4, top = 4, bottom = 4}
		})
		diagnosticFrame:SetBackdropColor(0, 0, 0, 0.96)
		local title = diagnosticFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		title:SetPoint("TOPLEFT", diagnosticFrame, "TOPLEFT", 16, -14)
		title:SetText(L["Diagnostic report"])
		local instruction = diagnosticFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		instruction:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -7)
		instruction:SetWidth(550)
		instruction:SetJustifyH("LEFT")
		instruction:SetText(L["Press Ctrl+C to copy the selected report text. WoW does not allow addons to write directly to the clipboard."] .. "\n" .. L["Review the report before sharing; captured locals may contain personal or account-specific data."])
		local close = CreateFrame("Button", nil, diagnosticFrame, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", diagnosticFrame, "TOPRIGHT", -2, -2)
		local scroll = CreateFrame("ScrollFrame", "BugSackDiagnosticReportScroll", diagnosticFrame, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", diagnosticFrame, "TOPLEFT", 12, -58)
		scroll:SetPoint("BOTTOMRIGHT", diagnosticFrame, "BOTTOMRIGHT", -32, 48)
		diagnosticEditBox = CreateFrame("EditBox", "BugSackDiagnosticReportText", scroll)
		diagnosticEditBox:SetAutoFocus(false)
		diagnosticEditBox:SetMultiLine(true)
		diagnosticEditBox:SetFontObject(ChatFontNormal)
		diagnosticEditBox:SetWidth(560)
		diagnosticEditBox:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
		diagnosticEditBox:SetMaxLetters(200000)
		diagnosticEditBox:EnableMouse(true)
		diagnosticEditBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		scroll:SetScrollChild(diagnosticEditBox)
		local selectAll = CreateFrame("Button", "BugSackDiagnosticSelectAllButton", diagnosticFrame, "UIPanelButtonTemplate2")
		selectAll:SetSize(100, 24)
		selectAll:SetPoint("BOTTOMLEFT", diagnosticFrame, "BOTTOMLEFT", 14, 12)
		selectAll:SetText(L["Select all"])
		selectAll:SetScript("OnClick", function()
			diagnosticEditBox:SetFocus()
			diagnosticEditBox:HighlightText()
		end)
		local done = CreateFrame("Button", "BugSackDiagnosticCloseButton", diagnosticFrame, "UIPanelButtonTemplate2")
		done:SetSize(90, 24)
		done:SetPoint("BOTTOMRIGHT", diagnosticFrame, "BOTTOMRIGHT", -14, 12)
		done:SetText(CLOSE or L["Close"])
		done:SetScript("OnClick", function() diagnosticFrame:Hide() end)
	end
	local report = self:BuildDiagnosticReport(err)
	diagnosticEditBox:SetText(report)
	local lineCount = select(2, report:gsub("\n", "\n")) + 1
	diagnosticEditBox:SetHeight(math.max(320, lineCount * 15 + 20))
	local scroll = _G.BugSackDiagnosticReportScroll
	if scroll then scroll:SetVerticalScroll(0) end
	diagnosticFrame:Show()
	diagnosticEditBox:SetFocus()
	diagnosticEditBox:HighlightText()
end

function BugSack:Reset()
	local preserveIgnored = self.db and self.db.keepIgnoredOnWipe
	local preserved = 0
	if preserveIgnored then
		preserved = BugGrabber:Reset(function(err) return self:IsIgnored(err) end) or 0
	else
		BugGrabber:Reset()
	end
	self:RefreshCurrentView()
	if preserved > 0 then
		print(L["Wiped stored bugs; preserved %d ignored error records."]:format(preserved))
	else
		print(L["All stored bugs have been exterminated painfully."])
	end
	if BugSackLDB then BugSackLDB:Update() end
end

-- The Error catching function.
do
	local lastError = nil
	function BugSack:OnError(event, err)
		if err and self:IsIgnored(err) then
			if BugSackLDB then BugSackLDB:Update() end
			return
		end

		if viewInitialized and (currentSackSession == nil or currentSackSession == BugGrabber:GetSessionId()) then
			self:RefreshCurrentView()
		end

		if not lastError or GetTime() > (lastError + 2) then
			if self.db.soundEnabled and type(self.db.soundMedia) == "string" and self.db.soundMedia ~= "" then
				if not media then media = LibStub("LibSharedMedia-3.0", true) end
				local sound
				if self.db.soundMedia == "BugSack: Fatality" then
					sound = "Interface\\AddOns\\BugSack\\Media\\error.wav"
				elseif media then
					sound = media:Fetch("sound", self.db.soundMedia)
				end
				if sound then PlaySoundFile(sound) end
			end
			if self.db.auto then self:OpenSack() end
			if self.db.chatframe then print(L["There's a bug in your soup!"]) end
			lastError = GetTime()
		end
		if BugSackLDB then BugSackLDB:Update() end
	end
end

-- Sends the current session errors to another player using AceComm-3.0
function BugSack:SendBugsToUser(player, session)
	if type(player) ~= "string" or player:trim():len() < 2 then
		error("Player needs to be a valid string.")
	end
	if not self.Serialize then return end

	local errors = self:GetErrors(session)
	if not errors or #errors == 0 then return end
	local sz = self:Serialize(errors)
	self:SendCommMessage("BugSack", sz, "WHISPER", player, "BULK")

	print(L["%d bugs have been sent to %s. He must have BugSack to be able to examine them."]:format(#errors, player))
end

function BugSack:OnBugComm(prefix, message, distribution, sender)
	if prefix ~= "BugSack" or not self.Deserialize then return end
	if distribution ~= "WHISPER" then return end
	if type(sender) ~= "string" or sender == "" or #sender > 64 then return end
	if type(message) ~= "string" or #message > 262144 then
		print("Rejected an oversized or invalid incoming BugSack message.")
		return
	end

	local good, data = self:Deserialize(message)
	if not good or type(data) ~= "table" then
		print("Failure to deserialize incoming data from " .. sender .. ".")
		return
	end

	local count = #data
	if count < 1 or count > 200 then
		print("Rejected an incoming BugSack package with an invalid error count.")
		return
	end

	local session = BugGrabber:GetSessionId()
	local accepted = 0
	for i = 1, count do
		local incoming = data[i]
		if type(incoming) == "table" then
			local messageText = incoming.message
			local validMessage = type(messageText) == "string" and #messageText <= 12000
			if type(messageText) == "table" then
				validMessage = #messageText > 0
				local total = 0
				for j = 1, #messageText do
					if type(messageText[j]) ~= "string" then validMessage = false; break end
					total = total + #messageText[j]
					if total > 12000 then validMessage = false; break end
				end
				for key in pairs(messageText) do
					if type(key) ~= "number" or key < 1 or key > #messageText or key ~= math.floor(key) then validMessage = false; break end
				end
			end
			if validMessage then
				if type(messageText) == "table" then
					local chunks = {}
					for j = 1, #messageText do chunks[j] = messageText[j] end
					messageText = chunks
				end
				local receivedCounter = tonumber(incoming.counter)
				if not receivedCounter or receivedCounter ~= receivedCounter or receivedCounter < 1 or receivedCounter > 1000000 then
					receivedCounter = 1
				else
					receivedCounter = math.floor(receivedCounter)
				end
				local copy = {
					message = messageText,
					session = session,
					time = type(incoming.time) == "string" and #incoming.time <= 64 and incoming.time or date("%Y/%m/%d %H:%M:%S"),
					type = incoming.type == "event" and "event" or "error",
					counter = receivedCounter,
					source = sender,
				}
				BugGrabber:StoreError(copy)
				accepted = accepted + 1
			end
		end
	end

	if accepted > 0 then
		print(L["You've received %d bugs from %s."]:format(accepted, sender))
		self:RefreshCurrentView()
		if BugSackLDB then BugSackLDB:Update() end
	else
		print("No valid errors were found in the incoming BugSack package.")
	end
end

BugSack:SetScript("OnEvent", function(self, event, addon)
	if event == "ADDON_LOADED" and addon == "BugSack" then
		local ac = LibStub("AceComm-3.0", true)
		if ac then ac:Embed(self) end
		local as = LibStub("AceSerializer-3.0", true)
		if as then as:Embed(self) end

		local popup = _G.StaticPopupDialogs
		if type(popup) ~= "table" then popup = {} end
		if type(popup["BugSackSendBugs"]) ~= "table" then
			popup["BugSackSendBugs"] = {
				text = L["Send all bugs from the currently viewed session (%d) in the sack to the player specified below."],
				button1 = L["Send"],
				button2 = CLOSE,
				timeout = 0,
				whileDead = true,
				hideOnEscape = true,
				hasEditBox = true,
				OnAccept = function(self, data)
					local recipient = self.editBox:GetText()
					BugSack:SendBugsToUser(recipient, data)
				end,
				OnShow = function(self)
					self.button1:Disable()
				end,
				EditBoxOnTextChanged = function(self, data)
					if self:GetText():len() > 1 then
						self:GetParent().button1:Enable()
					else
						self:GetParent().button1:Disable()
					end
				end,
				enterClicksFirstButton = true,
				OnCancel = function() show() end, -- Need to wrap it so we don't pass |self| as an error argument to show().
			}
		end

		if type(BugSackDB) ~= "table" then BugSackDB = {} end
		local sv = BugSackDB
		sv.profileKeys = nil
		sv.profiles = nil
		if type(sv.auto) ~= "boolean" then sv.auto = false end
		if type(sv.chatframe) ~= "boolean" then sv.chatframe = false end
		if type(sv.filterAddonMistakes) ~= "boolean" then sv.filterAddonMistakes = true end
		if type(sv.soundEnabled) ~= "boolean" then
			if type(sv.mute) == "boolean" then
				sv.soundEnabled = not sv.mute
			else
				sv.soundEnabled = true
			end
		end
		-- The old default selected this sound automatically. Treat that legacy
		-- value as no selection so the new default is genuinely silent.
		if sv.soundMedia == "BugSack: Fatality" then sv.soundMedia = nil end
		if type(sv.soundMedia) ~= "string" then sv.soundMedia = nil end
		if type(sv.ignoredErrors) ~= "table" then sv.ignoredErrors = {} end
		if type(sv.keepIgnoredOnWipe) ~= "boolean" then sv.keepIgnoredOnWipe = true end
		sv.mute = nil
		self.db = sv

		if media then
			media:Register("sound", "BugSack: Fatality", "Interface\\AddOns\\BugSack\\Media\\error.wav")
		end
	elseif event == "PLAYER_LOGIN" then
		-- Make sure we grab any errors fired before bugsack loaded.
		local session = self:GetErrors(BugGrabber:GetSessionId())
		if #session > 0 then self:OnError() end

		if self.RegisterComm then
			self:RegisterComm("BugSack", "OnBugComm")
		end

		-- Set up our error event handler
		BugGrabber.RegisterCallback(self, "BugGrabber_BugGrabbed", "OnError")
		BugGrabber.RegisterCallback(self, "BugGrabber_BugGrabbedAgain", "OnError")
		BugGrabber.RegisterCallback(self, "BugGrabber_EventGrabbed", "OnError")
		BugGrabber.RegisterCallback(self, "BugGrabber_EventGrabbedAgain", "OnError")

		if BugGrabber.SetAddonActionEventsEnabled then
			BugGrabber:SetAddonActionEventsEnabled(not self:GetFilter())
		elseif not self:GetFilter() then
			BugGrabber:RegisterAddonActionEvents()
		else
			BugGrabber:UnregisterAddonActionEvents()
		end
		
		SlashCmdList.BugSack = function() InterfaceOptionsFrame_OpenToCategory("BugSack") end
		SLASH_BugSack1 = "/bugsack"
	end
end)
BugSack:RegisterEvent("ADDON_LOADED")
BugSack:RegisterEvent("PLAYER_LOGIN")

-- vim:set ts=4:
