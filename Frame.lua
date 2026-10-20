local _, ns = ...

local format, floor, ceil = string.format, math.floor, math.ceil

local ROW_HEIGHT = 20
local NUM_ROWS = 14
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"
local CHOICE_TEXTURES = {
	need = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
	greed = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
	disenchant = "Interface\\Buttons\\UI-GroupLoot-DE-Up",
	pass = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
}
local CHOICE_ORDER = { need = 1, greed = 2, disenchant = 3, pass = 4 }
local WHITE = "|cffffffff"
local GRAY = "|cff808080"

local rows, listEntry, listName, listCount = {}, {}, {}, 0
local Update

local frame = CreateFrame("Frame", "GreedIsGoodFrame", UIParent, "DefaultPanelFlatTemplate")
frame:SetWidth(300)
frame:SetHeight(360)
frame:SetTitle("Розыгрыш добычи")
frame:SetFrameStrata("MEDIUM")
frame:SetPoint("LEFT", UIParent, "CENTER", 60, 0)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:SetClampedToScreen(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relativePoint, x, y = self:GetPoint()
	ns.db.point = { point, relativePoint, x, y }
end)
frame:Hide()
table.insert(UISpecialFrames, "GreedIsGoodFrame")

CreateFrame("Button", nil, frame, "DF_UIPanelCloseButtonDefaultAnchors")

local scroll = CreateFrame("ScrollFrame", "GreedIsGoodFrameScroll", frame, "FauxScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -28)
scroll:SetPoint("BOTTOMRIGHT", -32, 44)
scroll:SetScript("OnVerticalScroll", function(self, offset)
	FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, Update)
end)

local clear = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
clear:SetWidth(120)
clear:SetHeight(22)
clear:SetPoint("BOTTOM", 0, 12)
clear:SetText(CLEAR_ALL)
clear:SetScript("OnClick", function()
	wipe(ns.db.entries)
	Update()
end)

local function ClassHex(class)
	local color = class and RAID_CLASS_COLORS[class]
	if not color then
		return WHITE
	end
	return format("|cff%02x%02x%02x", floor(color.r * 255 + 0.5), floor(color.g * 255 + 0.5), floor(color.b * 255 + 0.5))
end

local function IsExpanded(entry)
	if entry.expanded == nil then
		return not entry.done
	end
	return entry.expanded
end

local function SortedPlayers(entry)
	local names, players = {}, entry.players
	for i, name in ipairs(entry.roster) do
		names[i] = name
	end
	table.sort(names, function(a, b)
		local pa, pb = players[a], players[b]
		local oa, ob = CHOICE_ORDER[pa.choice] or 5, CHOICE_ORDER[pb.choice] or 5
		if oa ~= ob then
			return oa < ob
		end
		local ra, rb = pa.roll or -1, pb.roll or -1
		if ra ~= rb then
			return ra > rb
		end
		return a < b
	end)
	return names
end

local function IsPlayerShown(entry, name)
	local choice = entry.players[name].choice
	if choice == "pass" then
		return ns.db.showPassed
	elseif choice == nil then
		return ns.db.showWaiting
	end
	return true
end

local function CountWaiting(entry)
	local waiting = 0
	for _, name in ipairs(entry.roster) do
		if not entry.players[name].choice then
			waiting = waiting + 1
		end
	end
	return waiting
end

local function TimeLeft(entry)
	if entry.rollID then
		return (GetLootRollTimeLeft(entry.rollID) or 0) / 1000
	elseif entry.rollTime then
		return entry.rollTime / 1000 - (GetTime() - entry.startTime)
	end
	return 0
end

local function RowEnter(row)
	if row.name or not row.entry then
		return
	end
	row.tipLink = row.entry.link
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(row.entry.link)
	GameTooltip:Show()
end

local function SyncTooltip(row, link)
	if row.tipLink == link then
		return
	end
	row.tipLink = link
	if GameTooltip:IsOwned(row) then
		if link then
			RowEnter(row)
		else
			GameTooltip:Hide()
		end
	end
end

