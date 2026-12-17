--[[
	Map.lua: markers on the game's world map (a MapCanvas data provider).

	What a map shows depends on what it is and the "detail" setting (1, 2 or 3):
	  - the world map: one count bubble per continent, at every detail.
	  - a continent: one bubble per zone and city (2, 3), or one for the whole continent (1).
	  - a zone or city: an exact marker per known spot (3), or one count bubble for the whole
	    map (2), or nothing (1). Pieces whose exact spot is unknown share a bubble in the corner.
	Hover a bubble: found / total by category. Click it: open that map.
	Hover a spot: what it is and whether you have it. Click: waypoint. Shift-click: read it.
]]

local _, MLL = ...

local TEMPLATE = "MyLittleLibraryPinTemplate"
local provider

-------------------------------------------------------------------------------
-- Pins
-------------------------------------------------------------------------------

-- MapCanvasPinMixin's own methods are copied in by SetupMap, once the map code is loaded.
MyLittleLibraryPinMixin = {}
local Pin = MyLittleLibraryPinMixin

function Pin:OnLoad()
	self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
	self:SetScalingLimits(1, 1.0, 1.4)

	self.mask = self:CreateMaskTexture()
	self.mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	self.mask:SetAllPoints()

	self.bg = self:CreateTexture(nil, "BACKGROUND")
	self.bg:SetPoint("TOPLEFT", -2, 2)
	self.bg:SetPoint("BOTTOMRIGHT", 2, -2)
	self.bg:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")

	self.icon = self:CreateTexture(nil, "ARTWORK")
	self.icon:SetAllPoints()
	self.icon:AddMaskTexture(self.mask)

	self.mark = self:CreateTexture(nil, "OVERLAY")
	self.mark:SetSize(12, 12)
	self.mark:SetPoint("BOTTOMRIGHT", 4, -4)

	self.label = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	self.label:SetPoint("TOP", self, "BOTTOM", 0, -1)
	local font, size = self.label:GetFont()
	if font then self.label:SetFont(font, size or 10, "OUTLINE") end

	self.highlight = self:CreateTexture(nil, "HIGHLIGHT")
	self.highlight:SetAllPoints()
	self.highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	self.highlight:SetBlendMode("ADD")
end

-- kind "spot": data = { entry, x, y, mine }
-- kind "bubble": data = { mapID (the map it stands for), x, y, entries, here (true = this map itself) }
function Pin:OnAcquired(kind, data)
	self.kind, self.data = kind, data
	local scale = MLL.db.settings.map.scale or 1
	if kind == "spot" then
		local e = data.entry
		local c = MLL.CAT[e.c] or MLL.CAT.other
		local found = MLL.IsFound(e.k)
		self:SetSize(18 * scale, 18 * scale)
		self.icon:SetTexture(c.icon)
		self.icon:SetDesaturated(not found)
		self.icon:SetAlpha(found and 1 or 0.85)
		self.bg:SetVertexColor(c.color[1], c.color[2], c.color[3], 1)
		self.mark:Show()
		if found then
			self.mark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
		else
			self.mark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Waiting")
		end
		self.label:SetText("")
	else
		local f, t = MLL.Count(data.entries)
		local done = f == t
		self:SetSize(26 * scale, 26 * scale)
		self.icon:SetTexture(done and "Interface\\Icons\\INV_Misc_Book_11" or "Interface\\Icons\\INV_Misc_Book_09")
		self.icon:SetDesaturated(false)
		self.icon:SetAlpha(1)
		if done then self.bg:SetVertexColor(0.3, 1, 0.3, 1) else self.bg:SetVertexColor(1, 0.82, 0.2, 1) end
		self.mark:Hide()
		self.label:SetText(string.format("%d/%d", f, t))
		if done then self.label:SetTextColor(0.4, 1, 0.4) else self.label:SetTextColor(1, 0.82, 0) end
	end
	self:SetPosition(data.x, data.y)
end

