local _, ns = ...

local window

local function label(parent, text, x, y, font)
	local s = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	s:SetText(text)
	return s
end

local function button(parent, text, width, x, y, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

local function build()
	local f = CreateFrame("Frame", "NoRealLeftBehindOptions", UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(380, 498)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	label(f, "No Real Left Behind", 14, -6, "GameFontNormal")
	if UISpecialFrames then tinsert(UISpecialFrames, "NoRealLeftBehindOptions") end -- Escape closes it

	local updaters = {}
	function f.update()
		for _, fn in ipairs(updaters) do fn() end
	end

	local function checkbox(text, key, y, onChange)
		local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
		c:SetSize(26, 26)
		c:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
		label(f, text, 46, y - 7)
		c:SetScript("OnClick", function(self)
			ns.db()[key] = self:GetChecked() and true or false
			if onChange then onChange() end
		end)
		updaters[#updaters + 1] = function() c:SetChecked(ns.db()[key]) end
	end

	-- "< name >" selector with a Play button; changing it plays the new sound
	local function soundPicker(text, key, y)
		label(f, text, 20, y, "GameFontNormal")
		local name
		local function step(by)
			local index = 1
			for i, s in ipairs(ns.SOUNDS) do
				if s.key == ns.db()[key] then index = i end
			end
			ns.db()[key] = ns.SOUNDS[(index - 1 + by) % #ns.SOUNDS + 1].key
			f.update()
			ns.play(ns.db()[key])
		end
		button(f, "<", 28, 20, y - 20, function() step(-1) end)
		name = label(f, "", 56, y - 25)
		name:SetWidth(180)
		button(f, ">", 28, 244, y - 20, function() step(1) end)
		button(f, "Play", 76, 282, y - 20, function() ns.play(ns.db()[key]) end)
		updaters[#updaters + 1] = function() name:SetText(ns.soundName(ns.db()[key])) end
	end

	label(f, "Sound", 20, -38, "GameFontNormalLarge")
	checkbox("Play sounds", "sound", -56)
	soundPicker("Loot reminder", "soundKey", -90)
	soundPicker("Cap warning", "capSoundKey", -142)
	label(f, "Sounds use the Master volume channel.", 20, -194, "GameFontDisableSmall")

	label(f, "Display and alerts", 20, -216, "GameFontNormalLarge")
	checkbox("Show \"LOOT YOUR REAL!\" and boss names", "showText", -234, ns.refresh)
	checkbox("Lock the coin in place", "locked", -260)
	checkbox("Warn on entering a dungeon that could exceed the cap", "capWarn", -286)

	label(f, "Coin size", 20, -325, "GameFontNormal")
	local size
	local function resize(by)
		ns.db().scale = math.min(math.max(math.floor((ns.db().scale + by) * 10 + 0.5) / 10, 0.5), 3)
		ns.place()
		f.update()
	end
	button(f, "-", 28, 110, -319, function() resize(-0.1) end)
	size = label(f, "", 146, -324)
	size:SetWidth(52)
	button(f, "+", 28, 206, -319, function() resize(0.1) end)
	updaters[#updaters + 1] = function() size:SetText(math.floor(ns.db().scale * 100 + 0.5) .. "%") end

	button(f, "Preview / move coin", 168, 20, -356, ns.preview)
	button(f, "Reset position and size", 168, 192, -356, function() ns.reset() f.update() end)
	button(f, "Already looted these", 168, 20, -384, ns.markDone)
	button(f, "Reset today's tracking", 168, 192, -384, ns.clearLooted)
	button(f, "Show Real status in chat", 340, 20, -412, ns.status)
	button(f, "Open dungeon planner", 340, 20, -440, ns.togglePlanner)
	label(f, "Drag the coin to move it. Right-click it to hide it.", 20, -472, "GameFontDisableSmall")

	f:SetScript("OnShow", f.update)
	f:SetScript("OnHide", ns.endPreview)
	f:Hide()
	return f
end

function ns.toggleOptions()
	window = window or build()
	if window:IsShown() then
		window:Hide()
	else
		window:Show()
		window.update()
	end
end

-- an entry under Options > AddOns that opens the window
function ns.registerOptions()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local panel = CreateFrame("Frame")
	panel:Hide()
	label(panel, "No Real Left Behind", 16, -16, "GameFontNormalLarge")
	button(panel, "Open settings", 160, 16, -48, function()
		if SettingsPanel and HideUIPanel and not (InCombatLockdown and InCombatLockdown()) then HideUIPanel(SettingsPanel) end
		window = window or build()
		window:Show()
		window.update()
	end)
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "No Real Left Behind"))
end

function NoRealLeftBehind_OnCompartmentClick()
	ns.toggleOptions()
end
