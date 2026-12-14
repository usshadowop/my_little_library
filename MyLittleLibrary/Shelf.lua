--[[
	Shelf.lua: the bookshelf view. A wooden case with one spine for every piece you have found;
	a new shelf appears each time the last one fills. Hover a spine for its title, click to open
	it in the library. All drawing is plain colour and gradients (no art files).
	Opened by the book button next to the library window's cog, or /mll shelf.
	[sim] Not yet seen in game.
]]

local _, MLL = ...

local W, PAD, SHELF_H, BOARD_H = 560, 18, 112, 12
local MAX_ROWS_SHOWN = 5
local win, inner, scroll, child
local spines, boards, cubbies = {}, {}, {}
local mode = "books"   -- "books" (the bookshelf), "scrolls" (the scroll wall) or "trinkets" (the trinket shelf) or "letters" (the letter box)

-- A steady pseudo-random number per piece, so its spine keeps its size between openings.
local function Hash(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
	return h
end

local MATERIAL_COLOR = {
	Stone = { 0.40, 0.40, 0.42 }, Marble = { 0.62, 0.60, 0.56 }, Silver = { 0.50, 0.52, 0.58 },
	Bronze = { 0.62, 0.42, 0.20 }, Valentine = { 0.80, 0.35, 0.45 },
}

local function SpineColor(e)
	local t = MLL.db.texts[e.k]
	local m = (t and t.material) or (MLL.MATERIAL and MLL.MATERIAL[e.k])
	if m and MATERIAL_COLOR[m] then return MATERIAL_COLOR[m] end
	local c = (MLL.CAT[e.c] or MLL.CAT.other).color
	-- Leather tones: the category colour, darkened and varied a little per book.
	local v = (Hash(e.k) % 30) / 100
	return { c[1] * (0.35 + v), c[2] * (0.27 + v), c[3] * (0.24 + v) }
end

local function Wood(tex, dark)
	local a, b = dark and 0.22 or 0.42, dark and 0.12 or 0.26
	tex:SetColorTexture(1, 1, 1, 1)
	if tex.SetGradient and CreateColor then
		tex:SetGradient("VERTICAL", CreateColor(a * 0.8, b * 0.7, 0.05, 1), CreateColor(a, b, 0.08, 1))
	else
		tex:SetColorTexture(a, b, 0.07, 1)
	end
end

-- How much text a piece has (its kept pages, or the bundled text), for the width of its book.
local function TextLength(e)
	local n = 0
	local t = MLL.db.texts[e.k]
	if t and t.pages then for _, p in pairs(t.pages) do n = n + #p end end
	if n == 0 and MLL.TEXT and MLL.TEXT[e.k] then for _, p in ipairs(MLL.TEXT[e.k]) do n = n + #p end end
	return n
end

-- Book, scroll (notes, letters, fortunes), stone tablet (plaques, stones, carved markers) or trinket
-- (an odd object such as an apple, a pendant or a relic). Items take their shape from their icon
-- (MLL.SHAPE, made by tools/gen_text.py); world objects go by category and name.
local function Shape(e)
	local t = MLL.db.texts[e.k]
	local m = (t and t.material) or (MLL.MATERIAL and MLL.MATERIAL[e.k])
	if e.c == "stone" or m == "Stone" or m == "Marble" then return "tablet" end
	local low = e.n:lower()
	local function IsLetter()
		for _, w in ipairs({ "letter", "missive", "dispatch", "orders", "note to", "message", "correspondence", "envelope" }) do
			if low:find(w, 1, true) then return true end
		end
	end
	local known = MLL.SHAPE and MLL.SHAPE[e.k]
	if known == "scroll" and IsLetter() then return "letter" end
	if known then return known end
	if IsLetter() then return "letter" end
	-- Pieces the bundled data does not know (kept in game): odd objects by name.
	for _, w in ipairs({ "bag", "pendant", "relic", "insignia", "amulet", "ring", "locket", "idol", "apple", "skull",
		"crate", "box", "coin", "gem", "orb", "key", "medallion", "badge", "trinket", "charm", "figurine", "egg" }) do
		if low:find("%f[%a]" .. w .. "%f[%A]") then return "trinket" end
	end
	if e.c == "note" or e.c == "fortune" then return "scroll" end
	local n = e.n:lower()
	if n:find("scroll") or n:find("letter") or n:find("note") or n:find("orders") or n:find("missive") then return "scroll" end
	return "book"
end

-- Flat (unturned) text for labels on scrolls and trinket bases.
local function PlainLabel(fs, size, r, g, b, lines)
	if fs.SetRotation then pcall(fs.SetRotation, fs, 0) end
	fs:SetFont(STANDARD_TEXT_FONT, size, "")
	fs:SetTextColor(r, g, b)
	if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0) end
	if fs.SetMaxLines then fs:SetMaxLines(lines) end
	fs:SetWordWrap(lines > 1)
	fs:SetJustifyH("CENTER"); fs:SetJustifyV("MIDDLE")
	fs:ClearAllPoints()
