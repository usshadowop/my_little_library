--[[
	My Little Library  -  World of Warcraft: Forever (interface 16001)

	Core.lua: the namespace, saved data, the index of every known lore piece (Data.lua plus
	the ones the player has found that Data.lua does not know), map helpers shared by the map
	and the library window, events and the slash command.

	Saved data (MyLittleLibraryDB, account-wide):
	  texts[key]  = { title, pages = { [n] = text }, material, creator, firstSeen, where = { map, x, y } }
	  found[key]  = { [character] = time }   who has read it, and when
	  read[key]   = { [character] = time }   who has opened it in the bookshelf reader or library window, and when
	  wantedDone[questID] = { [character] = time }   wanted poster quests turned in
	  extra[key]  = { k, n, c, s = { { map, x, y } } }   pieces found that Data.lua did not know
	  settings
]]

local ADDON_NAME, ns = ...
local MLL = ns
_G.MyLittleLibrary = MLL

MLL.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")) or "?"

MLL.CATEGORIES = {
	{ key = "library", name = "Library books",       short = "library", icon = "Interface\\Icons\\INV_Misc_Book_11",        color = { 0.55, 0.75, 1.00 } },
	{ key = "lore",    name = "Lore books",          short = "books",   icon = "Interface\\Icons\\INV_Misc_Book_09",        color = { 0.95, 0.80, 0.45 } },
	{ key = "stone",   name = "Stones & plaques",    short = "stones",  icon = "Interface\\Icons\\INV_Misc_StoneTablet_05", color = { 0.75, 0.75, 0.75 } },
	{ key = "note",    name = "Notes & letters",     short = "notes",   icon = "Interface\\Icons\\INV_Misc_Note_01",        color = { 0.90, 0.90, 0.70 } },
	{ key = "quest",   name = "Quest items & relics", short = "quest",  icon = "Interface\\Icons\\INV_Misc_Note_02",        color = { 1.00, 0.65, 0.30 } },
	{ key = "fortune",name = "Darkmoon fortunes",   short = "fortunes",icon = "Interface\\Icons\\INV_Misc_Ticket_Tarot_Madness", color = { 0.80, 0.55, 1.00 } },
	{ key = "wanted",  name = "Wanted posters",      short = "wanted",  icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", color = { 0.85, 0.35, 0.25 } },
	{ key = "mail",    name = "Mailbox letters",     short = "mail",    icon = "Interface\\Icons\\INV_Letter_15",           color = { 0.95, 0.70, 0.70 } },
	{ key = "other",   name = "Other writings",      short = "other",   icon = "Interface\\Icons\\INV_Scroll_03",           color = { 0.70, 0.90, 0.70 } },
}
-- What each category holds (the "?" tooltip on its heading).
MLL.CAT_HELP = {
	lore    = "Books and tomes in the world that you can open and read: on tables, shelves and lecterns.",
	library = "Books from a library collection, usually handed in for a quest. Ones from quests you finished earlier are added for you.",
	stone   = "Engraved stones, plaques, monuments and grave markers.",
	note    = "Notes, letters, journals and orders found in the world.",
	quest   = "Quest items and relics with lore on their tooltip, and readable items that start or belong to a quest.",
	fortune = "Darkmoon Faire fortunes from Sayge and the fortune cards.",
	wanted  = "Wanted posters and bounty boards: the quest each one offers, kept when you click the poster. " ..
		"The wanted board in the bookshelf window pins them up, each on its own poster art where it is known.",
	mail    = "Letters that people of Azeroth and holiday events send you, kept when you open them at a mailbox. " ..
		"Mail from other players is never kept.",
	other   = "Anything else you read that does not fit the groups above: readable items you pick up, " ..
		"and items kept for their flavour text when \"Keep every item with flavour text\" is on.",
}
MLL.CAT = {}
for i, c in ipairs(MLL.CATEGORIES) do c.order = i; MLL.CAT[c.key] = c end

local DEFAULTS = {
	perCharacter = false,   -- false: a piece any of your characters read counts as found
	autoPages = false,      -- turn through every page when a text opens, so all of it is kept (off since 1.14; asked once, Capture.lua)
	skipLetters = true,     -- don't keep player-written letters (mail)
	keepMail = true,        -- keep letters from people of Azeroth and events when opened at a mailbox (Mail.lua)
	announce = true,        -- chat line (your own chat window only) when something new goes into the library
	ownTextOnly = false,    -- hide the bundled page text and flavour lines from outside databases
	spoilerFree = true,     -- one switch over every spoiler: hides unfound names, places and map markers
	hideMissingNames = false, -- library list shows "? ? ?" for pieces not found yet (under Spoiler free)
	questItems = true,      -- keep quest items and readable items that carry lore (their tooltip's flavour text)
	useMaterials = true,    -- show each piece on the game's page background (parchment, stone, bronze...)
	paginate = false,       -- false: a multi-page book reads as one scrolling text; true: page by page
	hideMissingPlaces = false, -- library entries of unfound pieces do not say where they are (under Spoiler free)
	popup = false,          -- "Logged to My Little Library" on screen when a new piece is found
	readerAnim = true,      -- books open and scrolls unroll in the shelf reader
	readMarks = false,      -- a small red check on every piece you have read in the library (off by default since 1.1.2)
	scale = 1,              -- size of the library, bookshelf and reader windows (0.7 to 1.5)
	shelfDefault = false,   -- /mll and the minimap button open the bookshelf instead of the library
	allFlavor = false,      -- also keep any other item with flavour text (many vendor and junk items have some)
	map = {
		enabled = true,
		detail = 3,          -- 1 = continent counts only, 2 = zone counts, 3 = exact pins on zone and city maps
		showFound = true,
		showMissing = true,
		cats = {},           -- category key -> false to hide it on the map
		scale = 1,
	},
	minimap = { hide = false, angle = 200 },
	window = {},
}

local function Fill(t, d)
	for k, v in pairs(d) do
		if t[k] == nil then
			if type(v) == "table" then t[k] = {}; Fill(t[k], v) else t[k] = v end
		elseif type(v) == "table" and type(t[k]) == "table" then
			Fill(t[k], v)
		end
	end
end

function MLL.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffd8b26aMy Little Library:|r " .. msg)
end

-------------------------------------------------------------------------------
-- Names
-------------------------------------------------------------------------------

-- Lower case, no colour codes, straight quotes, single spaces: titles from the game and
-- from the web differ in apostrophes ("Theocritus's" / "Theocritus'") and spacing.
function MLL.Norm(s)
	if not s then return "" end
	s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	s = s:gsub("\226\128\153", "'"):gsub("\226\128\152", "'")
	s = s:lower():gsub("'s%f[%A]", "'"):gsub("[%s%p]+", " ")
	return (s:gsub("^ +", ""):gsub(" +$", ""))
end

-------------------------------------------------------------------------------
-- The index
-------------------------------------------------------------------------------

MLL.entries = {}   -- list of every entry (Data.lua + db.extra)
MLL.byKey = {}
MLL.byName = {}    -- Norm(name) -> { entry, ... }

local function AddEntry(e)
	if MLL.byKey[e.k] then return MLL.byKey[e.k] end
	MLL.entries[#MLL.entries + 1] = e
	MLL.byKey[e.k] = e
	local n = MLL.Norm(e.n)
	MLL.byName[n] = MLL.byName[n] or {}
	table.insert(MLL.byName[n], e)
	return e
end
MLL.AddEntry = AddEntry

MLL.byItem = {}

MLL.byObject = {}      -- game object ID -> its entry (world pieces only, not wanted posters)
MLL.byObjectQuest = {} -- quest ID -> the world object that offers it (a journal, a grave, a statue)

-- What was kept under another key belongs to entry e now: a merged copy of an item, or a piece the player
-- read before the bundled list knew it. Copied, never moved, so an older version of the addon still finds it.
local function Adopt(old, e)
	if old == e.k then return end
	local db = MLL.db
	for _, name in ipairs({ "found", "finds", "read" }) do
		local from = db[name][old]
		if from then
			local into = db[name][e.k] or {}
			db[name][e.k] = into
			for char, v in pairs(from) do if into[char] == nil then into[char] = v end end
		end
	end
	for _, name in ipairs({ "texts", "notes" }) do
		if db[name][e.k] == nil then db[name][e.k] = db[name][old] end
	end
end

-- A piece the player read before the bundled list knew it ("found:<title>@<map>"): the listed entry with
-- the same title, when there is just one and it is on that map (or its place is not known).
local function NowListed(x)
	local list = x.k:find("^found:") and MLL.byName[MLL.Norm(x.n)]
	if not list or #list ~= 1 or not list[1].o then return nil end
	local e, map = list[1], x.k:match("@(%d+)$")
	if not (e.s or e.z) then return e end
	for _, s in ipairs(e.s or {}) do if tostring(s[1]) == map then return e end end
	for _, m in ipairs(e.z or {}) do if tostring(m) == map then return e end end
	return nil
end

local function BuildIndex()
	for _, e in ipairs(MLL.DATA) do
		AddEntry(e)
		for _, o in ipairs(e.o or {}) do MLL.byObject[o] = e end
		if e.o then
			if e.q then MLL.byObjectQuest[e.q] = e end
			for _, q in ipairs(e.qs or {}) do MLL.byObjectQuest[q] = e end
		end
	end
	-- Wanted posters (DataWanted.lua): one entry per quest a poster offers.
	MLL.WANTED_BY_OBJECT = {}
	local perObject = {}
	for _, e in ipairs(MLL.DATA_WANTED or {}) do
		AddEntry(e)
		for _, o in ipairs(e.o or {}) do perObject[o] = (perObject[o] or 0) + 1; MLL.WANTED_BY_OBJECT[o] = e.k end
	end
	-- Letters sent by people and events (DataMail.lua).
	for _, e in ipairs(MLL.DATA_MAIL or {}) do AddEntry(e) end
	MLL.WANTED_ART_BY_OBJECT = {}
	for _, e in ipairs(MLL.DATA_WANTED or {}) do
		if e.tex then for _, o in ipairs(e.o or {}) do MLL.WANTED_ART_BY_OBJECT[o] = e end end
	end
	-- a board that offers several quests names none of them on its own
	for o, n in pairs(perObject) do if n > 1 then MLL.WANTED_BY_OBJECT[o] = nil end end
	-- Lore items from the client's item table. A library book or fortune that is also an item keeps
	-- its own entry (and gains the itemID) instead of being counted twice.
	for _, e in ipairs(MLL.DATA_ITEMS or {}) do
		local same = MLL.byName[MLL.Norm(e.n)]
		local into = same and same[1]
		if into and not into.k:find("^item:") then
			into.i = into.i or e.i
			into.q = into.q or e.q
			into.qs = into.qs or e.qs
			MLL.byItem[e.i] = into
		else
			MLL.byItem[e.i] = AddEntry(e)
		end
		-- other copies of the same item (a second Tome of Divinity) share the entry
		for _, a in ipairs(e.a or {}) do
			MLL.byItem[a] = MLL.byItem[e.i]
			Adopt("item:" .. a, MLL.byItem[e.i])
		end
		for _, o in ipairs(e.o or {}) do MLL.byObject[o] = MLL.byItem[e.i] end
	end
	for _, e in pairs(MLL.db.extra) do
		local listed = NowListed(e)
		if listed then Adopt(e.k, listed) end
		local got = listed or AddEntry(e)
		if got.i == nil and e.k:find("^item:") then got.i = tonumber(e.k:match("^item:(%d+)")) end
		if got.i and not MLL.byItem[got.i] then MLL.byItem[got.i] = got end
	end
end

-- A wanted poster whose quest is done: its title gets a skull and crossbones (our own drawing,
-- media\SkullBones, tools/make_skull.py). Done = this character has the quest flagged completed, or
-- a turn-in was seen on any of your characters (on one only when "per character" is on).
MLL.SKULL = "|TInterface\\AddOns\\MyLittleLibrary\\media\\SkullBones:%d:%d|t"
function MLL.WantedDone(e)
	if not (e and e.c == "wanted" and e.q) then return false end
	local d = MLL.db.wantedDone and MLL.db.wantedDone[e.q]
	if d then
		if not MLL.db.settings.perCharacter and next(d) then return true end
		if d[MLL.CharKey()] then return true end
	end
	return (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(e.q)) and true or false
end
-- when: the time of the turn-in, or 0 for a quest found done at login (done before the addon, date unknown).
function MLL.RecordWantedDone(q, when)
	MLL.db.wantedDone = MLL.db.wantedDone or {}
	local d = MLL.db.wantedDone[q] or {}
	MLL.db.wantedDone[q] = d
	local me = MLL.CharKey()
	if d[me] and (d[me] > 0 or (when or 0) == 0) then return false end
	d[me] = when or 0
	return true
end
-- "Killed on: 19 Dec 2026, 21:44 (Lochael)" for a done poster, or nil. Every character that did it, oldest first.
function MLL.WantedKilledLine(e)
	if not (MLL.IsFound(e.k) and MLL.WantedDone(e)) then return nil end
	local d = MLL.db.wantedDone and MLL.db.wantedDone[e.q] or {}
	local me, chars = MLL.CharKey(), {}
	for c in pairs(d) do
		if not MLL.db.settings.perCharacter or c == me then chars[#chars + 1] = c end
	end
	table.sort(chars, function(a, b) return (d[a] == 0 and 0 or d[a]) < (d[b] == 0 and 0 or d[b]) end)
	local out = {}
	for _, c in ipairs(chars) do
		local who = c:match("^[^-]+") or c
		if d[c] > 0 then
			out[#out + 1] = string.format("Killed on: %s (%s)", date("%d %b %Y, %H:%M", d[c]), who)
		else
			out[#out + 1] = string.format("Killed before My Little Library kept dates (%s)", who)
		end
	end
	if #out == 0 then out[1] = "Killed before My Little Library kept dates" end
	return MLL.SKULL:format(14, 14) .. " |cffb01818" .. table.concat(out, "\n") .. "|r"
end
-- The title with its skull when the poster is done (size in px).
function MLL.WantedTitle(e, size)
	if MLL.IsFound(e.k) and MLL.WantedDone(e) then return e.n .. " " .. MLL.SKULL:format(size or 14, size or 14) end
	return e.n
end

-- The game's own art for a wanted poster: { tex = fileID, tc = { left, right, top, bottom } }, from
-- the bundled list (the texture of the poster's model, cut to the paper), or nil. A poster the list
-- does not know borrows the art of the object it was clicked on, when that object is in the list.
function MLL.WantedArt(e)
	if e.tex then return { tex = e.tex, tc = e.tc or { 0, 1, 0, 1 } } end
	local t = MLL.db.texts[e.k]
	local k = t and t.objectID and MLL.WANTED_ART_BY_OBJECT and MLL.WANTED_ART_BY_OBJECT[t.objectID]
	if k then return { tex = k.tex, tc = k.tc or { 0, 1, 0, 1 } } end
	return nil
end

-------------------------------------------------------------------------------
-- Found / not found
-------------------------------------------------------------------------------

function MLL.CharKey()
	return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

local function RealFound(key)
	local f = MLL.db.found[key]
	if not f then return false end
	if MLL.db.settings.perCharacter then return f[MLL.CharKey()] ~= nil end
	return next(f) ~= nil
end

MLL.RealFound = RealFound

-- "Show everything" preview (triple-click the version number in the settings): every piece counts
-- as found while it is on. Nothing is saved; a /reload turns it off too.
function MLL.IsFound(key)
	if MLL.showAll then return true end
	return RealFound(key)
end

MLL.DEBUG_TAG = "  |cffff4040DEBUG: showing all|r"

-- What /mll and the minimap button open: the library window, or the bookshelf when that option is on.
-- The spoiler settings as they apply: "Spoiler free" overrides the three below it.
function MLL.HideNames() local s = MLL.db.settings; return s.spoilerFree or s.hideMissingNames end
function MLL.HidePlaces() local s = MLL.db.settings; return s.spoilerFree or s.hideMissingPlaces end
function MLL.ShowMissingOnMap() local s = MLL.db.settings; return not s.spoilerFree and s.map.showMissing end

-- "Only text read in game": the bundled page text (Wowhead's WoW Forever pages, the CMaNGOS
-- database) and the bundled flavour lines (the game's item database, read off-line) are put away,
-- so only what this player read in game is shown. Everything else reads MLL.TEXT and MLL.FLAVOR.
function MLL.ApplyOwnTextOnly()
	MLL.ALL_TEXT = MLL.ALL_TEXT or MLL.TEXT or {}
	MLL.ALL_FLAVOR = MLL.ALL_FLAVOR or MLL.FLAVOR or {}
	local off = MLL.db and MLL.db.settings.ownTextOnly
	MLL.TEXT = off and {} or MLL.ALL_TEXT
	MLL.FLAVOR = off and {} or MLL.ALL_FLAVOR
end

function MLL.OpenMain()
	if MLL.db.settings.shelfDefault and MLL.ToggleShelf then MLL.ToggleShelf()
	elseif MLL.ToggleWindow then MLL.ToggleWindow() end
end

function MLL.ToggleShowAll()
	MLL.showAll = not MLL.showAll
	MLL.Print(MLL.showAll and "Debug: showing every piece as if found (nothing is saved). Triple-click the version again to stop."
		or "Debug off: showing your real finds again.")
	local lib = _G.MyLittleLibraryFrame
	if lib and lib.myTitle then lib.myTitle:SetText("My Little Library" .. (MLL.showAll and MLL.DEBUG_TAG or "")) end
	if MLL.Changed then MLL.Changed() end
	local shelf = _G.MyLittleLibraryShelf
	if shelf and shelf:IsShown() then shelf:Hide(); shelf:Show() end
	if MLL.OnShowAll then MLL.OnShowAll() end
end

-- how: "read", "picked up", "in the bank", "quest done" (found before the addon, from the
-- character's completed quests). place: { map, x, y } or nil.
function MLL.MarkFound(key, how, place, retro)
	local f = MLL.db.found[key]
	if not f then f = {}; MLL.db.found[key] = f end
	local me = MLL.CharKey()
	local new = not RealFound(key)
	local newForMe = not f[me]   -- first time for this character (another may have found it already)
	if not f[me] then f[me] = time() end
	-- The story of each find, per character: when, where, how.
	local log = MLL.db.finds[key]
	if not log then log = {}; MLL.db.finds[key] = log end
	if not log[me] then
		log[me] = { t = time(), how = how, retro = retro or nil,
			map = place and place.map, x = place and place.x, y = place and place.y }
	end
	-- Optional pop-up in the middle of the screen (off by default).
	if new and not retro and MLL.db.settings.popup and UIErrorsFrame then
		UIErrorsFrame:AddMessage("Logged to My Little Library", 1, 0.82, 0, 1, 4)
	end
	return new, newForMe
end

-- Lines describing who found a piece, when, where and how.
function MLL.FindLines(key)
	local out = {}
	local log = MLL.db.finds[key]
	if log then
		local chars = {}
		for c in pairs(log) do chars[#chars + 1] = c end
		table.sort(chars, function(a, b) return (log[a].t or 0) < (log[b].t or 0) end)
		for _, c in ipairs(chars) do
			local r = log[c]
			local s
			if r.retro then
				-- "Found prior to add-on", then where it came from on its own line ("From Quest: Patience").
				s = (#chars > 1 and ((c:match("^[^-]+") or c) .. ": ") or "") .. "Found prior to add-on"
				local quest = r.how and r.how:match("^quest \"(.+)\"")
				if quest then
					s = s .. "\nFrom Quest: " .. quest
				elseif r.how then
					s = s .. "\n" .. r.how:gsub("^%l", string.upper)
				end
			else
				s = string.format("%s: %s %s", c:match("^[^-]+") or c, r.how or "found", date("%d %b %Y, %H:%M", r.t))
				if r.map then
					s = s .. " in " .. MLL.MapName(r.map)
					if r.x then s = s .. string.format(" (%.1f, %.1f)", r.x, r.y) end
				end
			end
			out[#out + 1] = s
		end
	end
	if #out == 0 and MLL.db.found[key] then
		for c, t in pairs(MLL.db.found[key]) do
			out[#out + 1] = string.format("%s: found %s", c:match("^[^-]+") or c, date("%d %b %Y", t))
		end
	end
	return out
end

-- found, total for a list of entries
-- An item Wowhead has not seen in Forever (u in DataItems.lua) may not exist in the game: it is left out of
-- the lists and the counts until it is found (Jon, 23 Dec 2026).
function MLL.Doubtful(e)
	return e.u == true and not MLL.IsFound(e.k)
end

function MLL.Count(list)
	local found, total = 0, 0
	for _, e in ipairs(list) do
		if not MLL.Doubtful(e) then
			total = total + 1
			if MLL.IsFound(e.k) then found = found + 1 end
		end
	end
	return found, total
end

-------------------------------------------------------------------------------
-- Maps
-------------------------------------------------------------------------------

local mapInfoCache = {}
function MLL.MapInfo(mapID)
	if not mapID then return nil end
	local i = mapInfoCache[mapID]
	if i == nil then
		i = C_Map.GetMapInfo(mapID) or false
		mapInfoCache[mapID] = i
	end
	return i or nil
end

function MLL.MapName(mapID)
	local i = MLL.MapInfo(mapID)
	return i and i.name or ("map " .. tostring(mapID))
end

-- The chain from a map up to the top: { mapID, parent, grandparent, ... }
local chainCache = {}
function MLL.Chain(mapID)
	local c = chainCache[mapID]
	if c then return c end
	c = {}
	local id, guard = mapID, 0
	while id and id ~= 0 and guard < 12 do
		c[#c + 1] = id
		local i = MLL.MapInfo(id)
		id = i and i.parentMapID
		guard = guard + 1
	end
	chainCache[mapID] = c
	return c
end

-- The map just below `ancestor` on the way down to `mapID`; nil when ancestor is not above it.
-- Returns mapID itself when they are equal.
function MLL.ChildToward(ancestor, mapID)
	local c = MLL.Chain(mapID)
	for i, id in ipairs(c) do
		if id == ancestor then
			return c[i - 1] or mapID, i == 1
		end
	end
	return nil
end

function MLL.ContinentOf(mapID)
	local c = MLL.Chain(mapID)
	for _, id in ipairs(c) do
		local i = MLL.MapInfo(id)
		if i and i.mapType == Enum.UIMapType.Continent then return id end
	end
	return c[#c - 1] or c[#c]
end

-- Where a point of one map lies on another map (0..1), or nil.
local rectCache = {}
local function Rect(child, parent)
	local key = child * 100000 + parent
	local r = rectCache[key]
	if r == nil then
		local ok, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, child, parent)
		if ok and minX and maxX and (maxX - minX) > 0 then
			r = { minX, maxX, minY, maxY }
		else
			r = false
		end
		rectCache[key] = r
	end
	return r or nil
end

function MLL.Translate(fromMap, x, y, toMap)
	if fromMap == toMap then return x, y end
	local r = Rect(fromMap, toMap)
	if r then return r[1] + x * (r[2] - r[1]), r[3] + y * (r[4] - r[3]) end
	-- No rect for this map (some dungeon maps): place it where its child-of-toMap sits.
	local child = MLL.ChildToward(toMap, fromMap)
	if child and child ~= fromMap then
		r = Rect(child, toMap)
		if r then return (r[1] + r[2]) / 2, (r[3] + r[4]) / 2 end
	end
	return nil
end

-- Every place an entry is known to be: { map, x (0..1) or nil, y } — exact spots first,
-- then zone-only hints. The player's own finds come first of all.
function MLL.Places(e)
	local out = {}
	local t = MLL.db.texts[e.k]
	if t and t.where and t.where.map and t.where.x then
		out[#out + 1] = { t.where.map, t.where.x / 100, t.where.y / 100, mine = true }
	end
	if e.s then
		for _, s in ipairs(e.s) do out[#out + 1] = { s[1], s[2] / 100, s[3] / 100 } end
	end
	if e.z then
		for _, m in ipairs(e.z) do out[#out + 1] = { m } end
	end
	return out
end

function MLL.PlaceText(e)
	local p = MLL.Places(e)[1]
	if not p then
		if e.c == "fortune" then return "Darkmoon Faire" end
		if e.c == "mail" then return "Mailbox" end
		if e.c == "quest" or e.k:find("^item:") then return "Item" end
		return "Location unknown"
	end
	if p[2] then return string.format("%s  %.1f, %.1f", MLL.MapName(p[1]), p[2] * 100, p[3] * 100) end
	return MLL.MapName(p[1]) .. " (exact spot unknown)"
end

-- Puts the game's own waypoint (and super-tracking) on an entry's first exact spot.
function MLL.SetWaypoint(e)
	for _, p in ipairs(MLL.Places(e)) do
		if p[2] and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(p[1]) then
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(p[1], p[2], p[3]))
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
			MLL.Print(string.format("Waypoint set: %s, %s %.1f %.1f", e.n, MLL.MapName(p[1]), p[2] * 100, p[3] * 100))
			return true
		end
	end
	MLL.Print("No exact spot known for " .. e.n .. " yet.")
	return false
end

-------------------------------------------------------------------------------
-- Change notifications (the map and the window listen)
-------------------------------------------------------------------------------

local listeners = {}
function MLL.OnChange(fn) listeners[#listeners + 1] = fn end
function MLL.Changed(key)
	for _, fn in ipairs(listeners) do pcall(fn, key) end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
MLL.eventFrame = ev
local handlers = {}
MLL.handlers = handlers
ev:SetScript("OnEvent", function(_, event, ...)
	for _, h in ipairs(handlers[event] or {}) do h(...) end
end)
-- Several files (or parts of one) may listen to the same event: each is called, in the order they asked.
function MLL.On(event, fn)
	handlers[event] = handlers[event] or {}
	table.insert(handlers[event], fn)
	ev:RegisterEvent(event)
end

MLL.On("ADDON_LOADED", function(name)
	if name == "Blizzard_WorldMap" and MLL.db and MLL.SetupMap then MLL.SetupMap() end
	if name ~= ADDON_NAME then return end
	MyLittleLibraryDB = MyLittleLibraryDB or {}
	local db = MyLittleLibraryDB
	db.texts = db.texts or {}
	db.found = db.found or {}
	db.extra = db.extra or {}
	db.read = db.read or {}   -- read[key] = { [character] = time }: opened in the bookshelf reader or the library window
	db.finds = db.finds or {}     -- key -> { [character] = { t, how, map, x, y, retro } }
	db.notes = db.notes or {}     -- key -> the player's own note
	db.questTitles = db.questTitles or {} -- questID -> title (cache for the look back at completed quests)
	db.settings = db.settings or {}
	Fill(db.settings, DEFAULTS)
	-- 0.5.2: chat announcements became off by default; switch them off once for existing installs too.
	if not db.settings.announceDefaultOff then db.settings.announce = false; db.settings.announceDefaultOff = true end
	-- 0.5.2: names of missing pieces became hidden by default; apply once to existing installs too.
	-- 0.6.2: chat announcements back on by default (they are local only); apply once.
	if not db.settings.announceDefaultOn then db.settings.announce = true; db.settings.announceDefaultOn = true end
	-- (0.9.31: the spoiler options now default off, under "Spoiler free", which defaults on; existing choices are kept.)
	db.settings.hideNamesDefaultOn = true
	-- 1.1.2: the red read checks became off by default (Jon, 19 Dec); switch them off once for existing installs too.
	if not db.settings.readMarksDefaultOff then db.settings.readMarks = false; db.settings.readMarksDefaultOff = true end
	-- 1.14: automatic page turning became off by default (Jon, 29 Dec); switch it off once for existing installs too.
	-- The first book with several pages asks whether to turn it on (Capture.lua).
	if not db.settings.autoPagesDefaultOff then db.settings.autoPages = false; db.settings.autoPagesDefaultOff = true end
	MLL.db = db
	MLL.ApplyOwnTextOnly()
	-- 1.15: opening a blank page used to mark the piece as read. Take those marks off, once: pieces with
	-- nothing to read, and the ones that were blank until their quest's words were added (DataQuestText.lua).
	if not db.blankReadsCleared then
		for k in pairs(db.read or {}) do
			local t = db.texts[k]
			local own = t and ((t.pages and next(t.pages)) or t.flavor)
			local bundled = MLL.ALL_FLAVOR[k] or (MLL.ALL_TEXT[k] and not (MLL.QUEST_TEXT and MLL.QUEST_TEXT[k]))
			if not own and not bundled then db.read[k] = nil end
		end
		db.blankReadsCleared = true
	end
	BuildIndex()
	if MLL.OnLoaded then MLL.OnLoaded() end
	if MLL.SetupOptions then MLL.SetupOptions() end
end)

MLL.On("PLAYER_LOGIN", function()
	if MLL.SetupMap then MLL.SetupMap() end
	if MLL.SetupMinimap then MLL.SetupMinimap() end
	if MLL.StartLookBack then MLL.StartLookBack() end
end)

-------------------------------------------------------------------------------
-- Slash command
-------------------------------------------------------------------------------

local function Help()
	MLL.Print("v" .. MLL.VERSION .. "  commands:")
	print("  /mll  - open or close the library")
	print("  /mll map  - turn the world map markers on or off")
	print("  /mll detail 1|2|3  - map detail: 1 continent counts, 2 zone counts, 3 exact spots")
	print("  /mll found | missing  - show or hide found / missing pieces on the map")
	print("  /mll percharacter  - show only books found on this character, or those of all your characters")
	print("  /mll pages  - turn automatic page turning on or off")
	print("  /mll names  - hide or show the pieces you have not found")
	print("  /mll quest  - keep quest items and readable items with lore (on by default)")
	print("  /mll flavor  - also keep every other item that has flavour text")
	print("  /mll minimap  - show or hide the minimap button")
	print("  /mll lookback  - look through this character's completed quests for library books handed in before")
	print("  /mll settings  - open the settings (also the cog on the library window, and Options > AddOns)")
	print("  /mll shelf  - open the bookshelf (also the book button on the library window)")
	print("  /mll stats  - totals by category")
end

local function Toggle(tbl, key, label, spoiler)
	tbl[key] = not tbl[key]
	local note = (spoiler and MLL.db.settings.spoilerFree) and " (\"Spoiler free\" is on and hides them anyway; turn it off in the settings for this to matter)" or ""
	MLL.Print(label .. ": " .. (tbl[key] and "on" or "off") .. note)
	MLL.Changed()
end

SLASH_MYLITTLELIBRARY1 = "/mll"
SLASH_MYLITTLELIBRARY2 = "/library"
SlashCmdList.MYLITTLELIBRARY = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local cmd, arg = msg:match("^(%S*)%s*(.*)$")
	local s = MLL.db.settings
	if cmd == "" then
		MLL.OpenMain()
	elseif cmd == "help" or cmd == "?" then Help()
	elseif cmd == "map" then Toggle(s.map, "enabled", "Map markers")
	elseif cmd == "detail" then
		local n = tonumber(arg)
		if n and n >= 1 and n <= 3 then
			s.map.detail = n
			MLL.Print("Map detail: " .. ({ "continent counts", "zone counts", "exact spots" })[n])
			MLL.Changed()
		else
			MLL.Print("Map detail is " .. s.map.detail .. ". Use /mll detail 1, 2 or 3.")
		end
	elseif cmd == "found" then Toggle(s.map, "showFound", "Found pieces on the map")
	elseif cmd == "missing" then Toggle(s.map, "showMissing", "Missing lore items on the map", true)
	elseif cmd == "percharacter" then Toggle(s, "perCharacter", "Show only books on this character")
	elseif cmd == "pages" then Toggle(s, "autoPages", "Automatic page turning")
	elseif cmd == "quest" then Toggle(s, "questItems", "Keep quest items and readable items"); if MLL.Rescan then MLL.Rescan() end
	elseif cmd == "flavor" or cmd == "flavour" then Toggle(s, "allFlavor", "Keep every item with flavour text"); if MLL.Rescan then MLL.Rescan() end
	elseif cmd == "settings" or cmd == "options" or cmd == "config" then if MLL.ToggleSettings then MLL.ToggleSettings() end
	elseif cmd == "shelf" or cmd == "bookshelf" then if MLL.ToggleShelf then MLL.ToggleShelf() end
	elseif cmd == "shelfdebug" then if MLL.ShelfDebug then MLL.ShelfDebug() end
	elseif cmd == "lookback" then if MLL.LookBack then MLL.LookBack(true) end
	elseif cmd == "names" then Toggle(s, "hideMissingNames", "Hide pieces not found yet", true)
	elseif cmd == "minimap" then
		s.minimap.hide = not s.minimap.hide
		if MLL.UpdateMinimap then MLL.UpdateMinimap() end
		MLL.Print("Minimap button: " .. (s.minimap.hide and "hidden" or "shown"))
	elseif cmd == "stats" then
		local all = { MLL.Count(MLL.entries) }
		MLL.Print(string.format("%d of %d pieces found.", all[1], all[2]))
		for _, c in ipairs(MLL.CATEGORIES) do
			local list = {}
			for _, e in ipairs(MLL.entries) do if e.c == c.key then list[#list + 1] = e end end
			if #list > 0 then
				local f, t = MLL.Count(list)
				print(string.format("  %s: %d / %d", c.name, f, t))
			end
		end
	else
		Help()
	end
end

-- Size of the addon's windows (the settings window keeps its size so its slider stays put).
local SCALED = { "MyLittleLibraryFrame", "MyLittleLibraryShelf", "MyLittleLibraryCase", "MyLittleLibraryReader" }
function MLL.ApplyScale()
	local s = (MLL.db and MLL.db.settings.scale) or 1
	for _, name in ipairs(SCALED) do
		local f = _G[name]
		if f then f:SetScale(s) end
	end
end
