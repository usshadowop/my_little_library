--[[
	Reader.lua: the shelf reader. A piece clicked on the bookshelf or the scroll wall opens in a
	reader shaped like it: a book opens out into two pages, a scroll unrolls from the middle,
	a stone tablet rises into view. Drawn with plain colour (no art files); the motion is a
	short OnUpdate animation that the "Animate the shelf reader" setting can turn off.
	[sim] Not yet seen in game.
]]

local _, MLL = ...

local DURATION = 0.7
local win, body, bodyChild, text, titleFS, metaFS
local ShowSpread
local parts = {}
local anim -- { kind, t }

local function Ease(p) return 1 - (1 - p) * (1 - p) * (1 - p) end

local function Tex(layer, sub, r, g, b, a)
	local t = win:CreateTexture(nil, layer, nil, sub)
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

local function Parchment(t, mirror)
	local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("QuestBG-Parchment")
	if info and mirror == "turn" and (info.file or info.filename) then
		-- The scroll: the art turned a quarter clockwise, so its rough edge runs along the bottom.
		local l, r, tp, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
		t:SetTexture(info.file or info.filename)
		t:SetTexCoord(l, b, r, b, l, tp, r, tp)
	elseif info and mirror and (info.file or info.filename) then
		-- The left page: the same art flipped left to right, so its bound edge faces the spine.
		t:SetTexture(info.file or info.filename)
		t:SetTexCoord(info.rightTexCoord, info.leftTexCoord, info.topTexCoord, info.bottomTexCoord)
	elseif info then
		t:SetAtlas("QuestBG-Parchment")
	else
		t:SetColorTexture(0.90, 0.82, 0.64, 1)
	end
end

-- Shapes (final sizes)
local BOOK_W, BOOK_H = 600, 420
local SCROLL_W, SCROLL_H = 400, 460
local STONE_W, STONE_H = 420, 380
local BOX_W, BOX_H = 400, 340

local function HideParts() for _, t in pairs(parts) do t:Hide() end end

-- A plain scroll area (no grey arrows and buttons): the mouse wheel scrolls it, and a thin
-- brown mark at the right edge shows where you are when the text is longer than the page.
local function MakeBody()
	local sf = CreateFrame("ScrollFrame", nil, win)
	local ch = CreateFrame("Frame", nil, sf)
	ch:SetSize(10, 10)
	sf:SetScrollChild(ch)
	sf:EnableMouseWheel(true)
	local mark = sf:CreateTexture(nil, "OVERLAY")
	mark:SetColorTexture(0.35, 0.2, 0.08, 0.7)
	mark:SetWidth(3)
	local function UpdateMark()
		local range = sf:GetVerticalScrollRange()
		if range <= 1 then mark:Hide(); return end
		local h = sf:GetHeight()
		local mh = math.max(20, h * h / (h + range))
		mark:SetHeight(mh)
		mark:ClearAllPoints()
		mark:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 12, -(h - mh) * sf:GetVerticalScroll() / range)
		mark:Show()
	end
	sf:SetScript("OnMouseWheel", function(self, delta)
		self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 40)))
		UpdateMark()
	end)
	sf:SetScript("OnScrollRangeChanged", UpdateMark)
	sf:SetScript("OnSizeChanged", UpdateMark)
	local fs = ch:CreateFontString(nil, "OVERLAY", "QuestFont")
	fs:SetPoint("TOPLEFT")
	fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
	hooksecurefunc(fs, "SetText", function(self) ch:SetHeight(math.max(10, self:GetStringHeight() + 16)) end)
	sf.text, sf.child = fs, ch
	function sf:SetTextWidth(w) fs:SetWidth(w); ch:SetWidth(w) end
	return sf
end

local leftBody, spread, pages, current = nil, 0, {}, nil

