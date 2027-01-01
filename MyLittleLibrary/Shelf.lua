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
local mode = "books"   -- "books" (the bookshelf), "scrolls", "trinkets", "letters", "stones", "maps" or "wanted" (the wanted board)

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

-- Holiday books get their own look on the shelf: a festive colour, gold bands and a small picture
-- at the top of the spine (media\Holly, tools/make_holly.py).
-- Special covers picked by Jon (21 Dec 2026) from the cover picker; art drawn by tools/make_covers.py.
-- Each may give a colour, band colours, a picture at the top (art) and pictured bands (bandArt);
-- what it leaves out stays the usual design.
local COVER_0 = { color = { 0.10, 0.42, 0.23 }, bands = { 0.56, 0.88, 0.66 } }
local COVER_1 = { color = { 0.12, 0.37, 0.53 }, bandArt = [[Interface\AddOns\MyLittleLibrary\media\Band_Rope]] }
local COVER_2 = { color = { 0.36, 0.07, 0.06 }, bandArt = [[Interface\AddOns\MyLittleLibrary\media\Band_Scales]] }
local COVER_3 = { color = { 0.43, 0.42, 0.39 }, art = [[Interface\AddOns\MyLittleLibrary\media\Cover_TitanRune]], bandArt = [[Interface\AddOns\MyLittleLibrary\media\Band_RuneStrip]] }
local COVER_4 = { color = { 0.48, 0.16, 0.12 }, bandArt = [[Interface\AddOns\MyLittleLibrary\media\Band_Checker]] }
local COVER_5 = { color = { 0.18, 0.42, 0.23 }, bandArt = [[Interface\AddOns\MyLittleLibrary\media\Band_Zigzag]] }
local COVER_6 = { color = { 0.54, 0.42, 0.17 }, art = [[Interface\AddOns\MyLittleLibrary\media\Cover_Gear]], bandArt = [[Interface\AddOns\MyLittleLibrary\media\Band_Cogs]] }
local COVER_7 = { color = { 0.91, 0.85, 0.63 }, bands = { 0.78, 0.63, 0.25 } }
local COVER_8 = { color = { 0.16, 0.16, 0.19 } }
local COVER_9 = { art = 134075, artCrop = true }
local COVER_10 = { color = { 0.11, 0.35, 0.44 }, art = [[Interface\AddOns\MyLittleLibrary\media\Cover_Anchor]] }
local COVER_11 = { color = { 0.23, 0.12, 0.28 }, bands = { 0.56, 0.88, 0.35 } }
local COVER_12 = { color = { 0.10, 0.16, 0.29 }, bands = { 0.62, 0.82, 1.00 } }
local COVER_13 = { color = { 0.14, 0.27, 0.43 }, bands = { 0.81, 0.91, 1.00 } }
-- (bandArtTop: a different picture for the top band; bandH: taller bands)
local COVER_LICH = { color = { 0.12, 0.24, 0.36 }, bandH = 16, bandArt = [[Interface\AddOns\MyLittleLibrary\media\Band_Frostmourne]] }
local FESTIVE = {
	["item:17735"] = { color = { 0.62, 0.06, 0.07 }, bands = { 0.95, 0.78, 0.32 }, art = [[Interface\AddOns\MyLittleLibrary\media\Holly]] }, -- The Feast of Winter Veil
	-- the four Green Hills of Stranglethorn chapters bound together (below): green, with a thorny vine
	-- and a leaf in place of the top and bottom bands
	["greenhills:bound"] = { color = { 0.12, 0.36, 0.14 }, bands = { 0.62, 0.42, 0.20 }, bandArt = [[Interface\AddOns\MyLittleLibrary\media\ThornBand]] },
	-- The Birth of the Lich King: frost blue, Frostmourne with icicles as both bands
	["The Birth of the Lich King"] = COVER_LICH,
	-- The Emerald Dream: emerald, pale green bands
	["item:18364"] = COVER_0,
	-- Nat Pagle's guide: sea blue, rope bands
	["item:18229"] = COVER_1,
	-- Dragon slaying: dark red, dragon-scale bands
	["item:18401"] = COVER_2,
	-- Mythology of the Titans: titan grey, gold rune bands and a titan rune
	["item:5536"] = COVER_3,
	-- Cookbooks: tablecloth bands
	["item:5428"] = COVER_4,
	["item:18358"] = COVER_4,
	-- Troll lore: jungle green, zigzag bands
	["item:3899"] = COVER_5,
	["LIB:The Lessons of Ta'zo"] = COVER_5,
	-- Gnome engineering: brass, cog bands and a gear
	["LIB:Rumi of Gnomeregan: The Collected Works"] = COVER_6,
	["item:227285"] = COVER_6,
	["item:10789"] = COVER_6,
	-- The eight Librams: bright holy gold
	["item:11733"] = COVER_7,
	["item:18333"] = COVER_7,
	["item:18334"] = COVER_7,
	["item:18332"] = COVER_7,
	["item:11736"] = COVER_7,
	["item:11732"] = COVER_7,
	["item:11734"] = COVER_7,
	["item:11737"] = COVER_7,
	-- Undead studies: grave-dark cover, usual bands
	["LIB:Necromancy 101"] = COVER_8,
	["LIB:Scourge: Undead Menace or Misunderstood?"] = COVER_8,
	["item:5861"] = COVER_8,
	-- Demon books: usual cover and bands, the game's Soul Shard icon on top
	["LIB:Demons and You"] = COVER_9,
	["LIB:A Luddite's Guide to Caring for Your Demonic Pet"] = COVER_9,
	-- Tidesages: sea teal, usual bands, an anchor
	["LIB:Legends of the Tidesages"] = COVER_10,
	-- Venomous Journeys: dark violet, venom-green bands
	["LIB:Venomous Journeys"] = COVER_11,
	-- Wisp Rituals and You: night blue, pale bands
	["item:267307"] = COVER_12,
	-- Frost Shock and You: icy blue, frost-white bands
	["item:18363"] = COVER_13,
}

-- Green Hills of Stranglethorn (Jon, 21 Dec 2026): the chapters stand on the bookshelf one by one until
-- all four are found; then they, and the finished book if found, become one large book of that name,
-- green with thorny vines (media\ThornBand, tools/make_thorns.py), that reads chapter after chapter.
local GH_CHAPTERS = { "item:2756", "item:2757", "item:2758", "item:2759" }
local GH_BOOK = "item:2755"
local ghBound = { k = "greenhills:bound", n = "Green Hills of Stranglethorn", c = "quest" }
local function GreenHillsBound()
	local parts = {}
	for i, k in ipairs(GH_CHAPTERS) do
		local e = MLL.byKey[k]
		if not (e and MLL.IsFound(k)) then return nil end
		parts[i] = e
	end
	ghBound.c = parts[1].c
	ghBound.parts = parts
	return ghBound
end

local function SpineColor(e)
	if FESTIVE[e.k] and FESTIVE[e.k].color then return FESTIVE[e.k].color end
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
local TextLength
function TextLength(e)
	local n = 0
	if e.parts then
		for _, p in ipairs(e.parts) do n = n + TextLength(p) end
		return n
	end
	local t = MLL.db.texts[e.k]
	if t and t.pages then for _, p in pairs(t.pages) do n = n + #p end end
	if n == 0 and MLL.TEXT and MLL.TEXT[e.k] then for _, p in ipairs(MLL.TEXT[e.k]) do n = n + #p end end
	return n
end

-- A piece with only a tooltip line (a flavour quote) and no pages to read.
local function Flavor(e)
	local t = MLL.db.texts[e.k]
	return (t and t.flavor) or (MLL.FLAVOR and MLL.FLAVOR[e.k])
end
local function TooltipOnly(e)
	if e.parts then return false end
	return TextLength(e) == 0 and Flavor(e) ~= nil
end
-- No pages to open: only a tooltip line, or no text at all yet.
local function NothingToOpen(e)
	return not e.parts and TextLength(e) == 0
end

-- Book, scroll (notes, letters, fortunes), stone tablet (plaques, stones, carved markers) or trinket
-- (an odd object such as an apple, a pendant or a relic). Items take their shape from their icon
-- (MLL.SHAPE, made by tools/gen_text.py); world objects go by category and name.
local function BaseShape(e)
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
	-- An item the bundled data does not know (kept in game, like Student Fodder): its icon decides.
	-- Paper and stone icons (DataIcons.lua, tools/gen_icon_shapes.py) keep their shape; anything else
	-- (food, a pendant, a head) is a trinket (Jon, 21 Dec 2026).
	local id = e.i or tonumber(e.k:match("^item:(%d+)$")) or (t and t.itemID)
	if type(id) == "number" and C_Item and C_Item.GetItemInfoInstant then
		local icon = select(5, C_Item.GetItemInfoInstant(id))
		if icon then return (MLL.ICON_SHAPE and MLL.ICON_SHAPE[icon]) or "trinket" end
	end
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

-- Jon's rules (14 Dec), on top of the icon:
--   a name with the word "map" (or a map in its tooltip line) goes on the map wall;
--   a name with "page" or "note" (one, not "notes"), a tooltip line that calls a paper a page or
--   note, and the clues to Sander's treasure go in the letter box as a loose page, not an envelope;
--   a scroll that speaks of leather or hide is drawn as a leather scroll;
--   the Crystallized Note stays a trinket.
local function Has(s, w) return s and s:lower():find("%f[%a]" .. w .. "%f[%A]") ~= nil end

-- The game picture a piece's pages show, if any (Interface\Pictures\...).
local function PictureOf(e)
	local t = MLL.db.texts[e.k]
	local src = (t and t.pages and next(t.pages)) and t.pages or (MLL.TEXT and MLL.TEXT[e.k])
	if not src then return nil end
	for _, p in pairs(src) do
		local path = p:match('<[Ii][Mm][Gg][^>]-[Ss][Rr][Cc]%s*=%s*["\']([^"\']+)')
		if path then return path end
	end
end

-- A piece whose pages are nothing but a picture (the Faded Photograph, a portrait).
local function PictureOnly(e)
	local t = MLL.db.texts[e.k]
	local src = (t and t.pages and next(t.pages)) and t.pages or (MLL.TEXT and MLL.TEXT[e.k])
	if not src then return false end
	local pic = false
	for _, p in pairs(src) do
		if p:find("<[Ii][Mm][Gg]") then pic = true end
		if p:gsub("<[^>]*>", ""):find("%S") then return false end -- any words: not just a picture
	end
	return pic
end

-- Pieces the stone rule put in the stone hall that are not carved stone (Jon, 14 Dec): objects,
-- bones and keepsakes go to the trinket shelf; a bound compendium goes to the bookshelf.
local NOT_STONE = {
	["Model 4711-FTZ Power Source"] = "trinket", ["The Eye of Divinity"] = "trinket", ["Fel-Tainted Rock"] = "trinket",
	["Fossilized Egg"] = "trinket", ["Saurial Egg"] = "trinket", ["Highborne Astrolabe"] = "trinket",
	["Pet Fish"] = "trinket", ["Roc Talon"] = "trinket", ["Pteradon Skeleton"] = "trinket", ["Sparkle"] = "trinket",
	["Toothgnasher's Skeleton"] = "trinket", ["The Skull of Tyrannistrasz"] = "trinket", ["Uldaman Relics"] = "trinket",
	["Horde Catapult"] = "trinket", ["Of Love and Family"] = "trinket",
	["Nostro's Compendium of Dragon Slaying"] = "book",
}

-- World objects moved to the trinket shelf have no item icon of their own; without this they would
-- wear their category's stone tablet icon. Game icons that fit the object.
local OBJECT_ICON = {
	["The Skull of Tyrannistrasz"] = "INV_Misc_Bone_HumanSkull_01", ["Pteradon Skeleton"] = "INV_Misc_Bone_01",
	["Toothgnasher's Skeleton"] = "INV_Misc_Bone_01", ["Roc Talon"] = "INV_Misc_MonsterClaw_04",
	["Fossilized Egg"] = "INV_Egg_01", ["Saurial Egg"] = "INV_Egg_01", ["Pet Fish"] = "INV_Misc_Fish_02",
	["Highborne Astrolabe"] = "INV_Misc_Spyglass_02", ["Uldaman Relics"] = "INV_Misc_Idol_02",
	["Horde Catapult"] = "INV_Misc_Wrench_01", ["Sparkle"] = "INV_Misc_Gem_Pearl_04",
	["Skeletal Remains of Telmius Dreamseeker"] = "INV_Misc_Bone_01",
}
-- The audio crystals of Zephras Isle and Un'Goro's crystal pylons.
for _, n in ipairs({ "On the Shal'nan", "The Shal'nan's Abdication", "The Sky-Touched Mystery", "On the Windlord",
	"The Rebellion In Eldre'Thalas, Part 1", "The Rebellion In Eldre'Thalas, Part 2",
	"The Rebellion In Eldre'Thalas, Part 3", "The Rebellion In Eldre'Thalas, Part 4",
	"Northern Crystal Pylon", "Eastern Crystal Pylon", "Western Crystal Pylon" }) do
	OBJECT_ICON[n] = "INV_Misc_Gem_Crystal_02"
