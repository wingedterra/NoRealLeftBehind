local _, ns = ...

local ROW = 22
local window, selected

local function text(parent, x, y, width, justify, font)
	local s = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	s:SetWidth(width)
	s:SetJustifyH(justify or "LEFT")
	return s
end

local function count(main, extra)
	return extra > 0 and (main .. " (+" .. extra .. ")") or tostring(main)
end

local function update()
	local f = window
	if not f or not f:IsShown() then return end
	local list, have, cap = ns.plan()
	f.total:SetText(have and ("You have %d/%d Reals. Room for %d."):format(have, cap, math.max(cap - have, 0))
		or "Your Real total is not available yet.")
	local chosen
	for _, r in ipairs(list) do
		if r.name == selected then chosen = r end
	end
	chosen = chosen or list[1]
	selected = chosen.name
	for i, row in ipairs(f.rows) do
		local r = list[i]
		row.run = r.name
		local none = r.left + r.extraLeft == 0
		local color = none and "|cff808080" or (r.over and "|cffff6040" or "|cffffffff")
		row.name:SetText(color .. r.name .. "|r")
		row.left:SetText(color .. count(r.left, r.extraLeft) .. "|r")
		row.max:SetText(count(r.max, r.extraMax))
		row.note:SetText(none and "|cff808080Done|r" or (r.over and "|cffff6040Over cap|r" or ""))
		row.mark:SetShown(r.name == selected)
	end
	f.heading:SetText(chosen.name)
	for i, line in ipairs(f.lines) do
		local b = chosen.bosses[i]
		if b then
			local label = b.name .. (b.either and " (either side)" or "") .. ": " .. b.amount
			line:SetText(b.looted and ("|cff808080" .. label .. " - looted|r") or label)
		else
			line:SetText("")
		end
	end
end

local function build()
	local f = CreateFrame("Frame", "NoRealLeftBehindPlanner", UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(640, 390)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if UISpecialFrames then tinsert(UISpecialFrames, "NoRealLeftBehindPlanner") end

	text(f, 14, -6, 300, "LEFT", "GameFontNormal"):SetText("Real Planner")
	f.total = text(f, 20, -36, 600, "LEFT", "GameFontNormalLarge")
	text(f, 24, -64, 170, "LEFT", "GameFontNormalSmall"):SetText("Dungeon (click for bosses)")
	text(f, 200, -64, 60, "RIGHT", "GameFontNormalSmall"):SetText("Left today")
	text(f, 264, -64, 50, "RIGHT", "GameFontNormalSmall"):SetText("Max")

	f.rows = {}
	for i = 1, #ns.RUNS do
		local row = CreateFrame("Button", nil, f)
		row:SetSize(370, ROW)
		row:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -82 - (i - 1) * ROW)
		row.mark = row:CreateTexture(nil, "BACKGROUND")
		row.mark:SetAllPoints()
		row.mark:SetColorTexture(1, 0.82, 0, 0.18)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.name = text(row, 4, -5, 170)
		row.left = text(row, 180, -5, 60, "RIGHT")
		row.max = text(row, 244, -5, 50, "RIGHT")
		row.note = text(row, 304, -5, 66)
		row:SetScript("OnClick", function(self)
			selected = self.run
			update()
		end)
		f.rows[i] = row
	end

	f.heading = text(f, 410, -64, 215, "LEFT", "GameFontNormal")
	local most = 0
	for _, r in ipairs((ns.plan())) do most = math.max(most, #r.bosses) end
	f.lines = {}
	for i = 1, most do
		f.lines[i] = text(f, 410, -82 - (i - 1) * 20, 220, "LEFT", "GameFontHighlightSmall")
	end

	text(f, 20, -354, 600, "LEFT", "GameFontDisableSmall"):SetText(
		"(+N) is Postmaster Malown, on either Stratholme side. Looted status is only what this addon has seen today.")
	f:SetScript("OnShow", update)
	f:Hide()
	return f
end

ns.updatePlanner = update

function ns.togglePlanner()
	window = window or build()
	if window:IsShown() then
		window:Hide()
	else
		selected = nil
		window:Show()
		update()
	end
end
