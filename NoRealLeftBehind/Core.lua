local ADDON, ns = ...

local CURRENCY = 3469
local DEFAULT_CAP = 165
local DEFAULT_ICON = 133799

local DB
local byId, byName = {}, {}
for mapID, zone in pairs(ns.ZONES) do
	for id, boss in pairs(zone.bosses) do
		boss.id, boss.map = id, mapID
		byId[id] = boss
		for _, other in ipairs(boss.ids or {}) do byId[other] = boss end
		byName[boss.n:lower()] = boss
		for _, name in ipairs(boss.other or {}) do byName[name:lower()] = boss end
	end
end

local frame -- the dancing coin
local loot  -- what the open loot window has shown: { bosses = {id=boss}, real = {id=true} }
local lastLoot -- the most recent one, kept briefly after it closes

local function say(msg)
	print("|cffffd100No Real Left Behind:|r " .. msg)
end

-- the modern client hides some values from addons; treat those as unknown
local function plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function now()
	return (GetServerTime and GetServerTime()) or time()
end

local function nextReset()
	local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and plain(C_DateAndTime.GetSecondsUntilDailyReset())
	if type(left) ~= "number" or left <= 0 then left = 20 * 3600 end
	return now() + left
end

-- amount held, cap, icon
local function currency()
	local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(CURRENCY)
	if not info then return nil, DEFAULT_CAP, DEFAULT_ICON end
	local cap = plain(info.maxQuantity)
	if type(cap) ~= "number" or cap <= 0 then cap = DEFAULT_CAP end
	return plain(info.quantity), cap, plain(info.iconFileID) or DEFAULT_ICON
end

local function lootedToday(boss)
	local expires = DB.looted[boss.id]
	if expires and expires > now() then return true end
	DB.looted[boss.id] = nil
	return false
end

local function amountOf(boss)
	return math.max(boss.a, DB.seen[boss.id] or 0)
end

local function npcIdOf(guid)
	guid = plain(guid)
	if type(guid) ~= "string" then return nil end
	local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
	if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

---------------------------------------------------------------------------
-- the dancing coin
---------------------------------------------------------------------------
local function pendingNames()
	local list = {}
	for id, p in pairs(DB.pending) do
		if p.expires <= now() or not byId[id] then
			DB.pending[id] = nil
		else
			list[#list + 1] = byId[id].n
		end
	end
	table.sort(list)
	return list
end

local function refresh()
	if ns.updatePlanner then ns.updatePlanner() end
	local names = pendingNames()
	if #names == 0 and not frame.preview then
		frame:Hide()
		return
	end
	local _, _, icon = currency()
	frame.icon:SetTexture(icon)
	frame.text:SetText("LOOT YOUR REAL!")
	frame.sub:SetText(#names > 0 and table.concat(names, "\n") or "(preview - drag me)")
	frame.text:SetShown(DB.showText)
	frame.sub:SetShown(DB.showText)
	frame:Show()
end

local function dance(self, elapsed)
	self.t = (self.t or 0) + elapsed
	local t = self.t
	local hop = math.abs(math.sin(t * 5))
	local sway = math.sin(t * 2.5)
	-- squash on landing, stretch in the air, with a spin every few seconds
	local spin = (t % 4 < 0.6) and math.cos((t % 4) / 0.6 * 2 * math.pi) or 1
	local w = 64 * (1.2 - 0.25 * hop) * math.max(math.abs(spin), 0.08)
	local h = 64 * (0.8 + 0.25 * hop)
	self.icon:SetSize(w, h)
	self.icon:ClearAllPoints()
	self.icon:SetPoint("BOTTOM", self, "BOTTOM", sway * 24, hop * 30)
	self.icon:SetRotation(sway * 0.35)
end

local function place()
	frame:ClearAllPoints()
	local p = DB.pos
	if p then
		frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		frame:SetPoint("BOTTOM", UIParent, "CENTER", 0, 175)
	end
	frame:SetScale(DB.scale)
end

local function buildFrame()
	frame = CreateFrame("Frame", "NoRealLeftBehindFrame", UIParent)
	frame:SetSize(130, 110)
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(64, 64)
	frame.icon:SetPoint("BOTTOM", frame, "BOTTOM", 0, 0)
	frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	frame.text:SetPoint("TOP", frame, "BOTTOM", 0, -6)
	frame.sub = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	frame.sub:SetPoint("TOP", frame.text, "BOTTOM", 0, -4)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		if not DB.locked then self:StartMoving() end
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint(1)
		DB.pos = { point, rel, x, y }
	end)
	frame:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then
			self.preview = nil
			for id in pairs(DB.pending) do DB.dismissed[id] = nextReset() end
			wipe(DB.pending)
			refresh()
		end
	end)
	frame:SetScript("OnUpdate", dance)
	place()
	frame:Hide()
