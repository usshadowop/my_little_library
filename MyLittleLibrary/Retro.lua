--[[
	Retro.lua: what was found before the addon was installed.

	The game keeps nothing on disk about books read or items carried, and the server keeps no
	reading history either. What it does keep, per character, is the list of completed quests
	(C_QuestLog.GetAllCompletedQuestIDs). Each library book is handed in through a quest with
	the book's own name, so a completed quest whose title matches a piece in the library means
	that piece was found. Their text is not known until the piece is read again.

	Titles come from C_QuestLog.GetTitleForQuestID, which is empty until the quest's data has
	been loaded (RequestLoadQuestByID, answered by QUEST_DATA_LOAD_RESULT). Titles are cached
	account-wide (quest IDs are the same for every character), and the work is spread over
	frames so a character with thousands of quests does not stall the game.
]]

local _, MLL = ...

local queue, qi, pending, running = nil, 1, 0, false
local MAX_PENDING = 20
local PER_TICK = 40
local matched = 0

local function TryTitle(id)
	local title = MLL.db.questTitles[id]
	if not title then
		title = C_QuestLog.GetTitleForQuestID(id)
		if title and title ~= "" then MLL.db.questTitles[id] = title end
	end
	if not title or title == "" then return false end
	local list = MLL.byName[MLL.Norm(title)]
	if list then
		for _, e in ipairs(list) do
			-- Only library books: other quests can share a title with a book or a plaque.
			if e.c == "library" and not (MLL.db.finds[e.k] and MLL.db.finds[e.k][MLL.CharKey()]) then
				local wasNew = MLL.MarkFound(e.k, "quest \"" .. title .. "\" done", nil, true)
				if wasNew then matched = matched + 1 end
			end
		end
	end
	return true
end

local waiting = {} -- questID -> true while its data is being loaded

local ticker
local function Step()
	if not queue then return end
	local n = 0
	while qi <= #queue and n < PER_TICK do
		local id = queue[qi]
		if not TryTitle(id) then
			if pending >= MAX_PENDING then break end
			waiting[id] = true
			pending = pending + 1
			C_QuestLog.RequestLoadQuestByID(id)
		end
		qi = qi + 1
		n = n + 1
	end
	if qi > #queue and pending == 0 then
		if ticker then ticker:Cancel(); ticker = nil end
		queue, running = nil, false
		local me = MLL.CharKey()
		MLL.db.retroDone = MLL.db.retroDone or {}
		MLL.db.retroDone[me] = time()
		if matched > 0 then
			MLL.Print(string.format("Looked back through this character's completed quests: %d piece%s found before the addon (handed-in library books). Read them again to keep their text.",
				matched, matched == 1 and "" or "s"))
		end
		MLL.Changed()
	end
end

MLL.On("QUEST_DATA_LOAD_RESULT", function(id, success)
	if not waiting[id] then return end
	waiting[id] = nil
	pending = math.max(0, pending - 1)
	if success then TryTitle(id) end
end)

-- Items that start a quest (letters, orders, journals): if that quest is done, the item was
-- carried once. Cheap: one IsQuestFlaggedCompleted per item.
-- A piece only one race can pick up (race in Data.lua: the Lost Journal, night elves) counts from its quest
-- for a character of that race alone: everyone else can do the quest without it (Jon, 23 Dec 2026).
local function RaceFits(e)
	return not e.race or select(2, UnitRace("player")) == e.race
end

-- 1.12.0 counted such a piece for any race. Those finds are taken back once, for every character (their race
-- is not known here); a character of the right race gets it back at its next login. One read in game stays.
local function UndoWrongRace()
	local db = MLL.db
	if db.raceFindsFixed then return end
	db.raceFindsFixed = true
	for _, e in ipairs(MLL.entries) do
		local log, t = e.race and db.finds[e.k], db.texts[e.k]
		if log and not (t and t.pages and next(t.pages)) then
			for char, f in pairs(log) do
				if f.retro then
					log[char] = nil
					if db.found[e.k] then db.found[e.k][char] = nil end
				end
			end
		end
	end
end

local function LookBackItems()
	if not (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return 0 end
	local me, n = MLL.CharKey(), 0
	for _, e in ipairs(MLL.entries) do
		-- letters come by mail some time after their quest: LookBackLetters (Mail.lua)
		if (e.q or e.qs) and e.c ~= "mail" and RaceFits(e) and not (MLL.db.finds[e.k] and MLL.db.finds[e.k][me]) then
			local why
			if e.q and C_QuestLog.IsQuestFlaggedCompleted(e.q) then
				local title = MLL.db.questTitles[e.q] or C_QuestLog.GetTitleForQuestID(e.q)
				why = (title and title ~= "") and ("quest \"" .. title .. "\" done") or "the quest it starts is done"
			elseif e.qs then
				for _, q in ipairs(e.qs) do
					if C_QuestLog.IsQuestFlaggedCompleted(q) then
						local title = MLL.db.questTitles[q] or C_QuestLog.GetTitleForQuestID(q)
						why = (title and title ~= "") and ("quest \"" .. title .. "\" done") or "a quest that uses it is done"
						break
					end
				end
			end
			if why and MLL.MarkFound(e.k, why, nil, true) then n = n + 1 end
		end
	end
	return n
end

function MLL.LookBack(announce)
	if running then
		if announce then MLL.Print("Already looking through your completed quests; the result follows shortly.") end
		return
	end
	if not (C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs) then return end
	UndoWrongRace()
	local items = LookBackItems() + (MLL.LookBackLetters and MLL.LookBackLetters() or 0)
	if items > 0 then
		MLL.Print(string.format("%d lore piece%s from quests you have done: added to your library as found.",
			items, items == 1 and "" or "s"))
		MLL.Changed()
	end
	local ok, ids = pcall(C_QuestLog.GetAllCompletedQuestIDs)
	if not ok or not ids then return end
	queue, qi, pending, matched, running = ids, 1, 0, 0, true
	wipe(waiting)
	if announce then MLL.Print(string.format("Looking through %d completed quests...", #ids)) end
	ticker = C_Timer.NewTicker(0.1, Step)
	-- Stop waiting for answers that never come.
	C_Timer.After(120, function()
		if running then pending = 0; wipe(waiting) end
	end)
end

-- On every login (cheap once the titles are cached), and on /mll lookback.
function MLL.StartLookBack()
	C_Timer.After(8, function() MLL.LookBack(false) end)
end