-- Show the current two-page spread of a book: the title page and page 1 first, then 2-3, 4-5...
ShowSpread = function()
	local s = spread
	local left, right
	if s == 0 then left, right = nil, pages[1] else left, right = pages[2 * s], pages[2 * s + 1] end
	local titlePage = (s == 0)
	if titlePage then titleFS:Show(); metaFS:Show() else titleFS:Hide(); metaFS:Hide() end
	leftBody:SetShown(not titlePage and left ~= nil)
	leftBody.text:SetText(left or ""); leftBody:SetVerticalScroll(0)
	text:SetText(right or ""); body:SetVerticalScroll(0)
	win.numL:SetText(titlePage and "" or tostring(2 * s))
	win.numR:SetText(right and tostring(s == 0 and 1 or 2 * s + 1) or "")
	win.prev:SetEnabled(s > 0); win.next:SetEnabled(s < win.spreads - 1)
end

local function Build()
	win = CreateFrame("Frame", "MyLittleLibraryReader", UIParent)
	win:SetScale(MLL.db.settings.scale or 1)
	win:SetSize(BOOK_W, BOOK_H)
	win:SetPoint("CENTER", 0, 30)
	win:SetFrameStrata("DIALOG")
	win:SetToplevel(true)
	win:EnableMouse(true); win:SetMovable(true); win:SetClampedToScreen(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	tinsert(UISpecialFrames, "MyLittleLibraryReader")

	-- Book: leather boards behind two pages, and a front cover that swings shut-to-open.
	parts.leatherL = Tex("BACKGROUND", 1, 0.30, 0.12, 0.06)
	parts.leatherR = Tex("BACKGROUND", 1, 0.30, 0.12, 0.06)
	parts.pageL = win:CreateTexture(nil, "BACKGROUND", nil, 2); Parchment(parts.pageL, true)
	parts.pageR = win:CreateTexture(nil, "BACKGROUND", nil, 2); Parchment(parts.pageR)
	parts.gutter = Tex("BACKGROUND", 3, 0, 0, 0, 0.25)
	parts.cover = Tex("ARTWORK", 1, 0.36, 0.15, 0.07)
	parts.coverBand = Tex("ARTWORK", 2, 0.75, 0.58, 0.20)
	-- Scroll: parchment that grows from the middle between two wooden rods.
	parts.paper = win:CreateTexture(nil, "BACKGROUND", nil, 2); Parchment(parts.paper, "turn")
	parts.rodT = Tex("ARTWORK", 1, 0.32, 0.18, 0.06)
	parts.rodB = Tex("ARTWORK", 1, 0.32, 0.18, 0.06)
	parts.knobTL = Tex("ARTWORK", 2, 0.20, 0.10, 0.03); parts.knobTR = Tex("ARTWORK", 2, 0.20, 0.10, 0.03)
	parts.knobBL = Tex("ARTWORK", 2, 0.20, 0.10, 0.03); parts.knobBR = Tex("ARTWORK", 2, 0.20, 0.10, 0.03)
	-- Tablet: a grey slab with a darker rim.
	parts.rim = Tex("BACKGROUND", 1, 0.25, 0.25, 0.27)
	parts.stone = Tex("BACKGROUND", 2, 0.55, 0.55, 0.57)
	parts.stoneTop = Tex("BACKGROUND", 2, 0.55, 0.55, 0.57)
	-- Trinket: a plain box, a dark wooden frame round a parchment panel.
	parts.boxFrame = Tex("BACKGROUND", 1, 0.22, 0.12, 0.05)
	parts.boxPaper = win:CreateTexture(nil, "BACKGROUND", nil, 2); Parchment(parts.boxPaper)

	titleFS = win:CreateFontString(nil, "OVERLAY", "QuestTitleFont")
	titleFS:SetJustifyH("CENTER")
	metaFS = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	metaFS:SetJustifyH("CENTER")
	body = MakeBody()
	text, bodyChild = body.text, body.child
	leftBody = MakeBody()
	-- Page turning for books (always page by page, like the book in the world).
	local function Turn(delta)
		spread = math.max(0, math.min(win.spreads - 1, spread + delta))
		ShowSpread()
	end
	win.prev = CreateFrame("Button", nil, win)
	win.prev:SetSize(28, 28)
	win.prev:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
	win.prev:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
	win.prev:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Disabled")
	win.prev:SetScript("OnClick", function() Turn(-1) end)
	win.next = CreateFrame("Button", nil, win)
	win.next:SetSize(28, 28)
	win.next:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
	win.next:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down")
	win.next:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Disabled")
	win.next:SetScript("OnClick", function() Turn(1) end)
	win.numL = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); win.numL:SetTextColor(0.35, 0.22, 0.1)
	win.numR = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); win.numR:SetTextColor(0.35, 0.22, 0.1)

	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	win.close = close

	win:SetScript("OnUpdate", function(self, elapsed)
		if not anim then return end
		anim.t = anim.t + elapsed
		local p = math.min(1, anim.t / DURATION)
		self:Layout(Ease(p))
		if p >= 1 then anim = nil end
	end)
	win:Hide()
