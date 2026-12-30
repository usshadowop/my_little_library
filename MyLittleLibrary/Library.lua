--[[
	Library.lua: the library window (/mll).

	Left: every lore piece, grouped by category or by place (continent > zone/city), with a
	search box. Found pieces are bright, missing ones grey. Right: the selected piece's text,
	page by page, or for a missing piece where to look.
]]

local _, MLL = ...

local W, H = 820, 548
local LIST_W = 330
local ROW_H = 18
local NUM_ROWS = 24

local frame
local rows = {}
local lines = {}      -- what the list shows: { kind = "header"|"entry", ... }
local offset = 0
local selected        -- entry
local page = 1
local collapsed = {}  -- header id -> true
local groupBy = "category"
local search = ""

-------------------------------------------------------------------------------
-- Text
-------------------------------------------------------------------------------

-- Item text can be plain or simple HTML; show it as plain text.
local function PlainText(s)
	if not s then return "" end
	if s:find("<[Hh][Tt][Mm][Ll]>") or s:find("<[Pp][ >]") then
		-- Pictures (the Faded Photograph, the Crude Map...): <IMG src="Interface\Pictures\..."/> becomes an
		-- inline texture on a line of its own, so both readers show the picture above the words.
		s = s:gsub('<[Ii][Mm][Gg][^>]-[Ss][Rr][Cc]%s*=%s*["\']([^"\']+)["\'][^>]*>', function(path)
			return "\n|T" .. path .. ":200:200|t\n"
		end)
		s = s:gsub("<[Bb][Rr]%s*/?>", "\n")
		s = s:gsub("</[Pp]>", "\n\n"):gsub("</[Hh]%d>", "\n\n")
		s = s:gsub("<[^>]+>", "")
		s = s:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&amp;", "&"):gsub("&quot;", '"')
	end
	-- Placeholders for the reader, from bundled text: <name>, $N, <himself/herself>, $Ghis:her; ...
	local me = UnitName("player") or "you"
	local _, cls = UnitClass("player"); cls = (cls and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or UnitClass("player") or "adventurer"
	local race = UnitRace("player") or "traveller"
	local female = UnitSex("player") == 3
	s = s:gsub("<name>", me):gsub("%$[Nn]", me):gsub("<class>", cls):gsub("%$[Cc]", cls):gsub("<race>", race):gsub("%$[Rr]", race)
	s = s:gsub("<([^<>/]+)/([^<>/]+)>", function(m, f) return female and f or m end)
	s = s:gsub("%$[Gg]%s*([^:;]+):([^;]+);", function(m, f) return female and f or m end)
	s = s:gsub("\n\n\n+", "\n\n")
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Does a piece have anything to read: pages or a tooltip line, the player's own or bundled?
function MLL.HasText(e)
	if e.parts then
		for _, p in ipairs(e.parts) do if MLL.HasText(p) then return true end end
		return false
	end
	local t = MLL.db.texts[e.k]
	if t and ((t.pages and next(t.pages)) or t.flavor) then return true end
	return (MLL.TEXT and MLL.TEXT[e.k] or MLL.FLAVOR and MLL.FLAVOR[e.k]) and true or false
end

-- What a blank piece says. An item that only starts a quest can't be "read" again once the quest is done.
function MLL.NoTextLine(e)
	if e.q or e.aq then
		return "(No text for this piece yet. It only starts a quest: the quest's words are kept when you use it.)"
	end
	return "(No text kept for this piece yet: read it in game to keep it.)"
end

-- The pages of a piece in order (for the book reader, which always turns page by page);
-- the flavour line goes at the top of page 1.
function MLL.ReadablePages(e)
	-- a book bound from several pieces (the Green Hills chapters): each part's pages in turn, its name on top
	if e.parts then
		local out = {}
		for _, part in ipairs(e.parts) do
			local pp = MLL.ReadablePages(part)
			pp[1] = "|cff7a4a00" .. part.n:gsub("^.-%s%-%s", "") .. "|r\n\n" .. pp[1]
			for _, p in ipairs(pp) do out[#out + 1] = p end
		end
		return out
	end
	local t = MLL.db.texts[e.k]
	local src = (t and t.pages and next(t.pages)) and t.pages or (MLL.TEXT and MLL.TEXT[e.k])
	local flavor = (t and t.flavor) or (MLL.FLAVOR and MLL.FLAVOR[e.k])
	local out = {}
	if src then
		local n = 0
		for k in pairs(src) do if type(k) == "number" and k > n then n = k end end
		for p = 1, n do out[#out + 1] = src[p] and PlainText(src[p]) or "|cff999999(This page was not kept.)|r" end
	end
	if flavor then
		local fl = "|cff7a4a00\"" .. flavor:gsub("^\"", ""):gsub("\"$", "") .. "\"|r"
		out[1] = out[1] and (fl .. "\n\n" .. out[1]) or fl
	end
	if #out == 0 then out[1] = MLL.NoTextLine(e) end
	return out
end

-- The whole readable text of a piece as one string (for the shelf reader): its flavour line,
-- then every page in order, from the player's own copy or the bundled text.
-- Scrolls and letters (the scroll wall and letter box readers) run as one sheet, without page dividers.
local function IsRolled(e)
	local s = MLL.Shape and MLL.Shape(e)
	return s == "scroll" or s == "letter" or s == "map"
end

function MLL.ReadableText(e)
	if e.parts then return table.concat(MLL.ReadablePages(e), "\n\n~   ~   ~\n\n") end
	local t = MLL.db.texts[e.k]
	local pages = (t and t.pages and next(t.pages)) and t.pages or (MLL.TEXT and MLL.TEXT[e.k])
	local flavor = (t and t.flavor) or (MLL.FLAVOR and MLL.FLAVOR[e.k])
	local parts = {}
	if flavor then parts[#parts + 1] = "|cff7a4a00\"" .. flavor:gsub("^\"", ""):gsub("\"$", "") .. "\"|r" end
	if pages then
		local n = 0
		for k in pairs(pages) do if type(k) == "number" and k > n then n = k end end
		for p = 1, n do
			if pages[p] then parts[#parts + 1] = PlainText(pages[p]) end
		end
	end
	if #parts == 0 then return MLL.NoTextLine(e) end
	-- A scroll or letter is one sheet: its pages run on without dividers.
	return table.concat(parts, IsRolled(e) and "\n\n" or "\n\n~   ~   ~\n\n")
end

-------------------------------------------------------------------------------
-- Read in the library (Jon, 18 Dec)
-------------------------------------------------------------------------------

-- A piece counts as read once you open it in the bookshelf reader or the library window.
-- Kept per character, and counted like finds: "Show only books on this character" applies here too.
-- The mark is the game's gold check mark tinted red ([unverified] that the art is in Forever).
MLL.READ_CHECK = "|TInterface\\Buttons\\UI-CheckBox-Check:%d:%d:0:0:32:32:0:32:0:32:255:30:30|t"

function MLL.ReadTime(key)
	local r = MLL.db.read and MLL.db.read[key]
	if not r then return nil end
	if MLL.db.settings.perCharacter then return r[MLL.CharKey()] end
	local first
	for _, t in pairs(r) do if not first or t < first then first = t end end
	return first
end

function MLL.IsRead(key) return MLL.ReadTime(key) ~= nil end

-- Record that a found piece was opened. Returns true the first time.
function MLL.MarkRead(e)
	if e and e.parts then
		local any = false
		for _, p in ipairs(e.parts) do if MLL.MarkRead(p) then any = true end end
		return any
	end
	if not (e and MLL.RealFound(e.k)) then return false end
	if not MLL.HasText(e) then return false end -- a blank page is not reading it
	local was = MLL.IsRead(e.k)
	MLL.db.read[e.k] = MLL.db.read[e.k] or {}
	local me = MLL.CharKey()
	if not MLL.db.read[e.k][me] then MLL.db.read[e.k][me] = time() end
	if not was and MLL.RefreshReadMarks then MLL.RefreshReadMarks() end
	return not was
end

-- The line shown in an opened entry (always on).
function MLL.ReadLine(key)
	local t = MLL.ReadTime(key)
	if not t then return nil end
	return MLL.READ_CHECK:format(12, 12) .. " |cffb01818Read|r  |cff8a7a5a(first read " .. date("%d %b %Y", t) .. ")|r"
end

-------------------------------------------------------------------------------
-- Building the list
-------------------------------------------------------------------------------

local function Matches(e)
	if search == "" then return true end
	if MLL.Norm(e.n):find(search, 1, true) then return true end
	local t = MLL.db.texts[e.k]
	if (not t or not next(t.pages)) and MLL.IsFound(e.k) and MLL.TEXT and MLL.TEXT[e.k] then t = { pages = MLL.TEXT[e.k] } end
	if t then
		for _, p in pairs(t.pages) do
			if p:lower():find(search, 1, true) then return true end
		end
	end
	return false
end

local function SortEntries(list)
	table.sort(list, function(a, b)
		local fa, fb = MLL.IsFound(a.k), MLL.IsFound(b.k)
		if fa ~= fb then return fa end
		return a.n < b.n
	end)
end

local function PlaceGroup(e)
	local p = MLL.Places(e)[1]
	if not p then
		if e.c == "fortune" then return "Darkmoon Faire", "Darkmoon Faire" end
		if e.c == "mail" then return "Mailbox", "Mailbox" end
		if e.c == "quest" or e.k:find("^item:") then return "Carried items", "Carried items" end
		return "Unknown", "Location unknown"
	end
	local cont = MLL.ContinentOf(p[1])
	return MLL.MapName(cont), MLL.MapName(p[1])
end

-- When a piece was found (the latest find on any character, or this one's when finds are per character).
local function FoundTime(key)
	local f = MLL.db.found[key]
	if not f then return 0 end
	if MLL.db.settings.perCharacter then return f[MLL.CharKey()] or 0 end
	local best = 0
	for _, t in pairs(f) do if type(t) == "number" and t > best then best = t end end
	return best
end

local newest = false

local function Build()
	wipe(lines)
	if newest then
		-- Found pieces only, most recent first, in one list.
		local list = {}
		for _, e in ipairs(MLL.entries) do
			if MLL.IsFound(e.k) and Matches(e) then list[#list + 1] = e end
		end
		table.sort(list, function(a, b)
			local ta, tb = FoundTime(a.k), FoundTime(b.k)
			if ta ~= tb then return ta > tb end
			return a.n < b.n
		end)
		local f, t = MLL.Count(MLL.entries)
		lines[1] = { kind = "header", id = "newest", title = "Newest finds", level = 0, found = f, total = t }
		if collapsed.newest then return end
		for _, e in ipairs(list) do lines[#lines + 1] = { kind = "entry", entry = e, level = 1 } end
		return
	end
	local groups, gorder = {}, {}
	local function G(id, title, level, parent)
		local g = groups[id]
		if not g then
			g = { id = id, title = title, level = level, entries = {}, kids = {}, kidOrder = {} }
			groups[id] = g
			if parent then
				parent.kids[id] = g; parent.kidOrder[#parent.kidOrder + 1] = g
			else
				gorder[#gorder + 1] = g
			end
		end
		return g
	end

	for _, e in ipairs(MLL.entries) do
		if Matches(e) and not MLL.Doubtful(e) then
			if groupBy == "category" then
				local c = MLL.CAT[e.c] or MLL.CAT.other
				local g = G("c:" .. c.key, c.name, 0)
				g.order = c.order
				table.insert(g.entries, e)
			else
				local cont, zone = PlaceGroup(e)
				local g = G("p:" .. cont, cont, 0)
				local z = G("p:" .. cont .. ":" .. zone, zone, 1, g)
				table.insert(z.entries, e)
				table.insert(g.entries, e)
			end
		end
	end

	if groupBy == "category" then
		table.sort(gorder, function(a, b) return (a.order or 99) < (b.order or 99) end)
	else
		table.sort(gorder, function(a, b)
			if (a.title == "Unknown") ~= (b.title == "Unknown") then return b.title == "Unknown" end
			return a.title < b.title
		end)
	end

	local function Emit(g)
		local f, t = MLL.Count(g.entries)
		lines[#lines + 1] = { kind = "header", id = g.id, title = g.title, level = g.level, found = f, total = t }
		if collapsed[g.id] then return end
		if #g.kidOrder > 0 then
			table.sort(g.kidOrder, function(a, b) return a.title < b.title end)
			for _, k in ipairs(g.kidOrder) do Emit(k) end
		else
			SortEntries(g.entries)
			-- With missing pieces hidden, only found ones are listed; the header still counts them all.
			local hide = MLL.HideNames()
			for _, e in ipairs(g.entries) do
				if not hide or MLL.IsFound(e.k) then
					lines[#lines + 1] = { kind = "entry", entry = e, level = g.level + 1 }
				end
			end
		end
	end
	for _, g in ipairs(gorder) do
		-- Places start folded so the hierarchy reads continent > zone > piece.
		if groupBy == "place" and collapsed[g.id] == nil then collapsed[g.id] = true end
		Emit(g)
	end
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

-- Dress the reader in a page material ("Parchment" or nil = the plain parchment colour).
local DEFAULT_TEXT, DEFAULT_TITLE = { 0.18, 0.1, 0.02 }, { 0.25, 0.12, 0 }
local function SetMaterial(r, material)
	if not MLL.db.settings.useMaterials then material = nil end
	if material == "ParchmentLarge" then material = "Parchment" end
	local textColor, titleColor = DEFAULT_TEXT, DEFAULT_TITLE
	if material and material ~= "Parchment" then
		for part, tx in pairs(r.mat) do
			tx:SetTexture("Interface\\ItemTextFrame\\ItemText-" .. material .. "-" .. part)
			tx:Show()
		end
		r.paper:SetColorTexture(0, 0, 0, 0.9)
		if GetMaterialTextColors then
			local ok, tc, hc = pcall(GetMaterialTextColors, material)
			if ok and type(tc) == "table" then textColor = tc; titleColor = type(hc) == "table" and hc or tc end
		end
	else
		for _, tx in pairs(r.mat) do tx:Hide() end
		-- Parchment: the same atlas the game's book window uses (ItemTextFramePageBg, "QuestBG-Parchment").
		local atlas = MLL.db.settings.useMaterials and ((QuestTextContrast and QuestTextContrast.GetDefaultBackgroundAtlas
			and QuestTextContrast.GetDefaultBackgroundAtlas()) or "QuestBG-Parchment")
		if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
			r.paper:SetAtlas(atlas)
		else
			r.paper:SetColorTexture(0.92, 0.85, 0.70, 0.97)
		end
	end
	r.text:SetTextColor(textColor[1], textColor[2], textColor[3])
	r.title:SetTextColor(titleColor[1], titleColor[2], titleColor[3])
	r.meta:SetTextColor(textColor[1], textColor[2], textColor[3], 0.85)
	r.pageText:SetTextColor(textColor[1], textColor[2], textColor[3])
end

-- The item's own icon (from the game's item table, works before the item is ever seen), else nil.
local function EntryIcon(e)
	local id = e.i or (MLL.ITEMID and MLL.ITEMID[e.k])
	if not id then return nil end
	if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
	return GetItemIcon and GetItemIcon(id)
end
MLL.EntryIcon = EntryIcon

local function ShowSelected()
	local r = frame.reader
	-- A missing piece whose name is now hidden (a spoiler setting changed) is not shown.
	if selected and MLL.HideNames() and not MLL.IsFound(selected.k) then selected = nil end
	local e = selected
	if not e then
		SetMaterial(r, nil)
		r.title:SetText("My Little Library")
		local f, t = MLL.Count(MLL.entries)
		r.meta:SetText(string.format("%d of %d lore pieces found", f, t))
		r.text:SetText("Open any book, plaque, stone, note or fortune in the world and it goes on these shelves.\n\n"
			.. "Pick a piece on the left to read it again, or to see where a missing one is.\n\n"
			.. "On the world map, bubbles count what you have found in each continent, zone and city; "
			.. "zoom in for exact spots. /mll detail 1, 2 or 3 sets how much the map gives away.")
		r.prev:Hide(); r.next:Hide(); r.pageText:SetText(""); r.way:Hide(); r.bigIcon:Hide()
		r.scroll:SetVerticalScroll(0)
		return
	end
	local c = MLL.CAT[e.c] or MLL.CAT.other
	local t = MLL.db.texts[e.k]
	local found = MLL.IsFound(e.k)
	-- Found but never read with the addon on (found before it, or handed in): use the bundled text.
	local bundled = found and MLL.TEXT and MLL.TEXT[e.k]
	if bundled and (not t or not next(t.pages)) then
		t = { pages = bundled, numPages = #bundled, flavor = t and t.flavor, gotAt = t and t.gotAt, bundled = true }
	end
	local fl0 = found and MLL.FLAVOR and MLL.FLAVOR[e.k]
	if fl0 and not (t and t.flavor) then
		if t then
			local copy = {}
			for k, v in pairs(t) do copy[k] = v end
			t = copy
		else
			t = { pages = {} }
		end
		t.flavor = fl0
	end
	r.title:SetText(MLL.WantedTitle(e, 18))
	r.bigIcon:SetTexture(EntryIcon(e) or c.icon)
	r.bigIcon:SetDesaturated(not found)
	r.bigIcon:ClearAllPoints()
	-- A clear gap after the title, centred on the title's first line.
	local tw = math.min(r.title:GetStringWidth(), r.title:GetWidth() - 44)
	local lineH = (select(2, r.title:GetFont()) or 16)
	r.bigIcon:SetPoint("CENTER", r.title, "TOPLEFT", tw + 18 + 14, -lineH / 2 - 1)
	r.bigIcon:Show()
	SetMaterial(r, found and ((t and t.material) or (MLL.MATERIAL and MLL.MATERIAL[e.k])) or nil)
	local hidePlace = not found and MLL.HidePlaces()
	local meta = "|T" .. c.icon .. ":14|t " .. c.name .. (hidePlace and "" or ("   |cff999999" .. MLL.PlaceText(e) .. "|r"))
	local readLine = found and MLL.ReadLine(e.k)
	if readLine then meta = meta .. "\n" .. readLine end
	local killed = e.c == "wanted" and MLL.WantedKilledLine(e)
	if killed then meta = meta .. "\n" .. killed end
	if t and t.bundled then
		local from = (MLL.TEXT_CLASSIC and MLL.TEXT_CLASSIC[e.k]) and "the classic game database"
			or e.c == "mail" and "the game's own list of letters" or "Wowhead's WoW Forever pages"
		meta = meta .. "\n|cff999999Text from " .. from .. "; read it in game to keep your own copy.|r"
	end
	r.way:SetShown(not hidePlace)
	local findText = ""
	local fl = MLL.FindLines(e.k)
	if #fl > 0 then findText = "|cff6b5a3a" .. table.concat(fl, "\n") .. "|r\n\n" end
	if found and not t then
		r.meta:SetText(meta)
		r.text:SetText(findText .. "|cff999999" .. MLL.NoTextLine(e) .. "|r")
		r.pageText:SetText(""); r.prev:Hide(); r.next:Hide()
	elseif found then
		r.meta:SetText(meta)
		local n = 0
		for k in pairs(t.pages) do if k > n then n = k end end
		n = math.max(n, t.numPages or 0, 1)
		if page > n then page = n end
		local paged = MLL.db.settings.paginate
		if not paged then page = 1 end
		local body = t.pages[page]
		if not paged and n > 1 then
			-- One scrolling text: every page in order, a rule between them.
			local parts = {}
			for p = 1, n do
				parts[#parts + 1] = t.pages[p] and PlainText(t.pages[p])
					or "|cff999999(This page was not kept: open the book again and turn to it.)|r"
			end
			body = table.concat(parts, "\n\n|cff9a8a6a~   ~   ~|r\n\n")
		end
		local shown
		if body and not paged and n > 1 then
			shown = body
		elseif body then
			shown = PlainText(body)
		elseif t.flavor and not next(t.pages) then
			shown = nil
		elseif t.readable then
			shown = "|cff999999(Not read yet: open the item to keep its pages.)|r"
		else
			shown = "|cff999999(This page was not kept: open the book again and turn to it.)|r"
		end
		if t.flavor and page == 1 then
			local fl = "|cff7a4a00" .. t.flavor .. "|r"
			shown = shown and (fl .. "\n\n" .. shown) or fl
		end
		if page == 1 then shown = findText .. (shown or "") end
		r.text:SetText(shown or "")
		if n > 1 and not paged then
			r.pageText:SetText(string.format("%d pages", n)); r.prev:Hide(); r.next:Hide()
		elseif n > 1 then
			r.pageText:SetText(string.format("Page %d / %d", page, n))
			r.prev:Show(); r.next:Show()
			r.prev:SetEnabled(page > 1); r.next:SetEnabled(page < n)
		else
			r.pageText:SetText(""); r.prev:Hide(); r.next:Hide()
		end
	else
		r.meta:SetText(meta)
		local hint = "|cffff8040Not found yet.|r\n\n"
		if e.h and not hidePlace then hint = hint .. e.h .. "\n\n" end
		if e.i then
			hint = hint .. (e.r and "A readable item" or e.c == "quest" and "A quest item with lore on its tooltip" or "An item with lore on its tooltip")
				.. string.format(" (item %d). The game files do not say where it comes from; it is added when it reaches your bags.\n\n", e.i)
		end
		local p = hidePlace and {} or MLL.Places(e)
		if hidePlace then
			hint = hint .. "|cff999999Its location is hidden until you find it (see the settings).|r\n"
		elseif #p > 0 then
			hint = hint .. "Known places:\n"
			for _, pl in ipairs(p) do
				if pl[2] then
					hint = hint .. string.format("  %s  %.1f, %.1f\n", MLL.MapName(pl[1]), pl[2] * 100, pl[3] * 100)
				else
					hint = hint .. "  " .. MLL.MapName(pl[1]) .. " (exact spot unknown)\n"
				end
			end
		end
		r.text:SetText(hint)
		r.pageText:SetText(""); r.prev:Hide(); r.next:Hide()
	end
	r.scroll:SetVerticalScroll(0)
end

local function DrawList()
	local maxOff = math.max(0, #lines - NUM_ROWS)
	if offset > maxOff then offset = maxOff end
	if offset < 0 then offset = 0 end
	frame.slider:SetMinMaxValues(0, maxOff)
	frame.slider:SetValue(offset)
	if maxOff == 0 then frame.slider:Hide() else frame.slider:Show() end
	local hideNames = MLL.HideNames()
	for i = 1, NUM_ROWS do
		local row, line = rows[i], lines[offset + i]
		row.line = line
		if not line then
			row:Hide()
		else
			row:Show()
			local indent = 6 + (line.level or 0) * 12
			row.icon:ClearAllPoints()
			row.icon:SetPoint("LEFT", indent, 0)
			if line.kind == "header" then
				row.icon:SetTexture(collapsed[line.id] and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
				row.icon:SetDesaturated(false)
				row.text:SetText(line.title)
				row.text:SetTextColor(1, 0.82, 0)
				local help = line.id and MLL.CAT_HELP and MLL.CAT_HELP[line.id:match("^c:(.+)$") or ""]
				row.help.tip, row.help.title = help, line.title
				if help then
					row.help:ClearAllPoints()
					row.help:SetPoint("LEFT", row.text, "LEFT", row.text:GetStringWidth() + 4, 0)
				end
				row.help:SetShown(help ~= nil)
				row.right:SetText(line.found .. " / " .. line.total)
				if line.found == line.total then row.right:SetTextColor(0.4, 1, 0.4) else row.right:SetTextColor(0.8, 0.8, 0.8) end
				row.sel:Hide()
			else
				row.help:Hide()
				local e = line.entry
				local c = MLL.CAT[e.c] or MLL.CAT.other
				local found = MLL.IsFound(e.k)
				row.icon:SetTexture(EntryIcon(e) or c.icon)
				row.icon:SetDesaturated(not found)
				row.text:SetText((found or not hideNames) and MLL.WantedTitle(e, 13) or "? ? ?")
				if found then row.text:SetTextColor(1, 1, 1) else row.text:SetTextColor(0.55, 0.55, 0.55) end
				local mark = (found and MLL.db.settings.readMarks and MLL.IsRead(e.k)) and (MLL.READ_CHECK:format(12, 12) .. " ") or ""
				row.right:SetText(found and (mark .. "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t") or "")
				row.sel:SetShown(selected == e)
			end
		end
	end
	local f, t = MLL.Count(MLL.entries)
	frame.status:SetText(string.format("%d / %d found", f, t))
end

-- Redraw the read marks after a piece is read for the first time: this list and the bookshelf.
function MLL.RefreshReadMarks()
	if frame and frame:IsShown() then DrawList() end
	if MLL.RefreshShelfReadMarks then MLL.RefreshShelfReadMarks() end
end

function MLL.RefreshWindow()
	if not frame or not frame:IsShown() then return end
	Build()
	DrawList()
	ShowSelected()
end

-------------------------------------------------------------------------------
-- The frame
-------------------------------------------------------------------------------

local function MakeButton(parent, text, w)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w or 80, 22)
	b:SetText(text)
	return b
end

local function Create()
	frame = CreateFrame("Frame", "MyLittleLibraryFrame", UIParent, "BasicFrameTemplateWithInset")
	frame:SetScale(MLL.db.settings.scale or 1)
	frame:SetSize(W, H)
	-- Drawn above other windows: DIALOG strata, toplevel (raised when clicked), raised again on every open.
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	local cog = MLL.AddCog and MLL.AddCog(frame)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		MLL.db.settings.window.pos = { p, rp, x, y }
	end)
	local pos = MLL.db.settings.window.pos
	if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else frame:SetPoint("CENTER") end
	tinsert(UISpecialFrames, "MyLittleLibraryFrame")

	frame.myTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	frame.myTitle:SetPoint("TOP", 0, -6)
	frame.myTitle:SetText("My Little Library")

	-- The bookshelf: a full button with the book picture, above the search box.
	local shelf = MakeButton(frame, "Bookshelf", 130)
	shelf:SetHeight(24)
	shelf:SetPoint("TOPLEFT", 14, -30)
	local book = shelf:CreateTexture(nil, "OVERLAY")
	book:SetSize(18, 18)
	book:SetPoint("LEFT", 8, 0)
	book:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
	book:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if shelf:GetFontString() then shelf:GetFontString():ClearAllPoints(); shelf:GetFontString():SetPoint("CENTER", 10, 0) end
	shelf:SetScript("OnClick", function() if MLL.ToggleShelf then MLL.ToggleShelf() end end)
	shelf:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Bookshelf", 1, 1, 1)
		GameTooltip:AddLine("Your finds as books, scrolls, trinkets and letters.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	shelf:SetScript("OnLeave", GameTooltip_Hide)

	-- Search
	local sb = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
	sb:SetSize(LIST_W - 178, 20)
	sb:SetPoint("TOPLEFT", 18, -60)
	sb:SetAutoFocus(false)
	sb:SetScript("OnTextChanged", function(self)
		search = MLL.Norm(self:GetText())
		offset = 0
		MLL.RefreshWindow()
	end)
	sb:SetScript("OnEscapePressed", sb.ClearFocus)
	local ph = sb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	ph:SetPoint("LEFT", 4, 0)
	ph:SetText("Search titles and text")
	sb:HookScript("OnEditFocusGained", function() ph:Hide() end)
	sb:HookScript("OnEditFocusLost", function(self) ph:SetShown(self:GetText() == "") end)

	local gb = MakeButton(frame, "By place", 90)
	gb:SetPoint("LEFT", sb, "RIGHT", 6, 0)
	-- Two little turning arrows: this button cycles between views.
	local cyc = gb:CreateTexture(nil, "OVERLAY")
	cyc:SetSize(12, 12)
	cyc:SetPoint("LEFT", 6, 0)
	cyc:SetTexture("Interface\\Buttons\\UI-RefreshButton")
	if gb:GetFontString() then gb:GetFontString():ClearAllPoints(); gb:GetFontString():SetPoint("CENTER", 7, 0) end
	gb:SetScript("OnClick", function(self)
		groupBy = (groupBy == "category") and "place" or "category"
		self:SetText(groupBy == "category" and "By place" or "By type")
		offset = 0
		MLL.RefreshWindow()
	end)
	-- Newest: found pieces only, most recently found first. Click again to go back.
	local nb = MakeButton(frame, "Newest", 64)
	nb:SetPoint("LEFT", gb, "RIGHT", 4, 0)
	nb:SetScript("OnClick", function(self)
		newest = not newest
		self:SetText(newest and "All" or "Newest")
		offset = 0
		MLL.RefreshWindow()
	end)

	-- List
	local list = CreateFrame("Frame", nil, frame)
	list:SetPoint("TOPLEFT", 10, -86)
	list:SetSize(LIST_W, NUM_ROWS * ROW_H)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		offset = offset - delta * 3
		DrawList()
	end)
	for i = 1, NUM_ROWS do
		local row = CreateFrame("Button", nil, list)
		row:SetSize(LIST_W - 16, ROW_H)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(14, 14)
		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
		row.text:SetPoint("RIGHT", -52, 0)
		row.text:SetJustifyH("LEFT")
		row.text:SetWordWrap(false)
		-- A "?" on category headings: what the category holds.
		row.help = CreateFrame("Button", nil, row)
		row.help:SetSize(14, 14)
		row.help:SetNormalTexture("Interface\\Common\\help-i")
		row.help:SetHighlightTexture("Interface\\Common\\help-i", "ADD")
		row.help:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.title or "", 1, 0.82, 0)
			GameTooltip:AddLine(self.tip or "", 1, 1, 1, true)
			GameTooltip:Show()
		end)
		row.help:SetScript("OnLeave", GameTooltip_Hide)
		row.help:Hide()
		row.right = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		row.right:SetPoint("RIGHT", -4, 0)
		row.sel = row:CreateTexture(nil, "BACKGROUND")
		row.sel:SetAllPoints()
		row.sel:SetColorTexture(1, 0.82, 0, 0.18)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row:SetScript("OnClick", function(self)
			local line = self.line
			if not line then return end
			if line.kind == "header" then
				collapsed[line.id] = not collapsed[line.id]
				MLL.RefreshWindow()
			else
				if IsShiftKeyDown() and (MLL.IsFound(line.entry.k) or not MLL.HidePlaces()) then MLL.SetWaypoint(line.entry) end
				selected = line.entry
				page = 1
				MLL.MarkRead(selected)
				DrawList()
				ShowSelected()
			end
		end)
		rows[i] = row
	end

	local slider = CreateFrame("Slider", nil, frame)
	slider:SetPoint("TOPLEFT", list, "TOPRIGHT", -12, 0)
	slider:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", -12, 0)
	slider:SetWidth(12)
	slider:SetOrientation("VERTICAL")
	slider:SetValueStep(1)
	slider:SetObeyStepOnDrag(true)
	local thumb = slider:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(1, 0.82, 0, 0.6)
	thumb:SetSize(8, 30)
	slider:SetThumbTexture(thumb)
	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(0, 0, 0, 0.3)
	slider:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v + 0.5)
		if v ~= offset then offset = v; DrawList() end
	end)
	frame.slider = slider

	frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.status:SetPoint("BOTTOMLEFT", 16, 12)

	-- Reader
	local r = CreateFrame("Frame", nil, frame)
	r:SetPoint("TOPLEFT", LIST_W + 20, -30)
	r:SetPoint("BOTTOMRIGHT", -12, 10)
	frame.reader = r
	local paper = r:CreateTexture(nil, "BACKGROUND")
	paper:SetAllPoints()
	paper:SetColorTexture(0.92, 0.85, 0.70, 0.97) -- parchment
	r.paper = paper
	-- The game's page materials (ItemTextFrame): four pieces of Interface\ItemTextFrame\ItemText-<Material>-*,
	-- 256+64 wide and 256+128 high, stretched here to fill the reader. [source] ItemTextFrame.lua/.xml, forever.
	r.mat = {}
	for _, part in ipairs({ "TopLeft", "TopRight", "BotLeft", "BotRight" }) do
		local tx = r:CreateTexture(nil, "BACKGROUND", nil, 1)
		tx:Hide()
		r.mat[part] = tx
	end
	local function LayoutMaterial()
		local w, h = r:GetWidth(), r:GetHeight()
		if not w or w <= 0 then return end
		local lw, th = w * 256 / 320, h * 256 / 384
		r.mat.TopLeft:ClearAllPoints();  r.mat.TopLeft:SetPoint("TOPLEFT");  r.mat.TopLeft:SetSize(lw, th)
		r.mat.TopRight:ClearAllPoints(); r.mat.TopRight:SetPoint("TOPLEFT", r.mat.TopLeft, "TOPRIGHT"); r.mat.TopRight:SetSize(w - lw, th)
		r.mat.BotLeft:ClearAllPoints();  r.mat.BotLeft:SetPoint("TOPLEFT", r.mat.TopLeft, "BOTTOMLEFT"); r.mat.BotLeft:SetSize(lw, h - th)
		r.mat.BotRight:ClearAllPoints(); r.mat.BotRight:SetPoint("TOPLEFT", r.mat.TopLeft, "BOTTOMRIGHT"); r.mat.BotRight:SetSize(w - lw, h - th)
	end
	r:SetScript("OnSizeChanged", LayoutMaterial)
	LayoutMaterial()

	r.title = r:CreateFontString(nil, "OVERLAY", "QuestTitleFont")
	r.title:SetPoint("TOPLEFT", 18, -18)
	r.title:SetPoint("TOPRIGHT", -18, -18)
	r.title:SetJustifyH("LEFT")
	r.title:SetTextColor(0.25, 0.12, 0)
	-- A larger copy of the entry's list icon, just right of its name.
	r.bigIcon = r:CreateTexture(nil, "ARTWORK")
	r.bigIcon:SetSize(28, 28)
	r.bigIcon:Hide()

	r.meta = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	r.meta:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
	r.meta:SetPoint("RIGHT", -16, 0)
	r.meta:SetJustifyH("LEFT")
	r.meta:SetTextColor(0.3, 0.2, 0.1)

	local scroll = CreateFrame("ScrollFrame", nil, r, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 16, -76)
	scroll:SetPoint("BOTTOMRIGHT", -32, 40)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(W - LIST_W - 90, 10)
	scroll:SetScrollChild(child)
	r.text = child:CreateFontString(nil, "OVERLAY", "QuestFont")
	r.text:SetPoint("TOPLEFT")
	r.text:SetWidth(W - LIST_W - 90)
	r.text:SetJustifyH("LEFT")
	r.text:SetJustifyV("TOP")
	r.text:SetTextColor(0.18, 0.1, 0.02)
	hooksecurefunc(r.text, "SetText", function(self)
		child:SetHeight(math.max(10, self:GetStringHeight() + 20))
	end)
	r.scroll = scroll
	-- The text starts below the heading lines: further down when there are more of them (a done
	-- wanted poster adds a "Killed on" line), so they never run into the text (Jon, 19 Dec).
	hooksecurefunc(r.meta, "SetText", function(self)
		local y = 18 + (r.title:GetStringHeight() or 20) + 4 + (self:GetStringHeight() or 0) + 10
		scroll:ClearAllPoints()
		scroll:SetPoint("TOPLEFT", 16, -math.max(76, math.ceil(y)))
		scroll:SetPoint("BOTTOMRIGHT", -32, 40)
	end)

	r.prev = MakeButton(r, "< Prev", 70)
	r.prev:SetPoint("BOTTOMLEFT", 16, 10)
	r.prev:SetScript("OnClick", function() page = page - 1; ShowSelected() end)
	r.next = MakeButton(r, "Next >", 70)
	r.next:SetPoint("LEFT", r.prev, "RIGHT", 6, 0)
	r.next:SetScript("OnClick", function() page = page + 1; ShowSelected() end)
	r.pageText = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	r.pageText:SetPoint("LEFT", r.next, "RIGHT", 10, 0)
	r.pageText:SetTextColor(0.3, 0.2, 0.1)

	r.way = MakeButton(r, "Waypoint", 90)
	r.way:SetPoint("BOTTOMRIGHT", -16, 10)
	r.way:SetScript("OnClick", function() if selected then MLL.SetWaypoint(selected) end end)


	frame:SetScript("OnShow", function(self) self:Raise(); MLL.RefreshWindow() end)
	frame:Hide()
end

function MLL.ToggleWindow()
	if not frame then Create() end
	frame:SetShown(not frame:IsShown())
end

function MLL.ShowEntry(e)
	if not frame then Create() end
	if frame:IsShown() then frame:Raise() end
	selected = e
	page = 1
	MLL.MarkRead(e)
	frame:Show()
	MLL.RefreshWindow()
end

MLL.OnChange(function() MLL.RefreshWindow() end)
