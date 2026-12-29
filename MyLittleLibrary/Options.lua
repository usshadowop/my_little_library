--[[
	Options.lua: the settings, in two places that show the same values (the owner's standard,
	wow_addon_notes research/OPTIONS-MENUS.md):
	  1. the addon's own settings window, opened by the cog next to the library window's X;
	  2. a page under Game Menu > Options > AddOns > My Little Library.
	Both are built from the one list below and read and write MyLittleLibraryDB.settings.
	[source] Settings API read on the forever branch of Gethe/wow-ui-source; not yet seen in game.
]]

local _, MLL = ...

local function S() return MLL.db.settings end

-- Each option: label, tooltip, get, set (set also applies the change).
local OPTIONS = {
	{ header = "Windows" },
	{ key = "scale", label = "Window size", slider = { min = 0.7, max = 1.5, step = 0.05 },
	  tip = "Make the library, bookshelf and reader windows larger or smaller. 100% is the normal size.",
	  get = function() return S().scale or 1 end,
	  set = function(v) S().scale = v; if MLL.ApplyScale then MLL.ApplyScale() end end },
	{ key = "shelfDefault", label = "Open the bookshelf by default",
	  tip = "/mll and the minimap button open the bookshelf instead of the library window. The bookshelf then has a Library button to open the list.",
	  get = function() return S().shelfDefault end,
	  set = function(v) S().shelfDefault = v; if MLL.UpdateShelfLibraryButton then MLL.UpdateShelfLibraryButton() end end },
	{ header = "Reading" },
	{ key = "useMaterials", label = "Page backgrounds from the game",
	  tip = "Show each piece on the background the game uses for it: parchment, stone, marble, bronze, silver.",
	  get = function() return S().useMaterials end,
	  set = function(v) S().useMaterials = v; MLL.Changed() end },
	{ key = "paginate", label = "Show entries with original pagination",
	  tip = "Off: a book with several pages reads as one scrolling text. On: one page at a time, with Prev and Next.",
	  get = function() return S().paginate end,
	  set = function(v) S().paginate = v; MLL.Changed() end },
	{ key = "readerAnim", label = "Animate the shelf reader",
	  tip = "When you click a piece on the bookshelf or scroll wall, the book opens, the scroll unrolls or the tablet rises. Off: it appears at once.",
	  get = function() return S().readerAnim end,
	  set = function(v) S().readerAnim = v end },
	{ key = "readMarks", label = "Red check on read pieces",
	  tip = "A small red check on every piece on the bookshelf and in the library list that you have opened in the reader or the library window. An opened piece always says when you first read it.",
	  get = function() return S().readMarks end,
	  set = function(v) S().readMarks = v; if MLL.RefreshReadMarks then MLL.RefreshReadMarks() end end },
	{ key = "autoPages", label = "Turn pages automatically",
	  tip = "When you open a book, turn through every page so the whole text is kept. When this is off, only the pages you turn to yourself are kept.",
	  get = function() return S().autoPages end,
	  set = function(v) S().autoPages = v end },
	{ key = "skipLetters", label = "Skip letters from players",
	  tip = "Do not keep mail written by other players.",
	  get = function() return S().skipLetters end,
	  set = function(v) S().skipLetters = v end },
	{ key = "popup", label = "Pop-up when a piece is found",
	  tip = "Show \"Logged to My Little Library\" in the middle of the screen when something new goes into the library.",
	  get = function() return S().popup end,
	  set = function(v) S().popup = v end },
	{ key = "announce", label = "Announce finds in chat",
	  tip = "A line in your own chat window when something new goes into the library. Only you see it.",
	  get = function() return S().announce end,
	  set = function(v) S().announce = v end },
	{ key = "ownTextOnly", label = "Only text read in game",
	  tip = "Hide the page text and tooltip lines that came with the addon from outside sources (Wowhead's WoW Forever pages, the CMaNGOS database and the game's item database). Pieces then show only what you have read yourself in game. Nothing you have read is removed.",
	  get = function() return S().ownTextOnly end,
	  set = function(v) S().ownTextOnly = v; MLL.ApplyOwnTextOnly(); MLL.Changed() end },
	{ header = "Collecting" },
	{ key = "questItems", label = "Keep quest items and readable items",
	  tip = "Quest items with lore on their tooltip, and every item you can read.",
	  get = function() return S().questItems end,
	  set = function(v) S().questItems = v; if MLL.Rescan then MLL.Rescan() end end },
	{ key = "keepMail", label = "Keep letters from the mailbox",
	  tip = "Letters that people of Azeroth and holiday events send you, such as Greatfather Winter, are kept when you open them at a mailbox. Mail from other players and the auction house is never kept.",
	  get = function() return S().keepMail end,
	  set = function(v) S().keepMail = v end },
	{ key = "allFlavor", label = "Keep every item with flavour text",
	  tip = "Also keep other items with a quoted flavour line. Many vendor and junk items have one.",
	  get = function() return S().allFlavor end,
	  set = function(v) S().allFlavor = v; if MLL.Rescan then MLL.Rescan() end end },
	{ key = "perCharacter", label = "Show only books on this character",
	  tip = "On: the library, bookshelf and map count only what this character has found. Pieces only your other characters found count as not found yet. Off: a piece found on any of your characters shows on all of them. Nothing is deleted either way.",
	  get = function() return S().perCharacter end,
	  set = function(v) S().perCharacter = v; MLL.Changed() end },
	{ header = "Spoilers" },
	{ key = "spoilerFree", label = "Spoiler free", big = true,
	  tip = "Hide everything about pieces you have not found yet: their names, where they are, and their markers on the map. While this is on, the options below it are greyed out.",
	  get = function() return S().spoilerFree end,
	  set = function(v) S().spoilerFree = v; MLL.Changed() end },
	{ key = "hideMissingNames", label = "Hide pieces not found yet", spoiler = true,
	  tip = "List only the pieces you have found. Each heading still shows found / total.",
	  get = function() return S().hideMissingNames end,
	  set = function(v) S().hideMissingNames = v; MLL.Changed() end },
	{ key = "hideMissingPlaces", label = "Hide locations of undiscovered entries", spoiler = true,
	  tip = "In the library, do not show where a piece you have not found is: no zone, coordinates, hint or waypoint.",
	  get = function() return S().hideMissingPlaces end,
	  set = function(v) S().hideMissingPlaces = v; MLL.Changed() end },
	{ key = "mapMissing", label = "Hide missing lore items on the map", spoiler = true,
	  tip = "Leave pieces you have not found yet off the world map. Off: they are marked, so you can go looking for them.",
	  get = function() return not S().map.showMissing end,
	  set = function(v) S().map.showMissing = not v; MLL.Changed() end },
	{ header = "Map" },
	{ key = "mapEnabled", label = "Show lore on the world map",
	  tip = "Markers for lore pieces on the world map: counts per continent and zone, and exact spots when zoomed in.",
	  get = function() return S().map.enabled end,
	  set = function(v) S().map.enabled = v; MLL.Changed() end },
	{ key = "mapFound", label = "Show found pieces",
	  tip = "Include pieces you have already found on the world map.",
	  get = function() return S().map.showFound end,
	  set = function(v) S().map.showFound = v; MLL.Changed() end },
	{ key = "minimap", label = "Show the minimap button",
	  tip = "A book button on the minimap edge: left-click opens the library, right-click changes the map detail.",
	  get = function() return not S().minimap.hide end,
	  set = function(v) S().minimap.hide = not v; if MLL.UpdateMinimap then MLL.UpdateMinimap() end end },
}