end

local function Content(alpha)
	local book = win.kind == "book"
	for _, r in ipairs({ titleFS, metaFS, body, leftBody, win.prev, win.next, win.numL, win.numR }) do r:SetAlpha(alpha) end
	if alpha > 0 then
		body:Show()
		if book then
			win.prev:Show(); win.next:Show(); win.numL:Show(); win.numR:Show()
			ShowSpread()
		else
			titleFS:Show(); metaFS:Show()
		end
	else
		titleFS:Hide(); metaFS:Hide(); body:Hide()
	end
	if alpha <= 0 or not book then leftBody:Hide(); win.prev:Hide(); win.next:Hide(); win.numL:Hide(); win.numR:Hide() end
end

-- Lay out the current shape at progress p (0 = closed / rolled / sunk, 1 = open).
local function Layout(self, p)
	local kind = self.kind
	HideParts()
	if kind == "book" then
		local half = BOOK_W / 2
		-- First half: the cover swings in toward the spine. Second half: the left page opens out.
		local p1, p2 = math.min(1, p * 2), math.max(0, p * 2 - 1)
		parts.leatherR:ClearAllPoints(); parts.leatherR:SetPoint("TOPLEFT", self, "TOP", 0, 0); parts.leatherR:SetSize(half, BOOK_H); parts.leatherR:Show()
		parts.pageR:ClearAllPoints(); parts.pageR:SetPoint("TOPLEFT", self, "TOP", 0, -10); parts.pageR:SetSize(half - 10, BOOK_H - 20); parts.pageR:Show()
		local lw = half * p2
		if lw > 1 then
			parts.leatherL:ClearAllPoints(); parts.leatherL:SetPoint("TOPRIGHT", self, "TOP", 0, 0); parts.leatherL:SetSize(lw, BOOK_H); parts.leatherL:Show()
			if lw > 12 then
				parts.pageL:ClearAllPoints(); parts.pageL:SetPoint("TOPRIGHT", self, "TOP", 0, -10); parts.pageL:SetSize(lw - 10, BOOK_H - 20); parts.pageL:Show()
			end
		end
		parts.gutter:ClearAllPoints(); parts.gutter:SetPoint("TOP", self, "TOP", 0, -10); parts.gutter:SetSize(6, BOOK_H - 20); parts.gutter:Show()
		local cw = half * (1 - p1)
		if cw > 1 then
			parts.cover:ClearAllPoints(); parts.cover:SetPoint("TOPLEFT", self, "TOP", 0, 0); parts.cover:SetSize(cw, BOOK_H); parts.cover:Show()
			parts.coverBand:ClearAllPoints(); parts.coverBand:SetPoint("LEFT", parts.cover, "LEFT", cw * 0.15, 0); parts.coverBand:SetSize(math.max(1, cw * 0.7), 6); parts.coverBand:Show()
		end
		Content(p >= 1 and 1 or math.max(0, (p - 0.8) * 5))
	elseif kind == "scroll" then
		local ph = math.max(4, (SCROLL_H - 40) * p)
		parts.paper:ClearAllPoints(); parts.paper:SetPoint("CENTER", self, "CENTER"); parts.paper:SetSize(SCROLL_W - 40, ph); parts.paper:Show()
		for _, which in ipairs({ "T", "B" }) do
			local rod = parts["rod" .. which]
			rod:ClearAllPoints()
			rod:SetPoint(which == "T" and "BOTTOM" or "TOP", parts.paper, which == "T" and "TOP" or "BOTTOM", 0, which == "T" and -4 or 4)
			rod:SetSize(SCROLL_W - 24, 16); rod:Show()
			local kl, kr = parts["knob" .. which .. "L"], parts["knob" .. which .. "R"]
			kl:ClearAllPoints(); kl:SetPoint("RIGHT", rod, "LEFT", 2, 0); kl:SetSize(12, 20); kl:Show()
			kr:ClearAllPoints(); kr:SetPoint("LEFT", rod, "RIGHT", -2, 0); kr:SetSize(12, 20); kr:Show()
		end
		Content(p >= 1 and 1 or math.max(0, (p - 0.75) * 4))
	elseif kind == "box" or kind == "letter" then
		-- A trinket sits in a dark wooden box; a letter is a sheet of paper with a soft brown edge.
		if kind == "letter" then parts.boxFrame:SetColorTexture(0.62, 0.48, 0.30, 1) else parts.boxFrame:SetColorTexture(0.22, 0.12, 0.05, 1) end
		parts.boxFrame:ClearAllPoints(); parts.boxFrame:SetAllPoints(); parts.boxFrame:Show()
		parts.boxPaper:ClearAllPoints(); parts.boxPaper:SetPoint("TOPLEFT", 8, -8); parts.boxPaper:SetPoint("BOTTOMRIGHT", -8, 8); parts.boxPaper:Show()
		Content(1)
	else -- tablet
		self:SetAlpha(math.min(1, 0.2 + p))
		local rise = (1 - p) * 30
		parts.rim:ClearAllPoints(); parts.rim:SetPoint("TOPLEFT", 0, -16 - rise); parts.rim:SetPoint("BOTTOMRIGHT", 0, -rise); parts.rim:Show()
		parts.stone:ClearAllPoints(); parts.stone:SetPoint("TOPLEFT", parts.rim, 6, -6); parts.stone:SetPoint("BOTTOMRIGHT", parts.rim, -6, 6); parts.stone:Show()
		parts.stoneTop:ClearAllPoints(); parts.stoneTop:SetPoint("BOTTOMLEFT", parts.rim, "TOPLEFT", 40, 0); parts.stoneTop:SetPoint("BOTTOMRIGHT", parts.rim, "TOPRIGHT", -40, 0); parts.stoneTop:SetHeight(16); parts.stoneTop:Show()
		Content(p >= 1 and 1 or math.max(0, (p - 0.6) * 2.5))
	end
