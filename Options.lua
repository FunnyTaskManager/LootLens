local _, ns = ...

local floor = math.floor

local CLASS_IDS = { 2, 4, 3, 9, 7, 0, 5, 1, 16, 15, 12, 6, 11, 13, 8 }
local GRAY = "|cff808080"
local ENTRIES_NAME = "GreedIsGoodOptionsEntries"

local panel = CreateFrame("Frame", "GreedIsGoodOptions", InterfaceOptionsFramePanelContainer)
panel.name = "GreedIsGood"
panel:Hide()
InterfaceOptions_AddCategory(panel)

local checks, built = {}
local dropdown, slider

function ns.OpenOptions()
	InterfaceOptionsFrame_OpenToCategory(panel)
	InterfaceOptionsFrame_OpenToCategory(panel)
end

local function Label(font, text, x, y)
	local label = panel:CreateFontString(nil, "ARTWORK", font)
	label:SetPoint("TOPLEFT", x, -y)
	label:SetText(text)
end

local function Check(name, text, x, y, get, set)
	local check = CreateFrame("CheckButton", "GreedIsGoodOptions" .. name, panel, "InterfaceOptionsCheckButtonTemplate")
	check:SetPoint("TOPLEFT", x, -y)
	_G[check:GetName() .. "Text"]:SetText(text)
	check:HookScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		ns.Refresh()
	end)
	check.get = get
	checks[#checks + 1] = check
end

local function Button(name, text, x, y, onClick)
	local button = CreateFrame("Button", "GreedIsGoodOptions" .. name, panel, "UIPanelButtonTemplate")
	button:SetWidth(150)
	button:SetHeight(22)
	button:SetPoint("TOPLEFT", x, -y)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
end

local function QualityText(quality)
	return ITEM_QUALITY_COLORS[quality].hex .. _G["ITEM_QUALITY" .. quality .. "_DESC"] .. "|r"
end

local function SelectQuality(self)
	ns.db.minQuality = self.value
	UIDropDownMenu_SetSelectedValue(dropdown, self.value)
	UIDropDownMenu_SetText(dropdown, QualityText(self.value))
	ns.Refresh()
end

local function InitQuality()
	for quality = 0, 5 do
		local info = UIDropDownMenu_CreateInfo()
		info.text = QualityText(quality)
		info.value = quality
		info.func = SelectQuality
		info.checked = ns.db.minQuality == quality
		UIDropDownMenu_AddButton(info)
	end
end

local function SliderText(value)
	_G[ENTRIES_NAME .. "Text"]:SetText("Хранить розыгрышей: " .. value)
end

local function Build()
	Label("GameFontNormalLarge", "GreedIsGood", 16, 16)
	Label("GameFontHighlightSmall", GRAY .. "Окно розыгрыша добычи: кто что выбрал, броски и победитель. Открыть: /loot|r", 16, 40)

	Label("GameFontNormal", "Окно", 16, 64)
	Check("AutoShow", "Открывать окно при начале розыгрыша", 20, 80, function()
		return ns.db.autoShow
	end, function(on)
		ns.db.autoShow = on
	end)
	Check("Minimap", "Кнопка у миникарты", 20, 104, function()
		return not ns.db.minimap.hide
	end, function(on)
		ns.db.minimap.hide = not on
		ns.UpdateMinimapButton()
	end)

	Label("GameFontNormal", "Что показывать", 16, 140)
	Label("GameFontHighlight", "Качество не ниже", 24, 166)
	dropdown = CreateFrame("Frame", "GreedIsGoodOptionsQuality", panel, "UIDropDownMenuTemplate")
	dropdown:SetPoint("TOPLEFT", 150, -156)
	UIDropDownMenu_SetWidth(dropdown, 120)
	UIDropDownMenu_Initialize(dropdown, InitQuality)
	Check("ShowPassed", "Показывать отказавшихся", 20, 192, function()
		return ns.db.showPassed
	end, function(on)
		ns.db.showPassed = on
	end)
	Check("ShowWaiting", "Показывать тех, кто не нажал", 20, 216, function()
		return ns.db.showWaiting
	end, function(on)
		ns.db.showWaiting = on
	end)

	Label("GameFontHighlight", "Категории предметов", 24, 252)
	local shown = 0
	for _, classID in ipairs(CLASS_IDS) do
		local name = GetItemClassInfo(classID)
		if name then
			Check("Class" .. classID, name, 20 + (shown % 2) * 300, 270 + floor(shown / 2) * 24, function()
				return ns.db.classes[classID] ~= false
			end, function(on)
				if on then
					ns.db.classes[classID] = nil
				else
					ns.db.classes[classID] = false
				end
			end)
			shown = shown + 1
		end
	end

	Label("GameFontNormal", "История", 16, 480)
	slider = CreateFrame("Slider", ENTRIES_NAME, panel, "OptionsSliderTemplate")
	slider:SetPoint("TOPLEFT", 28, -520)
	slider:SetWidth(240)
	slider:SetMinMaxValues(10, 200)
	slider:SetValueStep(10)
	_G[ENTRIES_NAME .. "Low"]:SetText("10")
	_G[ENTRIES_NAME .. "High"]:SetText("200")
	slider:SetScript("OnValueChanged", function(_, value)
		value = floor(value + 0.5)
		SliderText(value)
		if value ~= ns.db.maxEntries then
			ns.db.maxEntries = value
			ns.TrimEntries()
			ns.Refresh()
		end
	end)
	Button("Clear", "Очистить историю", 290, 514, function()
		wipe(ns.db.entries)
		ns.Refresh()
	end)
	Button("Test", "Тестовый розыгрыш", 450, 514, ns.RunTest)
end

panel:SetScript("OnShow", function()
	if not built then
		built = true
		Build()
	end
	for _, check in ipairs(checks) do
		check:SetChecked(check.get())
	end
	UIDropDownMenu_SetSelectedValue(dropdown, ns.db.minQuality)
	UIDropDownMenu_SetText(dropdown, QualityText(ns.db.minQuality))
	slider:SetValue(ns.db.maxEntries)
	SliderText(ns.db.maxEntries)
end)

local minimapButton = CreateFrame("Button", "GreedIsGoodMinimapButton", Minimap)
minimapButton:SetWidth(31)
minimapButton:SetHeight(31)
minimapButton:SetFrameStrata("MEDIUM")
minimapButton:SetFrameLevel(8)
minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapButton:RegisterForDrag("LeftButton")
minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local background = minimapButton:CreateTexture(nil, "BACKGROUND")
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
background:SetWidth(20)
background:SetHeight(20)
background:SetPoint("TOPLEFT", 7, -5)

local icon = minimapButton:CreateTexture(nil, "ARTWORK")
icon:SetTexture("Interface\\Icons\\INV_Misc_Dice_02")
icon:SetWidth(20)
icon:SetHeight(20)
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
icon:SetPoint("TOPLEFT", 7, -5)

local border = minimapButton:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetWidth(53)
border:SetHeight(53)
border:SetPoint("TOPLEFT", 0, 0)

local function Place()
	local angle = math.rad(ns.db.minimap.angle)
	local radius = Minimap:GetWidth() / 2 + 10
	minimapButton:ClearAllPoints()
	minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function Drag()
	local centerX, centerY = Minimap:GetCenter()
	local cursorX, cursorY = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	ns.db.minimap.angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
	Place()
end

minimapButton:SetScript("OnDragStart", function(self)
	self:SetScript("OnUpdate", Drag)
end)
minimapButton:SetScript("OnDragStop", function(self)
	self:SetScript("OnUpdate", nil)
end)
minimapButton:SetScript("OnClick", function(_, mouseButton)
	if mouseButton == "RightButton" then
		ns.OpenOptions()
	else
		ns.Toggle()
	end
end)
minimapButton:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("GreedIsGood")
	GameTooltip:AddLine("ЛКМ: окно розыгрышей", 1, 1, 1)
	GameTooltip:AddLine("ПКМ: настройки", 1, 1, 1)
	GameTooltip:Show()
end)
minimapButton:SetScript("OnLeave", function()
	GameTooltip:Hide()
end)

function ns.UpdateMinimapButton()
	if ns.db.minimap.hide then
		minimapButton:Hide()
	else
		Place()
		minimapButton:Show()
	end
end