end

local soundByKey = {}
for _, s in ipairs(ns.SOUNDS) do soundByKey[s.key] = s end

function ns.soundName(key)
	return (soundByKey[key] or ns.SOUNDS[1]).name
end

local playing
-- plays one of ns.SOUNDS
function ns.play(key)
	local s = soundByKey[key] or ns.SOUNDS[1]
	if playing and StopSound then StopSound(playing) end
	local _, handle = PlaySound((SOUNDKIT and SOUNDKIT[s.kit]) or s.id, "Master")
	playing = handle
end

local function alert(setting)
	if DB.sound then ns.play(DB[setting]) end
end

local function remind(boss)
	if DB.pending[boss.id] or lootedToday(boss) then return end
	local have, cap = currency()
	if have and have >= cap then
		if not DB.capSaid or DB.capSaid <= now() then
			DB.capSaid = nextReset()
			say(("you are at the cap (%d/%d). Spend some Reals before looting more."):format(have, cap))
		end
		return
	end
	DB.dismissed[boss.id] = nil
	DB.pending[boss.id] = { expires = nextReset() }
	alert("soundKey")
	refresh()
end

local function done(boss)
	DB.looted[boss.id] = nextReset()
	DB.pending[boss.id] = nil
	refresh()
end

---------------------------------------------------------------------------
-- kills
---------------------------------------------------------------------------
local function onEncounter(name, success)
	name, success = plain(name), plain(success)
	if success ~= 1 and success ~= true then return end
	local boss = type(name) == "string" and byName[name:lower()]
	if boss then remind(boss) end
end

-- backup for bosses with no encounter event: a listed boss seen dead
local function checkUnit(unit)
	if not unit or not IsInInstance() then return end
	local boss = byId[npcIdOf(UnitGUID(unit)) or 0]
	if not boss or plain(UnitIsDead(unit)) ~= true then return end
	-- Dathrohan turns into Balnazzar and some bosses feign death: require a real corpse
	if UnitIsFeignDeath and plain(UnitIsFeignDeath(unit)) == true then return end
	-- looking at the corpse again must not undo a right-click dismissal
	if (DB.dismissed[boss.id] or 0) > now() then return end
	remind(boss)
end

---------------------------------------------------------------------------
-- loot
---------------------------------------------------------------------------
local function isReal(slot)
	local link = plain(GetLootSlotLink(slot))
	if type(link) == "string" and tonumber(link:match("currency:(%d+)")) == CURRENCY then return true end
	if C_CurrencyInfo and GetLootSlotInfo then
		local id = plain((select(4, GetLootSlotInfo(slot))))
		if id == CURRENCY then return true end
	end
	return false
end

local function scanLoot()
	loot = loot or { bosses = {}, real = {} }
	lastLoot = loot
	for slot = 1, GetNumLootItems() do
		local real = isReal(slot)
		local sources = { GetLootSourceInfo(slot) }
		for i = 1, #sources, 2 do
			local boss = byId[npcIdOf(sources[i]) or 0]
			if boss then
				loot.bosses[boss.id] = boss
				if real then
					loot.real[boss.id] = true
					local n = plain(sources[i + 1])
					if type(n) == "number" and n > (DB.seen[boss.id] or 0) then DB.seen[boss.id] = n end
					remind(boss) -- proof there is one to loot
				end
			end
		end
	end
end

