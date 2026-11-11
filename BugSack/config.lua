if not BugGrabber then return end

local frame = CreateFrame("Frame", nil, InterfaceOptionsFramePanelContainer)
frame.name = "BugSack"
frame:Hide()

local checkboxCounter = 0
local function createCheckbox(parent, label, description, onClick)
	checkboxCounter = checkboxCounter + 1
	local check = CreateFrame("CheckButton", "BugSackOptionsCheck" .. checkboxCounter, parent, "InterfaceOptionsCheckButtonTemplate")
	check:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
		onClick(self, self:GetChecked() and true or false)
	end)
	check.label = _G[check:GetName() .. "Text"]
	check.label:SetText(label)
	local parentWidth = parent:GetWidth()
	if not parentWidth or parentWidth < 100 then parentWidth = 360 end
	check.label:SetWidth(math.max(220, parentWidth - 58))
	check.label:SetJustifyH("LEFT")
	check.tooltipText = label
	check.tooltipRequirement = description
	return check
end

local numericInputCounter = 0
local function createNumericInput(parent, labelText, description, value, setter, y)
	numericInputCounter = numericInputCounter + 1
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, y)
	label:SetWidth(185)
	label:SetText(labelText)
	label:SetJustifyH("LEFT")

	local input = CreateFrame("EditBox", "BugSackNumericInput" .. numericInputCounter, parent, "InputBoxTemplate")
	input:SetSize(76, 20)
	input:SetPoint("LEFT", label, "RIGHT", 8, 0)
	input:SetAutoFocus(false)
	input:SetNumeric(true)
	input:SetMaxLetters(10)
	input:SetText(tostring(value))
	input.tooltipText = labelText
	input.tooltipRequirement = description

	local function apply(self)
		local number = tonumber(self:GetText())
		if number and setter(number) then
			value = math.floor(number)
			self:SetText(tostring(value))
		else
			self:SetText(tostring(value))
			DEFAULT_CHAT_FRAME:AddMessage("BugSack: Please enter a valid positive whole number.")
		end
	end
	input:SetScript("OnEnterPressed", function(self)
		apply(self)
		self:ClearFocus()
	end)
	input:SetScript("OnEditFocusLost", apply)
	input:SetScript("OnEscapePressed", function(self)
		self:SetText(tostring(value))
		self:ClearFocus()
	end)
	return input
end

local function createPopup(parent, name, width)
	local popup = CreateFrame("Frame", name, UIParent)
	popup:SetFrameStrata("DIALOG")
	popup:SetWidth(width)
	popup:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4}
	})
	popup:SetBackdropColor(0, 0, 0, 0.96)
	if popup.SetClampedToScreen then popup:SetClampedToScreen(true) end
	popup:Hide()
	return popup
end

local function anchorPopup(popup, anchor, width, height)
	popup:SetHeight(height)
	popup:ClearAllPoints()
	local screenWidth = UIParent:GetWidth()
	local alignRight = anchor:GetRight() + width > screenWidth
	local openAbove = anchor:GetBottom() - height < 0
	if openAbove then
		if alignRight then popup:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 4)
		else popup:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4) end
	else
		if alignRight then popup:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
		else popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4) end
	end
end

