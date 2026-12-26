--[[
	Mail.lua: keeps the letters that people of Azeroth and holiday events send you (Greatfather Winter,
	Gubber Blump, the elders of the Lunar Festival), when you open them at a mailbox.

	The mail window reads a letter with GetInboxText when you open it, so that call is what is listened to;
	the addon never opens, takes or deletes a mail itself. Never kept: mail from players (a mail you can
	reply to or report), returned mail, cash on delivery, auction house and crafting order mail, and mail
	from a Game Master.
	[source] GetInboxHeaderInfo and GetInboxText as read in the client's own Blizzard_MailFrame/MailFrame.lua,
	build 1.60.1.71619. [game] The Reply button is grey on a letter from Greatfather Winter (26 Dec 2026).

	A letter in the bundled list (DataMail.lua, "mail:<row>") is known by its words, whoever the client says
	sent it. Any other goes into db.extra ("letter:<sender>:<its first words>"). Your character's name is
	taken out of what is kept ($N): the library shows the name of the character that is reading.
]]

local _, MLL = ...

local function Secret(v)
	return v ~= nil and ((issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)))
end

-------------------------------------------------------------------------------
-- Which letter is it?
-------------------------------------------------------------------------------

-- Letters and digits only, in lower case, without the reader's name. The name is taken out of the bundled
-- text and of the letter alike, so a name that is also part of a word does no harm.
local function Squeeze(text, name)
	text = text:lower():gsub("%$[nb]", ""):gsub("[^a-z0-9]", "")
	name = name:lower():gsub("[^a-z0-9]", "")
	if name ~= "" then text = text:gsub(name, "") end
	return text
end

local known -- squeezed text -> entry, for this character's name
local function KnownLetter(body)
	local me = UnitName("player") or ""
	if not known then
		known = {}
		for _, e in ipairs(MLL.DATA_MAIL or {}) do
			local t = MLL.ALL_TEXT[e.k]
			if t then known[Squeeze(t[1], me)] = e end
		end
	end
	return known[Squeeze(body, me)]
end