end

-- A pass over every tab (14 Dec): pieces whose icon put them on the wrong shelf. "page" is a loose
-- page in the letter box.
local PLACE = {
	["Fel Tainted Journal"] = "book", ["Baelog's Journal"] = "book", ["Evenshade's Journal"] = "book",
	["Journal of Jandice Barov"] = "book", ["Sam's Tome"] = "book", ["Book"] = "book",
	["A Web of Lies: Debunking Myths and Legends"] = "book", ["Basilisks: Should Petrification be Feared?"] = "book",
	["Legends of the Tidesages"] = "book", ["Mummies: A Guide to the Unsavory Undead"] = "book",
	["Nar'thalas Almanac, Vol. 74"] = "book", ["Secrets of the Dreamers"] = "book", ["Venomous Journeys"] = "book",
	["Runes of the Sorcerer-Kings"] = "book", ["The Lessons of Ta'zo"] = "book",
	["Gnawed on Forearm"] = "trinket", ["Beasts Deck"] = "trinket", ["Elementals Deck"] = "trinket",
	["Portals Deck"] = "trinket", ["Warlords Deck"] = "trinket", ["Wilds Deck"] = "trinket", ["Plagues Deck"] = "trinket",
	["Dunes Deck"] = "trinket", ["Nightmares Deck"] = "trinket", ["Explorers' League Cartographer's Kit"] = "trinket",
	["Parcel of Mail"] = "trinket", ["Waylaid Herbs"] = "trinket", ["Battered Zeppelin Parcel"] = "trinket",
	["Stormwind Armor Marker"] = "trinket", ["Gnome Engineer Membership Card"] = "trinket",
	["Goblin Engineer Membership Card"] = "trinket", ["Valory Family Crest"] = "trinket",
	["Keepsake of Remembrance"] = "trinket", ['Sack of "Picture" Books'] = "trinket",
	["Jaina's Autograph"] = "page", ["Engineering Exchange Ticket"] = "page", ["Seed Voucher"] = "page",
	["iCoke Gift Box Voucher"] = "page", ["Deciphered Warlock Notes"] = "page",
	["Savage Coast Report Bundle"] = "scroll", ["Gordo's Report"] = "trinket", ["Delivery to Mathias"] = "letter",
	["On the Shal'nan"] = "trinket", ["The Shal'nan's Abdication"] = "trinket", ["The Sky-Touched Mystery"] = "trinket",
	["On the Windlord"] = "trinket", ["The Rebellion In Eldre'Thalas, Part 1"] = "trinket",
	["The Rebellion In Eldre'Thalas, Part 2"] = "trinket", ["The Rebellion In Eldre'Thalas, Part 3"] = "trinket",
	["The Rebellion In Eldre'Thalas, Part 4"] = "trinket", ["Northern Crystal Pylon"] = "trinket",
	["Eastern Crystal Pylon"] = "trinket", ["Western Crystal Pylon"] = "trinket",
	["Skeletal Remains of Telmius Dreamseeker"] = "trinket", ["James' Journal"] = "book",
	["Partially Digested Journal"] = "book",
	["Tablet of Kurniya"] = "tablet", ["Tablet of Theka"] = "tablet", ["Stone of Remembrance"] = "tablet",
}

local shapeCache, variantCache = {}, {}
local CRAFT_CLASSES = { [5] = true, [7] = true } -- Enum.ItemClass.Reagent, Enum.ItemClass.Tradegoods
local function IsCraftingItem(e)
	local id = e.i or tonumber(e.k:match("^item:(%d+)$"))
	id = id or (t and t.itemID)
	if type(id) ~= "number" or not (C_Item and C_Item.GetItemInfoInstant) then return false end
	local classID = select(6, C_Item.GetItemInfoInstant(id))
	return classID ~= nil and CRAFT_CLASSES[classID] == true
end

-- Which container of the trinket shelf a piece is kept in, and its section there (CASES): gear says so
-- itself (DataGear.lua), older pieces are listed in DataCases.lua, and gear you had that no list knows
-- goes by the kind of item it is. nil: it stands on the open shelves.
local BY_SLOT = {
	INVTYPE_FINGER = { "jewels", 1 }, INVTYPE_NECK = { "jewels", 2 }, INVTYPE_TRINKET = { "jewels", 3 },
	INVTYPE_SHIELD = { "arms", 4 }, INVTYPE_HEAD = { "clothes", 1 }, INVTYPE_CHEST = { "clothes", 2 },
	INVTYPE_ROBE = { "clothes", 2 }, INVTYPE_BODY = { "clothes", 2 }, INVTYPE_CLOAK = { "clothes", 2 },
	INVTYPE_TABARD = { "clothes", 2 }, INVTYPE_SHOULDER = { "clothes", 2 }, INVTYPE_HAND = { "clothes", 3 },
	INVTYPE_WRIST = { "clothes", 3 }, INVTYPE_WAIST = { "clothes", 3 }, INVTYPE_LEGS = { "clothes", 3 },
	INVTYPE_FEET = { "clothes", 3 }, INVTYPE_BAG = { "clothes", 4 },
}
local BY_WEAPON = { -- Enum.ItemWeaponSubclass
	[0] = { "arms", 2 }, [1] = { "arms", 2 }, [2] = { "arms", 4 }, [3] = { "arms", 4 }, [4] = { "arms", 2 },
	[5] = { "arms", 2 }, [6] = { "arms", 3 }, [7] = { "arms", 1 }, [8] = { "arms", 1 }, [10] = { "arms", 3 },
	[13] = { "arms", 1 }, [14] = { "tools", 2 }, [15] = { "arms", 1 }, [16] = { "arms", 4 }, [17] = { "arms", 3 },
	[18] = { "arms", 4 }, [19] = { "arms", 4 }, [20] = { "tools", 1 },
}
local caseCache = {}
local function CaseOf(e)
	if e.g then return e.g, e.gs end
	local c = caseCache[e.k]
	if c == nil then
		local id = e.i or tonumber(e.k:match("^item:(%d+)$"))
		c = id and MLL.CASE_ITEMS[id]
		if not c and id and e.mine and C_Item and C_Item.GetItemInfoInstant then
			local t = MLL.db and MLL.db.texts[e.k]
			if not (t and t.readable) then
				local _, _, _, slot, _, classID, subID = C_Item.GetItemInfoInstant(id)
				c = classID == 2 and BY_WEAPON[subID] or BY_SLOT[slot or ""]
			end
		end
		caseCache[e.k] = c or false
	end
	if c then return c[1], c[2] end
end

