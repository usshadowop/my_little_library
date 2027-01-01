# My Little Library (World of Warcraft: Forever, interface 16001)

Keeps every book, plaque, stone, note, library book and Darkmoon fortune you read, so you can reread it, and
shows on the world map what you have and have not found.

- **Library:** `/mll` (or `/library`) or the minimap book button. Group by type or by place (continent > zone),
  search titles and text, read page by page. Missing pieces show where to look; Shift-click or "Waypoint" sets the
  game's waypoint.
- **Map:** the world map shows a found/total bubble per continent; a continent shows one per zone and city; a zone
  shows exact spots (tick = found, hourglass = missing). Hover a bubble for the split by type, click it to zoom in.
  `/mll detail 1|2|3` (or right-click the minimap button) chooses how much the map gives away: continent counts
  only, zone counts, or exact spots.
- **Quest items:** quest items and readable items with lore are kept when they enter your bags: the tooltip's flavour text, and the pages once you open them. `/mll quest` turns this off; `/mll flavor` also keeps every other item that has flavour text.
- **When and where:** every find is logged per character with the date, time, zone, coordinates and how (read, picked up, in the bank). It shows at the top of the text and in the map tooltip.
- **Found before installing:** at each login the addon looks through the character's completed quests. Library books are handed in through quests with the book's own name, so those count as found (`/mll lookback` runs it now). Since 1.11.13 most are known by the quest's ID (`qs` in `Data.lua`), and a book you hand in counts at that moment. The bags are checked at login and the bank tabs when the bank opens.
- **Wanted posters:** click a wanted poster or bounty board and the quest it offers (its text and objectives) goes into
  its own "Wanted posters" section of the library, one entry per quest. The bookshelf window's "Wanted" tab pins them
  to a wanted board, each on the game's own art for that poster (the texture of the poster's model) where it is known,
  otherwise on a plain torn page. Wanted quests you have already done count as found.
  A poster whose quest is turned in gets a skull and crossbones by its title (in the library list, its entry and
  the reader) and stamped on its poster on the board, and its entry says "Killed on:" with the date and character.
  Quests done before the addon are picked up at login (their date is not known).
- **Mailbox letters:** a letter from one of Azeroth's people or a holiday event (Greatfather Winter, Gubber Blump, the
  Lunar Festival's elders) is kept when you open it at a mailbox, in its own "Mailbox letters" section and under "From the
  mailbox" in the bookshelf's letter box. Mail from players, the auction house and Game Masters is never kept, and your
  character's name is taken out. Letters whose quests you finished before 1.13 are added once per character. "Keep
  letters from the mailbox" in the settings turns it off.
- **Gear with a flavor line:** rings, weapons and other gear whose tooltip has a quoted yellow line (the Solid Gold Band)
  count as pieces too when they are in your bags or bank or you are wearing them. On the bookshelf's "Trinket shelf" tab they are kept in
  a jewelry box, a weapon rack, a tool box and (since 1.17) a wardrobe: click one and a window opens beside the shelf with its pieces, each
  with its icon from the game, sorted by kind; click it again to shut it. Odd off-hand items and trinkets stand on the open shelves.
  Since 1.19 older pieces that are rings, necklaces, gems, weapons, tools, armor or bags are kept in them too (`tools/cases.txt`),
  and so is gear you had that no list knows, by the kind of item it is.
- **Page backgrounds:** found pieces show on the background the game uses for them, the same stone, marble, bronze, silver or parchment art as the game's book window. Turn this off with the "Page backgrounds from the game" box.
- **Settings:** the cog next to the library window's X, `/mll settings`, or Game Menu > Options > AddOns > My Little Library. Both places show the same settings.
- **Other commands:** `/mll found`, `/mll missing`, `/mll names` (hide names of missing pieces), `/mll percharacter` (show only books found on this character),
  `/mll pages`, `/mll minimap`, `/mll stats`.

## Data