-- Puts $N where the character's name stands as a word of its own, as written or in capitals. (A name can
-- also be a common word, so "will" is left alone when the character is called Will.)
local function MaskName(text)
	local me = UnitName("player")
	if not me or me == "" then return text end
	local function Mask(name)
		local out, from = {}, 1
		while true do
			local a, b = text:find(name, from, true)
			if not a then break end
			-- bytes above 127 are parts of accented letters
			local before, after = text:sub(a - 1, a - 1), text:sub(b + 1, b + 1)
			local part = (a > 1 and before:find("[%w\128-\255]")) or after:find("[%w\128-\255]")
			-- a curly apostrophe or dash after the name is not part of a word
			if part and after == "\226" and not (a > 1 and before:find("[%w\128-\255]")) then part = nil end
			out[#out + 1] = text:sub(from, a - 1) .. (part and text:sub(a, b) or "$N")
			from = b + 1
		end
		text = table.concat(out) .. text:sub(from)
	end
	Mask(me)
	if me:upper() ~= me then Mask(me:upper()) end
	return text
end

-- A subject line fit for a title: no name in it ("Thank you, Lochael." is "Thank you").
local function TitleOf(subject)
	subject = MaskName(subject):gsub("%s*,?%s*%$N%s*,?%s*", " "):gsub("%s+([%.!%?])", "%1")
	return (subject:gsub("^[%s,]+", ""):gsub("[%s%.,]+$", ""))
end

-- The auction house's own mails, by their subject ("Auction expired: ..."). Compared without case.
local auctionSubjects
local function IsAuctionMail(subject)
	if not auctionSubjects then
		auctionSubjects = {}
		for _, name in ipairs({ "AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT", "AUCTION_SOLD_MAIL_SUBJECT",
			"AUCTION_WON_MAIL_SUBJECT", "AUCTION_OUTBID_MAIL_SUBJECT", "AUCTION_INVOICE_MAIL_SUBJECT" }) do
			local s = _G[name]
			local head = type(s) == "string" and s:lower():match("^(.-)%%")
			if head and #head > 3 then auctionSubjects[#auctionSubjects + 1] = head end
		end
	end
	subject = subject:lower()
	for _, head in ipairs(auctionSubjects) do
		if subject:sub(1, #head) == head then return true end
	end
	return false
end

-------------------------------------------------------------------------------
-- Keeping a letter
-------------------------------------------------------------------------------

local done = {} -- letters looked at in this session, so that a redraw of the mail window does nothing

local function KeepLetter(index)
	local s = MLL.db and MLL.db.settings
	if not s or not s.keepMail or type(index) ~= "number" or index < 1 then return end
	local _, _, sender, subject, _, cod, _, _, _, wasReturned, _, canReply, isGM = GetInboxHeaderInfo(index)
	local body, _, _, _, isInvoice, isConsortium = GetInboxText(index)
	for _, v in ipairs({ sender or false, subject or false, body or false, cod or false, wasReturned or false,
		canReply or false, isGM or false, isInvoice or false, isConsortium or false }) do
		if Secret(v) then return end
	end
	if type(body) ~= "string" or not body:find("%S") then return end -- not here yet, or an empty mail
	if canReply or wasReturned or isGM or isInvoice or isConsortium or (tonumber(cod) or 0) > 0 then return end
	if CanComplainInboxItem and CanComplainInboxItem(index) then return end -- written by a player
	if type(sender) ~= "string" or sender == "" then sender = nil end
	if type(subject) ~= "string" then subject = "" end
	if IsAuctionMail(subject) then return end

	local id = (sender or "") .. "\1" .. subject .. "\1" .. body
	if done[id] then return end

	local e, text = KnownLetter(body), nil
	if e then
		text = MLL.ALL_TEXT[e.k][1] -- the same words, with $N in the right places
	else
		if not sender then return end -- the sender's name comes a moment later, with another redraw
		text = MaskName(body)
		local title = TitleOf(subject)
		local key = "letter:" .. MLL.Norm(sender) .. ":" .. MLL.Norm((text:gsub("%$N", ""))):sub(1, 60)
		e = MLL.byKey[key]
		if not e then
			e = { k = key, n = "Letter from " .. sender .. (title ~= "" and (": " .. title) or ""), c = "mail", from = sender, mine = true }
			MLL.db.extra[key] = e
			MLL.AddEntry(e)
		end
	end
	done[id] = true
	MLL.KeepText(e, text, "read at a mailbox")
end

if hooksecurefunc and GetInboxText and GetInboxHeaderInfo then
	local busy = false -- KeepLetter reads the text itself, which comes back here
	hooksecurefunc("GetInboxText", function(index)
		if busy then return end
		busy = true
		pcall(KeepLetter, index) -- never let the mail window raise an error
		busy = false
	end)
end

-------------------------------------------------------------------------------
-- Letters from before
-------------------------------------------------------------------------------

-- Once per character: a letter whose quest was already done when this version first ran was sent then.
-- Only once, because a letter comes hours or days after its quest: from then on opening it is what counts.
function MLL.LookBackLetters()
	local db, me, n = MLL.db, MLL.CharKey(), 0
	if not (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or not db.settings.keepMail then return 0 end
	db.mailLookBack = db.mailLookBack or {}
	if db.mailLookBack[me] then return 0 end
	db.mailLookBack[me] = time()
	for _, e in ipairs(MLL.DATA_MAIL or {}) do
		for _, q in ipairs(e.qs or {}) do
			if C_QuestLog.IsQuestFlaggedCompleted(q) then
				local title = db.questTitles[q] or C_QuestLog.GetTitleForQuestID(q)
				local why = (title and title ~= "") and ("quest \"" .. title .. "\" done") or "the quest that brings it is done"
				if MLL.MarkFound(e.k, why, nil, true) then n = n + 1 end
				break
			end
		end
	end
	return n
end