local function Classify(e)
	if e.c == "wanted" then shapeCache[e.k], variantCache[e.k] = "wanted", false; return end
	if e.c == "mail" then shapeCache[e.k], variantCache[e.k] = "letter", false; return end
	if CaseOf(e) then shapeCache[e.k], variantCache[e.k] = "trinket", false; return end -- kept in a container (CASES)
	local base = BaseShape(e)
	local n, fl = e.n, Flavor(e)
	local shape, variant = base, nil
	if base == "tablet" and NOT_STONE[n] then base = NOT_STONE[n]; shape = base end
	if n == "Crystallized Note" or base == "tablet" then
		-- as it is
	elseif Has(n, "map") or ((base == "scroll" or base == "trinket") and Has(fl, "map")) then
		shape = "map"
	elseif n:find("Sander's Treasure") or n:find("Clue to Sander") then
		shape, variant = "letter", "torn"
	elseif Has(n, "page") or Has(n, "note") or ((base == "scroll" or base == "letter") and (Has(fl, "page") or Has(fl, "note"))) then
		shape, variant = "letter", "page"
		local l = (n .. " " .. (fl or "")):lower()
		if l:find("burn") or l:find("charred") or l:find("scorch") or l:find("soot") then variant = "burnt"
		elseif l:find("torn") or l:find("ripped") or l:find("ragged") then variant = "torn" end
	end
	-- A picture on its own is a keepsake: the trinket shelf (a picture in a book, or a map, stays put).
	if shape ~= "book" and shape ~= "map" and shape ~= "tablet" and PictureOnly(e) then shape, variant = "trinket", nil end
	if shape == "scroll" or n:find("^Inscribed Kodo Leather") then
		if Has(n, "leather") or Has(n, "hide") or Has(fl, "leather") or Has(fl, "hide") then shape, variant = "scroll", "leather" end
	end
	local placed = PLACE[n]
	if placed == "page" then shape, variant = "letter", "page"
	elseif placed then shape, variant = placed, (placed == "scroll" and variant == "leather") and "leather" or nil end
	if e.coin then shape, variant = "trinket", nil end -- a wish that speaks of a map is still a coin
	-- Crafting materials (Mild Spices, Cerulean Dye: the game's Trade Goods and Reagent classes) are
	-- trinkets, whatever their name says (Jon, 21 Dec 2026). Readable ones keep their place.
	if shape ~= "trinket" and not e.r and IsCraftingItem(e) then shape, variant = "trinket", nil end
	shapeCache[e.k], variantCache[e.k] = shape, variant or false
end
local function Shape(e)
	if shapeCache[e.k] == nil then Classify(e) end
	return shapeCache[e.k]
end
local function Variant(e)
	if variantCache[e.k] == nil then Classify(e) end
	return variantCache[e.k] or nil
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

MLL.Shape = Shape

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

-- top: room kept clear at the top of the spine (for a holiday picture); the title sits below it.
local function SpineTitle(s, title, w, ht, top, bottom, margin)
	-- top / bottom: room taken at the top and bottom of the spine (a picture, pictured bands);
	-- the title is centred in the room left between them.
	-- margin: room kept free at the ends besides top and bottom: 12 for the plain thin bands, which sit
	-- 10 in from each end; pictured bands are counted in top and bottom already, so only a little.
	top, bottom, margin = top or 0, bottom or 0, margin or 12
	if not measure then measure = child:CreateFontString(nil, "BACKGROUND"); measure:Hide() end
	local long, deep = ht - margin - top - bottom, w - 4
	local lines, size
	for _, fsz in ipairs({ 9, 8, 7 }) do
		size = fsz
		local wid
		-- 4 units to spare on each line: a line that only just fits was drawn cut ("Extreme An...")
		lines, wid = SplitTitle(title, fsz, long - 4)
		if #lines * (fsz + 1.5) <= deep and wid + 4 <= long then break end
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
	-- [game] Measured with /mll shelfdebug on 1.11.9 (Jon's screenshots, 21 Dec 2026): every turned
	-- line, on plain books, pictured covers and pictured bands alike, drew 6-8 screen px (about 5 units
	-- at his UI scale of 1.25) above where it was placed. So every line is placed 5 units lower.
	local NUDGE_Y = -5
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
		-- Shrink the box to the text itself: a turned line in a box wider than its text was drawn
		-- toward the top of the spine instead of centred (Jon's screenshot, 21 Dec 2026).
		-- Measured on the plain (unturned) measuring string, as SplitTitle does: a turned string's own
		-- width can come back short, which cut titles to "Fanta..." on the special covers (Jon, 21 Dec).
		measure:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE"); measure:SetText(l)
		local sw = measure:GetStringWidth() or long
		fs:SetWidth(math.min(long, math.ceil(sw) + 4))
		-- Line 1 is the leftmost (the text runs bottom to top); the block is centred on the spine.
		fs:ClearAllPoints(); fs:SetPoint("CENTER", s, "CENTER", NUDGE + (i - (#lines + 1) / 2) * step, NUDGE_Y - (top - bottom) / 2)
		pcall(fs.SetRotation, fs, math.pi / 2)
		fs:Show()
	end
	for i = #lines + 1, #s.lines do s.lines[i]:Hide() end
	-- Debug view (/mll shelfdebug): a red line down the spine's middle and a cyan line where each text
	-- line is meant to be centred (left to right); a green line across the middle of the room the title
	-- has, and orange lines across its two ends (top to bottom). A screenshot shows how far each title
	-- lands from the green line.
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
		end
		local mid = -(top - bottom) / 2
		local g = Mark(0, 1, 0, 0.9); g:SetPoint("LEFT", s, "LEFT", 0, mid); g:SetPoint("RIGHT", s, "RIGHT", 0, mid); g:SetHeight(1)
		for _, y in ipairs({ mid + long / 2, mid - long / 2 }) do
			local o = Mark(1, 0.5, 0, 0.9); o:SetPoint("LEFT", s, "LEFT", 0, y); o:SetPoint("RIGHT", s, "RIGHT", 0, y); o:SetHeight(1)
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

-- pool, parent: the container window's own; left out, the shelf's.
local function GetSpine(i, pool, parent)
	pool = pool or spines
	local s = pool[i]
	if s then return s end
	s = CreateFrame("Button", nil, parent or child)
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
		GameTooltip:SetText(MLL.WantedTitle(self.entry, 16), 1, 0.82, 0)
		GameTooltip:AddLine((MLL.CAT[self.entry.c] or MLL.CAT.other).name, 0.8, 0.8, 0.8)
		local killed = self.entry.c == "wanted" and MLL.WantedKilledLine(self.entry)
		if killed then GameTooltip:AddLine(killed, 1, 1, 1, true) end
		-- The item's tooltip line (its flavour quote), for every piece that has one.
		local fl = Flavor(self.entry)
		if fl then GameTooltip:AddLine("\"" .. fl:gsub("^\"", ""):gsub("\"$", "") .. "\"", 1, 0.82, 0, true) end
		if self.noRead then
			if not fl and self.entry.c ~= "wanted" then GameTooltip:AddLine("No text for this piece yet", 0.6, 0.6, 0.6) end
			GameTooltip:AddLine("Shift-click to open in the library", 0.5, 0.8, 1)
		else
			GameTooltip:AddLine("Click to read", 0.5, 0.8, 1); GameTooltip:AddLine("Shift-click to open in the library", 0.5, 0.8, 1)
		end
		GameTooltip:Show()
	end)
	s:SetScript("OnLeave", GameTooltip_Hide)
	-- A click opens the piece in the shelf reader (a book opens, a scroll unrolls); shift-click opens the library.
	s:SetScript("OnClick", function(self)
		if self.noRead and not IsShiftKeyDown() then return end -- nothing to read: the tooltip is the whole piece
		local shape = Shape(self.entry)
		if shape == "trinket" then shape = "box" end -- a trinket opens a plain box, no animation
		if shape == "map" or shape == "wanted" then shape = "letter" end -- a map or a poster opens as a plain sheet
		-- a letter opens as a plain sheet of paper
		if IsShiftKeyDown() or not MLL.OpenReader then MLL.ShowEntry(self.entry.parts and self.entry.parts[1] or self.entry)
		else MLL.OpenReader(self.entry, shape) end
	end)
	pool[i] = s
	return s
end

local function GetBoard(i, pool, parent)
	pool, parent = pool or boards, parent or child
	local b = pool[i]
	if b then return b end
	b = { back = parent:CreateTexture(nil, "BACKGROUND", nil, 1), plank = parent:CreateTexture(nil, "BORDER"),
		lip = parent:CreateTexture(nil, "BORDER", nil, 1) }
	Wood(b.back, true)
	Wood(b.plank, false)
	b.lip:SetColorTexture(0.12, 0.07, 0.02, 1)
	pool[i] = b
	return b
end

-- Shelf boards 1 to rows, each usable wide; the rest of the pool is hidden.
local function DrawBoards(rows, usable, pool, parent)
	pool, parent = pool or boards, parent or child
	for r = 1, rows do
		local b = GetBoard(r, pool, parent)
		local top = -(r - 1) * SHELF_H
		b.back:ClearAllPoints(); b.back:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD - 6, top); b.back:SetSize(usable + 12, SHELF_H - BOARD_H)
		b.plank:ClearAllPoints(); b.plank:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD - 10, top - SHELF_H + BOARD_H); b.plank:SetSize(usable + 20, BOARD_H)
		b.lip:ClearAllPoints(); b.lip:SetPoint("TOPLEFT", b.plank, "BOTTOMLEFT"); b.lip:SetSize(usable + 20, 3)
		b.back:Show(); b.plank:Show(); b.lip:Show()
	end
	for r = rows + 1, #pool do pool[r].back:Hide(); pool[r].plank:Hide(); pool[r].lip:Hide() end
end

-- Sections at the bottom of the trinket shelf, each starting a shelf of its own under a small heading
-- (Jon, 21 Dec 2026): trophies taken from beasts and bosses, the capital cities' Midsummer flames, then the
-- Darkmoon Faire's card decks and the wish coins fished up in Dalaran. Deputization papers come last, without a heading.
local DECKS = { ["Beasts Deck"] = true, ["Elementals Deck"] = true, ["Portals Deck"] = true, ["Warlords Deck"] = true,
	["Wilds Deck"] = true, ["Plagues Deck"] = true, ["Dunes Deck"] = true, ["Nightmares Deck"] = true }
local TROPHIES = { ["Hoof of Lakota'mani"] = true, ["Owatanka's Tailspike"] = true, ["Washte Pawne's Feather"] = true,
	["Harvester's Head"] = true, ["Head of Balnazzar"] = true, ["Ursangous's Paw"] = true, ["Shadumbra's Head"] = true,
	["Sharptalon's Claw"] = true, ["Head of Ossirian the Unscarred"] = true, ["Eye of C'Thun"] = true,
	["Heart of Hakkar"] = true, ["Croaky's Head"] = true, ["Elmpaw's Head"] = true, ["Head of Scaldaron"] = true,
	["Halikor's Hoof"] = true, ["Fang of Githyiss"] = true, ["Abominable Head"] = true }
local TRINKET_SECTIONS = {
	{ title = "Trophies (%d)", color = { 0.90, 0.55, 0.40 }, test = function(e) return TROPHIES[e.n] == true end },
	{ title = "Midsummer flames (%d)", color = { 1.00, 0.70, 0.25 }, test = function(e) return e.n:find("^Flame of ") ~= nil end },
	{ title = "Darkmoon decks (%d)", color = { 0.80, 0.62, 1.00 }, test = function(e) return DECKS[e.n] == true end },
	{ title = "Dalaran wish coins (%d)", color = { 1.00, 0.85, 0.40 }, test = function(e) return e.coin == true end },
}
local trinketHeads = {}

-- Four containers on the first board of the trinket shelf (Jon, 31 Dec 2026): a click opens a
-- window of its own beside the shelf (FillCase), with what it holds on boards like the trinket shelf's, sorted
-- into sections; a second click shuts it. One is open at a time. What goes in which: CaseOf. Art: tools/make_cases.py.
local CASES = {
	{ key = "jewels", name = "Jewelry box", art = "Case_Jewels", color = { 1.00, 0.60, 0.75 },
	  sections = { "Rings (%d)", "Necklaces (%d)", "Seals, gems and charms (%d)" } },
	{ key = "arms", name = "Weapon rack", art = "Case_Arms", color = { 0.75, 0.85, 1.00 },
	  sections = { "Swords and daggers (%d)", "Axes, maces and hammers (%d)", "Staves and spears (%d)", "Bows, guns, wands and shields (%d)" } },
	{ key = "tools", name = "Tool box", art = "Case_Tools", color = { 1.00, 0.75, 0.45 },
	  sections = { "Fishing poles (%d)", "Tools and instruments (%d)", "Gadgets (%d)" } },
	{ key = "clothes", name = "Wardrobe", art = "Case_Clothes", color = { 0.75, 0.95, 0.65 },
	  sections = { "Head (%d)", "Chest, back and tabards (%d)", "Hands, belts, legs and boots (%d)", "Bags (%d)" } },
}
local CASE_W, CASE_H = 128, 64
local caseButtons, openCase = {}, nil
local caseWin -- its window
local Refresh, OpenCase -- below

local function ShowCases(counts)
	local gap = (W - 2 * PAD - #CASES * CASE_W) / (#CASES - 1)
	for i, c in ipairs(CASES) do
		local b = caseButtons[i]
		if not b then
			b = CreateFrame("Button", nil, child)
			b:SetSize(CASE_W, CASE_H + 16)
			b:SetPoint("BOTTOMLEFT", child, "TOPLEFT", PAD + (i - 1) * (CASE_W + gap), -SHELF_H + BOARD_H)
			b.art = b:CreateTexture(nil, "ARTWORK")
			b.art:SetPoint("BOTTOM"); b.art:SetSize(CASE_W, CASE_H)
			b.text = b:CreateFontString(nil, "OVERLAY")
			b.text:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
			b.text:SetPoint("TOP", 0, -1)
			b.text:SetTextColor(c.color[1], c.color[2], c.color[3])
			b:SetScript("OnEnter", function(self)
				self.art:SetVertexColor(1.25, 1.25, 1.25)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(c.name, 1, 0.82, 0)
				if self.count == 0 then GameTooltip:AddLine("Nothing in it yet. Gear with a flavor line goes in here when you find it.", 0.8, 0.8, 0.8, true)
				else GameTooltip:AddLine(openCase == c.key and "Click to close" or "Click to open", 0.5, 0.8, 1) end
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", function(self) self.art:SetVertexColor(1, 1, 1); GameTooltip:Hide() end)
			b:SetScript("OnClick", function(self)
				if openCase == c.key then OpenCase(nil) elseif self.count > 0 then OpenCase(c.key) end
				if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
			end)
			caseButtons[i] = b
		end
		b.count = counts[c.key] or 0
		b.art:SetTexture("Interface\\AddOns\\MyLittleLibrary\\media\\" .. c.art .. (openCase == c.key and "Open" or ""))
		b.text:SetText(string.format("%s (%d)", c.name, b.count))
		b:Show()
	end
end

local function TrinketSection(e)
	if e.n:find("^Deputization") then return #TRINKET_SECTIONS + 1 end
	for i, sec in ipairs(TRINKET_SECTIONS) do if sec.test(e) then return i end end
	return 0
end

local function DrawTrinket(s, e)
	-- A curio: the item's own picture in a small dark frame, on a little wooden plinth.
	s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT", 3, 0); s.bg:SetPoint("BOTTOMRIGHT", -3, 22)
	s.bg:SetColorTexture(0.06, 0.03, 0.01, 0.9)
	s.icon:ClearAllPoints(); s.icon:SetPoint("TOPLEFT", 5, -2); s.icon:SetPoint("BOTTOMRIGHT", -5, 24)
	s.icon:SetTexture(MLL.EntryIcon and MLL.EntryIcon(e) or OBJECT_ICON[e.n] and ("Interface\\Icons\\" .. OBJECT_ICON[e.n])
	or (MLL.CAT[e.c] or MLL.CAT.other).icon)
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
end

-- A heading that stands out on the dark wood: large outlined type on a dark plate with a coloured
-- edge in the section's colour (Jon, 21 Dec 2026: the small headings were hard to see).
local function DrawHead(pool, parent, k, title, c, n, row)
	local head = pool[k]
	if not head then
		head = CreateFrame("Frame", nil, parent)
		head:SetFrameLevel(parent:GetFrameLevel() + 20)
		head.plate = head:CreateTexture(nil, "BACKGROUND"); head.plate:SetAllPoints(); head.plate:SetColorTexture(0, 0, 0, 0.72)
		head.edge = head:CreateTexture(nil, "BORDER"); head.edge:SetPoint("TOPLEFT"); head.edge:SetPoint("BOTTOMLEFT"); head.edge:SetWidth(3)
		head.text = head:CreateFontString(nil, "OVERLAY")
		head.text:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
		head.text:SetPoint("LEFT", 9, 0)
		pool[k] = head
	end
	head.text:SetTextColor(c[1], c[2], c[3])
	head.edge:SetColorTexture(c[1], c[2], c[3], 1)
	head.text:SetText(string.format(title, n))
	head:ClearAllPoints(); head:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD - 4, -(row - 1) * SHELF_H - 3)
	head:SetSize(head.text:GetStringWidth() + 18, 20)
	head:Show()
end

local function Fill(only)   -- only: nil (books), "trinket" (trinket shelf) or "tablet" (stone hall)
	local onlyTrinkets = only == "trinket"
	local found = {}
	for _, e in ipairs(MLL.entries) do
		local sh = MLL.IsFound(e.k) and Shape(e)
		if sh and sh ~= "scroll" and sh ~= "letter" and sh ~= "map" and sh ~= "wanted" and ((only and sh == only) or (not only and sh ~= "trinket" and sh ~= "tablet")) then
			found[#found + 1] = e
		end
	end
	-- The containers: count what each holds; their pieces show in the container's window, not here.
	local total = #found
	if onlyTrinkets then
		local counts, keep = {}, {}
		for _, e in ipairs(found) do
			local g = CaseOf(e)
			if g then counts[g] = (counts[g] or 0) + 1 else keep[#keep + 1] = e end
		end
		found = keep
		ShowCases(counts)
	end
	-- all four Green Hills chapters found: one bound book in their place (and the finished book's)
	local bound = not only and GreenHillsBound()
	if bound then
		local drop = { [GH_BOOK] = true }
		for _, k in ipairs(GH_CHAPTERS) do drop[k] = true end
		local keep = {}
		for _, e in ipairs(found) do if not drop[e.k] then keep[#keep + 1] = e end end
		keep[#keep + 1] = bound
		found = keep
		total = #found
	end
	for _, cb in ipairs(cubbies) do cb.back:Hide(); cb.frame:Hide() end
	-- Grouped by category, then by name, like books sorted on a real shelf.
	local flatOf = {}
	for _, e in ipairs(found) do flatOf[e] = (not onlyTrinkets) and Shape(e) == "book" and TooltipOnly(e) end
	table.sort(found, function(a, b)
		-- the trinket shelf's own sections (trophies, flames, decks, Deputization papers) at its bottom
		local da, db = TrinketSection(a), TrinketSection(b)
		if da ~= db then return da < db end
		-- Librams (spell items, not lore): together at the end of the bookshelf
		-- then the library's own books (the "Library books" category) on rows of their own at the bottom
		local function G(e) return e.c == "library" and 2 or e.n:find("^Libram") and 1 or 0 end
		local la, lb = G(a), G(b)
		if la ~= lb then return la < lb end
		local ca, cb = (MLL.CAT[a.c] or MLL.CAT.other).order, (MLL.CAT[b.c] or MLL.CAT.other).order
		if ca ~= cb and only ~= "trinket" then return ca < cb end -- the trinket shelf is plain A to Z
		return a.n < b.n
	end)
	local usable = W - 2 * PAD
	local x, row = 0, onlyTrinkets and 2 or 1 -- the containers have the trinket shelf's first board
	local rotate = nil
	local pileX, pileN = nil, 0   -- the current stack of books lying on their side
	local startedDeput = false
	local secRow, secN = {}, {}
	for _, e in ipairs(found) do
		local k = onlyTrinkets and TrinketSection(e) or 0
		if k > 0 then secN[k] = (secN[k] or 0) + 1 end
	end
	local lastGroup = 0
	for i, e in ipairs(found) do
		local h = Hash(e.k)
		local shape, len = Shape(e), TextLength(e)
		local w, ht
		local flat = flatOf[e]
		-- A sideways book with an upright book on each side leans at 15 degrees between them.
		local LEAN = math.pi / 12
		local lean = flat and not only and x > 0 and i > 1 and not flatOf[found[i - 1]]
			and found[i + 1] and not flatOf[found[i + 1]] and (found[i + 1].c == "library") == (e.c == "library")
			and (found[i + 1].n:find("^Libram") ~= nil) == (e.n:find("^Libram") ~= nil)
		local leanL
		if lean then
			leanL = 72 + h % 10
			flat = false
		end
		if shape == "trinket" then
			w, ht = 58, 74
		elseif shape == "scroll" then
			w, ht = 13 + h % 3, 38 + h % 8
		elseif shape == "tablet" then
			-- Wide enough to carve the whole name across it.
			w, ht = 66 + math.min(18, math.floor(len / 300)), 64 + math.floor(h / 7) % 14
		else
			-- Longer texts make wider books: 16 px for a short note, up to 40 for a long tome.
			w, ht = 19 + math.min(22, math.floor(len / 180)) + h % 3, 80 + math.floor(h / 7) % 18
			-- Thick enough for the title: one line of small type holds about (height - 10) / 4.6 letters.
			local perLine = (ht - 10) / 4.6
			local need = math.min(3, math.ceil(#(e.n:gsub("^The ", "")) / perLine))
			w = math.min(44, math.max(w, 6 + need * 10))
			if e.parts then w, ht = 46, 98 end -- the bound Green Hills: one large book
		end
		if lean then
			w = math.ceil(leanL * math.sin(LEAN) + 13 * math.cos(LEAN)) + 2
			ht = math.ceil(leanL * math.cos(LEAN) + 13 * math.sin(LEAN))
		end
		local lift = 0
		-- The first Deputization paper starts a new shelf, so they sit together below the rest.
		if onlyTrinkets and e.n:find("^Deputization") and not startedDeput then
			startedDeput = true
			if x > 0 then x, row = 0, row + 1 end
		end
		-- Each trinket section starts a shelf of its own too, under a small heading.
		local sec = onlyTrinkets and TrinketSection(e) or 0
		if sec > 0 and sec <= #TRINKET_SECTIONS and not secRow[sec] then
			if x > 0 then x, row = 0, row + 1 end
			secRow[sec] = row
		end
		if not only then
			-- the Librams, then the library books, each start a new shelf
			local g = e.c == "library" and 2 or e.n:find("^Libram") and 1 or 0
			if g ~= lastGroup then lastGroup = g; if x > 0 then x, row = 0, row + 1 end; pileX = nil end
		end
		if flat then
			-- Lying on its side in a stack of up to five; a new stack starts beside a full one.
			w, ht = 72 + h % 10, 13
			if pileX and pileN < 5 then
				lift = pileN * 13
				pileN = pileN + 1
			else
				if x + 84 > usable then x, row = 0, row + 1 end
				pileX, pileN = x, 1
				x = x + 84
			end
		else
			-- an upright book ends the stack beside it; books lying flat sit in name order among the rest
			pileX = nil
			if x + w > usable then x, row = 0, row + 1 end
		end
		local s = GetSpine(i)
		s.entry = e
		s.flat = flat
		s.lean = lean and leanL or nil
		s.noRead = NothingToOpen(e) -- only a tooltip line, or no text yet: nothing to open
		s:SetSize(w, ht)
		s:ClearAllPoints()
		s:SetPoint("BOTTOMLEFT", child, "TOPLEFT", PAD + (flat and (pileX + (h % 5)) or x), -(row * SHELF_H) + BOARD_H + lift)
		s.icon:Hide(); s.icon:SetTexCoord(0, 1, 0, 1); HideLines(s)
		s.band1:Show(); s.band2:Show(); s.bg:SetVertexColor(1, 1, 1)
		s.band1:SetTexCoord(0, 1, 0, 1); s.band2:SetTexCoord(0, 1, 0, 1)
		s.bg:ClearAllPoints(); s.bg:SetAllPoints()
		s.band1:ClearAllPoints(); s.band2:ClearAllPoints()
		if rotate == nil then rotate = s.label.SetRotation ~= nil end
		if flat then
			local col = SpineColor(e)
			s.bg:SetColorTexture(col[1], col[2], col[3], 1)
			local hi = { math.min(1, col[1] + 0.35), math.min(1, col[2] + 0.3), math.min(1, col[3] + 0.2) }
			s.band1:SetPoint("TOPLEFT", 6, 0); s.band1:SetPoint("BOTTOMLEFT", 6, 0); s.band1:SetWidth(2)
			s.band2:SetPoint("TOPRIGHT", -6, 0); s.band2:SetPoint("BOTTOMRIGHT", -6, 0); s.band2:SetWidth(2)
			s.band1:SetColorTexture(hi[1], hi[2], hi[3], 0.8); s.band2:SetColorTexture(hi[1], hi[2], hi[3], 0.8)
			PlainLabel(s.label, 7, 1, 0.96, 0.85, 1)
			s.label:SetFont(STANDARD_TEXT_FONT, 7, "OUTLINE")
			s.label:SetPoint("LEFT", 10, 0); s.label:SetPoint("RIGHT", -10, 0); s.label:SetHeight(ht)
			s.label:SetText(e.n:gsub("^The ", ""))
			s.label:Show()
		elseif shape == "trinket" then
			DrawTrinket(s, e)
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
			-- Carved lettering: pale on dark stone, dark on pale marble, with a cut-in shadow.
			local pale = (col[1] + col[2] + col[3]) / 3 > 0.55
			PlainLabel(s.label, 8, pale and 0.14 or 0.93, pale and 0.13 or 0.91, pale and 0.12 or 0.86, 4)
			if s.label.SetShadowColor then
				if pale then s.label:SetShadowColor(1, 1, 1, 0.5); s.label:SetShadowOffset(1, -1)
				else s.label:SetShadowColor(0, 0, 0, 0.9); s.label:SetShadowOffset(1, -1) end
			end
			s.label:SetWidth(w - 12); s.label:SetHeight(ht - 18)
			s.label:SetPoint("CENTER", 0, -2)
			s.label:SetText(e.n:gsub("^The ", ""))
			if s.label:IsTruncated() then s.label:SetFont(STANDARD_TEXT_FONT, 7, ""); s.label:SetText(e.n:gsub("^The ", "")) end
			s.label:Show()
		else
			local col = SpineColor(e)
			s.bg:SetColorTexture(col[1], col[2], col[3], 1)
			local hi = { math.min(1, col[1] + 0.35), math.min(1, col[2] + 0.3), math.min(1, col[3] + 0.2) }
			s.band1:SetPoint("TOPLEFT", 0, -10); s.band1:SetPoint("TOPRIGHT", 0, -10); s.band1:SetHeight(2)
			s.band2:SetPoint("BOTTOMLEFT", 0, 10); s.band2:SetPoint("BOTTOMRIGHT", 0, 10); s.band2:SetHeight(2)
			local fest = FESTIVE[e.k]
			if fest and fest.bands then hi = fest.bands end
			s.band1:SetColorTexture(hi[1], hi[2], hi[3], 0.8)
			s.band2:SetColorTexture(hi[1], hi[2], hi[3], 0.8)
			s.band1:SetTexCoord(0, 1, 0, 1); s.band2:SetTexCoord(0, 1, 0, 1)
			local bandTop = 0
			if fest and fest.bandArt then
				-- pictured bands: the vine across the top, and the same picture upside down at the bottom
				local bh = fest.bandH or 12
				s.band1:SetTexture(fest.bandArtTop or fest.bandArt); s.band2:SetTexture(fest.bandArt)
				s.band1:SetVertexColor(1, 1, 1, 1); s.band2:SetVertexColor(1, 1, 1, 1)
				s.band1:ClearAllPoints(); s.band1:SetPoint("TOPLEFT", 0, -3); s.band1:SetPoint("TOPRIGHT", 0, -3); s.band1:SetHeight(bh)
				s.band2:ClearAllPoints(); s.band2:SetPoint("BOTTOMLEFT", 0, 3); s.band2:SetPoint("BOTTOMRIGHT", 0, 3); s.band2:SetHeight(bh)
				s.band2:SetTexCoord(1, 0, 1, 0)
				bandTop = bh + 3
			end
			-- A holiday book's picture right at the top of the spine, with the top band moved down
			-- under it; the title moves down to make room.
			local art = 0
			if fest and fest.art then
				-- 14 high (was 20): smaller, to give the title and bands more room (Jon, 21 Dec 2026)
				art = math.min(14, w - 6)
				s.icon:ClearAllPoints(); s.icon:SetPoint("TOP", 0, -2); s.icon:SetSize(art, art)
				s.icon:SetTexture(fest.art); s.icon:SetVertexColor(1, 1, 1); s.icon:Show()
				-- a game icon has a dark frame round its edge: cut it off
				if fest.artCrop then s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else s.icon:SetTexCoord(0, 1, 0, 1) end
				s.band1:ClearAllPoints()
				s.band1:SetPoint("TOPLEFT", 0, -(art + 3)); s.band1:SetPoint("TOPRIGHT", 0, -(art + 3))
				if fest.bandArt then
					-- picture and pictured bands together: the top band sits under the picture
					s.band1:SetHeight(10); art = art + 10
				else
					s.band1:SetHeight(2)
				end
			end
			-- The title down the spine (bottom to top), white with an outline so it reads on any colour.
			-- The title's room runs between the decorative bands (Jon, 21 Dec 2026): the plain bands end
			-- 12 in from each end; a picture and its band, or a pictured band, take their own height.
			local roomTop = (art > 0 and art + 5) or (bandTop > 0 and bandTop) or 12
			local roomBottom = bandTop > 0 and bandTop or 12
			if rotate then SpineTitle(s, e.n:gsub("^The ", ""), w, ht, roomTop, roomBottom, 2) end
			s.label:Hide()
		end
		s:Show()
		if not flat then x = x + w + (shape == "trinket" and 8 or 2) end
	end
	-- Draw the leaning books: the cover turned 15 degrees, top towards the right-hand neighbour.
	for i = 1, #found do
		local s = spines[i]
		if s.lean then
			local L = s.lean
			local a = math.pi / 12
			s.flat = true -- a tooltip-only book: no "Click to read"
			-- a book drawn already leaning, with smooth edges (media\LeanBook, tools/make_pages.py),
			-- tinted with this book's colour: 100 px long in the picture, so scale it to L
			local k = L / 100
			local col = SpineColor(s.entry)
			s.bg:ClearAllPoints(); s.bg:SetPoint("CENTER"); s.bg:SetSize(64 * k, 128 * k)
			s.bg:SetTexture([[Interface\AddOns\MyLittleLibrary\media\LeanBook]])
			s.bg:SetTexCoord(0, 1, 0, 1)
			s.bg:SetVertexColor(col[1] * 1.15, col[2] * 1.15, col[3] * 1.15)
			-- the two light bands, like the upright books, in the lighter shade of the book's colour
			s.band1:ClearAllPoints(); s.band1:SetPoint("CENTER"); s.band1:SetSize(64 * k, 128 * k)
			s.band1:SetTexture([[Interface\AddOns\MyLittleLibrary\media\LeanBookBands]])
			s.band1:SetTexCoord(0, 1, 0, 1)
			s.band1:SetVertexColor(math.min(1, col[1] + 0.35), math.min(1, col[2] + 0.3), math.min(1, col[3] + 0.2), 0.8)
			s.band1:Show(); s.band2:Hide()
			HideLines(s) -- drop the upright title lines
			if s.label.SetRotation then
				PlainLabel(s.label, 7, 1, 0.96, 0.85, 1)
				s.label:SetFont(STANDARD_TEXT_FONT, 7, "OUTLINE")
				s.label:SetPoint("CENTER"); s.label:SetSize(L - 12, 10)
				s.label:SetText((s.entry.n:gsub("^The ", "")))
				s.label:SetRotation(math.pi / 2 - a)
				s.label:Show()
			end
		end
	end
	for i = #found + 1, #spines do spines[i]:Hide() end
	for k, sec in ipairs(TRINKET_SECTIONS) do
		if secRow[k] then DrawHead(trinketHeads, child, k, sec.title, sec.color, secN[k] or 0, secRow[k])
		elseif trinketHeads[k] then trinketHeads[k]:Hide() end
	end
	-- One more empty shelf than needed, so there is always room to grow.
	local rows = math.max(row + ((x > 0) and 1 or 0), 2)
	DrawBoards(rows, usable)
	child:SetHeight(rows * SHELF_H + 4)
	win.count:SetText(string.format(only == "trinket" and "%d trinkets on the shelves" or only == "tablet" and "%d stones and plaques in the hall" or "%d books on the shelves", total))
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

-- A case of shelves for a section of slips (the Intelligence Reports, the Craftsman's Writs):
-- a cubby box round the section and a plank under each row, so the slips sit on shelves.
local slipPlanks = {}
local function SlipCase(cubIndex, plankFrom, x, y, w, rows, step)
	local cb = GetCubby(cubIndex)
	cb.frame:ClearAllPoints(); cb.frame:SetPoint("TOPLEFT", child, "TOPLEFT", x - 6, y + 6); cb.frame:SetSize(w + 12, rows * step + 10)
	cb.back:ClearAllPoints(); cb.back:SetPoint("TOPLEFT", child, "TOPLEFT", x - 3, y + 3); cb.back:SetSize(w + 6, rows * step + 4)
	cb.frame:Show(); cb.back:Show()
	for r = 1, rows do
		local p = slipPlanks[plankFrom + r]
		if not p then p = child:CreateTexture(nil, "BACKGROUND", nil, 4); Wood(p, false); slipPlanks[plankFrom + r] = p end
		p:ClearAllPoints(); p:SetPoint("TOPLEFT", child, "TOPLEFT", x - 3, y - r * step + 3); p:SetSize(w + 6, 3)
		p:Show()
	end
	return plankFrom + rows
end

-- Scroll variety: parchment (cream, yellowed, browned, grey-white), wooden ends, tie colours.
local SCROLL_PAPER = { { 0.90, 0.82, 0.62 }, { 0.92, 0.84, 0.52 }, { 0.80, 0.66, 0.46 }, { 0.84, 0.82, 0.76 }, { 0.88, 0.76, 0.56 } }
local SCROLL_WOOD = { { 0.32, 0.18, 0.06 }, { 0.20, 0.11, 0.04 }, { 0.45, 0.30, 0.14 }, { 0.12, 0.10, 0.09 } }
local LEATHER = { 0.50, 0.32, 0.18 } -- a rolled hide
local SCROLL_TIE = { { 0.65, 0.12, 0.10 }, { 0.15, 0.42, 0.18 }, { 0.16, 0.24, 0.55 }, { 0.78, 0.60, 0.15 }, { 0.08, 0.08, 0.08 }, { 0.45, 0.18, 0.45 } }

local writHead, craftHead, briefHead, fortHead, intelHead, mageHead
-- Darkmoon fortunes: violet parchment, gold ties, dark knobs.
local FORTUNE_PAPER = { { 0.66, 0.52, 0.78 }, { 0.58, 0.44, 0.72 }, { 0.72, 0.60, 0.82 }, { 0.52, 0.40, 0.66 } }
-- Mage scrolls: pale arcane-blue parchment, silver ties, dark blue knobs.
local MAGE_PAPER = { { 0.64, 0.74, 0.90 }, { 0.58, 0.68, 0.86 }, { 0.72, 0.80, 0.93 }, { 0.54, 0.62, 0.82 } }

-- The scrolls a Mage deciphers with Comprehension ("Scroll: VOCE WELL"): the name after "Scroll: "
-- is in capitals, or the flavour text names the Comprehension skill.
local function IsMageScroll(e)
	local rest = e.n:match("^Scroll: (.+)")
	if not rest then return false end
	if rest == rest:upper() then return true end
	local fl = Flavor(e)
	return type(fl) == "string" and fl:find("Comprehension") ~= nil
end

local function FillScrolls()
	local writs = {}   -- Argent Dawn writs ("Craftsman's Writ - Baked Salmon"): a section of slips under the cubbies
	local crafts = {}  -- crafting orders ("Craftsman's Writ: Mageweave Bag"): their own section under those
	local briefs = {}  -- Ahn'Qiraj war effort Task Briefings: the last section of slips
	local fort = {}    -- Darkmoon fortunes: their own purple cubbies between the scrolls and the writs
	local intel = {}   -- Intelligence Reports: a section of slips above the writs
	local mage = {}    -- Mage scrolls: their own blue cubbies between the scrolls and the fortunes
	for _, b in ipairs(boards) do b.back:Hide(); b.plank:Hide(); b.lip:Hide() end
	local list = {}
	for _, e in ipairs(MLL.entries) do
		if MLL.IsFound(e.k) and Shape(e) == "scroll" then
			if e.n:find("Task Briefing") then briefs[#briefs + 1] = e
			elseif e.n:find("^Craftsman's Writ:") then crafts[#crafts + 1] = e
			elseif e.n:find("^Craftsman's Writ") then writs[#writs + 1] = e
			elseif e.c == "fortune" then fort[#fort + 1] = e
			elseif e.n:find("^Intelligence Report") then intel[#intel + 1] = e
			elseif IsMageScroll(e) then mage[#mage + 1] = e
			else list[#list + 1] = e end
		end
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	local cols = math.floor((W - 2 * PAD) / (CUB_W + 6))
	local need = math.max(math.ceil(#list / PER_CUB) + 1, cols * 2) -- always some empty cubbies
	need = math.ceil(need / cols) * cols
	local mainRows = need / cols
	-- Sections of cubbies under the main ones, each under its own heading: Mage scrolls, then fortunes.
	local groups = {}
	if #mage > 0 then groups[#groups + 1] = { items = mage, kind = "mage" } end
	if #fort > 0 then groups[#groups + 1] = { items = fort, kind = "fort" } end
	local HEAD_H = 20
	local y0 = -6 - mainRows * (CUB_H + 6) -- where the next section's heading sits
	local mainCubs = need
	for _, g in ipairs(groups) do
		table.sort(g.items, function(a, b) return a.n < b.n end)
		g.cubs = math.ceil(math.ceil(#g.items / PER_CUB) / cols) * cols
		g.top, g.first = y0, need
		y0 = y0 - HEAD_H - g.cubs / cols * (CUB_H + 6)
		need = need + g.cubs
	end
	for i = 1, need do
		local cb = GetCubby(i)
		local x, y
		if i <= mainCubs then
			local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
			x, y = PAD + col * (CUB_W + 6), -6 - row * (CUB_H + 6)
		else
			for _, g in ipairs(groups) do
				if i > g.first and i <= g.first + g.cubs then
					local j = i - g.first
					local col, row = (j - 1) % cols, math.floor((j - 1) / cols)
					x, y = PAD + col * (CUB_W + 6), g.top - HEAD_H - row * (CUB_H + 6)
				end
			end
		end
		cb.frame:ClearAllPoints(); cb.frame:SetPoint("TOPLEFT", child, "TOPLEFT", x - 3, y + 3); cb.frame:SetSize(CUB_W + 6, CUB_H + 6)
		cb.back:ClearAllPoints(); cb.back:SetPoint("TOPLEFT", child, "TOPLEFT", x, y); cb.back:SetSize(CUB_W, CUB_H)
		cb.x, cb.y = x, y
		cb.frame:Show(); cb.back:Show()
	end
	for i = need + 1, #cubbies do cubbies[i].frame:Hide(); cubbies[i].back:Hide() end
	local where = {} -- list index -> { section, place in it } for the sectioned scrolls
	for _, g in ipairs(groups) do
		for k, e in ipairs(g.items) do list[#list + 1] = e; where[#list] = { g, k } end
	end
	for i, e in ipairs(list) do
		local g = where[i] and where[i][1]
		local isFort, isMage = g and g.kind == "fort", g and g.kind == "mage"
		local pos = g and where[i][2] or i
		local cb = cubbies[(g and g.first or 0) + math.floor((pos - 1) / PER_CUB) + 1]
		local slot = PILE[(pos - 1) % PER_CUB + 1]
		local h = Hash(e.k)
		-- Each scroll is a little different (fixed per piece, so they never shuffle): length, thickness,
		-- parchment, wooden ends and the colour of its tie.
		local w, ht = 92 + h % 19, 13 + math.floor(h / 19) % 6
		local s = GetSpine(i)
		HideLines(s)
		s.flat = nil
		s.noRead = NothingToOpen(e) -- only a tooltip line, or no text yet: nothing to open
		s.band1:Show(); s.band2:Show(); s.bg:SetVertexColor(1, 1, 1)
		s.entry = e
		s:SetSize(w, ht)
		s:ClearAllPoints()
		-- Lying on its side: knobs at the left and right ends, the tie round its middle.
		s:SetPoint("BOTTOMLEFT", child, "TOPLEFT", cb.x + 3 + slot[1] * 5 + (h % 3), cb.y - CUB_H + 3 + slot[2] * 19)
		s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT", 3, 0); s.bg:SetPoint("BOTTOMRIGHT", -3, 0)
		local leather = Variant(e) == "leather"
		local P = isFort and FORTUNE_PAPER[math.floor(h / 3) % #FORTUNE_PAPER + 1]
			or isMage and MAGE_PAPER[math.floor(h / 3) % #MAGE_PAPER + 1]
			or leather and LEATHER or SCROLL_PAPER[math.floor(h / 3) % #SCROLL_PAPER + 1]
		local v = ((h % 11) - 5) / 100
		s.bg:SetColorTexture(P[1] + v, P[2] + v, P[3] + v, 1)
		s.band1:ClearAllPoints(); s.band1:SetPoint("TOPLEFT", 0, 1); s.band1:SetPoint("BOTTOMLEFT", 0, -1); s.band1:SetWidth(4)
		s.band2:ClearAllPoints(); s.band2:SetPoint("TOPRIGHT", 0, 1); s.band2:SetPoint("BOTTOMRIGHT", 0, -1); s.band2:SetWidth(4)
		local K = isFort and { 0.18, 0.10, 0.22 } or isMage and { 0.10, 0.12, 0.30 } or SCROLL_WOOD[math.floor(h / 5) % #SCROLL_WOOD + 1]
		s.band1:SetColorTexture(K[1], K[2], K[3], 1); s.band2:SetColorTexture(K[1], K[2], K[3], 1)
		s.icon:SetTexCoord(0, 1, 0, 1)
		-- The tie near the left end near the left end, so the title has the rest of the roll.
		s.icon:ClearAllPoints(); s.icon:SetPoint("TOPLEFT", 9, 0); s.icon:SetPoint("BOTTOMLEFT", 9, 0); s.icon:SetWidth(3)
		local T = isFort and { 0.90, 0.72, 0.25 } or isMage and { 0.86, 0.88, 0.94 } or leather and { 0.22, 0.12, 0.05 } or SCROLL_TIE[math.floor(h / 7) % #SCROLL_TIE + 1] -- a leather thong
		s.icon:SetColorTexture(T[1], T[2], T[3], 1); s.icon:Show()
		if isFort then PlainLabel(s.label, ht >= 16 and 8 or 7, 0.20, 0.06, 0.26, 1)
		elseif isMage then PlainLabel(s.label, ht >= 16 and 8 or 7, 0.06, 0.08, 0.26, 1)
		elseif leather then PlainLabel(s.label, ht >= 16 and 8 or 7, 0.96, 0.88, 0.70, 1)
		else PlainLabel(s.label, ht >= 16 and 8 or 7, 0.20, 0.11, 0.03, 1) end
		s.label:SetPoint("LEFT", 15, 0); s.label:SetPoint("RIGHT", -6, 0); s.label:SetHeight(ht)
		s.label:SetText(isMage and (e.n:gsub("^Scroll: ", "")) or (e.n:gsub("^The ", "")))
		s.label:Show()
		s:Show()
	end
	-- Craftsman's Writs: small plain order slips in muted colours, four to a row, under a quiet heading.
	if not fortHead then fortHead = child:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall") end
	if not mageHead then mageHead = child:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall") end
	fortHead:Hide(); mageHead:Hide()
	for _, g in ipairs(groups) do
		local head = g.kind == "mage" and mageHead or fortHead
		head:ClearAllPoints(); head:SetPoint("TOPLEFT", child, "TOPLEFT", PAD, g.top - 4)
		if g.kind == "mage" then
			head:SetTextColor(0.55, 0.75, 1.00)
			head:SetText(string.format("Mage scrolls (%d)", #mage))
		else
			head:SetTextColor(0.80, 0.62, 1.00)
			head:SetText(string.format("Darkmoon fortunes (%d)", #fort))
		end
		head:Show()
	end
	if not writHead then writHead = child:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall") end
	local cubsH = -y0 - 6
	local SLIP_W, SLIP_H, per = 124, 16, 4
	-- Intelligence Reports: field-report slips in a cool grey-green, under their own heading.
	if not intelHead then intelHead = child:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall") end
	local itop = -cubsH - 14
	intelHead:SetShown(#intel > 0)
	intelHead:ClearAllPoints(); intelHead:SetPoint("TOPLEFT", child, "TOPLEFT", PAD, itop)
	intelHead:SetTextColor(0.70, 0.82, 0.70)
	intelHead:SetText(string.format("Intelligence Reports (%d)", #intel))
	table.sort(intel, function(a, b) return a.n < b.n end)
	local base = #list
	for j, e in ipairs(intel) do
		local s = GetSpine(base + j)
		HideLines(s)
		s.flat = nil
		s.noRead = NothingToOpen(e)
		s.entry = e
		s:SetSize(SLIP_W, SLIP_H + 2)
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", child, "TOPLEFT", PAD + ((j - 1) % per) * (SLIP_W + 6), itop - 16 - math.floor((j - 1) / per) * (SLIP_H + 6))
		s.bg:ClearAllPoints(); s.bg:SetAllPoints(); s.bg:SetVertexColor(1, 1, 1)
		s.bg:SetColorTexture(0.62, 0.66, 0.56, 1)
		s.band1:Hide(); s.band2:Hide()
		s.icon:SetTexCoord(0, 1, 0, 1)
		s.icon:ClearAllPoints(); s.icon:SetPoint("TOPLEFT"); s.icon:SetPoint("BOTTOMLEFT"); s.icon:SetWidth(4)
		s.icon:SetColorTexture(0.55, 0.12, 0.10, 1); s.icon:Show() -- a red field-report stripe
		PlainLabel(s.label, 7, 0.12, 0.14, 0.10, 1)
		s.label:SetPoint("LEFT", 8, 0); s.label:SetPoint("RIGHT", -3, 0); s.label:SetHeight(SLIP_H + 2)
		s.label:SetJustifyH("LEFT")
		s.label:SetText((e.n:gsub("^Intelligence Report:%s*", "")))
		s.label:Show()
		s:Show()
	end
	for _, p in pairs(slipPlanks) do p:Hide() end
	local caseW, planks = per * (SLIP_W + 6) - 6, 0
	if #intel > 0 then planks = SlipCase(need + 1, planks, PAD, itop - 16, caseW, math.ceil(#intel / per), SLIP_H + 6) end
	local intelH = #intel > 0 and (30 + math.ceil(#intel / per) * (SLIP_H + 6)) or 0
	local top = itop - intelH
	for j = 1, #intel do list[#list + 1] = intel[j] end -- so the writs take the spines after them
	-- Three sections of slips, each under its own heading: the Argent Dawn's writs (silver-grey, a blue-green
	-- stripe), the crafting orders (muted brown) and the war effort's Task Briefings (sand, a red stripe).
	if not craftHead then craftHead = child:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall") end
	if not briefHead then briefHead = child:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall") end
	local slipGroups = {
		{ items = writs, head = writHead, title = "Argent Dawn writs (%d)", paper = { 0.66, 0.68, 0.66, 0.90 },
		  stripe = { 0.16, 0.42, 0.40, 1 }, ink = { 0.12, 0.14, 0.14 } },
		{ items = crafts, head = craftHead, title = "Craftsman's Writs (%d)", paper = { 0.50, 0.46, 0.38, 0.85 },
		  stripe = { 0.32, 0.28, 0.22, 1 }, ink = { 0.16, 0.14, 0.11 } },
		-- the war effort's orders: sand-coloured slips with a dark red stripe
		{ items = briefs, head = briefHead, title = "Task Briefings (%d)", paper = { 0.78, 0.66, 0.44, 0.90 },
		  stripe = { 0.45, 0.16, 0.10, 1 }, ink = { 0.20, 0.12, 0.06 } },
	}
	local slipH, nSlips = 0, 0
	for gi, g in ipairs(slipGroups) do
		local items = g.items
		g.head:SetShown(#items > 0)
		if #items > 0 then
			g.head:ClearAllPoints(); g.head:SetPoint("TOPLEFT", child, "TOPLEFT", PAD, top)
			g.head:SetText(string.format(g.title, #items))
			table.sort(items, function(a, b) return a.n < b.n end)
			planks = SlipCase(need + 1 + gi, planks, PAD, top - 16, caseW, math.ceil(#items / per), SLIP_H + 4)
			for j, e in ipairs(items) do
				local s = GetSpine(#list + nSlips + j)
				HideLines(s)
				s.flat = nil
				s.noRead = NothingToOpen(e)
				s.entry = e
				s:SetSize(SLIP_W, SLIP_H)
				s:ClearAllPoints()
				s:SetPoint("TOPLEFT", child, "TOPLEFT", PAD + ((j - 1) % per) * (SLIP_W + 6), top - 16 - math.floor((j - 1) / per) * (SLIP_H + 4))
				s.bg:ClearAllPoints(); s.bg:SetAllPoints(); s.bg:SetVertexColor(1, 1, 1)
				s.bg:SetColorTexture(unpack(g.paper))
				s.band1:Hide(); s.band2:Hide()
				s.icon:SetTexCoord(0, 1, 0, 1)
				s.icon:ClearAllPoints(); s.icon:SetPoint("TOPLEFT"); s.icon:SetPoint("BOTTOMLEFT"); s.icon:SetWidth(3)
				s.icon:SetColorTexture(unpack(g.stripe)); s.icon:Show()
				PlainLabel(s.label, 7, g.ink[1], g.ink[2], g.ink[3], 1)
				s.label:SetPoint("LEFT", 6, 0); s.label:SetPoint("RIGHT", -3, 0); s.label:SetHeight(SLIP_H)
				s.label:SetJustifyH("LEFT")
				s.label:SetText((e.n:gsub("^Craftsman's Writ%s*[%-:]?%s*", "")))
				s.label:Show()
				s:Show()
			end
			nSlips = nSlips + #items
			local h = 32 + math.ceil(#items / per) * (SLIP_H + 4)
			top = top - h
			slipH = slipH + h
		end
	end
	for i = #list + nSlips + 1, #spines do spines[i]:Hide() end
	child:SetHeight(cubsH + 12 + intelH + slipH)
	win.count:SetText(string.format("%d scrolls on the wall (%d Mage scrolls, %d fortunes, %d reports, %d Argent Dawn writs, %d Craftsman's Writs, %d Task Briefings)",
		#list + nSlips, #mage, #fort, #intel, #writs, #crafts, #briefs))
end

-------------------------------------------------------------------------------
-- The letter box: wooden trays of envelopes, four to a tray, each sealed with red wax and
-- addressed with its title. Our own art: media\Envelope and media\Seal (tools/make_letters.py).
-------------------------------------------------------------------------------

local ENV_W, ENV_H, ENV_GAP, TRAY_H = 118, 58, 8, 78
local letterHeads
local PAGE_ART = { page = [[Interface\AddOns\MyLittleLibrary\media\Page]], torn = [[Interface\AddOns\MyLittleLibrary\media\PageTorn]],
	burnt = [[Interface\AddOns\MyLittleLibrary\media\PageBurnt]] }

local function FillLetters()
	for _, b in ipairs(boards) do b.back:Hide(); b.plank:Hide(); b.lip:Hide() end
	local list = {}
	for _, e in ipairs(MLL.entries) do
		if MLL.IsFound(e.k) and Shape(e) == "letter" then list[#list + 1] = e end
	end
	-- Groups: the letters, then the Green Hills of Stranglethorn pages in page order, then the
	-- Nightmare Incursions mission orders in a tray of their own, then the letters that came by mail. Each group starts a new tray.
	local function Group(e)
		if e.n:find("^Green Hills of Stranglethorn") then return 2 end
		if e.n:find("^Nightmare Incursions") then return 3 end
		if e.c == "mail" then return 4 end
		return 1
	end
	local function PageNo(e)
		local p = e.n:match("Page (%d+)$")
		if p then return 100 + tonumber(p) end
		local roman = { I = 1, II = 2, III = 3, IV = 4, V = 5, VI = 6 }
		local ch = e.n:match("Chapter (%u+)$")
		return ch and roman[ch] or 0 -- the book itself first, then chapters, then pages
	end
	table.sort(list, function(a, b)
		local ga, gb = Group(a), Group(b)
		if ga ~= gb then return ga < gb end
		if ga == 2 then return PageNo(a) < PageNo(b) end
		return a.n < b.n
	end)
	local cols = math.floor((W - 2 * PAD + ENV_GAP) / (ENV_W + ENV_GAP))
	-- where each piece sits: column and tray, with a new tray per group
	local place, tray, col, last = {}, 0, -1, nil
	for i, e in ipairs(list) do
		local g = Group(e)
		col = col + 1
		if col >= cols or (last and g ~= last) then col, tray = 0, tray + 1 end
		place[i] = { col, tray }; last = g
	end
	letterHeads = letterHeads or {}
	for _, fs in pairs(letterHeads) do fs:Hide() end
	local trays = math.max(3, tray + 2)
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
	local headed = {}
	for i, e in ipairs(list) do
		local col, tray = place[i][1], place[i][2]
		local g = Group(e)
		if g > 1 and not headed[g] then
			headed[g] = true
			local fs = letterHeads[g] or child:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			letterHeads[g] = fs
			fs:ClearAllPoints(); fs:SetPoint("BOTTOMLEFT", child, "TOPLEFT", PAD, -tray * TRAY_H - 4)
			fs:SetText(g == 2 and "Green Hills of Stranglethorn" or g == 4 and "From the mailbox" or "Nightmare Incursions: mission orders")
			fs:Show()
		end
		local h = Hash(e.k)
		local s = GetSpine(i)
		HideLines(s)
		s.flat = nil
		s.noRead = NothingToOpen(e) -- only a tooltip line, or no text yet: nothing to open
		s.entry = e
		s:SetSize(ENV_W, ENV_H)
		s:ClearAllPoints()
		-- a little untidy, like real letters dropped in a tray
		s:SetPoint("TOPLEFT", child, "TOPLEFT", PAD + col * (ENV_W + ENV_GAP) + (h % 3) - 1, -10 - tray * TRAY_H - (h % 4))
		s.bg:ClearAllPoints(); s.bg:SetAllPoints()
		-- A letter in its envelope, or a loose page (plain, torn or burnt) with no envelope or seal.
		local v = Variant(e)
		s.bg:SetTexture(v == "page" and PAGE_ART.page or v == "torn" and PAGE_ART.torn or v == "burnt" and PAGE_ART.burnt
			or [[Interface\AddOns\MyLittleLibrary\media\Envelope]])
		local tint = 0.92 + (h % 9) / 100
		if g == 3 then s.bg:SetVertexColor(0.78, 0.80, 0.84) -- official grey-blue envelopes
		else s.bg:SetVertexColor(tint, tint, tint * 0.97) end
		s.band1:Hide(); s.band2:Hide()
		s.icon:SetTexCoord(0, 1, 0, 1)
		s.icon:SetTexture([[Interface\AddOns\MyLittleLibrary\media\Seal]])
		if g == 3 then s.icon:SetVertexColor(0.30, 0.40, 0.75) else s.icon:SetVertexColor(1, 1, 1) end
		s.icon:ClearAllPoints(); s.icon:SetSize(16, 16); s.icon:SetPoint("CENTER", s, "TOP", 0, -ENV_H * 0.56)
		s.icon:SetShown(not v)
		PlainLabel(s.label, 8, 0.25, 0.15, 0.05, 2)
		s.label:SetPoint("BOTTOMLEFT", 8, 4); s.label:SetPoint("BOTTOMRIGHT", -8, 4); s.label:SetHeight(20)
		local label = e.n:gsub("^The ", "")
		if g == 3 then label = label:gsub("^Nightmare Incursions:%s*", "") end
		if g == 4 then label = label:gsub("^Letter from ", "") end -- the envelope says who it is from
		if g == 2 then label = label:gsub("^Green Hills of Stranglethorn%s*%-?%s*", ""); if label == "" then label = "Green Hills of Stranglethorn" end end
		s.label:SetText(label)
		s.label:Show()
		s:Show()
	end
	for i = #list + 1, #spines do spines[i]:Hide() end
	child:SetHeight(trays * TRAY_H + 12)
	win.count:SetText(string.format("%d letters and pages in the box", #list))
end

-------------------------------------------------------------------------------
-- The map wall: maps pinned to a dark board, three across, each with its name on a slip below.
-- Our own art: media\Map (tools/make_pages.py); the pin is the wax seal, small.
-------------------------------------------------------------------------------

local MAP_W, MAP_H, MAP_GAP, MAP_ROW = 150, 96, 14, 128

local function FillMaps()
	for _, b in ipairs(boards) do b.back:Hide(); b.plank:Hide(); b.lip:Hide() end
	local list = {}
	for _, e in ipairs(MLL.entries) do
		if MLL.IsFound(e.k) and Shape(e) == "map" then list[#list + 1] = e end
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	local cols = math.floor((W - 2 * PAD + MAP_GAP) / (MAP_W + MAP_GAP))
	local rows = math.max(2, math.ceil(#list / cols) + 1)
	local board = GetCubby(1)
	board.frame:ClearAllPoints(); board.frame:SetPoint("TOPLEFT", child, "TOPLEFT", PAD - 10, -4); board.frame:SetSize(W - 2 * PAD + 20, rows * MAP_ROW + 8)
	board.back:ClearAllPoints(); board.back:SetPoint("TOPLEFT", board.frame, "TOPLEFT", 4, -4); board.back:SetPoint("BOTTOMRIGHT", board.frame, "BOTTOMRIGHT", -4, 4)
	board.frame:Show(); board.back:Show()
	for i = 2, #cubbies do cubbies[i].frame:Hide(); cubbies[i].back:Hide() end
	for i, e in ipairs(list) do
		local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
		local h = Hash(e.k)
		local s = GetSpine(i)
		HideLines(s)
		s.flat = nil
		s.noRead = NothingToOpen(e)
		s.entry = e
		s:SetSize(MAP_W, MAP_H + 16)
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", child, "TOPLEFT", PAD + col * (MAP_W + MAP_GAP), -14 - row * MAP_ROW - (h % 3))
		s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT"); s.bg:SetPoint("TOPRIGHT"); s.bg:SetHeight(MAP_H)
		local pic = PictureOf(e)
		if pic then
			-- the game's own picture of this map (the Crude Map): its middle band, to fit the frame
			s.bg:SetTexture(pic)
			s.bg:SetTexCoord(0, 1, 0.18, 0.82)
		else
			s.bg:SetTexture([[Interface\AddOns\MyLittleLibrary\media\Map]])
			-- each map shows a different corner of the drawing, so they do not all look the same
			local u, w = (h % 4) * 0.08, ((h / 4) % 4) * 0.06
			s.bg:SetTexCoord(u, u + 0.7, w, w + 0.45 * 0.7 * MAP_H / MAP_W * 2)
		end
		local tint = 0.9 + (h % 11) / 100
		s.bg:SetVertexColor(tint, tint * 0.98, tint * 0.94)
		s.band1:Hide()
		-- the name slip under the map
		s.band2:Show(); s.band2:ClearAllPoints(); s.band2:SetPoint("BOTTOMLEFT", 10, 0); s.band2:SetPoint("BOTTOMRIGHT", -10, 0); s.band2:SetHeight(14)
		s.band2:SetColorTexture(0.86, 0.80, 0.66, 1)
		s.icon:SetTexCoord(0, 1, 0, 1)
		s.icon:SetTexture([[Interface\AddOns\MyLittleLibrary\media\Seal]])
		s.icon:ClearAllPoints(); s.icon:SetSize(10, 10); s.icon:SetPoint("CENTER", s, "TOP", 0, -3)
		s.icon:Show()
		PlainLabel(s.label, 8, 0.22, 0.13, 0.05, 1)
		s.label:SetPoint("BOTTOMLEFT", 12, 0); s.label:SetPoint("BOTTOMRIGHT", -12, 0); s.label:SetHeight(14)
		s.label:SetText(e.n:gsub("^The ", ""))
		s.label:Show()
		s:Show()
	end
	for i = #list + 1, #spines do spines[i]:Hide() end
	child:SetHeight(rows * MAP_ROW + 16)
	win.count:SetText(string.format("%d maps on the wall", #list))
end

-------------------------------------------------------------------------------
-- The wanted board: every wanted poster you have clicked, pinned to a wooden board, four across.
-- Each wears the game's own poster art where it is known (MLL.WantedArt: the texture of the
-- poster's model, cut to the paper, from DataWanted.lua); otherwise our own torn page with
-- WANTED across the top. [unverified] SetTexture with a world texture's file ID draws in Forever.
-------------------------------------------------------------------------------

local POST_W, POST_H, POST_GAP, POST_ROW = 112, 150, 22, 184
local wantedBoard

local function FillWanted()
	for _, b in ipairs(boards) do b.back:Hide(); b.plank:Hide(); b.lip:Hide() end
	local list = {}
	for _, e in ipairs(MLL.entries) do
		if MLL.IsFound(e.k) and Shape(e) == "wanted" then list[#list + 1] = e end
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	local cols = math.floor((W - 2 * PAD + POST_GAP) / (POST_W + POST_GAP))
	local rows = math.max(2, math.ceil(#list / cols))
	local left = PAD + math.floor((W - 2 * PAD - (cols * POST_W + (cols - 1) * POST_GAP)) / 2)
	-- the board: a dark frame round a plank of lighter wood (its own textures, so the cubbies keep theirs)
	if not wantedBoard then
		wantedBoard = { frame = child:CreateTexture(nil, "BACKGROUND", nil, 2), back = child:CreateTexture(nil, "BACKGROUND", nil, 3) }
		Wood(wantedBoard.frame, true)
		Wood(wantedBoard.back, false)
	end
	local board = wantedBoard
	board.frame:ClearAllPoints(); board.frame:SetPoint("TOPLEFT", child, "TOPLEFT", PAD - 10, -4); board.frame:SetSize(W - 2 * PAD + 20, rows * POST_ROW + 12)
	board.back:ClearAllPoints(); board.back:SetPoint("TOPLEFT", board.frame, "TOPLEFT", 5, -5); board.back:SetPoint("BOTTOMRIGHT", board.frame, "BOTTOMRIGHT", -5, 5)
	board.frame:Show(); board.back:Show()
	for i = 1, #cubbies do cubbies[i].frame:Hide(); cubbies[i].back:Hide() end
	for i, e in ipairs(list) do
		local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
		local h = Hash(e.k)
		local s = GetSpine(i)
		HideLines(s)
		s.flat = nil
		s.noRead = TextLength(e) == 0
		s.entry = e
		s:SetSize(POST_W, POST_H + 18)
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", child, "TOPLEFT", left + col * (POST_W + POST_GAP) + (h % 5) - 2, -16 - row * POST_ROW - (h % 4))
		s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT"); s.bg:SetPoint("TOPRIGHT"); s.bg:SetHeight(POST_H)
		local art = MLL.WantedArt and MLL.WantedArt(e)
		s.band1:Hide()
		if art then
			s.bg:SetTexture(art.tex)
			s.bg:SetTexCoord(art.tc[1], art.tc[2], art.tc[3], art.tc[4])
			s.bg:SetVertexColor(1, 1, 1)
		else
			-- our own torn page, a different corner each, with WANTED across the top
			s.bg:SetTexture([[Interface\AddOns\MyLittleLibrary\media\PageTorn]])
			local u = (h % 3) * 0.04
			s.bg:SetTexCoord(u, u + 0.88, 0.04, 0.96)
			local tint = 0.86 + (h % 11) / 100
			s.bg:SetVertexColor(tint, tint * 0.93, tint * 0.8)
			-- a red rule under WANTED
			s.band1:Show(); s.band1:ClearAllPoints()
			s.band1:SetPoint("TOPLEFT", 16, -36); s.band1:SetPoint("TOPRIGHT", -16, -36); s.band1:SetHeight(2)
			s.band1:SetColorTexture(0.42, 0.08, 0.04, 0.9)
		end
		-- the name slip under the poster
		s.band2:Show(); s.band2:ClearAllPoints(); s.band2:SetPoint("BOTTOMLEFT", 6, 0); s.band2:SetPoint("BOTTOMRIGHT", -6, 0); s.band2:SetHeight(16)
		s.band2:SetColorTexture(0.86, 0.80, 0.66, 1)
		-- a nail at the top
		s.icon:SetTexCoord(0, 1, 0, 1)
		s.icon:SetTexture([[Interface\AddOns\MyLittleLibrary\media\Seal]])
		s.icon:SetVertexColor(0.45, 0.42, 0.40)
		s.icon:ClearAllPoints(); s.icon:SetSize(9, 9); s.icon:SetPoint("CENTER", s, "TOP", 0, -4)
		s.icon:Show()
		if not s.wantedHead then
			s.wantedHead = s:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		end
		s.wantedHead:ClearAllPoints(); s.wantedHead:SetPoint("TOP", 0, -14)
		s.wantedHead:SetTextColor(0.42, 0.08, 0.04)
		s.wantedHead:SetText("WANTED")
		s.wantedHead:SetShown(not art)
		-- a done poster: the skull and crossbones over its bottom right corner, like a stamp
		if not s.skull then s.skull = s:CreateTexture(nil, "OVERLAY", nil, 6) end
		s.skull:SetTexture([[Interface\AddOns\MyLittleLibrary\media\SkullBones]])
		s.skull:ClearAllPoints(); s.skull:SetSize(30, 30); s.skull:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -2, 14)
		s.skull:SetShown(MLL.WantedDone(e))
		PlainLabel(s.label, 8, 0.22, 0.13, 0.05, 2)
		s.label:SetPoint("BOTTOMLEFT", 8, 0); s.label:SetPoint("BOTTOMRIGHT", -8, 0); s.label:SetHeight(16)
		local name = e.n:gsub("^[Ww][Aa][Nn][Tt][Ee][Dd]%s*[:!%-]?%s*", "")
		if name == "" then name = e.n end
		s.label:SetText(name)
		s.label:Show()
		s:Show()
	end
	for i = #list + 1, #spines do spines[i]:Hide() end
	child:SetHeight(rows * POST_ROW + 20)
	win.count:SetText(string.format("%d wanted poster%s on the board", #list, #list == 1 and "" or "s"))
end

-- A mark on every piece that has pages to read, so it shows at a glance without hovering:
-- a bookmark ribbon poking out of the top of a book, and a quill before the name everywhere
-- else (Jon, 14 Dec). Tooltip-only pieces get none.
local RIBBON = { 0.72, 0.08, 0.10 }
local function Ribbon(s)
	if not s.ribbon then
		s.ribbon = s:CreateTexture(nil, "OVERLAY", nil, 6)
		s.ribbonTip = s:CreateTexture(nil, "OVERLAY", nil, 7)
	end
	local r, tip = s.ribbon, s.ribbonTip
	r:Hide(); tip:Hide()
	if s.gold then for _, g in ipairs(s.gold) do g:Hide() end end
	-- the hover glow: the whole piece, except on the trinket shelf where it lights just the name plate
	local hl = s:GetHighlightTexture()
	if hl then
		hl:ClearAllPoints()
		if mode == "books" and s.lean then
			-- a leaning book: the glow in the shape of the leaning book, smooth-edged
			local k = s.lean / 100
			hl:SetTexture([[Interface\AddOns\MyLittleLibrary\media\LeanBook]]); hl:SetVertexColor(0.35, 0.55, 1, 0.7)
			hl:SetPoint("CENTER"); hl:SetSize(64 * k, 128 * k)
		else
			hl:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight"); hl:SetVertexColor(1, 1, 1, 1)
			if mode == "trinkets" then hl:SetPoint("BOTTOMLEFT", 0, 0); hl:SetPoint("BOTTOMRIGHT", 0, 0); hl:SetHeight(20)
			else hl:SetAllPoints() end
		end
	end
	local e = s.entry
	if mode == "books" then return end -- upright or lying flat already says whether a book reads
	if not (s:IsShown() and e) or s.noRead or s.flat or TextLength(e) == 0 then return end
	if mode == "trinkets" then
		-- a readable trinket: a thin gold frame round its name plate
		if not s.gold then
			s.gold = {}
			for i = 1, 4 do s.gold[i] = s:CreateTexture(nil, "OVERLAY", nil, 5); s.gold[i]:SetColorTexture(0.95, 0.78, 0.30, 1) end
		end
		local g = s.gold
		g[1]:ClearAllPoints(); g[1]:SetPoint("BOTTOMLEFT", 0, 19); g[1]:SetPoint("BOTTOMRIGHT", 0, 19); g[1]:SetHeight(1)
		g[2]:ClearAllPoints(); g[2]:SetPoint("BOTTOMLEFT", 0, 0); g[2]:SetPoint("BOTTOMRIGHT", 0, 0); g[2]:SetHeight(1)
		g[3]:ClearAllPoints(); g[3]:SetPoint("BOTTOMLEFT", 0, 0); g[3]:SetSize(1, 20)
		g[4]:ClearAllPoints(); g[4]:SetPoint("BOTTOMRIGHT", 0, 0); g[4]:SetSize(1, 20)
		for i = 1, 4 do g[i]:Show() end
		return
	end
	if mode == "letters" or mode == "stones" then
		-- a readable letter, page or tablet: the quill drawn on its bottom right corner
		r:SetTexture([[Interface\AddOns\MyLittleLibrary\media\Quill]]); r:SetVertexColor(1, 1, 1)
		r:SetSize(16, 16); r:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -3, 4)
		r:Show()
		-- keep the name clear of it
		if mode == "letters" then s.label:SetPoint("BOTTOMRIGHT", -20, 4)
		else s.label:SetHeight(s:GetHeight() - 30); s.label:SetPoint("CENTER", 0, 2) end
		return
	end
	if mode ~= "books" then
		-- every tab but the bookshelf: a little quill before the name (our own drawing, media\Quill)
		local txt = s.label:GetText()
		local size = mode == "scrolls" and 9 or 10
		if txt then s.label:SetText("|TInterface\\AddOns\\MyLittleLibrary\\media\\Quill:" .. size .. ":" .. size .. ":0:0|t " .. txt) end
		return
	end
	r:SetColorTexture(RIBBON[1], RIBBON[2], RIBBON[3], 1)
	tip:SetColorTexture(RIBBON[1] * 0.6, RIBBON[2] * 0.6, RIBBON[3] * 0.6, 1)
	r:ClearAllPoints(); tip:ClearAllPoints()
	if mode == "books" then
		-- a bookmark: out of the top of the spine, a little right of centre
		local w = s:GetWidth()
		r:SetSize(3, 11); r:SetPoint("BOTTOM", s, "TOP", math.floor(w * 0.2), -5)
		tip:SetSize(3, 2); tip:SetPoint("TOP", r, "TOP", 0, 0)
	else
		-- a tag over the top right corner
		r:SetSize(4, 14); r:SetPoint("TOPRIGHT", s, "TOPRIGHT", -6, 4)
		tip:SetSize(4, 2); tip:SetPoint("BOTTOM", r, "BOTTOM", 0, 0)
	end
	r:Show(); tip:Show()
end

-- A small red check on every piece you have read in the library (opened in the reader or the
-- library window). "Red check on read pieces" in the settings turns it off (Jon, 18 Dec).
local function ReadMark(s)
	if not s.readMark then
		s.readMark = s:CreateTexture(nil, "OVERLAY", nil, 7)
		s.readMark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		s.readMark:SetVertexColor(1, 0.12, 0.12)
	end
	local m, e = s.readMark, s.entry
	m:Hide()
	local read = e and MLL.IsRead and MLL.IsRead(e.k)
	if e and e.parts and MLL.IsRead then
		read = true
		for _, p in ipairs(e.parts) do if not MLL.IsRead(p.k) then read = false end end
	end
	if not (s:IsShown() and e and MLL.db.settings.readMarks and read) then return end
	m:ClearAllPoints()
	local h = s:GetHeight()
	if h <= 24 then
		-- a book lying on its side, a rolled scroll or a slip: at its right end
		local sz = math.min(12, h - 1)
		m:SetSize(sz, sz); m:SetPoint("RIGHT", s, "RIGHT", mode == "books" and -2 or -5, 0)
	elseif mode == "books" and s.lean then
		-- a leaning book: at the middle of its bottom end, on the cover (the frame is the
		-- upright box around the tilted book, so step from its centre down the tilted spine)
		local a, d = math.pi / 12, s.lean / 2 - 6
		m:SetSize(10, 10); m:SetPoint("CENTER", s, "CENTER", -d * math.sin(a), -d * math.cos(a))
	elseif mode == "books" then
		-- an upright book: bottom middle of the spine, below the lower band and the title
		m:SetSize(10, 10); m:SetPoint("BOTTOM", s, "BOTTOM", 0, 0)
	else
		m:SetSize(13, 13); m:SetPoint("TOPLEFT", s, "TOPLEFT", 2, -2)
	end
	m:Show()
end

function MLL.RefreshShelfReadMarks()
	for _, sp in ipairs(spines) do ReadMark(sp) end
	if caseWin and caseWin:IsShown() then for _, sp in ipairs(caseWin.spines) do ReadMark(sp) end end
end

-------------------------------------------------------------------------------
-- An open container's window: the pieces it holds, each with the item's own game icon on boards like the
-- trinket shelf's, under a heading per kind (Jon, 31 Dec 2026).
-------------------------------------------------------------------------------

local CASE_COLS, CASE_STEP = 5, 66 -- pieces to a board; a trinket's width and gap
local CASE_INNER = CASE_COLS * CASE_STEP - 8

local function BuildCase()
	local f = CreateFrame("Frame", "MyLittleLibraryCase", UIParent, "BasicFrameTemplateWithInset")
	f:SetScale(MLL.db.settings.scale or 1)
	f:SetSize(CASE_INNER + 2 * PAD + 40, 4 * SHELF_H + 68)
	f:SetPoint("TOPLEFT", win, "TOPRIGHT", 4, 0)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	tinsert(UISpecialFrames, "MyLittleLibraryCase")
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.title:SetPoint("TOP", 0, -6)
	local wood = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	wood:SetPoint("TOPLEFT", 8, -28); wood:SetPoint("BOTTOMRIGHT", -8, 28)
	Wood(wood, true)
	f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	f.scroll:SetPoint("TOPLEFT", 8, -32); f.scroll:SetPoint("BOTTOMRIGHT", -30, 30)
	f.child = CreateFrame("Frame", nil, f.scroll)
	f.child:SetSize(CASE_INNER + 2 * PAD, 10)
	f.scroll:SetScrollChild(f.child)
	f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.count:SetPoint("BOTTOMLEFT", 14, 10)
	f.spines, f.boards, f.heads = {}, {}, {}
	f:Hide() -- before OnHide is set: this first hide is not a closing
	-- shut by its X or Escape: the picture on the shelf shuts too
	f:SetScript("OnHide", function() if openCase then OpenCase(nil) end end)
	caseWin = f
end

local function FillCase()
	local c
	for _, x in ipairs(CASES) do if x.key == openCase then c = x end end
	local list, n, sec = {}, {}, {}
	for _, e in ipairs(MLL.entries) do
		local g, gs = CaseOf(e)
		if c and g == c.key and MLL.IsFound(e.k) then
			list[#list + 1] = e
			sec[e] = gs
			n[gs] = (n[gs] or 0) + 1
		end
	end
	if #list == 0 then OpenCase(nil); return end
	table.sort(list, function(a, b)
		if sec[a] ~= sec[b] then return sec[a] < sec[b] end
		return a.n < b.n
	end)
	local f = caseWin
	for _, head in pairs(f.heads) do head:Hide() end
	local col, row, last = 0, 0, nil
	for i, e in ipairs(list) do
		local gs = sec[e]
		if gs ~= last or col == CASE_COLS then col, row = 0, row + 1 end
		if gs ~= last then
			last = gs
			DrawHead(f.heads, f.child, gs, c.sections[gs], c.color, n[gs], row)
		end
		local s = GetSpine(i, f.spines, f.child)
		s.entry = e
		s.noRead = NothingToOpen(e)
		s:SetSize(58, 74)
		s:ClearAllPoints()
		s:SetPoint("BOTTOMLEFT", f.child, "TOPLEFT", PAD + col * CASE_STEP, -(row * SHELF_H) + BOARD_H)
		s.bg:ClearAllPoints(); s.band1:ClearAllPoints(); s.band2:ClearAllPoints()
		DrawTrinket(s, e)
		s:Show()
		Ribbon(s); ReadMark(s)
		col = col + 1
	end
	for i = #list + 1, #f.spines do f.spines[i]:Hide() end
	local rows = math.max(row, 4) -- the window is four boards tall: no bare wood under a small collection
	DrawBoards(rows, CASE_INNER, f.boards, f.child)
	f.child:SetHeight(rows * SHELF_H + 4)
	f.title:SetText(c.name)
	f.count:SetText(string.format(#list == 1 and "%d piece" or "%d pieces", #list))
end

function OpenCase(key)
	if key == openCase then return end
	openCase = key
	if SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then PlaySound(key and SOUNDKIT.IG_BACKPACK_OPEN or SOUNDKIT.IG_BACKPACK_CLOSE) end
	if key then
		if not caseWin then BuildCase() end
		caseWin.scroll:SetVerticalScroll(0)
		FillCase()
		if openCase then caseWin:Show(); caseWin:Raise() end
	elseif caseWin then
		caseWin:Hide()
	end
	for i, c in ipairs(CASES) do -- the pictures on the shelf: open or shut
		if caseButtons[i] then caseButtons[i].art:SetTexture("Interface\\AddOns\\MyLittleLibrary\\media\\" .. c.art .. (openCase == c.key and "Open" or "")) end
	end
end

function Refresh()
	for _, b in ipairs(caseButtons) do b:Hide() end
	if writHead then writHead:Hide() end
	for _, head in pairs(trinketHeads) do head:Hide() end
	if craftHead then craftHead:Hide() end
	if briefHead then briefHead:Hide() end
	if fortHead then fortHead:Hide() end
	if mageHead then mageHead:Hide() end
	if intelHead then intelHead:Hide() end
	for _, p in pairs(slipPlanks) do p:Hide() end
	if letterHeads then for _, fs in pairs(letterHeads) do fs:Hide() end end
	wipe(shapeCache); wipe(variantCache) -- a piece read since may have a new tooltip line
	if wantedBoard and mode ~= "wanted" then wantedBoard.frame:Hide(); wantedBoard.back:Hide() end
	for _, sp in ipairs(spines) do
		if sp.wantedHead then sp.wantedHead:Hide() end
		if sp.skull then sp.skull:Hide() end
		sp.bg:SetTexCoord(0, 1, 0, 1); sp.icon:SetVertexColor(1, 1, 1); sp.band1:SetVertexColor(1, 1, 1, 1)
		if sp.bg.SetRotation then sp.bg:SetRotation(0) end
	end
	if mode == "scrolls" then FillScrolls() elseif mode == "letters" then FillLetters() elseif mode == "maps" then FillMaps()
	elseif mode == "wanted" then FillWanted()
	else Fill(mode == "trinkets" and "trinket" or mode == "stones" and "tablet" or nil) end
	for _, sp in ipairs(spines) do Ribbon(sp); ReadMark(sp) end
	-- an open container's window belongs to the trinket shelf: it follows changes there, and goes with it
	if openCase then if mode == "trinkets" then FillCase() else OpenCase(nil) end end
	win.title:SetText("My Little Library: " .. (mode == "scrolls" and "scroll wall" or mode == "trinkets" and "trinket shelf" or mode == "letters" and "letter box" or mode == "stones" and "stone hall" or mode == "maps" and "map wall" or mode == "wanted" and "wanted board" or "bookshelf")
		.. (MLL.showAll and MLL.DEBUG_TAG or ""))
	win.tabBooks:SetEnabled(mode ~= "books")
	win.tabScrolls:SetEnabled(mode ~= "scrolls")
	win.tabTrinkets:SetEnabled(mode ~= "trinkets")
	win.tabLetters:SetEnabled(mode ~= "letters")
	win.tabStones:SetEnabled(mode ~= "stones")
	win.tabMaps:SetEnabled(mode ~= "maps")
	win.tabWanted:SetEnabled(mode ~= "wanted")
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
	if MLL.AddCog then MLL.AddCog(win) end -- the settings cog beside the X, as on the library window
	win.title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	win.title:SetPoint("TOP", 0, -6)
	-- Seven tabs: the bookshelf, the scroll wall, the trinket shelf, the letter box, the stone hall,
	-- the map wall and the wanted board (a little narrower each since the wanted board joined, to fit).
	local function Tab(text, m, w)
		local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
		b:SetSize(w, 20)
		b:SetText(text)
		b:SetScript("OnClick", function() mode = m; scroll:SetVerticalScroll(0); Refresh() end)
		return b
	end
	win.tabBooks = Tab("Bookshelf", "books", 74)
	win.tabBooks:SetPoint("TOPLEFT", 12, -28)
	win.tabScrolls = Tab("Scroll wall", "scrolls", 76)
	win.tabScrolls:SetPoint("LEFT", win.tabBooks, "RIGHT", 4, 0)
	win.tabTrinkets = Tab("Trinket shelf", "trinkets", 88)
	win.tabTrinkets:SetPoint("LEFT", win.tabScrolls, "RIGHT", 4, 0)
	win.tabLetters = Tab("Letter box", "letters", 74)
	win.tabLetters:SetPoint("LEFT", win.tabTrinkets, "RIGHT", 4, 0)
	win.tabStones = Tab("Stone hall", "stones", 72)
	win.tabStones:SetPoint("LEFT", win.tabLetters, "RIGHT", 4, 0)
	win.tabMaps = Tab("Map wall", "maps", 68)
	win.tabMaps:SetPoint("LEFT", win.tabStones, "RIGHT", 4, 0)
	win.tabWanted = Tab("Wanted", "wanted", 64)
	win.tabWanted:SetPoint("LEFT", win.tabMaps, "RIGHT", 4, 0)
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
	-- With "Open the bookshelf by default" on, a button to open the library window (the list).
	win.libBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	win.libBtn:SetSize(70, 18)
	win.libBtn:SetText("Library")
	-- bottom right, centred on the count line (whose text sits 10 px up), clear of the border and scroll bar
	win.libBtn:SetPoint("RIGHT", win, "BOTTOMRIGHT", -34, 17)
	win.libBtn:SetScript("OnClick", function() if MLL.ToggleWindow then MLL.ToggleWindow() end end)
	win.libBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Library window"); GameTooltip:AddLine("The list of every piece, with search and places.", 1, 1, 1, true); GameTooltip:Show()
	end)
	win.libBtn:SetScript("OnLeave", GameTooltip_Hide)
	win.count = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	win.count:SetPoint("BOTTOMLEFT", 14, 10)
	win:SetScript("OnShow", function(self) self:Raise(); MLL.UpdateShelfLibraryButton(); Refresh() end)
	win:SetScript("OnHide", function() if openCase then OpenCase(nil) end end)
	MLL.OnChange(function() if win:IsShown() then Refresh() end end)
	win:Hide()
end

function MLL.UpdateShelfLibraryButton()
	if win and win.libBtn then win.libBtn:SetShown(MLL.db.settings.shelfDefault and true or false) end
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
