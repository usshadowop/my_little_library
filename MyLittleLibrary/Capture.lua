--[[
	Capture.lua: keeps everything the game shows in its book/plaque window (ItemTextFrame).

	ITEM_TEXT_BEGIN fires when a readable object or item opens; ITEM_TEXT_READY fires for each
	page (ItemTextGetPage / ItemTextGetText). With "automatic page turning" on, the addon turns
	through the remaining pages itself (ItemTextNextPage) and then back to the first, so the
	whole text is kept even if the player only reads page one.
]]

local _, MLL = ...

local session -- the text open right now

local STONE_MATERIALS = { Stone = true, Marble = true, Bronze = true, Silver = true }

-- A chat line for a piece that is already in the library: another of your characters found it
-- first, so nothing new was added, but say so rather than stay silent.
local function SayAlreadyHave(name, how)
	if MLL.db.settings.announce then
		MLL.Print(string.format("%s |cffffffff%s|r: already in your library (another of your characters found it first).", how, name))
	end
end

local function NameFromLink(link)
	return link and link:match("%[(.-)%]")
end

-- Is a readable item with this title in the bags? Returns its itemID.
local function ItemInBags(title)
	local want = MLL.Norm(title)
	local last = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4)
	for bag = 0, last do
		local n = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, n do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.hyperlink and MLL.Norm(NameFromLink(info.hyperlink)) == want then
				return info.itemID or true
			end
		end
	end
	return nil
end

-- The world object whose window is open, as its entry in the bundled list, or nil.
-- [unverified] UnitGUID("npc") names the object while a book, gossip or quest window is open; it may be secret.
local function OpenObject()
	for _, unit in ipairs({ "questnpc", "npc" }) do
		local guid = UnitGUID(unit)
		if guid ~= nil and not (issecretvalue and issecretvalue(guid)) and not (canaccessvalue and not canaccessvalue(guid))
			and type(guid) == "string" then
			local id = tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
			if id then return MLL.byObject[id], id end
		end
	end
	return nil
end

local function PlayerPlace()
	local map = C_Map.GetBestMapForUnit("player")
	if not map then return nil end
	local pos = C_Map.GetPlayerMapPosition(map, "player")
	local x, y
	if pos then
		x, y = pos:GetXY()
		if x and x == 0 and y == 0 then x, y = nil, nil end
	end
	return { map = map, x = x and math.floor(x * 1000 + 0.5) / 10, y = y and math.floor(y * 1000 + 0.5) / 10 }
end

local function Dist2(place, map, x, y)
	if not place or not place.x or not x then return math.huge end
	local px, py = place.x / 100, place.y / 100
	if place.map ~= map then
		px, py = MLL.Translate(place.map, px, py, map)
		if not px then return math.huge end
	end
	return (px - x) ^ 2 + (py - y) ^ 2
end

-- The start of a page, for comparing texts: lower case, spaces squeezed.
local function Flat(text)
	return (text:lower():gsub("%s+", " "):gsub("^ ", "")):sub(1, 80)
end

-- Which entry is this text? Several entries can share a title ("Torn Page"): take the one whose
-- bundled text is the text read (the six Dark Keeper Nameplates), then the one whose known spot is
-- nearest the player, then one in the player's zone, then any not yet found.
local function Match(title, place, fromItem, firstPage)
	local list = MLL.byName[MLL.Norm(title)]
	if not list or #list == 0 then return nil end
	if #list == 1 then return list[1] end
	if type(firstPage) == "string" and firstPage ~= "" and MLL.TEXT then
		local read = Flat(firstPage)
		for _, e in ipairs(list) do
			local t = MLL.TEXT[e.k]
			if t and type(t[1]) == "string" and Flat(t[1]) == read then return e end
		end
	end
	local best, bestD
	for _, e in ipairs(list) do
		for _, p in ipairs(MLL.Places(e)) do
			local d
			if p[2] then d = Dist2(place, p[1], p[2], p[3])
			elseif place and MLL.ChildToward(p[1], place.map) then d = 1 end
			if d and (not bestD or d < bestD) then best, bestD = e, d end
		end
	end
	if best then return best end
	for _, e in ipairs(list) do if not MLL.RealFound(e.k) then return e end end
	return list[1]