end

-- Spine titles: we break the title into lines ourselves (measured on a hidden flat string), then
-- give each line its own single-line string, turned to run up the spine and placed at an exact
-- distance from the spine's middle. Turned text that wraps by itself drifted sideways in game.
local measure
local function SplitTitle(title, size, long)
	measure:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
	local lines, cur = {}, nil
	for word in title:gmatch("%S+") do
		local try = cur and (cur .. " " .. word) or word
		measure:SetText(try)
		if cur and measure:GetStringWidth() > long then
			lines[#lines + 1] = cur; cur = word
		else
			cur = try
		end
	end
	if cur then lines[#lines + 1] = cur end
	local widest = 0
	for _, l in ipairs(lines) do measure:SetText(l); widest = math.max(widest, measure:GetStringWidth()) end
	return lines, widest
end

local function SpineTitle(s, title, w, ht)
	if not measure then measure = child:CreateFontString(nil, "BACKGROUND"); measure:Hide() end
	local long, deep = ht - 12, w - 4
	local lines, size
	for _, fsz in ipairs({ 9, 8, 7 }) do
		size = fsz
		local wid
		lines, wid = SplitTitle(title, fsz, long)
		if #lines * (fsz + 1.5) <= deep and wid <= long then break end
	end
	local maxLines = math.max(1, math.floor(deep / (size + 1.5)))
	while #lines > maxLines do -- too many: join the rest onto the last line (it ends in "...")
		lines[#lines - 1] = lines[#lines - 1] .. " " .. lines[#lines]; lines[#lines] = nil
	end
	s.lines = s.lines or {}
	local step = size + 1.5
	-- [game] Measured with /mll shelfdebug on 0.8.5 (14 Dec): each turned line drew 4-6 screen px
	-- (about 4 game units at Jon's UI scale of 1.25) right of where it was placed, the same for line 1,
	-- line 2 and single lines. So every line is placed 4 units to the left of its mark.
	local NUDGE = -4
	for i, l in ipairs(lines) do
		local fs = s.lines[i]
		if not fs then
			fs = s:CreateFontString(nil, "OVERLAY")
			fs:SetJustifyH("CENTER"); fs:SetJustifyV("MIDDLE")
			fs:SetWordWrap(false)
			s.lines[i] = fs
		end
		fs:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
		fs:SetTextColor(1, 0.96, 0.85)
		fs:SetSize(long, size + 2)
		fs:SetText(l)
		-- Line 1 is the leftmost (the text runs bottom to top); the block is centred on the spine.
		fs:ClearAllPoints(); fs:SetPoint("CENTER", s, "CENTER", NUDGE + (i - (#lines + 1) / 2) * step, 0)
		pcall(fs.SetRotation, fs, math.pi / 2)
		fs:Show()
	end
	for i = #lines + 1, #s.lines do s.lines[i]:Hide() end
	-- Debug view (/mll shelfdebug): a red line down the spine's middle, a cyan line where each
	-- text line is meant to be centred, and a yellow box round each line's text as the game reports it.
	s.dbg = s.dbg or {}
	local used = 0
	local function Mark(r, g, b, a)
		used = used + 1
		local t = s.dbg[used]
		if not t then t = s:CreateTexture(nil, "OVERLAY", nil, 7); s.dbg[used] = t end
		t:SetColorTexture(r, g, b, a); t:ClearAllPoints(); t:Show()
		return t
	end
	if MLL.shelfDebug then
		local m = Mark(1, 0, 0, 0.9); m:SetPoint("TOP", s, "TOP", 0, 0); m:SetPoint("BOTTOM", s, "BOTTOM", 0, 0); m:SetWidth(1)
		for i = 1, #lines do
			local x = NUDGE + (i - (#lines + 1) / 2) * step
			local l = Mark(0, 1, 1, 0.8); l:SetPoint("TOP", s, "TOP", x, -2); l:SetPoint("BOTTOM", s, "BOTTOM", x, 2); l:SetWidth(1)
			local fs = s.lines[i]
			local L, R, T, B = fs:GetLeft(), fs:GetRight(), fs:GetTop(), fs:GetBottom()
			if L and s:GetLeft() then
				local bx = Mark(1, 1, 0, 0.35)
				bx:SetPoint("TOPLEFT", s, "BOTTOMLEFT", L - s:GetLeft(), T - s:GetBottom())
				bx:SetSize(math.max(1, R - L), math.max(1, T - B))
			end
		end
	end
	for i = used + 1, #s.dbg do s.dbg[i]:Hide() end
	if MLL.shelfDebug and MLL.shelfDebugPrint and MLL.shelfDebugPrint > 0 then
		MLL.shelfDebugPrint = MLL.shelfDebugPrint - 1
		local fs = s.lines[1]
		MLL.Print(string.format("%s: spine w=%d h=%d, %d line(s) size %d, line1 box %.1f-%.1f x (spine %.1f-%.1f), text w=%.1f h=%.1f",
			title, w, ht, #lines, size, fs:GetLeft() or -1, fs:GetRight() or -1, s:GetLeft() or -1, s:GetRight() or -1,
			fs:GetStringWidth(), fs:GetStringHeight()))
	end
end

function MLL.ShelfDebug()
	MLL.shelfDebug = not MLL.shelfDebug
	MLL.shelfDebugPrint = MLL.shelfDebug and 6 or 0
	MLL.Print("Shelf debug view " .. (MLL.shelfDebug and "on: open the bookshelf and take a screenshot." or "off."))
	if win and win:IsShown() then win:Hide(); win:Show() elseif MLL.ToggleShelf then MLL.ToggleShelf() end
end

local function HideLines(s)
	if s.lines then for _, fs in ipairs(s.lines) do fs:Hide() end end
end

local function GetSpine(i)
	local s = spines[i]
	if s then return s end
	s = CreateFrame("Button", nil, child)
	if s.SetClipsChildren then s:SetClipsChildren(true) end
	s.bg = s:CreateTexture(nil, "ARTWORK")
	s.bg:SetAllPoints()
	s.edge = s:CreateTexture(nil, "ARTWORK", nil, 1)
	s.edge:SetPoint("TOPLEFT"); s.edge:SetPoint("BOTTOMLEFT"); s.edge:SetWidth(2)
	s.edge:SetColorTexture(0, 0, 0, 0.35)
	s.band1 = s:CreateTexture(nil, "ARTWORK", nil, 2)
	s.band1:SetPoint("TOPLEFT", 0, -10); s.band1:SetPoint("TOPRIGHT", 0, -10); s.band1:SetHeight(2)
	s.band2 = s:CreateTexture(nil, "ARTWORK", nil, 2)
	s.band2:SetPoint("BOTTOMLEFT", 0, 10); s.band2:SetPoint("BOTTOMRIGHT", 0, 10); s.band2:SetHeight(2)
	s.icon = s:CreateTexture(nil, "OVERLAY")
	s.icon:SetPoint("TOP", 0, -15)
	s.label = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	s.label:SetPoint("CENTER", 0, -8)
	s:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	s:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.entry.n, 1, 0.82, 0)
		GameTooltip:AddLine((MLL.CAT[self.entry.c] or MLL.CAT.other).name, 0.8, 0.8, 0.8)
		GameTooltip:AddLine("Click to read, shift-click to open in the library", 0.5, 0.8, 1)
		GameTooltip:Show()
	end)
	s:SetScript("OnLeave", GameTooltip_Hide)
	-- A click opens the piece in the shelf reader (a book opens, a scroll unrolls); shift-click opens the library.
	s:SetScript("OnClick", function(self)
		local shape = Shape(self.entry)
		if shape == "trinket" then shape = "box" end -- a trinket opens a plain box, no animation
		-- a letter opens as a plain sheet of paper
		if IsShiftKeyDown() or not MLL.OpenReader then MLL.ShowEntry(self.entry) else MLL.OpenReader(self.entry, shape) end
	end)
	spines[i] = s
	return s
end

local function GetBoard(i)
	local b = boards[i]
	if b then return b end
	b = { back = child:CreateTexture(nil, "BACKGROUND", nil, 1), plank = child:CreateTexture(nil, "BORDER"),
		lip = child:CreateTexture(nil, "BORDER", nil, 1) }
	Wood(b.back, true)
	Wood(b.plank, false)
	b.lip:SetColorTexture(0.12, 0.07, 0.02, 1)
	boards[i] = b
	return b
end

local function Fill(onlyTrinkets)
	local found = {}
	for _, e in ipairs(MLL.entries) do
		local sh = MLL.IsFound(e.k) and Shape(e)
		if sh and sh ~= "scroll" and sh ~= "letter" and (sh == "trinket") == (onlyTrinkets and true or false) then found[#found + 1] = e end
	end
	for _, cb in ipairs(cubbies) do cb.back:Hide(); cb.frame:Hide() end
	-- Grouped by category, then by name, like books sorted on a real shelf.
	table.sort(found, function(a, b)
		local ca, cb = (MLL.CAT[a.c] or MLL.CAT.other).order, (MLL.CAT[b.c] or MLL.CAT.other).order
		if ca ~= cb then return ca < cb end
		return a.n < b.n
	end)
	local usable = W - 2 * PAD
	local x, row = 0, 1
	local rotate = nil
	for i, e in ipairs(found) do
		local h = Hash(e.k)
		local shape, len = Shape(e), TextLength(e)
		local w, ht
		if shape == "trinket" then
			w, ht = 58, 74
		elseif shape == "scroll" then
			w, ht = 13 + h % 3, 38 + h % 8
		elseif shape == "tablet" then
			w, ht = 30 + math.min(14, math.floor(len / 250)), 50 + math.floor(h / 7) % 14
		else
			-- Longer texts make wider books: 16 px for a short note, up to 40 for a long tome.
			w, ht = 19 + math.min(22, math.floor(len / 180)) + h % 3, 80 + math.floor(h / 7) % 18
			-- Thick enough for the title: one line of small type holds about (height - 10) / 4.6 letters.
			local perLine = (ht - 10) / 4.6
			local need = math.min(3, math.ceil(#(e.n:gsub("^The ", "")) / perLine))
			w = math.min(44, math.max(w, 6 + need * 10))
		end
		if x + w > usable then x, row = 0, row + 1 end
		local s = GetSpine(i)
		s.entry = e
		s:SetSize(w, ht)
		s:ClearAllPoints()
		s:SetPoint("BOTTOMLEFT", child, "TOPLEFT", PAD + x, -(row * SHELF_H) + BOARD_H)
		s.icon:Hide(); s.icon:SetTexCoord(0, 1, 0, 1); HideLines(s)
		s.band1:Show(); s.band2:Show(); s.bg:SetVertexColor(1, 1, 1)
		s.bg:ClearAllPoints(); s.bg:SetAllPoints()
		s.band1:ClearAllPoints(); s.band2:ClearAllPoints()
		if rotate == nil then rotate = s.label.SetRotation ~= nil end
		if shape == "trinket" then
			-- A curio: the item's own picture in a small dark frame, on a little wooden plinth.
			s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT", 3, 0); s.bg:SetPoint("BOTTOMRIGHT", -3, 22)
			s.bg:SetColorTexture(0.06, 0.03, 0.01, 0.9)
			s.icon:ClearAllPoints(); s.icon:SetPoint("TOPLEFT", 5, -2); s.icon:SetPoint("BOTTOMRIGHT", -5, 24)
			s.icon:SetTexture(MLL.EntryIcon and MLL.EntryIcon(e) or (MLL.CAT[e.c] or MLL.CAT.other).icon)
			s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); s.icon:Show()
			-- The base, with the trinket's name on it like a museum label.
			s.band2:SetPoint("BOTTOMLEFT", 0, 0); s.band2:SetPoint("BOTTOMRIGHT", 0, 0); s.band2:SetHeight(20)
			s.band2:SetColorTexture(0.30, 0.17, 0.07, 1)
			s.band1:SetPoint("BOTTOMLEFT", 3, 20); s.band1:SetPoint("BOTTOMRIGHT", -3, 20); s.band1:SetHeight(2)
			s.band1:SetColorTexture(0.45, 0.28, 0.12, 1)
			PlainLabel(s.label, 7, 1, 0.9, 0.65, 2)
			s.label:SetPoint("BOTTOMLEFT", 1, 1); s.label:SetPoint("BOTTOMRIGHT", -1, 1); s.label:SetHeight(18)
			s.label:SetText(e.n:gsub("^The ", ""))
			s.label:Show()
		elseif shape == "scroll" then
			-- A small rolled scroll standing on end: parchment roll, dark wooden knobs, a red tie.
			s.bg:SetColorTexture(0.86, 0.76, 0.56, 1)
			s.band1:SetPoint("TOPLEFT", -1, 0); s.band1:SetPoint("TOPRIGHT", 1, 0); s.band1:SetHeight(4)
			s.band2:SetPoint("BOTTOMLEFT", -1, 0); s.band2:SetPoint("BOTTOMRIGHT", 1, 0); s.band2:SetHeight(4)
			s.band1:SetColorTexture(0.32, 0.18, 0.06, 1); s.band2:SetColorTexture(0.32, 0.18, 0.06, 1)
			s.icon:ClearAllPoints(); s.icon:SetPoint("LEFT"); s.icon:SetPoint("RIGHT"); s.icon:SetHeight(3)
			s.icon:SetColorTexture(0.65, 0.12, 0.1, 1); s.icon:Show()
			s.label:Hide()
		elseif shape == "tablet" then
			-- A stone tablet: grey slab with a narrower top step, the title cut into its face.
			local col = SpineColor(e)
			if col[1] > 0.3 and math.abs(col[1] - col[3]) > 0.1 then col = { 0.45, 0.45, 0.47 } end
			s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT", 0, -4); s.bg:SetPoint("BOTTOMRIGHT")
			s.bg:SetColorTexture(col[1], col[2], col[3], 1)
			s.band1:SetPoint("TOPLEFT", 4, 0); s.band1:SetPoint("TOPRIGHT", -4, 0); s.band1:SetHeight(4)
			s.band1:SetColorTexture(col[1], col[2], col[3], 1)
			s.band2:SetPoint("BOTTOMLEFT"); s.band2:SetPoint("BOTTOMRIGHT"); s.band2:SetHeight(2)
			s.band2:SetColorTexture(0, 0, 0, 0.3)
			s.label:SetFont(STANDARD_TEXT_FONT, 7, "")
			s.label:SetTextColor(0.15, 0.15, 0.16)
			if s.label.SetShadowColor then s.label:SetShadowColor(1, 1, 1, 0.25); s.label:SetShadowOffset(0, -1) end
			if rotate then pcall(s.label.SetRotation, s.label, 0) end
			s.label:SetSize(w - 6, ht - 14)
			s.label:SetWordWrap(true)
			if s.label.SetMaxLines then s.label:SetMaxLines(5) end
			s.label:SetJustifyH("CENTER"); s.label:SetJustifyV("MIDDLE")
			s.label:ClearAllPoints(); s.label:SetPoint("CENTER", 0, -2)
			s.label:SetText(e.n:gsub("^The ", ""))
			s.label:Show()
		else
			local col = SpineColor(e)
			s.bg:SetColorTexture(col[1], col[2], col[3], 1)
			local hi = { math.min(1, col[1] + 0.35), math.min(1, col[2] + 0.3), math.min(1, col[3] + 0.2) }
			s.band1:SetPoint("TOPLEFT", 0, -10); s.band1:SetPoint("TOPRIGHT", 0, -10); s.band1:SetHeight(2)
			s.band2:SetPoint("BOTTOMLEFT", 0, 10); s.band2:SetPoint("BOTTOMRIGHT", 0, 10); s.band2:SetHeight(2)
			s.band1:SetColorTexture(hi[1], hi[2], hi[3], 0.8)
			s.band2:SetColorTexture(hi[1], hi[2], hi[3], 0.8)
			-- The title down the spine (bottom to top), white with an outline so it reads on any colour.
			if rotate then SpineTitle(s, e.n:gsub("^The ", ""), w, ht) end
			s.label:Hide()
		end
		s:Show()
		x = x + w + (shape == "trinket" and 8 or 2)
	end
	for i = #found + 1, #spines do spines[i]:Hide() end
	-- One more empty shelf than needed, so there is always room to grow.
	local rows = math.max(row + ((x > 0) and 1 or 0), 2)
	for r = 1, rows do
		local b = GetBoard(r)
		local top = -(r - 1) * SHELF_H
		b.back:ClearAllPoints(); b.back:SetPoint("TOPLEFT", child, "TOPLEFT", PAD - 6, top); b.back:SetSize(usable + 12, SHELF_H - BOARD_H)
		b.plank:ClearAllPoints(); b.plank:SetPoint("TOPLEFT", child, "TOPLEFT", PAD - 10, top - SHELF_H + BOARD_H); b.plank:SetSize(usable + 20, BOARD_H)
		b.lip:ClearAllPoints(); b.lip:SetPoint("TOPLEFT", b.plank, "BOTTOMLEFT"); b.lip:SetSize(usable + 20, 3)
		b.back:Show(); b.plank:Show(); b.lip:Show()
	end
	for r = rows + 1, #boards do boards[r].back:Hide(); boards[r].plank:Hide(); boards[r].lip:Hide() end
	child:SetHeight(rows * SHELF_H + 4)
	win.count:SetText(string.format(onlyTrinkets and "%d trinkets on the shelves" or "%d books and tablets on the shelves", #found))
end

-------------------------------------------------------------------------------
-- The scroll wall: a grid of wooden cubbies, each holding a stack of four long scrolls on their sides,
-- each with its title written along the roll.
-------------------------------------------------------------------------------

local CUB_W, CUB_H, PER_CUB = 124, 82, 4
local PILE = { { 0, 0 }, { 1, 1 }, { 0, 2 }, { 1, 3 } } -- small sideways shift, layer

local function GetCubby(i)
	local cb = cubbies[i]
	if cb then return cb end
	cb = { frame = child:CreateTexture(nil, "BACKGROUND", nil, 2), back = child:CreateTexture(nil, "BACKGROUND", nil, 3) }
	Wood(cb.frame, false)
	cb.back:SetColorTexture(0.08, 0.04, 0.01, 1)
	cubbies[i] = cb
	return cb
end

local function FillScrolls()
	for _, b in ipairs(boards) do b.back:Hide(); b.plank:Hide(); b.lip:Hide() end
	local list = {}
	for _, e in ipairs(MLL.entries) do
		if MLL.IsFound(e.k) and Shape(e) == "scroll" then list[#list + 1] = e end
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	local cols = math.floor((W - 2 * PAD) / (CUB_W + 6))
	local need = math.max(math.ceil(#list / PER_CUB) + 1, cols * 2) -- always some empty cubbies
	need = math.ceil(need / cols) * cols
	for i = 1, need do
		local cb = GetCubby(i)
		local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
		local x, y = PAD + col * (CUB_W + 6), -6 - row * (CUB_H + 6)
		cb.frame:ClearAllPoints(); cb.frame:SetPoint("TOPLEFT", child, "TOPLEFT", x - 3, y + 3); cb.frame:SetSize(CUB_W + 6, CUB_H + 6)
		cb.back:ClearAllPoints(); cb.back:SetPoint("TOPLEFT", child, "TOPLEFT", x, y); cb.back:SetSize(CUB_W, CUB_H)
		cb.x, cb.y = x, y
		cb.frame:Show(); cb.back:Show()
	end
	for i = need + 1, #cubbies do cubbies[i].frame:Hide(); cubbies[i].back:Hide() end
	for i, e in ipairs(list) do
		local cb = cubbies[math.floor((i - 1) / PER_CUB) + 1]
		local slot = PILE[(i - 1) % PER_CUB + 1]
		local h = Hash(e.k)
		local w, ht = 108 + h % 6, 18
		local s = GetSpine(i)
		HideLines(s)
		s.band1:Show(); s.band2:Show(); s.bg:SetVertexColor(1, 1, 1)
		s.entry = e
		s:SetSize(w, ht)
		s:ClearAllPoints()
		-- Lying on its side: knobs at the left and right ends, the tie round its middle.
		s:SetPoint("BOTTOMLEFT", child, "TOPLEFT", cb.x + 3 + slot[1] * 5 + (h % 3), cb.y - CUB_H + 3 + slot[2] * 19)
		s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT", 3, 0); s.bg:SetPoint("BOTTOMRIGHT", -3, 0)
		local tint = (h % 20) / 100
		s.bg:SetColorTexture(0.80 + tint * 0.5, 0.70 + tint * 0.4, 0.50 + tint * 0.3, 1)
		s.band1:ClearAllPoints(); s.band1:SetPoint("TOPLEFT", 0, 1); s.band1:SetPoint("BOTTOMLEFT", 0, -1); s.band1:SetWidth(4)
		s.band2:ClearAllPoints(); s.band2:SetPoint("TOPRIGHT", 0, 1); s.band2:SetPoint("BOTTOMRIGHT", 0, -1); s.band2:SetWidth(4)
		s.band1:SetColorTexture(0.32, 0.18, 0.06, 1); s.band2:SetColorTexture(0.32, 0.18, 0.06, 1)
		s.icon:SetTexCoord(0, 1, 0, 1)
		-- The red tie near the left end, so the title has the rest of the roll.
		s.icon:ClearAllPoints(); s.icon:SetPoint("TOPLEFT", 9, 0); s.icon:SetPoint("BOTTOMLEFT", 9, 0); s.icon:SetWidth(3)
		s.icon:SetColorTexture(0.65, 0.12, 0.1, 1); s.icon:Show()
		PlainLabel(s.label, 8, 0.22, 0.12, 0.03, 1)
		s.label:SetPoint("LEFT", 15, 0); s.label:SetPoint("RIGHT", -6, 0); s.label:SetHeight(ht)
		s.label:SetText(e.n:gsub("^The ", ""))
		s.label:Show()
		s:Show()
	end
	for i = #list + 1, #spines do spines[i]:Hide() end
	child:SetHeight(math.ceil(need / cols) * (CUB_H + 6) + 12)
	win.count:SetText(string.format("%d scrolls on the wall", #list))
end

-------------------------------------------------------------------------------
-- The letter box: wooden trays of envelopes, four to a tray, each sealed with red wax and
-- addressed with its title. Our own art: media\Envelope and media\Seal (tools/make_letters.py).
-------------------------------------------------------------------------------

local ENV_W, ENV_H, ENV_GAP, TRAY_H = 118, 58, 8, 78

local function FillLetters()
	for _, b in ipairs(boards) do b.back:Hide(); b.plank:Hide(); b.lip:Hide() end
	local list = {}
	for _, e in ipairs(MLL.entries) do
		if MLL.IsFound(e.k) and Shape(e) == "letter" then list[#list + 1] = e end
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	local cols = math.floor((W - 2 * PAD + ENV_GAP) / (ENV_W + ENV_GAP))
	local trays = math.max(3, math.ceil(#list / cols) + 1)
	local trayW = cols * (ENV_W + ENV_GAP) - ENV_GAP + 16
	for i = 1, trays do
		-- each tray: a dark well with a lighter wooden front edge
		local cb = GetCubby(i)
		local y = -6 - (i - 1) * TRAY_H
		cb.frame:ClearAllPoints(); cb.frame:SetPoint("TOPLEFT", child, "TOPLEFT", PAD - 8, y - TRAY_H + 20); cb.frame:SetSize(trayW, 12)
		cb.back:ClearAllPoints(); cb.back:SetPoint("TOPLEFT", child, "TOPLEFT", PAD - 8, y); cb.back:SetSize(trayW, TRAY_H - 8)
		cb.frame:Show(); cb.back:Show()
	end
	for i = trays + 1, #cubbies do cubbies[i].frame:Hide(); cubbies[i].back:Hide() end
	for i, e in ipairs(list) do
		local col, tray = (i - 1) % cols, math.floor((i - 1) / cols)
		local h = Hash(e.k)
		local s = GetSpine(i)
		HideLines(s)
		s.entry = e
		s:SetSize(ENV_W, ENV_H)
		s:ClearAllPoints()
		-- a little untidy, like real letters dropped in a tray
		s:SetPoint("TOPLEFT", child, "TOPLEFT", PAD + col * (ENV_W + ENV_GAP) + (h % 3) - 1, -10 - tray * TRAY_H - (h % 4))
		s.bg:ClearAllPoints(); s.bg:SetAllPoints()
		s.bg:SetTexture([[Interface\AddOns\MyLittleLibrary\media\Envelope]])
		local tint = 0.92 + (h % 9) / 100
		s.bg:SetVertexColor(tint, tint, tint * 0.97)
		s.band1:Hide(); s.band2:Hide()
		s.icon:SetTexCoord(0, 1, 0, 1)
		s.icon:SetTexture([[Interface\AddOns\MyLittleLibrary\media\Seal]])
		s.icon:ClearAllPoints(); s.icon:SetSize(16, 16); s.icon:SetPoint("CENTER", s, "TOP", 0, -ENV_H * 0.56)
		s.icon:Show()
		PlainLabel(s.label, 8, 0.25, 0.15, 0.05, 2)
		s.label:SetPoint("BOTTOMLEFT", 8, 4); s.label:SetPoint("BOTTOMRIGHT", -8, 4); s.label:SetHeight(20)
		s.label:SetText(e.n:gsub("^The ", ""))
		s.label:Show()
		s:Show()
	end
	for i = #list + 1, #spines do spines[i]:Hide() end
	child:SetHeight(trays * TRAY_H + 12)
	win.count:SetText(string.format("%d letters in the box", #list))
end

local function Refresh()
	if mode == "scrolls" then FillScrolls() elseif mode == "letters" then FillLetters() else Fill(mode == "trinkets") end
	win.title:SetText("My Little Library: " .. (mode == "scrolls" and "scroll wall" or mode == "trinkets" and "trinket shelf" or mode == "letters" and "letter box" or "bookshelf"))
	win.tabBooks:SetEnabled(mode ~= "books")
	win.tabScrolls:SetEnabled(mode ~= "scrolls")
	win.tabTrinkets:SetEnabled(mode ~= "trinkets")
	win.tabLetters:SetEnabled(mode ~= "letters")
end

local function Build()
	win = CreateFrame("Frame", "MyLittleLibraryShelf", UIParent, "BasicFrameTemplateWithInset")
	win:SetScale(MLL.db.settings.scale or 1)
	win:SetSize(W + 16, MAX_ROWS_SHOWN * SHELF_H + 88)
	win:SetPoint("CENTER", -40, 20)
	win:SetFrameStrata("DIALOG")
	win:SetToplevel(true)
	win:SetMovable(true); win:EnableMouse(true); win:SetClampedToScreen(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	tinsert(UISpecialFrames, "MyLittleLibraryShelf")
	win.title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	win.title:SetPoint("TOP", 0, -6)
	-- Four tabs: the bookshelf, the scroll wall, the trinket shelf and the letter box.
	local function Tab(text, m, w)
		local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
		b:SetSize(w, 20)
		b:SetText(text)
		b:SetScript("OnClick", function() mode = m; scroll:SetVerticalScroll(0); Refresh() end)
		return b
	end
	win.tabBooks = Tab("Bookshelf", "books", 90)
	win.tabBooks:SetPoint("TOPLEFT", 12, -28)
	win.tabScrolls = Tab("Scroll wall", "scrolls", 90)
	win.tabScrolls:SetPoint("LEFT", win.tabBooks, "RIGHT", 4, 0)
	win.tabTrinkets = Tab("Trinket shelf", "trinkets", 100)
	win.tabTrinkets:SetPoint("LEFT", win.tabScrolls, "RIGHT", 4, 0)
	win.tabLetters = Tab("Letter box", "letters", 90)
	win.tabLetters:SetPoint("LEFT", win.tabTrinkets, "RIGHT", 4, 0)
	-- The case: dark wood sides around the shelves.
	local case = win:CreateTexture(nil, "BACKGROUND", nil, 2)
	case:SetPoint("TOPLEFT", 8, -52); case:SetPoint("BOTTOMRIGHT", -8, 28)
	Wood(case, true)
	scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -56)
	scroll:SetPoint("BOTTOMRIGHT", -30, 30)
	child = CreateFrame("Frame", nil, scroll)
	child:SetSize(W, 10)
	scroll:SetScrollChild(child)
	win.count = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	win.count:SetPoint("BOTTOMLEFT", 14, 10)
	win:SetScript("OnShow", function(self) self:Raise(); Refresh() end)
	MLL.OnChange(function() if win:IsShown() then Refresh() end end)
	win:Hide()
end

function MLL.ToggleShelf()
	if not win then Build() end
	win:SetShown(not win:IsShown())
end

-- The book button beside the cog on the library window.
function MLL.AddShelfButton(frame, cog)
	local b = CreateFrame("Button", nil, frame)
	b:SetSize(16, 16)
	b:SetPoint("RIGHT", cog, "LEFT", -9, 0) -- a clear gap from the gear
	b:SetNormalTexture("Interface\\Icons\\INV_Misc_Book_09")
	b:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trim the icon's own border
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Bookshelf"); GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnClick", MLL.ToggleShelf)
	return b
end