Version 0.4.0 adds:
- `DataItems.lua` (`tools/gen_items.py`): 1,153 lore items, meaning 388 readable items and 765 quest items with flavour text. It comes from the Forever client's own Item and ItemSparse tables for build 1.60.1.71542 (1.60.1.71346 before 1.5), via wago.tools. Items that start a quest you have done count as found. Since 1.5 it also holds written items that start a quest but have no pages (the Damp Note and 50 more): using one opens the quest offer, and its text is kept as the item's page. Moving to build 71542 also brought 25 newer quest items with flavour text. Since 1.6 it also has the 150 crafting orders ("Craftsman's Writ: Mageweave Bag"); the scroll wall shows them under "Craftsman's Writs", apart from the older Argent Dawn writs ("Craftsman's Writ - Baked Salmon"), which now have their own "Argent Dawn writs" section. Since 1.7 the Ahn'Qiraj war effort's Task Briefings are in too, with a "Task Briefings" section of their own on the scroll wall, and so are the Darkmoon Faire's eight card decks ("Beasts Deck" and the rest), on a shelf of their own under "Darkmoon decks" on the trinket shelf. Starting-zone gift vouchers are left out. Since 1.8 the 105 objects that start a quest (heads, pendants, black boxes, beacons, relics) are in too, as 99 entries: most go on the trinket shelf by their icon, and the two that are letters (General Drakkisath's Command, Preposterously Prosed Postage) go in the letter box. Since 1.9 the trinket shelf ends with sections of its own, each on a new shelf under a heading: Trophies (heads, paws, claws and hooves from beasts and bosses), Midsummer flames (the capital cities' flames), then Darkmoon decks. Since 1.10 the four Green Hills of Stranglethorn chapters stand on the bookshelf one by one until all four are found; then they (and the finished book, if found) become one large green book whose top and bottom bands are thorny vines with a leaf (`media/ThornBand.tga`, `tools/make_thorns.py`) that reads chapter after chapter. Since 1.11 some books have special covers that Jon picked (`tools/make_covers.py` draws the art into `media/Cover_*.tga` and `media/Band_*.tga`; the list is at the top of `Shelf.lua`): The Emerald Dream, Nat Pagle's guide, Nostro's dragon-slaying book, Mythology of the Titans, the two cookbooks, the troll lore books, the gnome engineering books, the eight Librams, the undead books, the two demon books (with the game's Soul Shard icon), Legends of the Tidesages, Venomous Journeys, Wisp Rituals and You, Frost Shock and You, and (since 1.11.2) The Birth of the Lich King, frost blue, with Frostmourne and its icicles as both the top and bottom bands. Since 1.11.1 an item the bundled data does not know (kept in game, like Student Fodder) is shelved by its icon: paper and stone icons (`DataIcons.lua`, `tools/gen_icon_shapes.py`) keep their shape, and anything else goes on the trinket shelf. Since 1.12 (build 71619, still no change in the list of items) it also has the 44 wish coins fished up in the City of Dalaran (`coin`, category "Other writings", a "Dalaran wish coins" section at the end of the trinket shelf), 20 written items with a flavour line that are not quest items (Mining for Dummies, the eight Draconic for Dummies chapters and others), and one entry for each of 12 names whose copies read the same (Tortured Soul and others; `a` lists the copies, and what was found under a copy is carried over at login). 162 entries that Wowhead has not seen in Forever (`u`, from `tools/unconfirmed_items.txt`) are left out of the lists and counts until found. The coins and those written items have no bundled text: their tooltip line is kept in game. For the items of 1.5 to 1.8, shelf shapes and flavour text were added to DataText.lua from the client's item table (gen_text.py was not re-run).
- `DataGear.lua` (`tools/gen_gear.py` from `tools/gear.txt`, 1.16): 121 pieces of gear with a flavour line. The lines are
  not bundled; each is copied from the item's tooltip when you have it. Containers are drawn by `tools/make_cases.py`.
- `DataText.lua` (`tools/gen_text.py`): page text for pieces found before the addon. It holds 489 texts, from the CMaNGOS classic world database and Wowhead Forever pages (`tools/fetched_text.json`). It also has flavour text for 930 items, library books and fortunes. This text shows only for pieces you have found, and your own in-game copy replaces it.
- `DataQuestText.lua` (`tools/gen_quest_text.py`, since 1.15): the quest's words for items that only start a quest and have no text or tooltip line of their own (the Hoof of Lakota'mani), 158 so far, from Wowhead's WoW Forever quest pages (`tools/fetched_quests.json`). 9 are still blank: quests 1, 1155, 3482 and 95331 are developers' placeholders there, and 82070, 92908, 98468, 98472 and 99043 have no page. The script prints the list. A piece with nothing to read says so, does not open from the bookshelf and is not marked as read.
- `DataWanted.lua` (`tools/gen_wanted.py`, 1.2): 33 quests from 29 wanted posters and boards, from Wowhead's Forever
  object pages, with each poster's texture file found through the client's model files on wago.tools.
- `DataMail.lua` (`tools/gen_mail.py`, 1.13): 41 letters, with the texts of the Forever client's own mail table
  (`tools/mail_templates.csv`, MailTemplate, build 1.60.1.71619). The senders, quests and hints are written in the script; its
  top says where each comes from. The table has no senders or quests, so those are the part to check in game. Six letters
  not known to be sent in Forever (`u`) stay out of the lists and counts until found.
- `tools/fetched_objects.txt`: Wowhead Forever coordinates. 112 of 145 world pieces now have exact spots; most of the rest are inside dungeons.

`Data.lua` is generated by `tools/gen_data.py` (259 pieces): 76 lore books, 40 library books, 85 stones and
plaques, 28 notes, 29 Sayge's fortunes and 1 other. Since 1.12 it has 45 more world objects (the `ADDED` list): eight
audio crystals on Zephras Isle, four notes, objects that offer a quest (the offer's text is kept as their page), and
small objects that may or may not show text. Only the Lost Journal has bundled text (from Jon's screenshot, 1.12.1); its finished quest counts as a find for night elves alone (`race`). Objects are also known by their object ID (`o`). Sources: Wowhead's WoW Forever book objects (exact coordinates for about a
third; the rest have their zone only, because Wowhead's human check stopped the scrape), Wowhead's Forever library
book guide with its community corrections, and Method.gg's library book guide. Anything you read that the data does
not know is added where you read it, and your own spot replaces the web's on the map.

`tools/luacheck_lite.py` checks block and bracket balance of the Lua files (no Lua on this machine).