end

local function GuessCategory(title, material, fromItem)
	local t = title:lower()
	if t:find("fortune") then return "fortune" end
	if STONE_MATERIALS[material or ""] then return "stone" end
	if fromItem then return "note" end
	return "lore"
end

local function Commit()
	local s = session
	if not s or not s.title then return end
	if s.creator and MLL.db.settings.skipLetters then return end

	local e = s.entry
	if not e and type(s.itemID) == "number" then e = MLL.byItem[s.itemID] end
	if not e then
		e = Match(s.title, s.place, s.fromItem, s.pages[1]) or s.object
		if not e then
			-- Something Data.lua does not know: add it, at the place it was read.
			local key = "found:" .. MLL.Norm(s.title) .. ((s.place and not s.fromItem) and ("@" .. s.place.map) or "")
			e = MLL.db.extra[key]
			if not e then
				e = { k = key, n = s.title, c = GuessCategory(s.title, s.material, s.fromItem), mine = true }
				-- A carried item (a note in the bags) is read anywhere, so it gets no spot.
				if s.place and s.place.x and not s.fromItem then e.s = { { s.place.map, s.place.x, s.place.y } }
				elseif s.place and not s.fromItem then e.z = { s.place.map } end
				MLL.db.extra[key] = e
			end
			MLL.AddEntry(e)
		end
		s.entry = e
	end

	local t = MLL.db.texts[e.k]
	if not t then
		t = { title = s.title, pages = {}, firstSeen = time() }
		MLL.db.texts[e.k] = t
	end
	local hadText = next(t.pages) ~= nil
	t.material = s.material or t.material
	t.creator = s.creator
	if s.itemID and s.itemID ~= true then t.itemID = s.itemID end
	-- Keep the spot where the player read it, unless it was read from the bags somewhere else.
	if s.place and not s.fromItem and (not t.where or not t.where.x) then t.where = s.place end
	if s.place and s.fromItem and not t.where and e.c ~= "library" then t.where = { map = s.place.map } end
	for n, text in pairs(s.pages) do
		if not t.pages[n] or #text >= #t.pages[n] then t.pages[n] = text end
	end
	t.numPages = math.max(t.numPages or 0, s.maxPage or 0)

	local isNew, newForMe = MLL.MarkFound(e.k, s.how or (s.fromItem and "read (from the bags)" or "read"), s.place)
	if not isNew and not s.announced and (not hadText and next(t.pages)) then
		-- Already in the library (picked up earlier, or found by another character), but this is
		-- the first time its text was kept.
		s.announced = true
		if MLL.db.settings.announce then
			MLL.Print(string.format("Kept the text of |cffffffff%s|r in your library. Open it there to read it again.", e.n))
		end
	elseif not isNew and not s.announced and newForMe then
		s.announced = true
		SayAlreadyHave(e.n, "Read")
	end
	if isNew and not s.announced then
		s.announced = true
		local c = MLL.CAT[e.c] or MLL.CAT.other
		local f, total = MLL.Count(MLL.entries)
		if MLL.db.settings.announce then
			MLL.Print(string.format("Added |cffffffff%s|r to your library (%s). %d / %d found.", e.n, c.name, f, total))
		end
		pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_OPEN or 875, "Master")
	end
	MLL.Changed(e.k)
end

-- Keep a text that opens in some other window (a letter in the mail window, Mail.lua) as entry e's one page.
-- fromItem: where it was read says nothing about where it belongs, so it gets no spot on the map.
function MLL.KeepText(e, text, how)
	local prev = session
	session = { title = e.n, entry = e, place = PlayerPlace(), fromItem = true, how = how, pages = { [1] = text }, maxPage = 1 }
	local ok, err = pcall(Commit)
	session = prev
	if not ok then error(err, 0) end
end

MLL.On("ITEM_TEXT_BEGIN", function()
	local title = ItemTextGetItem()
	local itemID = title and ItemInBags(title)
	session = {
		title = title,
		material = ItemTextGetMaterial and ItemTextGetMaterial() or nil,
		place = PlayerPlace(),
		fromItem = itemID and true or false,
		itemID = itemID,
		object = not itemID and OpenObject() or nil, -- for a piece whose window has another title than its entry
		pages = {},
		maxPage = 0,
	}
end)