local DEFAULT_OF = { scale = 1, shelfDefault = false, spoilerFree = true, ownTextOnly = false, useMaterials = true, paginate = false, readerAnim = true, readMarks = false, autoPages = false, skipLetters = true, announce = true, popup = false, questItems = true, keepMail = true,
	allFlavor = false, perCharacter = false, hideMissingNames = false, hideMissingPlaces = false, mapEnabled = true, mapFound = true,
	mapMissing = false, minimap = true }

-- Both places (the cog window and the Options > AddOns page) are built by the same code below,
-- so they always show the same settings, in the same order and sections, with the same "?" help.
local sets = {}      -- one table of check buttons (key -> button) per place

local function Refresh()
	for _, boxes in ipairs(sets) do
		for _, o in ipairs(OPTIONS) do
			local b = o.key and boxes[o.key]
			if b and o.slider then b:SetValue(o.get()) elseif b then b:SetChecked(o.get() and true or false) end
			if b and o.spoiler then
				-- greyed out while "Spoiler free" is on
				local on = not S().spoilerFree
				b:SetEnabled(on)
				if b.text then b.text:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5) end
			end
		end
	end
end

MLL.OnChange(function() Refresh() end)

local function Apply(o, v)
	o.set(v)
	Refresh()
end

local function Help(owner, o)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(o.label, 1, 1, 1)
	GameTooltip:AddLine(o.tip, nil, nil, nil, true)
	GameTooltip:Show()