end

local function Place(kind)
	titleFS:ClearAllPoints(); metaFS:ClearAllPoints(); body:ClearAllPoints()
	win.close:ClearAllPoints()
	if kind == "book" then
		win:SetSize(BOOK_W, BOOK_H)
		-- Title on the left page; the text runs on the right page.
		titleFS:SetPoint("TOPLEFT", 30, -60); titleFS:SetPoint("TOPRIGHT", win, "TOP", -24, -60)
		metaFS:SetPoint("TOP", titleFS, "BOTTOM", 0, -12); metaFS:SetWidth(BOOK_W / 2 - 60)
		body:SetPoint("TOPLEFT", win, "TOP", 24, -34); body:SetPoint("BOTTOMRIGHT", -40, 50)
		body:SetTextWidth(BOOK_W / 2 - 64)
		leftBody:ClearAllPoints(); leftBody:SetPoint("TOPLEFT", 30, -34); leftBody:SetPoint("BOTTOMRIGHT", win, "BOTTOM", -34, 50)
		leftBody:SetTextWidth(BOOK_W / 2 - 64); leftBody.text:SetTextColor(0.18, 0.1, 0.02)
		win.prev:ClearAllPoints(); win.prev:SetPoint("BOTTOMLEFT", 24, 16)
		win.next:ClearAllPoints(); win.next:SetPoint("BOTTOMRIGHT", -24, 16)
		win.numL:ClearAllPoints(); win.numL:SetPoint("BOTTOM", win, "BOTTOMLEFT", BOOK_W / 4, 24)
		win.numR:ClearAllPoints(); win.numR:SetPoint("BOTTOM", win, "BOTTOMRIGHT", -BOOK_W / 4, 24)
		titleFS:SetTextColor(0.25, 0.12, 0); metaFS:SetTextColor(0.35, 0.22, 0.1); text:SetTextColor(0.18, 0.1, 0.02)
		win.close:SetPoint("TOPRIGHT", 4, 4)
	elseif kind == "scroll" then
		win:SetSize(SCROLL_W, SCROLL_H)
		titleFS:SetPoint("TOPLEFT", 40, -40); titleFS:SetPoint("TOPRIGHT", -40, -40)
		metaFS:SetPoint("TOP", titleFS, "BOTTOM", 0, -6); metaFS:SetWidth(SCROLL_W - 80)
		body:SetPoint("TOP", metaFS, "BOTTOM", 0, -12); body:SetPoint("LEFT", 44, 0); body:SetPoint("BOTTOMRIGHT", -52, 44)
		body:SetTextWidth(SCROLL_W - 96)
		titleFS:SetTextColor(0.25, 0.12, 0); metaFS:SetTextColor(0.35, 0.22, 0.1); text:SetTextColor(0.18, 0.1, 0.02)
		win.close:SetPoint("TOPRIGHT", 6, 6)
	elseif kind == "box" or kind == "letter" then
		win:SetSize(BOX_W, BOX_H)
		titleFS:SetPoint("TOPLEFT", 28, -26); titleFS:SetPoint("TOPRIGHT", -28, -26)
		metaFS:SetPoint("TOP", titleFS, "BOTTOM", 0, -6); metaFS:SetWidth(BOX_W - 56)
		body:SetPoint("TOP", metaFS, "BOTTOM", 0, -12); body:SetPoint("LEFT", 28, 0); body:SetPoint("BOTTOMRIGHT", -36, 22)
		body:SetTextWidth(BOX_W - 64)
		titleFS:SetTextColor(0.25, 0.12, 0); metaFS:SetTextColor(0.35, 0.22, 0.1); text:SetTextColor(0.18, 0.1, 0.02)
		win.close:SetPoint("TOPRIGHT", 2, 2)
	else
		win:SetSize(STONE_W, STONE_H)
		titleFS:SetPoint("TOPLEFT", 30, -40); titleFS:SetPoint("TOPRIGHT", -30, -40)
		metaFS:SetPoint("TOP", titleFS, "BOTTOM", 0, -6); metaFS:SetWidth(STONE_W - 60)
		body:SetPoint("TOP", metaFS, "BOTTOM", 0, -12); body:SetPoint("LEFT", 34, 0); body:SetPoint("BOTTOMRIGHT", -42, 26)
		body:SetTextWidth(STONE_W - 76)
		titleFS:SetTextColor(0.12, 0.12, 0.13); metaFS:SetTextColor(0.2, 0.2, 0.22); text:SetTextColor(0.1, 0.1, 0.11)
		win.close:SetPoint("TOPRIGHT", 4, -12)
	end