local function SetItemRow(row, entry)
	row.entry, row.name = entry, nil
	row:EnableMouse(true)
	if row.kind ~= "item" then
		row.kind = "item"
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", 2, 0)
		row.icon:SetWidth(18)
		row.icon:SetHeight(18)
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", row, "LEFT", 24, 0)
		row.text:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
	end
	row.icon:SetTexture(entry.texture or QUESTION_MARK)
	row.icon:Show()

	local link = entry.link
	local color = ITEM_QUALITY_COLORS[entry.quality]
	local hex = color and color.hex or link:match("^|c%x%x%x%x%x%x%x%x") or WHITE
	local title = link:match("%[(.-)%]") or link
	if entry.count and entry.count > 1 then
		title = title .. " x" .. entry.count
	end
	row.text:SetText(hex .. title .. "|r")

	if entry.done then
		if entry.allPassed then
			row.right:SetText(GRAY .. "никому не нужен|r")
		elseif entry.winner then
			local winner = entry.players[entry.winner]
			local roll = entry.winRoll or (winner and winner.roll)
			row.right:SetText(ClassHex(winner and winner.class) .. entry.winner .. "|r" .. (roll and " " .. roll or ""))
		else
			row.right:SetText(GRAY .. "—|r")
		end
	else
		local parts, waiting, seconds = {}, CountWaiting(entry), TimeLeft(entry)
		if waiting > 0 then
			parts[#parts + 1] = "ждём " .. waiting
		end
		if seconds > 0 then
			parts[#parts + 1] = format("%d с", ceil(seconds))
		end
		row.right:SetText(#parts > 0 and table.concat(parts, "  ") or "…")
	end
	SyncTooltip(row, link)
end

local function SetPlayerRow(row, entry, name)
	row.entry, row.name = entry, name
	row:EnableMouse(false)
	if row.kind ~= "player" then
		row.kind = "player"
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", 24, 0)
		row.icon:SetWidth(14)
		row.icon:SetHeight(14)
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", row, "LEFT", 42, 0)
		row.text:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
	end
	local player = entry.players[name]
	local texture = CHOICE_TEXTURES[player.choice]
	if texture then
		row.icon:SetTexture(texture)
		row.icon:Show()
		row.text:SetText(ClassHex(player.class) .. name .. "|r")
		row.right:SetText(player.roll and tostring(player.roll) or "")
	else
		row.icon:Hide()
		row.text:SetText(GRAY .. name .. "|r")
		row.right:SetText(GRAY .. "…|r")
	end
	SyncTooltip(row, nil)
end

local function RowClick(row)
	local entry = row.entry
	if not entry or row.name then
		return
	end
	if IsModifiedClick() then
		HandleModifiedItemClick(entry.link)
	else
		entry.expanded = not IsExpanded(entry)
		Update()
	end
end

for i = 1, NUM_ROWS do
	local row = CreateFrame("Button", nil, frame)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
	row:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, -(i - 1) * ROW_HEIGHT)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.right = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.right:SetPoint("RIGHT", -4, 0)
	row.right:SetJustifyH("RIGHT")
	row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.text:SetJustifyH("LEFT")
	row.text:SetHeight(14)
	if row.text.SetWordWrap then
		row.text:SetWordWrap(false)
	end
	row:SetScript("OnClick", RowClick)
	row:SetScript("OnEnter", RowEnter)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	rows[i] = row
end

function Update()
	local entries = ns.db.entries
	local count = 0
	for _, entry in ipairs(entries) do
		if ns.PassesFilter(entry) then
			count = count + 1
			listEntry[count], listName[count] = entry, nil
			if IsExpanded(entry) then
				for _, name in ipairs(SortedPlayers(entry)) do
					if IsPlayerShown(entry, name) then
						count = count + 1
						listEntry[count], listName[count] = entry, name
					end
				end
			end
		end
	end
	for i = count + 1, listCount do
		listEntry[i], listName[i] = nil, nil
	end
	listCount = count

	FauxScrollFrame_Update(scroll, count, NUM_ROWS, ROW_HEIGHT)
	local offset = count > NUM_ROWS and FauxScrollFrame_GetOffset(scroll) or 0
	for i = 1, NUM_ROWS do
		local row = rows[i]
		local index = offset + i
		local entry = listEntry[index]
		if entry then
			if listName[index] then
				SetPlayerRow(row, entry, listName[index])
			else
				SetItemRow(row, entry)
			end
			row:Show()
		else
			row.entry, row.name = nil, nil
			SyncTooltip(row, nil)
			row:Hide()
		end
	end
end

local elapsed = 0
frame:SetScript("OnUpdate", function(_, delta)
	elapsed = elapsed + delta
	if elapsed < 0.2 then
		return
	end
	elapsed = 0
	for _, entry in ipairs(ns.db.entries) do
		if not entry.done then
			Update()
			return
		end
	end
end)

function ns.Refresh()
	if frame:IsShown() then
		Update()
	end
end

function ns.Show()
	frame:Show()
	Update()
end

function ns.Toggle()
	if frame:IsShown() then
		frame:Hide()
	else
		ns.Show()
	end
end

function ns.RestorePosition()
	local point = ns.db.point
	if type(point) == "table" and point[1] then
		frame:ClearAllPoints()
		frame:SetPoint(point[1], UIParent, point[2], point[3], point[4])
	end
end