local function CategoryLines(tooltip, entries)
	local byCat = {}
	for _, e in ipairs(entries) do
		local c = byCat[e.c]
		if not c then c = { 0, 0 }; byCat[e.c] = c end
		c[2] = c[2] + 1
		if MLL.IsFound(e.k) then c[1] = c[1] + 1 end
	end
	for _, cat in ipairs(MLL.CATEGORIES) do
		local c = byCat[cat.key]
		if c then
			local col = c[1] == c[2] and { 0.4, 1, 0.4 } or { 1, 1, 1 }
			tooltip:AddDoubleLine("|T" .. cat.icon .. ":14|t " .. cat.name, c[1] .. " / " .. c[2], 0.9, 0.9, 0.9, col[1], col[2], col[3])
		end
	end
end

function Pin:OnMouseEnter()
	local tt = GameTooltip
	tt:SetOwner(self, "ANCHOR_RIGHT")
	local d = self.data
	if self.kind == "spot" then
		local e = d.entry
		local c = MLL.CAT[e.c] or MLL.CAT.other
		local found = MLL.IsFound(e.k)
		tt:SetText((found or not MLL.HideNames()) and e.n or "? ? ?", 1, 1, 1, 1, true)
		tt:AddLine(c.name, c.color[1], c.color[2], c.color[3])
		if found then
			tt:AddLine("In your library", 0.4, 1, 0.4)
			for _, l in ipairs(MLL.FindLines(e.k)) do tt:AddLine(l, 0.75, 0.75, 0.75, true) end
		else
			tt:AddLine("Not found yet", 1, 0.5, 0.3)
		end
		if e.h then tt:AddLine(e.h, 0.8, 0.8, 0.8, true) end
		tt:AddLine(string.format("%.1f, %.1f%s", d.x0 * 100, d.y0 * 100, d.mine and "  (where you read it)" or ""), 0.6, 0.6, 0.6)
		tt:AddLine(" ")
		tt:AddLine("Click: set a waypoint", 0.5, 0.8, 1)
		if found then tt:AddLine("Shift-click: read it", 0.5, 0.8, 1) end
	else
		local f, t = MLL.Count(d.entries)
		local title = MLL.MapName(d.mapID)
		if d.here then title = title .. (d.unknownOnly and " (exact spots unknown)" or "") end
		tt:SetText(title, 1, 0.82, 0)
		tt:AddLine(string.format("%d of %d lore pieces found", f, t), 1, 1, 1)
		CategoryLines(tt, d.entries)
		if not d.here then
			tt:AddLine(" ")
			tt:AddLine("Click to zoom in", 0.5, 0.8, 1)
		end
	end
	tt:Show()
end

function Pin:OnMouseLeave()
	GameTooltip:Hide()
end

function Pin:OnMouseClickAction(button)
	if button ~= "LeftButton" then return end
	local d = self.data
	if self.kind == "spot" then
		if IsShiftKeyDown() and MLL.IsFound(d.entry.k) and MLL.ShowEntry then
			MLL.ShowEntry(d.entry)
		else
			MLL.SetWaypoint(d.entry)
		end
	elseif not d.here then
		self:GetMap():SetMapID(d.mapID)
	end
end

-------------------------------------------------------------------------------
-- Data provider
-------------------------------------------------------------------------------

local function Visible(e)
	local s = MLL.db.settings.map
	if s.cats[e.c] == false then return false end
	return true
end

local function ShowSpot(e)
	local s = MLL.db.settings.map
	local found = MLL.IsFound(e.k)
	if found and not s.showFound then return false end
	if not found and not MLL.ShowMissingOnMap() then return false end
	return true
end