local function onLootClosed()
	local closed = loot
	loot = nil
	if not closed then return end
	closed.at = GetTime()
	-- wait for the currency update, then clear bosses whose corpse had no Real (already looted today)
	C_Timer.After(1.5, function()
		for id, boss in pairs(closed.bosses) do
			if not closed.real[id] and not closed.gained then done(boss) end
		end
	end)
end

local function onCurrency(id, _, change)
	id, change = plain(id), plain(change)
	if id == CURRENCY and ns.updatePlanner then ns.updatePlanner() end
	if id ~= CURRENCY or type(change) ~= "number" or change <= 0 then return end
	local recent = lastLoot and (loot == lastLoot or GetTime() - (lastLoot.at or 0) < 3) and lastLoot
	if recent then
		recent.gained = true
		-- one pickup is one boss: prefer a corpse in this window that showed a Real
		for bossId in pairs(recent.real) do
			if not (recent.taken and recent.taken[bossId]) then
				recent.taken = recent.taken or {}
				recent.taken[bossId] = true
				done(byId[bossId])
				return
			end
		end
		for bossId, boss in pairs(recent.bosses) do
			if DB.pending[bossId] then done(boss) return end
		end
	end
	-- source unknown: clear the one pending boss in this dungeon (never guess between several)
	local mapID = IsInInstance() and select(8, GetInstanceInfo())
	local only, count = nil, 0
	for bossId in pairs(DB.pending) do
		if byId[bossId].map == mapID then only, count = byId[bossId], count + 1 end
	end
	if count == 1 then done(only) end
end