end

-- Section headers, tick boxes and "?" icons into parent, starting at y; returns the y below them.
local function BuildControls(parent, x, y)
	local boxes = {}
	for _, o in ipairs(OPTIONS) do
		if o.header then
			local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			h:SetPoint("TOPLEFT", x - 4, y - 4)
			h:SetText(o.header)
			y = y - 24
		elseif o.slider then
			-- A slider: the label and value above, a plain bar with a gold thumb below.
			local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			fs:SetPoint("TOPLEFT", x + 4, y - 4)
			local sl = CreateFrame("Slider", nil, parent)
			sl:SetOrientation("HORIZONTAL")
			sl:SetSize(200, 16)
			sl:SetPoint("TOPLEFT", x + 6, y - 20)
			sl:SetMinMaxValues(o.slider.min, o.slider.max)
			sl:SetValueStep(o.slider.step)
			if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
			local bar = sl:CreateTexture(nil, "BACKGROUND")
			bar:SetColorTexture(0.15, 0.12, 0.08, 1)
			bar:SetPoint("LEFT"); bar:SetPoint("RIGHT"); bar:SetHeight(6)
			sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
			local function Show(v) fs:SetText(string.format("%s: %d%%", o.label, math.floor(v * 100 + 0.5))) end
			sl:SetScript("OnValueChanged", function(self, v, user)
				v = math.floor(v / o.slider.step + 0.5) * o.slider.step
				Show(v)
				if user ~= false and math.abs(v - o.get()) > 0.001 then o.set(v) end
			end)
			sl:SetValue(o.get()); Show(o.get())
			if o.tip then
				local q = CreateFrame("Button", nil, parent)
				q:SetSize(14, 14)
				q:SetPoint("LEFT", fs, "RIGHT", 4, 0)
				q:SetNormalTexture("Interface\\Common\\help-i")
				q:SetHighlightTexture("Interface\\Common\\help-i", "ADD")
				q:SetScript("OnEnter", function(self) Help(self, o) end)
				q:SetScript("OnLeave", GameTooltip_Hide)
			end
			boxes[o.key] = sl
			y = y - 44
		else
			-- "Spoiler free" is a big box; the options it covers sit indented under it
			local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
			cb:SetSize(o.big and 30 or 24, o.big and 30 or 24)
			cb:SetPoint("TOPLEFT", x + (o.spoiler and 18 or 0), y)
			local fs = cb:CreateFontString(nil, "OVERLAY", o.big and "GameFontNormalLarge" or "GameFontHighlightSmall")
			fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
			fs:SetText(o.label)
			cb.text = fs
			cb:SetScript("OnClick", function(self) Apply(o, self:GetChecked() and true or false) end)
			if o.tip then
				-- A "?" after the label: hover it for what the option does.
				local q = CreateFrame("Button", nil, parent)
				q:SetSize(14, 14)
				q:SetPoint("LEFT", fs, "RIGHT", 4, 0)
				q:SetNormalTexture("Interface\\Common\\help-i")
				q:SetHighlightTexture("Interface\\Common\\help-i", "ADD")
				q:SetScript("OnEnter", function(self) Help(self, o) end)
				q:SetScript("OnLeave", GameTooltip_Hide)
				cb:SetScript("OnEnter", function(self) Help(self, o) end)
				cb:SetScript("OnLeave", GameTooltip_Hide)
			end
			boxes[o.key] = cb
			y = y - (o.big and 32 or 24)
		end
	end
	sets[#sets + 1] = boxes
	return y
end

-- A hidden switch: three quick clicks on the title with the version number turn the
-- "show everything" preview on or off (MLL.ToggleShowAll in Core.lua).
local titles = {}
local function TripleClick(parent, fs)
	titles[#titles + 1] = fs
	local b = CreateFrame("Button", nil, parent)
	b:SetAllPoints(fs)
	local clicks, last = 0, 0
	b:SetScript("OnClick", function()
		local now = GetTime()
		clicks = (now - last < 0.5) and clicks + 1 or 1
		last = now
		if clicks >= 3 then clicks = 0; MLL.ToggleShowAll() end
	end)
end
function MLL.OnShowAll()
	for _, fs in ipairs(titles) do
		local base = fs:GetText():gsub("  |cffff4040DEBUG: showing all|r", "")
		fs:SetText(base .. (MLL.showAll and MLL.DEBUG_TAG or ""))
	end
end

-- A scroll frame on parent holding the controls (anchor it yourself); returns it and the list's height.
local function Scrolling(parent, x, y)
	local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	local content = CreateFrame("Frame", nil, sf)
	content:SetSize(300, 10)
	sf:SetScrollChild(content)
	local h = -BuildControls(content, x, y) + 8
	content:SetHeight(h)
	sf:SetScript("OnSizeChanged", function(self, w) if w and w > 0 then content:SetWidth(w) end end)
	return sf, h
end

-------------------------------------------------------------------------------
-- 1. The addon's own settings window
-------------------------------------------------------------------------------

local win
local function BuildWindow()
	win = CreateFrame("Frame", "MyLittleLibrarySettings", UIParent, "BasicFrameTemplateWithInset")
	win:SetSize(360, 120)
	win:SetPoint("CENTER", 300, 0)
	win:SetFrameStrata("FULLSCREEN_DIALOG") -- above the library window
	win:SetToplevel(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	win:SetClampedToScreen(true)
	tinsert(UISpecialFrames, "MyLittleLibrarySettings")
	local title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOP", 0, -6)
	title:SetText("My Little Library: settings  |cff999999v" .. MLL.VERSION .. "|r")
	TripleClick(win, title)
	-- The options sit in a scroll frame, so the window never runs off the screen (notes S17):
	-- it is as tall as the list, but at most 85% of the screen's height, and scrolls past that.
	local sf, listH = Scrolling(win, 18, -4)
	sf:SetPoint("TOPLEFT", 4, -28)
	sf:SetPoint("BOTTOMRIGHT", -28, 8)
	local function FitHeight()
		win:SetHeight(math.min(listH + 28 + 12, math.floor(UIParent:GetHeight() * 0.85)))
	end
	FitHeight()
	win:SetScript("OnShow", function() FitHeight(); Refresh() end)
	win:Hide()
end
function MLL.ToggleSettings()
	if not win then BuildWindow() end
	if win:IsShown() then win:Hide() else win:Show() end
end

-- The cog by the X of a window (the library window calls this when it is built).
function MLL.AddCog(frame)
	local cog = CreateFrame("Button", nil, frame)
	cog:SetSize(16, 16)
	if frame.CloseButton then
		cog:SetPoint("RIGHT", frame.CloseButton, "LEFT", -4, 0) -- a 4 px gap from the X
	else
		cog:SetPoint("TOPRIGHT", -26, -5)
	end
	-- Our own yellow gear (media\Gear.tga, drawn by tools/make_gear.py), the settings icon for all the owner's addons.
	cog:SetNormalTexture([[Interface\AddOns\MyLittleLibrary\media\Gear]])
	cog:SetHighlightTexture([[Interface\AddOns\MyLittleLibrary\media\Gear]], "ADD")
	cog:GetHighlightTexture():SetAlpha(0.4)
	cog:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Options"); GameTooltip:Show()
	end)
	cog:SetScript("OnLeave", GameTooltip_Hide)
	cog:SetScript("OnClick", MLL.ToggleSettings)
	return cog
end

-------------------------------------------------------------------------------
-- 2. The page under Options > AddOns
-------------------------------------------------------------------------------

function MLL.SetupOptions()
	if MLL.settingsCategory or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local ok, err = pcall(function()
		-- A canvas page (our own frame) so it can carry the section headers and "?" icons.
		local page = CreateFrame("Frame")
		local title = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		title:SetPoint("TOPLEFT", 16, -16)
		title:SetText("My Little Library  |cff999999v" .. MLL.VERSION .. "|r")
		TripleClick(page, title)
		-- Scrolls when the Options panel is shorter than the list (notes S17).
		local sf = Scrolling(page, 22, -4)
		sf:SetPoint("TOPLEFT", 0, -46)
		sf:SetPoint("BOTTOMRIGHT", -28, 8)
		page.OnRefresh = Refresh
		page:SetScript("OnShow", Refresh)
		page.OnDefault = function()
			for _, o in ipairs(OPTIONS) do
				if o.key and DEFAULT_OF[o.key] ~= nil then o.set(DEFAULT_OF[o.key]) end
			end
			Refresh()
		end
		local category = Settings.RegisterCanvasLayoutCategory(page, "My Little Library")
		Settings.RegisterAddOnCategory(category)
		MLL.settingsCategory = category
	end)
	if not ok then MLL.Print("Could not add the AddOns settings page: " .. tostring(err)) end
end
function MLL.OpenSettingsPage()
	if MLL.settingsCategory and Settings and Settings.OpenToCategory then
		Settings.OpenToCategory(MLL.settingsCategory:GetID())
	else
		MLL.ToggleSettings()
	end
end