local function buildSoundDropdown(parent, media, y)
	local L = LibStub("AceLocale-3.0"):GetLocale("BugSack")
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, y)
	label:SetText(L["Notification sound"])

	local button = CreateFrame("Button", "BugSackSoundSelectButton", parent, "UIPanelButtonTemplate2")
	button:SetSize(220, 24)
	button:SetPoint("TOPLEFT", label, "BOTTOMLEFT", -4, -7)

	local popup = createPopup(parent, "BugSackSoundSelectPopup", 220)
	local scroll = CreateFrame("ScrollFrame", "BugSackSoundSelectScroll", popup, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", popup, "TOPLEFT", 10, -10)
	scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -30, 10)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetWidth(178)
	scroll:SetScrollChild(content)
	local rows = {}

	local function selectedText()
		local selected = BugSack.db.soundMedia
		if not selected then return L["None"] end
		if selected == "BugSack: Fatality" then return selected end
		if media then
			local list = media:List("sound") or {}
			for i = 1, #list do
				if list[i] == selected then return selected end
			end
		end
		return selected .. " (unavailable)"
	end

	local function getChoices()
		local choices = {{label = L["None"], value = nil}}
		local names = {}
		if media then
			local list = media:List("sound") or {}
			for i = 1, #list do names[#names + 1] = list[i] end
		end
		local foundFatality = false
		for i = 1, #names do
			if names[i] == "BugSack: Fatality" then foundFatality = true end
		end
		if not foundFatality then names[#names + 1] = "BugSack: Fatality" end
		local foundSelected = not BugSack.db.soundMedia
		for i = 1, #names do
			if names[i] == BugSack.db.soundMedia then foundSelected = true end
		end
		if BugSack.db.soundMedia and not foundSelected then names[#names + 1] = BugSack.db.soundMedia end
		table.sort(names)
		for i = 1, #names do
			local name = names[i]
			local display = name
			if name ~= "BugSack: Fatality" and media and not media:Fetch("sound", name) then
				display = name .. " (unavailable)"
			end
			choices[#choices + 1] = {label = display, value = name}
		end
		return choices
	end

	local function refreshRows()
		local choices = getChoices()
		local rowHeight = 22
		content:SetHeight(#choices * rowHeight)
		local selectedIndex = 1
		for i = 1, #choices do
			if choices[i].value == BugSack.db.soundMedia then selectedIndex = i end
			local row = rows[i]
			if not row then
				row = CreateFrame("Button", nil, content)
				row:SetHeight(rowHeight)
				row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
				row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				row.label:SetPoint("LEFT", row, "LEFT", 5, 0)
				row.label:SetPoint("RIGHT", row, "RIGHT", -5, 0)
				row.label:SetJustifyH("LEFT")
				row:SetScript("OnClick", function(self)
					BugSack.db.soundMedia = self.soundValue
					button:SetText(selectedText())
					popup:Hide()
				end)
				rows[i] = row
			end
			row.soundValue = choices[i].value
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((i - 1) * rowHeight))
			row:SetWidth(178)
			local marker = choices[i].value == BugSack.db.soundMedia and "|cffffd100> |r" or "   "
			local display = choices[i].label
			if #display > 30 then display = display:sub(1, 27) .. "..." end
			row.label:SetText(marker .. display)
			row:Show()
		end
		for i = #choices + 1, #rows do rows[i]:Hide() end
		local height = math.min(260, #choices * rowHeight + 20)
		local visibleHeight = math.max(1, height - 20)
		local maxScroll = math.max(0, #choices * rowHeight - visibleHeight)
		local selectedScroll = (selectedIndex - 1) * rowHeight - (visibleHeight / 2)
		scroll:SetVerticalScroll(math.max(0, math.min(maxScroll, selectedScroll)))
		anchorPopup(popup, button, 220, height)
	end

	button:SetText(selectedText())
	button:SetScript("OnClick", function()
		if popup:IsShown() then
			popup:Hide()
		else
			refreshRows()
			popup:Show()
		end
	end)
	return button
end

local function createIgnoreManager()
	local L = LibStub("AceLocale-3.0"):GetLocale("BugSack")
	local manager = CreateFrame("Frame", "BugSackIgnoreManager", UIParent)
	manager:SetSize(500, 360)
	manager:SetPoint("CENTER")
	manager:SetFrameStrata("DIALOG")
	manager:SetMovable(true)
	manager:EnableMouse(true)
	manager:RegisterForDrag("LeftButton")
	manager:SetScript("OnDragStart", manager.StartMoving)
	manager:SetScript("OnDragStop", manager.StopMovingOrSizing)
	manager:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4}
	})
	manager:SetBackdropColor(0, 0, 0, 0.96)
	if manager.SetClampedToScreen then manager:SetClampedToScreen(true) end

	local title = manager:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", manager, "TOPLEFT", 16, -14)
	title:SetText(L["Ignored errors"])
	local close = CreateFrame("Button", nil, manager, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", manager, "TOPRIGHT", -2, -2)

	local scroll = CreateFrame("ScrollFrame", "BugSackIgnoreManagerScroll", manager, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", manager, "TOPLEFT", 12, -44)
	scroll:SetPoint("BOTTOMRIGHT", manager, "BOTTOMRIGHT", -32, 12)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetWidth(440)
	scroll:SetScrollChild(content)
	local rows = {}
	local removeButtonCounter = 0
	local empty = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	empty:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -8)
	empty:SetText(L["No ignored errors"])

	local function refresh()
		local entries = BugSack:GetIgnoredErrors()
		local rowHeight = 48
		content:SetHeight(math.max(40, #entries * rowHeight))
		if #entries == 0 then empty:Show() else empty:Hide() end
		for i = 1, #entries do
			local row = rows[i]
			if not row then
				row = CreateFrame("Frame", nil, content)
				row:SetHeight(rowHeight)
				row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -5)
				row.label:SetWidth(320)
				row.label:SetJustifyH("LEFT")
				row.label:SetJustifyV("TOP")
				removeButtonCounter = removeButtonCounter + 1
				row.remove = CreateFrame("Button", "BugSackIgnoreRemoveButton" .. removeButtonCounter, row, "UIPanelButtonTemplate2")
				row.remove:SetSize(80, 22)
				row.remove:SetPoint("RIGHT", row, "RIGHT", -4, 0)
				row.remove:SetText(L["Remove"])
				row.remove:SetScript("OnClick", function(self)
					BugSack:RemoveIgnoredError(self.ignoreKey)
					refresh()
				end)
				rows[i] = row
			end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((i - 1) * rowHeight))
			row:SetWidth(440)
			row.label:SetText(entries[i].label .. "\n" .. entries[i].added)
			row.remove.ignoreKey = entries[i].key
			row:Show()
		end
		for i = #entries + 1, #rows do rows[i]:Hide() end
		scroll:SetVerticalScroll(0)
	end
	manager:SetScript("OnShow", refresh)
	manager.refresh = refresh
	manager:Hide()
	return manager
end

frame:SetScript("OnShow", function()
	local L = LibStub("AceLocale-3.0"):GetLocale("BugSack")
	local media = LibStub("LibSharedMedia-3.0", true)
	local icon = LibStub("LibDBIcon-1.0", true)

	local panelWidth = frame:GetWidth()
	if not panelWidth or panelWidth < 100 then
		panelWidth = InterfaceOptionsFramePanelContainer:GetWidth()
	end
	if not panelWidth or panelWidth < 100 then panelWidth = 450 end
	local contentWidth = math.max(290, math.min(620, panelWidth - 60))

	local scroll = CreateFrame("ScrollFrame", "BugSackOptionsScrollFrame", frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -8)
	scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 8)
	scroll:EnableMouseWheel(true)
	local content = CreateFrame("Frame", "BugSackOptionsContent", scroll)
	content:SetWidth(contentWidth)
	content:SetHeight(740)
	scroll:SetScrollChild(content)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local maximum = math.max(0, content:GetHeight() - self:GetHeight())
		local nextValue = self:GetVerticalScroll() - (delta * 40)
		self:SetVerticalScroll(math.max(0, math.min(maximum, nextValue)))
	end)

	local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -12)
	title:SetText("BugSack")

	local subtitle = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	subtitle:SetPoint("RIGHT", content, "RIGHT", -12, 0)
	subtitle:SetHeight(40)
	subtitle:SetJustifyH("LEFT")
	subtitle:SetJustifyV("TOP")
	subtitle:SetText("BugSack collects and displays Lua errors captured by BugGrabber. Configure notifications, capture protection, storage and ignored errors below.")

	local autoPopup = createCheckbox(content, L["Auto popup"], L.autoDesc, function(self, value)
		BugSack.db.auto = value
	end)
	autoPopup:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -116)
	autoPopup:SetChecked(BugSack.db.auto)

	local chatFrame = createCheckbox(content, L["Chatframe output"], L.chatFrameDesc, function(self, value)
		BugSack.db.chatframe = value
	end)
	chatFrame:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -150)
	chatFrame:SetChecked(BugSack.db.chatframe)

	local minimap
	if icon then
		minimap = createCheckbox(content, L["Minimap icon"], L.minimapDesc, function(self, value)
			if type(BugSackLDBIconDB) ~= "table" then BugSackLDBIconDB = {} end
			BugSackLDBIconDB.hide = not value
			if BugSackLDBIconDB.hide then icon:Hide("BugSack") else icon:Show("BugSack") end
		end)
		minimap:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -184)
		minimap:SetChecked(not (BugSackLDBIconDB and BugSackLDBIconDB.hide))
	end

	local filter = createCheckbox(content, L["Filter addon mistakes"], L.filterDesc, function(self, value)
		BugSack:SetFilter(value)
	end)
	filter:SetPoint("TOPLEFT", content, "TOPLEFT", 8, minimap and -218 or -184)
	filter:SetChecked(BugSack:GetFilter())

	local throttle = createCheckbox(content, L["Throttle at excessive amount"], L.throttleDesc, function(self, value)
		BugGrabber:UseThrottling(value)
	end)
	throttle:SetPoint("TOPLEFT", content, "TOPLEFT", 8, minimap and -252 or -218)
	throttle:SetChecked(BugGrabber:IsThrottling())

	local save = createCheckbox(content, L["Save errors"], L.saveDesc, function(self, value)
		BugGrabber:ToggleSave()
		self:SetChecked(BugGrabber:GetSave())
	end)
	save:SetPoint("TOPLEFT", content, "TOPLEFT", 8, minimap and -286 or -252)
	save:SetChecked(BugGrabber:GetSave())

	local clear = CreateFrame("Button", "BugSackSaveButton", content, "UIPanelButtonTemplate2")
	clear:SetText(L["Wipe saved bugs"])
	clear:SetSize(160, 24)
	clear:SetPoint("TOPLEFT", content, "TOPLEFT", 24, minimap and -324 or -290)
	clear:SetScript("OnClick", function() BugSack:Reset() end)
	clear.tooltipText = L["Wipe saved bugs"]
	clear.tooltipRequirement = L.wipeDesc

	local limitLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	limitLabel:SetPoint("TOPLEFT", content, "TOPLEFT", 18, minimap and -366 or -332)
	limitLabel:SetText(L["Limit"])
	local limitValue = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	limitValue:SetText(BugGrabber:GetLimit())
	local limitSlider = CreateFrame("Slider", "BugSackErrorLimitSlider", content)
	limitSlider:SetHeight(17)
	limitSlider:SetWidth(150)
	limitSlider:SetOrientation("HORIZONTAL")
	limitSlider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	limitSlider:SetBackdrop({
		bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
		edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
		edgeSize = 8, tile = true, tileSize = 8,
		insets = {left = 3, right = 3, top = 6, bottom = 6}
	})
	limitSlider:SetMinMaxValues(10, MAX_BUGGRABBER_ERRORS or 1000)
	limitSlider:SetValue(BugGrabber:GetLimit())
	limitSlider:SetValueStep(10)
	limitSlider:SetScript("OnValueChanged", function(self, value)
		local v = math.floor(math.abs(value))
		BugGrabber:SetLimit(v)
		limitValue:SetText(v)
	end)
	limitSlider:SetPoint("LEFT", limitLabel, "RIGHT", 28, 0)
	limitValue:SetPoint("LEFT", limitSlider, "RIGHT", 8, 0)

	local soundDropdown = buildSoundDropdown(content, media, minimap and -410 or -376)

	local keepIgnored = createCheckbox(content, L["Keep ignored errors on wipe"], L.keepIgnoredDesc, function(self, value)
		BugSack.db.keepIgnoredOnWipe = value
	end)
	keepIgnored:SetPoint("TOPLEFT", content, "TOPLEFT", 8, minimap and -508 or -474)
	keepIgnored:SetChecked(BugSack.db.keepIgnoredOnWipe)

	local ignoreManagerButton = CreateFrame("Button", "BugSackIgnoreManagerButton", content, "UIPanelButtonTemplate2")
	ignoreManagerButton:SetSize(190, 24)
	ignoreManagerButton:SetPoint("TOPLEFT", content, "TOPLEFT", 16, minimap and -546 or -512)
	ignoreManagerButton:SetText(L["Manage ignored errors"])
	local ignoreManager = createIgnoreManager()
	ignoreManagerButton:SetScript("OnClick", function() ignoreManager:Show() end)

	local thresholdInput = createNumericInput(content, L["Errors per second"], L.thresholdDesc, BugGrabber:GetThrottleThreshold(), function(value)
		return BugGrabber:SetThrottleThreshold(value)
	end, minimap and -590 or -556)

	local resumeInput = createNumericInput(content, L["Resume after (seconds)"], L.resumeDesc, BugGrabber:GetResumeDelay(), function(value)
		return BugGrabber:SetResumeDelay(value)
	end, minimap and -628 or -594)

	local soundEnabled = createCheckbox(content, L["Enable sound"], L.soundEnabledDesc, function(self, value)
		BugSack.db.soundEnabled = value
	end)
	soundEnabled:SetPoint("TOPLEFT", content, "TOPLEFT", 8, minimap and -666 or -632)
	soundEnabled:SetChecked(BugSack.db.soundEnabled)

	frame:SetScript("OnShow", nil)
end)

InterfaceOptions_AddCategory(frame)