---------------------------------------------------------------------------
-- cap warning
---------------------------------------------------------------------------
-- totals for one run; "extra" is a boss that can be done on either Stratholme side
local function summary(run)
	local r = { name = run.name, map = run.map, left = 0, max = 0, extraLeft = 0, extraMax = 0, bosses = {} }
	for _, boss in pairs(ns.ZONES[run.map].bosses) do
		local either = run.either and boss.run == "either"
		if boss.run == run.key or either then
			local n, looted = amountOf(boss), lootedToday(boss)
			local maxKey, leftKey = either and "extraMax" or "max", either and "extraLeft" or "left"
			r[maxKey] = r[maxKey] + n
			if not looted then r[leftKey] = r[leftKey] + n end
			r.bosses[#r.bosses + 1] = { name = boss.n, amount = n, looted = looted, either = either }
		end
	end
	table.sort(r.bosses, function(x, y) return x.name < y.name end)
	return r
end

-- every run, most Reals still available first; also what you hold and the cap
function ns.plan()
	local have, cap = currency()
	local list = {}
	for i, run in ipairs(ns.RUNS) do
		local r = summary(run)
		r.order = i
		r.over = have ~= nil and r.left + r.extraLeft > 0 and have + r.left + r.extraLeft > cap
		list[#list + 1] = r
	end
	table.sort(list, function(x, y)
		local a, b = x.left + x.extraLeft, y.left + y.extraLeft
		if a ~= b then return a > b end
		return x.order < y.order
	end)
	return list, have, cap
end

local function checkCap(mapID)
	local list, have, cap = ns.plan()
	if not DB.capWarn or not have then return end
	local over = {}
	for _, r in ipairs(list) do
		if r.map == mapID and r.over then
			over[#over + 1] = r.name .. " up to " .. (r.left + r.extraLeft)
		end
	end
	if #over == 0 then return end
	local room = math.max(cap - have, 0)
	say(("cap warning. You have %d/%d Reals (room for %d). Could go over: %s."):format(have, cap, room, table.concat(over, ", ")))
	if RaidNotice_AddMessage and RaidWarningFrame then
		RaidNotice_AddMessage(RaidWarningFrame, ("Real cap warning: %d/%d, room for %d"):format(have, cap, room), ChatTypeInfo["RAID_WARNING"])
	end
	alert("capSoundKey")
end

local currentMap
local function onZone()
	local inside = IsInInstance()
	local mapID = inside and select(8, GetInstanceInfo()) or nil
	if mapID == currentMap then return end
	currentMap = mapID
	if mapID then
		C_Timer.After(4, function()
			if currentMap == mapID then checkCap(mapID) end
		end)
	end
end

---------------------------------------------------------------------------
-- actions (used by the settings window and the slash command)
---------------------------------------------------------------------------
function ns.db() return DB end
ns.refresh = function() refresh() end
ns.place = function() place() end

function ns.preview()
	frame.preview = not frame.preview
	if frame.preview then alert("soundKey") end
	refresh()
end

function ns.endPreview()
	frame.preview = nil
	refresh()
end

function ns.reset()
	DB.pos, DB.scale = nil, 1
	place()
	say("position and size reset")
end

function ns.markDone()
	for id in pairs(DB.pending) do DB.looted[id] = nextReset() end
	wipe(DB.pending)
	frame.preview = nil
	refresh()
	say("marked the waiting bosses as looted today")
end

function ns.clearLooted()
	wipe(DB.looted)
	wipe(DB.dismissed)
	say("today's tracking reset; all bosses can remind you again")
end

function ns.status()
	local list, have, cap = ns.plan()
	say(("Reals %s/%d"):format(tostring(have or "?"), cap))
	local mapID = IsInInstance() and select(8, GetInstanceInfo())
	if mapID and ns.ZONES[mapID] then
		for _, r in ipairs(list) do
			if r.map == mapID then
				say(("%s: up to %d left today"):format(r.name, r.left + r.extraLeft))
			end
		end
	else
		say("not in a listed dungeon (instance ID " .. tostring(mapID or "none") .. ")")
	end
end

SLASH_NOREALLEFTBEHIND1 = "/nrlb"
SlashCmdList.NOREALLEFTBEHIND = function(text)
	local cmd, arg = (text or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	if cmd == "" or cmd == "options" then
		ns.toggleOptions()
	elseif cmd == "plan" then
		ns.togglePlanner()
	elseif cmd == "test" then
		ns.preview()
	elseif cmd == "status" then
		ns.status()
	elseif cmd == "done" then
		ns.markDone()
	elseif cmd == "undo" and byName[arg] then
		DB.looted[byName[arg].id] = nil
		say(byName[arg].n .. " is available again")
	else
		say("/nrlb opens settings. Also: /nrlb plan | test | status | done | undo <boss name>")
	end
end

---------------------------------------------------------------------------
-- events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
local handlers = {
	ENCOUNTER_END = function(_, name, _, _, success) onEncounter(name, success) end,
	BOSS_KILL = function(_, name) onEncounter(name, 1) end,
	PLAYER_TARGET_CHANGED = function() checkUnit("target") end,
	UPDATE_MOUSEOVER_UNIT = function() checkUnit("mouseover") end,
	PLAYER_REGEN_ENABLED = function() checkUnit("target") end,
	NAME_PLATE_UNIT_ADDED = checkUnit,
	UNIT_FLAGS = checkUnit,
	LOOT_READY = scanLoot,
	LOOT_OPENED = scanLoot,
	LOOT_CLOSED = onLootClosed,
	CURRENCY_DISPLAY_UPDATE = onCurrency,
	PLAYER_ENTERING_WORLD = function() onZone() refresh() end,
	ZONE_CHANGED_NEW_AREA = onZone,
}

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, ...)
	if event == "ADDON_LOADED" then
		if ... ~= ADDON then return end
		NoRealLeftBehindDB = NoRealLeftBehindDB or {}
		DB = NoRealLeftBehindDB
		DB.looted = DB.looted or {}
		DB.pending = DB.pending or {}
		DB.seen = DB.seen or {}
		DB.dismissed = DB.dismissed or {}
		DB.scale = DB.scale or 1
		if DB.sound == nil then DB.sound = true end
		-- also replaces a saved choice that no longer exists
		if not soundByKey[DB.soundKey] then DB.soundKey = "raid" end
		if not soundByKey[DB.capSoundKey] then DB.capSoundKey = "raid" end
		if DB.showText == nil then DB.showText = true end
		if DB.capWarn == nil then DB.capWarn = true end
		buildFrame()
		ns.registerOptions()
		self:UnregisterEvent("ADDON_LOADED")
		for name in pairs(handlers) do
			-- an event this client does not know must not stop the others
			pcall(self.RegisterEvent, self, name)
		end
	elseif handlers[event] then
		handlers[event](...)
	end
end)