local function RefreshPins(self)
	local map = self:GetMap()
	map:RemoveAllPinsByTemplate(TEMPLATE)
	local s = MLL.db.settings.map
	if not s.enabled then return end
	local mapID = map:GetMapID()
	if not mapID then return end
	local info = MLL.MapInfo(mapID)
	local mapType = info and info.mapType or 3
	local isZoneOrBelow = mapType >= Enum.UIMapType.Zone
	local detail = s.detail or 3

	local buckets, order = {}, {}
	local function Bucket(id, here)
		local b = buckets[id]
		if not b then
			b = { mapID = id, entries = {}, seen = {}, sx = 0, sy = 0, n = 0, here = here, unknownOnly = true }
			buckets[id] = b
			order[#order + 1] = b
		end
		return b
	end
	local function AddTo(b, e, x, y)
		if not b.seen[e.k] then b.seen[e.k] = true; b.entries[#b.entries + 1] = e end
		if x then b.sx, b.sy, b.n = b.sx + x, b.sy + y, b.n + 1; b.unknownOnly = false end
	end

	for _, e in ipairs(MLL.entries) do
		if Visible(e) then
			local places = MLL.Places(e)
			local mineHere, spotHere = false, false
			for _, p in ipairs(places) do
				if p.mine and p[1] == mapID then mineHere = p end
				if p[2] and p[1] == mapID then spotHere = true end
			end
			for _, p in ipairs(places) do
				local child, isSelf = MLL.ChildToward(mapID, p[1])
				if child then
					if isSelf then
						if detail >= 3 and isZoneOrBelow and p[2] then
							local skip = mineHere and not p.mine and math.abs(p[2] - mineHere[2]) < 0.02 and math.abs(p[3] - mineHere[3]) < 0.02
							if not skip and ShowSpot(e) then
								map:AcquirePin(TEMPLATE, "spot", { entry = e, x = p[2], y = p[3], x0 = p[2], y0 = p[3], mine = p.mine })
							end
						elseif detail >= 3 and isZoneOrBelow then
							if not spotHere then AddTo(Bucket(mapID, true), e, nil) end
						elseif detail >= 2 or not isZoneOrBelow then
							AddTo(Bucket(mapID, true), e, p[2], p[3])
						end
					else
						-- Above the piece's own map. The world: one bubble per continent.
						-- A continent: one per zone and city (detail 2+), or one for the
						-- whole continent (detail 1). A zone with maps inside it (a city, a
						-- cave): one per inner map (detail 2+), nothing at detail 1.
						local x, y
						if p[2] then x, y = MLL.Translate(p[1], p[2], p[3], mapID) end
						if not x then x, y = MLL.Translate(child, 0.5, 0.5, mapID) end
						if mapType < Enum.UIMapType.Continent or detail >= 2 then
							AddTo(Bucket(child, false), e, x, y)
						elseif mapType == Enum.UIMapType.Continent then
							AddTo(Bucket(mapID, true), e, x, y)
						end
					end
				end
			end
		end
	end

	-- A count bubble for this map itself makes sense only when nothing finer is shown for it.
	for _, b in ipairs(order) do
		if #b.entries > 0 then
			local x, y
			if b.n > 0 then x, y = b.sx / b.n, b.sy / b.n
			elseif b.here then x, y = 0.08, 0.12 -- "somewhere here": out of the way, top left
			else x, y = MLL.Translate(b.mapID, 0.5, 0.5, mapID) end
			if b.here and detail >= 3 and isZoneOrBelow then x, y = 0.08, 0.12 end
			if x then
				map:AcquirePin(TEMPLATE, "bubble", { mapID = b.mapID, x = x, y = y, entries = b.entries, here = b.here, unknownOnly = b.unknownOnly })
			end
		end
	end
end

function MLL.SetupMap()
	if provider or not WorldMapFrame or not MapCanvasPinMixin then return end
	for k, v in pairs(MapCanvasPinMixin) do
		if Pin[k] == nil then Pin[k] = v end
	end
	provider = CreateFromMixins(MapCanvasDataProviderMixin)
	function provider:RemoveAllData()
		self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
	end
	function provider:RefreshAllData()
		local ok, err = pcall(RefreshPins, self)
		if not ok then MLL.Print("map error: " .. tostring(err)) end
	end
	WorldMapFrame:AddDataProvider(provider)
	MLL.OnChange(function()
		if WorldMapFrame:IsShown() then provider:RefreshAllData() end
	end)
end

function MLL.RefreshMap()
	if provider and WorldMapFrame:IsShown() then provider:RefreshAllData() end
end