local TurnSoon

-- Automatic page turning is off by default; the first text with several pages asks, once, whether to turn it on.
StaticPopupDialogs["MYLITTLELIBRARY_AUTOPAGES"] = {
	text = "My Little Library\n\nDo you want to turn auto page turning on?\n\nIt flips through every page when you open a book, so the whole text is kept. You can change this later in the settings.",
	button1 = YES or "Yes",
	button2 = NO or "No",
	OnAccept = function()
		MLL.db.settings.autoPages = true
		local s = session
		if s and s.maxPage > 0 and ItemTextHasNextPage() then -- the book is still open: keep the rest of it now
			s.turning = "forward"
			TurnSoon(s)
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

local function AskAutoPages(s)
	local set = MLL.db.settings
	if set.autoPagesAsked or s.creator then return end
	if set.autoPages then set.autoPagesAsked = true; return end -- already turned on by hand
	if ItemTextHasNextPage() and StaticPopup_Show("MYLITTLELIBRARY_AUTOPAGES") then set.autoPagesAsked = true end
end

-- Automatic page turning: forward to the end once, then back to page one, one turn per frame.
-- [game, 1.60.1.71619] Never turn a page inside the ITEM_TEXT_READY handler: READY for the new page fires
-- inside the call, so the turns nest and a long text (Belamoore's Research Journal, 19 pages) crashes the client.
local function TurnPage(s)
	if session ~= s or not MLL.db.settings.autoPages or s.creator then return end -- closed, or another text
	local page = ItemTextGetPage and ItemTextGetPage() or 1
	if s.turning == nil and page == 1 and ItemTextHasNextPage() then s.turning = "forward" end
	if s.turning == "forward" then
		if ItemTextHasNextPage() then
			ItemTextNextPage()
			return
		end
		s.turning = (page > 1) and "back" or "done"
	end
	if s.turning == "back" then
		if page > 1 then ItemTextPrevPage() else s.turning = "done" end
	end
end

function TurnSoon(s)
	if s.turnWaiting or s.turning == "done" or not MLL.db.settings.autoPages or s.creator then return end
	s.turnWaiting = true
	C_Timer.After(0, function()
		s.turnWaiting = nil
		TurnPage(s)
	end)
end

MLL.On("ITEM_TEXT_READY", function()
	local s = session
	if not s then return end
	local page = ItemTextGetPage and ItemTextGetPage() or 1
	local text = ItemTextGetText()
	s.creator = ItemTextGetCreator and ItemTextGetCreator() or nil
	if text and text ~= "" then
		s.pages[page] = text
		if page > s.maxPage then s.maxPage = page end
	end
	Commit()

	AskAutoPages(s)
	TurnSoon(s)
end)

MLL.On("ITEM_TEXT_CLOSED", function()
	session = nil
end)

-------------------------------------------------------------------------------
-- Books that open in the gossip window (a "Goodbye" button) instead of the book window,
-- such as Draconic for Dummies in Undercity. The text is the gossip greeting.
-- [unverified] UnitName("npc") and UnitGUID("npc") name the object for object gossip.
-------------------------------------------------------------------------------

-- Some values (an NPC's name, its GUID) can be "secret" on this client: an addon may hold them but
-- not compare or read them. [game] Comparing one raised an error in 0.5.15, so check first.
local function Secret(v)
	return v ~= nil and ((issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)))
end

local function GossipCaptureInner(getText)
	local name = UnitName("npc")
	if Secret(name) then return end
	if (not name or name == "") and GossipFrame and GossipFrame.TitleContainer and GossipFrame.TitleContainer.TitleText then
		name = GossipFrame.TitleContainer.TitleText:GetText()
	end
	if Secret(name) or not name or name == "" then return end
	local guid = UnitGUID("npc")
	if Secret(guid) then guid = nil end
	guid = guid or ""
	local isObject = guid:find("^GameObject") ~= nil
	-- Known pieces always; other objects only (never people) so shopkeepers do not fill the shelves.
	local known = MLL.byName[MLL.Norm(name)]
	if not known and not isObject then return end
	if known and not isObject and guid:find("^Creature") then return end
	local text = getText()
	if Secret(text) or type(text) ~= "string" or text == "" then return end
	local prev = session
	session = { title = name, object = OpenObject(), place = PlayerPlace(), fromItem = false, pages = { [1] = text }, maxPage = 1 }
	Commit()
	session = prev
end

-- Never let a conversation window raise an error: anything unexpected just skips the capture.
local function GossipCapture(getText)
	local prev = session
	if not pcall(GossipCaptureInner, getText) then session = prev end
end

MLL.On("GOSSIP_SHOW", function()
	GossipCapture(function() return C_GossipInfo and C_GossipInfo.GetText and C_GossipInfo.GetText() end)
end)
MLL.On("QUEST_GREETING", function()
	GossipCapture(function() return GetGreetingText and GetGreetingText() end)
end)

-------------------------------------------------------------------------------
-- Items that start a quest (Assassination Note, some letters and journals): using one opens the
-- quest offer instead of the book window, so the offer's text is kept as the item's page.
-- QUEST_DETAIL's first argument should be the item that started the quest, but [game, 21 Dec 2026] the
-- Damp Note's text was not kept, so it is not relied on: when it names no known item, the offered quest is
-- matched against the items' q= quest (and a merged entry's copies' quests) with the item in the bags.
-------------------------------------------------------------------------------

local function EntryForItem(id)
	local e = MLL.byItem[id]
	if e then return e end
	local seen = MLL.db.items and MLL.db.items[id]
	return type(seen) == "string" and MLL.byKey[seen] or nil
end

local function QuestItemCaptureInner(startItem)
	local e, id
	if type(startItem) == "number" and startItem > 0 then
		id = startItem
		e = EntryForItem(id)
	end
	-- QUEST_DETAIL's item argument can be 0 or missing even when a note in the bags started the quest
	-- (the Damp Note, 21 Dec 2026): then match the offered quest against the items' quests instead.
	if not e and GetQuestID then
		local q = GetQuestID()
		if Secret(q) or not q or q == 0 then return end
		for _, x in ipairs(MLL.entries) do
			if x.q == q and x.i then e, id = x, x.i; break end
			-- an entry that stands for several copies (a=) also starts the copies' quests
			if x.aq and x.i then
				for _, sq in ipairs(x.aq) do if sq == q then e, id = x, x.i end end
				if e then break end
			end
		end
		-- only when the item is in the bags: the same quest can also be offered by a person
		if e and not ItemInBags(e.n) then e = nil end
	end
	if not e then return end
	local title, body, goal = GetTitleText and GetTitleText(), GetQuestText and GetQuestText(), GetObjectiveText and GetObjectiveText()
	if Secret(title) or Secret(body) or Secret(goal) then return end
	if type(body) ~= "string" or body == "" then return end
	local text = body
	if type(title) == "string" and title ~= "" then text = title .. "\n\n" .. text end
	if type(goal) == "string" and goal ~= "" then text = text .. "\n\n" .. (QUEST_OBJECTIVES or "Quest Objectives") .. "\n" .. goal end
	local prev = session
	session = { title = e.n, entry = e, itemID = id, place = PlayerPlace(), fromItem = true, pages = { [1] = text }, maxPage = 1 }
	Commit()
	session = prev
	return true
end

-------------------------------------------------------------------------------
-- Wanted posters: a poster (or a wanted board) is a game object that offers a quest, so clicking
-- it opens the quest offer, not the book window. The offer's text is kept as the poster's page,
-- under the quest's own entry ("wanted:<questID>"), so two posters both called "WANTED" stay apart.
-- The poster art itself is not something the game hands an addon: the object's model and its
-- texture come from the bundled list (DataWanted.lua), matched by quest ID or object ID.
-- [unverified] UnitGUID("questnpc"/"npc") is "GameObject-..." for an object; it may be secret.
-------------------------------------------------------------------------------

local WANTED_WORDS = { "wanted", "bounty", "poster", "warrant", "dangerous", "kill on sight" }
local function Wantedish(s)
	if type(s) ~= "string" or Secret(s) then return false end
	local low = s:lower()
	for _, w in ipairs(WANTED_WORDS) do if low:find(w, 1, true) then return true end end
	return false
end

local function WantedCaptureInner()
	local q = GetQuestID and GetQuestID()
	if Secret(q) or type(q) ~= "number" or q == 0 then q = nil end
	local title, body, goal = GetTitleText and GetTitleText(), GetQuestText and GetQuestText(), GetObjectiveText and GetObjectiveText()
	if Secret(title) or Secret(body) or Secret(goal) then return end
	if type(body) ~= "string" or body == "" or type(title) ~= "string" or title == "" then return end
	local giver = UnitName("questnpc") or UnitName("npc")
	if Secret(giver) then giver = nil end
	local guid = UnitGUID("questnpc") or UnitGUID("npc")
	if Secret(guid) or type(guid) ~= "string" then guid = nil end
	local isObject = guid and guid:find("^GameObject") ~= nil
	local objectID = isObject and tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
	local known = q and MLL.byKey["wanted:" .. q]
	if not known and objectID and MLL.WANTED_BY_OBJECT then
		local k = MLL.WANTED_BY_OBJECT[objectID]
		known = k and MLL.byKey[k]
	end
	if not known then
		-- Not in the bundled list: only a game object (never a person) with a wanted-sounding name
		-- or quest title. A quest from a person ("WANTED: Ghostmaw" from Wheatley) is not a poster.
		if guid and not isObject then return end
		if not (Wantedish(giver) or Wantedish(title)) then return end
		if not guid and not (title:lower():find("^wanted") or title:lower():find("^dangerous")) then return end
	end
	local e = known
	if not e then
		local key = q and ("wanted:" .. q) or ("wanted:" .. MLL.Norm(title))
		e = MLL.db.extra[key]
		if not e then
			e = { k = key, n = title, c = "wanted", mine = true, q = q }
			local place = PlayerPlace()
			if place and place.x then e.s = { { place.map, place.x, place.y } } elseif place then e.z = { place.map } end
			MLL.db.extra[key] = e
			MLL.AddEntry(e)
		end
	end
	local text = title .. "\n\n" .. body
	if type(goal) == "string" and goal ~= "" then text = text .. "\n\n" .. (QUEST_OBJECTIVES or "Quest Objectives") .. "\n" .. goal end
	local prev = session
	session = { title = e.n, entry = e, place = PlayerPlace(), fromItem = false, pages = { [1] = text }, maxPage = 1 }
	Commit()
	session = prev
	local t = MLL.db.texts[e.k]
	if t then
		t.questID = q or t.questID
		t.objectID = objectID or t.objectID
		if giver and giver ~= "" then t.poster = giver end
		t.material = t.material or "Parchment"
	end
	return true
end

-- World objects in the bundled list that offer a quest (the Lost Journal, a grave, a statue): the offer's
-- text is kept as the object's page. The same quest offered by a person is not the object.
local function ObjectQuestCaptureInner()
	local q = GetQuestID and GetQuestID()
	if Secret(q) then q = nil end
	local e, objectID = OpenObject()
	if not e then
		if objectID or not q then return end -- another object
		local guid = UnitGUID("questnpc") or UnitGUID("npc")
		if guid ~= nil and not Secret(guid) then return end -- a person (or an item)
		e = MLL.byObjectQuest[q]
	end
	if not e then return end
	local title, body, goal = GetTitleText and GetTitleText(), GetQuestText and GetQuestText(), GetObjectiveText and GetObjectiveText()
	if Secret(title) or Secret(body) or Secret(goal) then return end
	if type(body) ~= "string" or body == "" then return end
	local text = body
	if type(title) == "string" and title ~= "" then text = title .. "\n\n" .. text end
	if type(goal) == "string" and goal ~= "" then text = text .. "\n\n" .. (QUEST_OBJECTIVES or "Quest Objectives") .. "\n" .. goal end
	local prev = session
	session = { title = e.n, entry = e, place = PlayerPlace(), fromItem = false, pages = { [1] = text }, maxPage = 1 }
	Commit()
	session = prev
	return true
end

MLL.On("QUEST_DETAIL", function(startItem)
	local prev = session
	local ok, gotItem = pcall(QuestItemCaptureInner, startItem)
	if not ok then session = prev end
	-- the offer's text may not be filled in yet when the event fires: try once more a moment later
	if not gotItem and C_Timer then
		C_Timer.After(0.3, function()
			local before = session
			if not pcall(QuestItemCaptureInner, startItem) then session = before end
		end)
	end
	-- a quest started by an item is not a poster
	if gotItem or (type(startItem) == "number" and startItem > 0) then return end
	local fine, gotObject = pcall(ObjectQuestCaptureInner)
	if not fine then session = prev end
	if gotObject then return end
	if not pcall(WantedCaptureInner) then session = prev end
end)

-- A library book handed in: it counts as found at once, also when its pickup was missed. The quest is
-- known by its ID (qs in Data.lua), else by its title, which is the book's own name.
local function LibraryBookHandedIn(questID)
	local book
	for _, e in ipairs(MLL.entries) do
		if e.c == "library" then
			for _, q in ipairs(e.qs or {}) do if q == questID then book = e end end
		end
	end
	if not book then
		local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
		if Secret(title) or type(title) ~= "string" or title == "" then return end
		for _, e in ipairs(MLL.byName[MLL.Norm(title)] or {}) do
			if e.c == "library" then book = e end
		end
	end
	if not book then return end
	local isNew, newForMe = MLL.MarkFound(book.k, "handed in", PlayerPlace())
	if isNew and MLL.db.settings.announce then
		local f, total = MLL.Count(MLL.entries)
		MLL.Print(string.format("Handed in |cffffffff%s|r: added to your library (%s). %d / %d found.",
			book.n, MLL.CAT.library.name, f, total))
	elseif newForMe then
		SayAlreadyHave(book.n, "Handed in")
	end
	if isNew or newForMe then MLL.Changed(book.k) end
end

-- A wanted quest turned in: the poster gets its skull and crossbones. A poster not clicked yet
-- (the quest came from a person or a shared quest) counts as found, the way the look-back does it.
MLL.On("QUEST_TURNED_IN", function(questID)
	if Secret(questID) or type(questID) ~= "number" then return end
	local e = MLL.byKey["wanted:" .. questID]
	if not e then LibraryBookHandedIn(questID); return end
	MLL.RecordWantedDone(questID, time())
	MLL.MarkFound(e.k, "quest done", PlayerPlace())
	if MLL.db.settings.announce then
		MLL.Print(string.format("Wanted poster done: |cffffffff%s|r %s", e.n, MLL.SKULL:format(14, 14)))
	end
	MLL.Changed(e.k)
end)

-- At login: every wanted quest this character has done is recorded, so the skulls show for posters
-- done before the addon (and stay when "per character" is off and you play another character).
MLL.On("PLAYER_ENTERING_WORLD", function()
	C_Timer.After(6, function()
		if not (MLL.db and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return end
		local any = false
		-- 1.3 stamped quests found done at login with the login time; they share one second, so put
		-- those back to "date not known" (once).
		if MLL.db.wantedDone and not MLL.db.wantedDoneDates then
			local count = {}
			for _, d in pairs(MLL.db.wantedDone) do for c, t in pairs(d) do if t > 0 then count[c .. t] = (count[c .. t] or 0) + 1 end end end
			for _, d in pairs(MLL.db.wantedDone) do for c, t in pairs(d) do if t > 0 and count[c .. t] > 1 then d[c] = 0 end end end
		end
		MLL.db.wantedDoneDates = true
		for _, e in ipairs(MLL.entries) do
			if e.c == "wanted" and e.q and C_QuestLog.IsQuestFlaggedCompleted(e.q) then
				if MLL.RecordWantedDone(e.q, 0) then any = true end
			end
		end
		if any then MLL.Changed() end
	end)
end)

-------------------------------------------------------------------------------
-- Items in the bags
--
-- A library book or a fortune picked up counts as found even before it is read (its text
-- is kept once it is opened). Quest items and readable items with lore are kept too: their
-- tooltip's flavour text (the yellow line in quotes) goes into the library, and a readable
-- one's pages are added when it is opened. Checked after bag changes and at login.
-------------------------------------------------------------------------------

local QUEST_CLASS = (Enum.ItemClass and Enum.ItemClass.Questitem) or 12
local FLAVOR_TYPE = Enum.TooltipDataLineType and Enum.TooltipDataLineType.FlavorText

-- Reads an item's tooltip: flavour text, whether it can be read, whether it is a quest item.
-- Returns nil when the tooltip is not ready yet (the item's data has not reached the client).
-- bag "worn": slot is an equipment slot instead.
local function TooltipFacts(bag, slot, itemID)
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return nil end
	local ok, data
	if bag == "worn" then ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
	else ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot) end
	if not ok or not data or not data.lines or #data.lines == 0 then return nil end
	local facts = { flavor = {}, readable = false, quest = false }
	for i, line in ipairs(data.lines) do
		local text = line.leftText
		if text and text ~= "" then
			if (FLAVOR_TYPE and line.type == FLAVOR_TYPE) or (i > 1 and text:match('^".+"$')) then
				facts.flavor[#facts.flavor + 1] = text
			end
			if (ITEM_READABLE and text == ITEM_READABLE) or text:find("Right Click to Read", 1, true) then facts.readable = true end
			if (ITEM_BIND_QUEST and text == ITEM_BIND_QUEST) or (ITEM_STARTS_QUEST and text == ITEM_STARTS_QUEST) then facts.quest = true end
		end
	end
	local classID = itemID and C_Item and C_Item.GetItemInfoInstant and select(6, C_Item.GetItemInfoInstant(itemID))
	if classID == QUEST_CLASS then facts.quest = true end
	return facts
end

local function KeepItem(bag, slot, info, name, how)
	local s = MLL.db.settings
	local id = info.itemID
	if not id then return true end
	if not s.questItems and not s.allFlavor and not MLL.byItem[id] then return true end
	MLL.db.items = MLL.db.items or {}
	local seen = MLL.db.items[id]                 -- false: looked at, not lore; a key: kept as that entry
	local listed = MLL.byItem[id]
	if seen == false and listed then seen = nil end -- looked at before the list knew it (a wish coin): look again
	if type(seen) == "string" and listed and not MLL.byKey[seen] then -- a copy that is merged into another entry now
		seen = listed.k
		MLL.db.items[id] = seen
	end
	if seen == false then return true end
	if type(seen) == "string" then
		if MLL.byKey[seen] then
			local isNew, newForMe = MLL.MarkFound(seen, how, PlayerPlace())
			if isNew and MLL.db.settings.announce then
				local e = MLL.byKey[seen]
				local f, total = MLL.Count(MLL.entries)
				MLL.Print(string.format("Added |cffffffff%s|r to your library (%s). %d / %d found.", name,
					(MLL.CAT[e.c] or MLL.CAT.other).name, f, total))
			elseif newForMe then
				SayAlreadyHave(name, "Picked up")
			end
			if isNew or newForMe then MLL.Changed(seen) end
		end
		return true
	end
	local facts = TooltipFacts(bag, slot, id)
	if not facts then return false end       -- try again on the next scan
	MLL.db.items[id] = false
	local hasFlavor = #facts.flavor > 0
	local known = MLL.byItem[id]               -- in the list of lore items
	local keep = known or (s.questItems and (facts.readable or (facts.quest and hasFlavor))) or (s.allFlavor and hasFlavor)
	if not keep then return true end

	-- Same title as something already known (a library book, a note read earlier)? Use it.
	local list = MLL.byName[MLL.Norm(name)]
	local e = known or (list and list[1])
	if not e then
		e = { k = "item:" .. id, n = name, c = facts.quest and "quest" or (facts.readable and "note" or "other"), mine = true }
		MLL.db.extra[e.k] = e
		MLL.AddEntry(e)
	end
	MLL.db.items[id] = e.k
	if e.mine and facts.quest and e.c ~= "quest" then e.c = "quest" end
	local t = MLL.db.texts[e.k]
	if not t then
		t = { title = name, pages = {}, firstSeen = time() }
		MLL.db.texts[e.k] = t
	end
	t.itemID = id
	if hasFlavor then t.flavor = table.concat(facts.flavor, "\n") end
	t.readable = facts.readable or nil
	t.quest = facts.quest or nil
	local place = PlayerPlace()
	if place and not t.gotAt then t.gotAt = { map = place.map } end

	local isNew, newForMe = MLL.MarkFound(e.k, how, place)
	if isNew and MLL.db.settings.announce then
		local f, total = MLL.Count(MLL.entries)
		MLL.Print(string.format("Added |cffffffff%s|r to your library (%s)%s. %d / %d found.", name,
			(MLL.CAT[e.c] or MLL.CAT.other).name, facts.readable and ", open it to keep its pages" or "", f, total))
	elseif not isNew and newForMe then
		SayAlreadyHave(name, "Picked up")
	end
	MLL.Changed(e.k)
	return true
end

local bagTimer
local retries = 0
local ScanBags

local function BagList()
	local list = {}
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do list[#list + 1] = bag end
	return list
end

-- The bank tabs (Forever has the tabbed bank: each bought tab is a container), readable only
-- while the bank is open.
local function BankList()
	local list = {}
	if C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum.BankType then
		for _, bt in ipairs({ Enum.BankType.Character, Enum.BankType.Account }) do
			if bt then
				local ok, ids = pcall(C_Bank.FetchPurchasedBankTabIDs, bt)
				if ok and ids then for _, id in ipairs(ids) do list[#list + 1] = id end end
			end
		end
	end
	return list
end

local function ScanContainers(containers, how)
	local retry = false
	for _, bag in ipairs(containers) do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local name = info and NameFromLink(info.hyperlink)
			local list = name and MLL.byName[MLL.Norm(name)]
			local handled = false
			if list then
				for _, e in ipairs(list) do
					if (e.c == "library" or e.c == "fortune") then
						handled = true
						if not MLL.RealFound(e.k) then
							MLL.MarkFound(e.k, how, PlayerPlace())
							local f, total = MLL.Count(MLL.entries)
							if MLL.db.settings.announce then MLL.Print(string.format("Found |cffffffff%s|r (%s). Open it to keep its text. %d / %d found.",
								e.n, (MLL.CAT[e.c] or MLL.CAT.other).name, f, total)) end
							MLL.Changed(e.k)
						else
							local _, newForMe = MLL.MarkFound(e.k, how, PlayerPlace())
							if newForMe then SayAlreadyHave(e.n, how == "in the bank" and "In the bank:" or "Picked up"); MLL.Changed(e.k) end
						end
					end
				end
			end
			if name and not handled and not KeepItem(bag, slot, info, name, how) then retry = true end
		end
	end
	return retry
end

-- Gear being worn never shows in the bags: the listed pieces among it (DataGear.lua) count as well.
local function ScanWorn()
	if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return false end
	local retry = false
	for slot = 1, 19 do -- head to tabard
		local id = GetInventoryItemID("player", slot)
		local e = id and MLL.byItem[id]
		if e and not KeepItem("worn", slot, { itemID = id }, e.n, "worn") then retry = true end
	end
	return retry
end

ScanBags = function()
	bagTimer = nil
	if not MLL.db then return end
	local retry = ScanContainers(BagList(), "picked up")
	if ScanWorn() then retry = true end
	if retry and not bagTimer and retries < 5 then
		retries = retries + 1
		bagTimer = C_Timer.NewTimer(2, ScanBags)
	end
end

MLL.On("BAG_UPDATE_DELAYED", function()
	retries = 0
	if not bagTimer then bagTimer = C_Timer.NewTimer(0.5, ScanBags) end
end)
MLL.On("BANKFRAME_OPENED", function()
	C_Timer.After(0.5, function() if MLL.db then ScanContainers(BankList(), "in the bank") end end)
end)
MLL.On("PLAYER_ENTERING_WORLD", function()
	C_Timer.After(3, ScanBags)
end)

function MLL.Rescan()
	if MLL.db then MLL.db.items = {} end
	retries = 0
	ScanBags()
end
