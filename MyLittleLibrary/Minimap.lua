--[[
	Minimap.lua: a round minimap button. Left-click opens the library, right-click cycles
	the map detail (continent counts > zone counts > exact spots), drag moves it round the ring.
]]

local _, MLL = ...

local button

local function Radius()
	local w = Minimap and Minimap:GetWidth()
	if not w or w < 50 then return 80 end
	return w / 2 + 5
end

local function Place()
	local a = math.rad(MLL.db.settings.minimap.angle or 200)
	local r = Radius()
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

function MLL.UpdateMinimap()
	if not button then return end
	button:SetShown(not MLL.db.settings.minimap.hide)
	Place()
end

function MLL.SetupMinimap()
	if button or not Minimap then return end
	button = CreateFrame("Button", "MyLittleLibraryMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")

	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(24, 24)
	bg:SetPoint("CENTER")
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER")
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(50, 50)
	ring:SetPoint("TOPLEFT")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	button:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			local m = MLL.db.settings.map
			m.detail = (m.detail % 3) + 1
			MLL.Print("Map detail: " .. ({ "continent counts", "zone counts", "exact spots" })[m.detail])
			MLL.Changed()
		else
			MLL.OpenMain()
		end
	end)
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local s = Minimap:GetEffectiveScale()
			MLL.db.settings.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
			Place()
		end)
	end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("My Little Library", 1, 0.82, 0)
		local f, t = MLL.Count(MLL.entries)
		GameTooltip:AddLine(string.format("%d of %d lore pieces found", f, t), 1, 1, 1)
		GameTooltip:AddLine("Left-click: open the " .. (MLL.db.settings.shelfDefault and "bookshelf" or "library"), 0.5, 0.8, 1)
		GameTooltip:AddLine("Right-click: map detail (now " .. ({ "continent counts", "zone counts", "exact spots" })[MLL.db.settings.map.detail] .. ")", 0.5, 0.8, 1)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	MLL.UpdateMinimap()
end
