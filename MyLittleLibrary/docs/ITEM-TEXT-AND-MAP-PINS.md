# Readable text and world map pins (World of Warcraft: Forever)

Findings from building My Little Library (2026-12-13), written for `wow_addon_notes` as
`research/ITEM-TEXT-AND-MAP-PINS.md`. Tags as in that repository's README.

## The client on the owner's machine

- **[game, 1.60.1.71346]** `Wow.exe` file version 1.60.1.71346; `.flavor.info` says `wowf`. Every working
  addon's `.toc` says `## Interface: 16001`.
- **[game]** `_forever_\Interface\AddOns` is a **junction** to `G:\My Drive\Wow Add Ons`. Writing an addon
  folder there installs it; there is no second copy to keep in step.

## Readable text: books, plaques, stones, notes (ItemText)

- **[doc]** Events (`ItemTextDocumentation.lua`, forever branch): `ITEM_TEXT_BEGIN`, `ITEM_TEXT_READY`,
  `ITEM_TEXT_CLOSED`, `ITEM_TEXT_TRANSLATION(delay)`.
- **[source]** `ItemTextFrame.lua` (Blizzard_UIPanels_Game/Mainline): at BEGIN the title is `ItemTextGetItem()`
  and the look is `ItemTextGetMaterial()` (nil means "Parchment"; "Stone", "Marble", "Bronze", "Silver",
  "ParchmentLarge" exist). Each page arrives as READY: `ItemTextGetText()`, `ItemTextGetPage()`,
  `ItemTextHasNextPage()`, `ItemTextNextPage()` / `ItemTextPrevPage()` (each brings another READY),
  `ItemTextGetCreator()` (non-nil for a player-written letter), `ItemTextIsFullPage()`.
- The same events fire for a world object (a book on a table, a plaque) and for a readable item in the bags;
  nothing in them says which. My Little Library looks for a bag item with the same name.
- An addon can turn pages itself to keep the whole text, then turn back to page one
  ([unverified] that this never upsets the player's view; My Little Library does it).
- Text may be plain or simple HTML (`<HTML><BODY><P>`): strip tags to show it in a FontString.

## World map pins (MapCanvas)

- **[source]** Forever's world map is the modern MapCanvas one. Its toc loads `Camelot/...` files with
  `[AllowLoadGameType camelot]`: **camelot is Forever's game type** in Blizzard's toc directives.
- **[source]** Add markers with a data provider: `local p = CreateFromMixins(MapCanvasDataProviderMixin)`,
  define `p:RemoveAllData()` and `p:RefreshAllData()`, then `WorldMapFrame:AddDataProvider(p)`. RefreshAllData
  runs on every map change and show. `self:GetMap():GetMapID()` is the map shown.
- **[source]** Pins: `map:AcquirePin("TemplateName", ...)` makes the pool from an XML virtual frame. The extra
  arguments go to `pin:OnAcquired(...)`. **AcquirePin calls `pin:OnLoad()` itself for a new pin**, so do not
  also give the XML template an OnLoad script (it would run twice). It wires `OnEnter`/`OnLeave` to
  `pin:OnMouseEnter`/`OnMouseLeave` (and asserts the template has no OnEnter/OnLeave of its own), and a click to
  `pin:OnMouseClickAction(button)`. Right clicks pass through (zoom out).
- **[source]** `pin:SetPosition(x, y)` takes 0..1 map coordinates. `pin:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")`
  is a level the world map defines; `pin:SetScalingLimits(1, 1.0, 1.4)` keeps pins a steady size when zooming.
- Define the pin mixin as a plain global table early and copy `MapCanvasPinMixin` into it once the map code is
  loaded, so the addon never depends on load order.
- **[doc]** `C_Map` on Forever has `GetMapInfo` (name, mapType, parentMapID), `GetMapChildrenInfo`,
  `GetMapRectOnMap(child, parent)` (where a zone lies on its continent: minX, maxX, minY, maxY), `GetBestMapForUnit`,
  `GetPlayerMapPosition`, `CanSetUserWaypointOnMap` / `SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x, y))`.
  Walking `parentMapID` gives zone > continent > world for counts at each level. `Enum.UIMapType`: Cosmic 0,
  World 1, Continent 2, Zone 3, Dungeon 4, Micro 5, Orphan 6.
- **[unverified]** uiMapIDs match Classic's (Elwynn 1429, Stormwind 1453, Kalimdor 1414, Eastern Kingdoms 1415):
  Wowhead's Forever pages use these numbers. Forever's new zones have their own (Riverglades 2548).

## Getting game data from the web

- **[game, 2026-12-13]** Wowhead answers 403 to scripts (PowerShell, curl) but serves a real browser. Its Forever
  database exists: `https://www.wowhead.com/forever/objects/books` lists 176 book objects in `g_listviews.objects.data`
  (id, name, `location` = area IDs). Each `/forever/object=ID` page has `g_mapperData` with `uiMapId` and spawn
  coordinates, and the book's pages. **After about 90 page fetches in a row (one per 0.35 s) Wowhead switches to a
  human check** and the rest fail; go slower, or ask the owner.
- Many Forever objects exist twice on Wowhead: the Classic ID ("unchanged") and a new Forever ID ("new"), often
  at different spots. Treat Wowhead's Forever coordinates as better than Classic ones, and the game as better
  than both.