end

-- Open a piece in the shelf reader. kind: "book", "scroll", "tablet", "box" (a trinket) or "letter" (no animation for those two).
function MLL.OpenReader(e, kind)
	if not win then Build(); win.Layout = Layout end
	kind = kind or "book"
	win.kind = kind
	win:SetAlpha(1)
	Place(kind)
	local c = MLL.CAT[e.c] or MLL.CAT.other
	titleFS:SetText(MLL.WantedTitle(e, 16))
	if MLL.MarkRead then MLL.MarkRead(e) end
	local readLine = MLL.ReadLine and MLL.ReadLine(e.k)
	metaFS:SetText(c.name .. ((MLL.FindLines and MLL.FindLines(e.k)[1]) and ("\n" .. MLL.FindLines(e.k)[1]) or "")
		.. (readLine and ("\n" .. readLine) or "")
		.. ((e.c == "wanted" and MLL.WantedKilledLine(e)) and ("\n" .. MLL.WantedKilledLine(e)) or ""))
	if kind == "book" then
		pages = MLL.ReadablePages(e)
		spread = 0
		win.spreads = 1 + math.ceil(math.max(0, #pages - 1) / 2)
		ShowSpread()
	else
		text:SetText(MLL.ReadableText(e))
	end
	body:SetVerticalScroll(0)
	win:Show(); win:Raise()
	if MLL.db.settings.readerAnim and kind ~= "box" and kind ~= "letter" then
		anim = { t = 0 }
		win:Layout(0)
	else
		anim = nil
		win:Layout(1)
	end
end
