# Builds MyLittleLibrary/Data.lua from the research gathered on 2026-12-13:
#  - Wowhead WoW Forever object list "Books" (type 9), 176 objects, with map coordinates for
#    the first ~60 (the rest hit Wowhead's human check, so only their zone is known)
#  - Wowhead Forever library book guide (40 books, uiMapID + coords, community-corrected)
#  - Sayge's Fortune #1-#29 (Darkmoon Faire)
import re, sys, math

OUT = sys.argv[1]
import os
# Coordinates fetched later from Wowhead object pages: id -> [(uiMapID, "x,y x,y")]
FETCHED = {}
_fp = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fetched_objects.txt")
if os.path.exists(_fp):
    for line in open(_fp, encoding="utf-8"):
        if line.startswith("#") or "|" not in line: continue
        oid, _name, maps = line.rstrip("\n").split("|", 2)
        FETCHED[int(oid)] = [(int(m.split(":")[0]), m.split(":")[1]) for m in maps.split(";") if ":" in m]

# area ID (Wowhead "location") -> uiMapID
AREA = {1519:1453, 1537:1455, 1637:1454, 1638:1456, 1657:1457, 1497:1458, 10:1431, 40:1436, 85:1420,
        12:1429, 17:1413, 33:1434, 45:1417, 4:1419, 267:1424, 11:1437, 331:1440, 8:1435, 44:1433,
        38:1432, 405:1443, 440:1446, 215:1412, 357:1444, 148:1439, 130:1421, 28:1422, 139:1423,
        46:1428, 16:1447, 47:1425, 1:1426, 14:1411, 15:1445, 16591:2548,
        # dungeons -> the zone their entrance is in
        796:1420, 1584:1427, 2057:1422, 2017:1423, 1337:1418, 2597:1416}

# (id, name, new?, maps)  maps: list of (uiMapID, "x,y x,y ...")  — from Wowhead object pages
WITH_COORDS = [
 (179706,"A Treatise on Military Ranks",0,[(1453,"74.8,67.6 74.9,67.4")]),
 (668544,"A Wartorn Land and The Brotherhood",1,[(2548,"62.2,85.4 62.4,85.6")]),
 (175738,"Aegwynn and the Dragon Hunt",0,[(1436,"56.4,30.2 56.4,30.6 56.5,30.2 56.5,30.5"),(1420,"61.8,52.3 61.9,52.5"),(1453,"73.2,6.4 73.2,6.7 76.2,29.4 76.3,29.6 76.4,30.7 76.9,30.5 77,30.3")]),
 (21581,"Aftermath of the Second War",0,[(1419,"64.3,15.4 64.3,15.5"),(1417,"22.4,24.2 22.8,23.8"),(1424,"86.2,51.5"),(1453,"73,9.4 73,9.6 75.4,31.7 76,31.4 76.4,31.6 76.5,31.5 76.6,31.4"),(1457,"55.4,13 55.5,12.5 56.5,14.3")]),
 (659313,"Alden Amberhall",1,[(2548,"59.4,85.4 59.5,85.2")]),
 (696376,"Alliance Military Ranks",1,[(1453,"75.6,66.6 76.1,65.9 76.4,65.3 76.5,65.4 76.5,65.5")]),
 (456674,"Altar of Reverence",0,[(1428,"39.4,27.9 39.6,28 39.6,28.5")]),
 (407347,"Altar of Thorns",0,[(1413,"58.2,26.7")]),
 (180367,"Altar of Zanza",0,[(1434,"13.4,15.1 13.5,15.1")]),
 (19025,"Ancient Inscription",0,[(1440,"50.3,39.5 50.4,39.3 50.5,39.4")]),
 (175734,"Arathor and the Troll Wars",0,[(1424,"48.2,59.2 62.4,20.3 62.4,20.5 62.5,20.4 62.8,20.5"),(1455,"75.4,10.7 75.6,10.6 75.8,10.4 75.9,11.5 76.3,9.3 76.9,9.4 76.9,10.7 77,9.5 77.2,11.8")]),
 (696392,"Archbishop Alonsus Faol",1,[(1453,"54.9,54.8 55.3,56.1 55.6,56.1 55.8,55.4 55.8,56.6")]),
 (175758,"Archimonde's Return and the Flight to Kalimdor",0,[(1413,"62.4,38.7 62.5,38.7"),(1443,"66.4,7.4 66.4,7.6 66.5,7.7"),(1453,"41.5,64.8 51.3,74 51.7,74.1 51.8,74.6")]),
 (696299,"Archmage Khadgar of the Kirin Tor",1,[(1453,"69.3,84 69.6,84.5 69.8,84.3 70.4,85.5 70.5,84.2 70.5,85.2 70.5,85.6")]),
 (21582,"Beyond the Dark Portal",0,[(1419,"65.2,22.8"),(1434,"26.9,77.3"),(1417,"22.4,24.2 22.7,23.9"),(1453,"73.2,6.2 76.3,29.3 76.3,29.5 76.5,29.4 76.5,29.5")]),
 (678602,"Book",1,[(1458,"23,36.4 23.1,36.5 24.1,35.3")]),
 (659308,"Brienne Stormhart",1,[(2548,"60,85")]),
 (674068,"Burnt Page",1,[(1417,"22.4,24.2 22.6,24.5 22.7,23.9")]),
 (410034,"Carved Stone",0,[(1431,"49.4,34 49.5,34")]),
 (410082,"Carved Stone",0,[(1440,"86.9,43.2")]),
 (175726,"Charge of the Dragonflights",0,[(1437,"10,56.6"),(1413,"62.7,36.3"),(1420,"60.8,50.6"),(1440,"34.8,49.7"),(1455,"74.3,9.7 74.4,11.7 74.7,11.5 75.3,10.1 75.4,10.9 75.7,10.4 76.1,11 76.3,11.5 76.8,11.5 76.9,11.2 77.1,10.1")]),
 (175761,"Civil War in the Plaguelands",0,[(1429,"49.7,39.7"),(1420,"62.2,73.1"),(1421,"76.8,1.2"),(1424,"51.2,58.8 51.4,58.4 51.5,58.4 51.5,58.5"),(1458,"66.4,38.3 66.4,38.5 67.4,38.2 67.4,38.5 67.6,38.2 67.6,38.5 67.8,37.4"),(1453,"38.8,62.2 39.2,63.4 39.2,63.6 39.5,63.2 73.2,10 76.3,32.1 76.6,31.5 76.7,31.3"),(1455,"74.9,13 75.4,11.1 75.4,12.1 75.6,10.9 75.7,12.7 75.9,12.2 76.5,11.4 76.8,12.3 76.8,12.7")]),
 (696298,"Danath Trollbane",1,[(1453,"71.1,86.4 71.2,87.5 71.4,86.5 71.5,86.4 71.5,87.1 72,88")]),
 (556650,"Decorated Headstone",1,[(1424,"51.8,52.9")]),
 (37,"Eliza's Tombstone",0,[(1431,"28.3,30.7 28.4,30.1 28.8,30.4 28.8,30.7")]),
 (175855,"Empires' Fall",0,[(1434,"27.9,77.2"),(1446,"52.4,27.9 52.5,27.9"),(1453,"37.8,62.3 38.2,63.8 38.4,62.6 38.5,62.1 38.5,62.5 38.5,63.8")]),
]

# (id, name, new?, [area IDs]) — zone known, exact spot not yet
ZONE_ONLY = [
 (175772,"Admiral Barean Westwind",0,[796]),(659167,"Horde Military Ranks",1,[1637]),
 (425896,"Archivists of the Monastery",0,[796]),(570207,"Archmage Khadgar",1,[16544]),
 (175771,"Arellas Fireleaf",0,[796]),(123463,"Baelog's Journal",0,[1337]),
 (164820,"Dark Keeper Nameplate",0,[1584]),(175773,"Dorgar Stoenbrow",0,[796]),
 (407505,"Etched Carving",0,[17]),(174746,"Etched Note",0,[1]),(613713,"Evenshade's Journal",1,[16651]),
 (175731,"Exile of the High Elves",0,[1497,1657]),(175774,"Fellari Swiftarrow",0,[796]),
 (667574,"Fern Crimsonleaf",1,[16591]),(175775,"Ferren Marcus",0,[796]),
 (177205,"Forestlord and the first Druids",0,[1638]),(650519,"Fossilized Egg",1,[1537]),
 (696296,"General Turalyon",1,[1519]),(650521,"Geru Strider",1,[1537]),(667572,"Gnawed on Forearm",1,[16591]),
 (696504,"Grand Admiral Daelin Proudmoore",1,[1519]),(573811,"Gravestone",1,[616]),
 (175776,"Harthal Truesight",0,[796]),(177209,"Hatred of the Centaur",0,[1638]),
 (644442,"Here Lies King Terenas Menethil II",1,[1497]),(650525,"Highborne Astrolabe",1,[1537]),
 (175777,"Holia Sunshield",0,[796]),(124374,"Horatio Montgomery, M.D.",0,[1519]),
 (650527,"Horde Catapult",1,[1537]),(175749,"Icecrown and the Frozen Throne",0,[1497,12]),
 (181062,"In Loving Memory",0,[267]),(175778,"Invar One-Arm",0,[796]),
 (175736,"Ironforge - the Awakening of the Dwarves",0,[1537,215,17]),
 (175754,"Kel'Thuzad and the Forming of the Scourge",0,[1497,267]),
 (175741,"Kil'jaeden and the Shadow Pact",0,[10]),(696503,"King Llane I of the House of Wrynn",1,[1519]),
 (667573,"Knights of the Brotherhood",1,[16591]),(696295,"Kurdran Wildhammer",1,[1519]),
 (688047,"Lady Isolde Brightlance",1,[16591]),(696505,"Lady Mara Fordragon",1,[1519]),
 (175751,"Lethargy of the Orcs",0,[12,17]),(179707,"Military Ranks of the Horde & Alliance",0,[1637]),
 (1726,"Missing: Corporal Keeshan",0,[44]),(177207,"Mists of Dawn",0,[1638]),
 (21004,"Monument to Grom Hellscream",0,[331]),(175729,"Mount Hyjal and Illidan's Gift",0,[1519,10]),
 (660331,"Note",1,[1519]),(175763,"Old Hatreds - The Colonization of Kalimdor",0,[440,2057]),
 (175779,"Orman of Stromgarde",0,[796]),(176366,"Pet Fish",0,[1519,1637,15]),
 (650524,"Pteradon Skeleton",1,[1537]),(696297,"Ranger Captain Alleria Windrunner",1,[1519]),
 (175760,"Rise of the Blood Elves",0,[1657,12]),(175742,"Rise of the Horde",0,[1537,14,8]),
 (650520,"Roc Talon",1,[1537]),(179909,"Rock of Durotan",0,[2597]),
 (659310,"Roderick the Unbroken",1,[16591]),(659311,"Rosalind Ashwood",1,[16591]),
 (175724,"Sargeras and the Betrayal",0,[17,45,331]),(650523,"Saurial Egg",1,[1537]),
 (441947,"Shrine of the Beast",0,[16]),(441946,"Shrine of the Moon",0,[47]),
 (659309,"Sir Howard Armstrong",1,[16591]),(177204,"Sorrow of the Earthmother",0,[1638]),
 (573815,"Sparkle",1,[616]),(175757,"Sunwell - The Fall of Quel'Thalas",0,[33,331]),
 (175746,"The Alliance of Lordaeron",0,[1537,1519,267]),(175755,"The Alliance Splinters",0,[1584]),
 (658980,"The Armor of Mannoroth",1,[1637]),(175750,"The Battle of Grim Batol",0,[1537,215,11]),
 (175759,"The Betrayer Ascendant",0,[1657]),(175748,"The Birth of the Lich King",0,[10,267]),
 (175745,"The Dark Portal and the Fall of Stormwind",0,[44,8,4]),
 (175733,"The Founding of Quel'Thalas",0,[148,10]),(175735,"The Guardians of Tirisfal",0,[1519]),
 (175747,"The Invasion of Draenor",0,[2057]),(21583,"The Kaldorei and the Well of Eternity",0,[1519,11]),
 (175740,"The Last Guardian",0,[40,38]),(175762,"The Lich King Triumphant",0,[2017,2057]),
 (175752,"The New Horde",0,[1519,8,17]),(175725,"The Old Gods and the Ordering of Azeroth",0,[1537,1657,1497]),
 (175756,"The Scourge of Lordaeron",0,[40]),(175732,"The Sentinels and the Long Vigil",0,[33,357]),
 (175737,"The Seven Kingdoms",0,[1519]),(650518,"The Skull of Tyrannistrasz",1,[1537]),
 (175854,"The Twin Empires",0,[440,33]),(175727,"The War of the Ancients",0,[1519,1657]),
 (177208,"The White Stag and the Moon",0,[1638]),(175730,"The World Tree and the Emerald Dream",0,[1519,1657]),
 (650522,"Toothgnasher's Skeleton",1,[1537]),(673928,"Torn Page",1,[]),(678414,"Torn Page",1,[1497]),
 (447821,"Torn Scroll",0,[1584]),(650526,"Uldaman Relics",1,[1537]),(650528,"Uldaman Reliefs",1,[1537]),
 (2082,"Uther the Lightbringer",0,[28]),(175780,"Valea Twinblades",0,[796]),
 (175753,"War of the Spider",0,[1519]),(175739,"War of the Three Hammers",0,[1537,215,1519]),
 (175856,"Wrath of Soulflayer",0,[33,440]),(175781,"Yana Bloodspear",0,[796]),
 (24777,"Yuriv's Tombstone",0,[130]),
]
# Found by cross-checking Wowpedia's readable objects against Wowhead Forever search (2026-12-13).
# Added only when fetched_objects.txt has their page (so their place is known).
WOWPEDIA_NEW = [(180666,"Draconic for Dummies"),(180794,"Journal of Jandice Barov"),
 (175926,"Mrs. Dalson's Diary"),(177787,"Rackmore's Log"),(142715,"Tablet of Theka"),(20923,"Stone of Remembrance"),
 (17189,"The Fall of Ameth'Aran"),(17188,"The Lay of Ameth'Aran"),(177199,"Archbishop Alonsus Faol"),
 (175659,"Here Lies King Terenas Menethil II")]
# Inside dungeons, where Wowhead has no map: the zone of the entrance.
WOWPEDIA_ZONE = {142715: 1446, 180794: 1422}  # Tablet of Theka: Zul'Farrak (Tanaris); Jandice Barov: Scholomance (W. Plaguelands)
# Six different nameplates, four archivist plaques, two etched carvings: separate entries, each its own
# object (and so its own text). Wowhead Forever object pages, checked 2026-12-19.
EXTRA_COPIES = {"Dark Keeper Nameplate": [164820, 164821, 164822, 164823, 164824, 164825],
                "Archivists of the Monastery": [425896, 425897, 425898, 425899],
                "Etched Carving": [407505, 407510]}

# Library books (returnable) — Wowhead Forever guide + community corrections (uiMapID, x, y, container)
LIBRARY = [
 ("Everyday Etiquette",1447,20.7,62.0,"Book"),("Nar'thalas Almanac, Vol. 74",1439,59.6,22.2,"Scrolls"),
 ("Demons and You",1443,55.1,26.2,"Mysterious Book"),("RwlRwlRwlRwl!",1445,57.2,20.8,"Waterlogged Book"),
 ("Northern Kalimdor - A Comprehensive Guide",1448,65.2,3.3,"Inside Timbermaw Hold"),
 ("The Liminal and the Arcane",1444,50.6,15.7,"Book"),("The Lessons of Ta'zo",1454,38.7,78.4,"Tablet"),
 ("Fury of the Land",1442,74.4,85.7,"Scrolls"),("Legends of the Tidesages",1446,72.7,47.8,"Book"),
 ("Arcanic Systems Manual",1413,56.3,8.8,"Manual"),("Baxtan: On Destructive Magics",1413,62.7,36.3,"Goblin Tome"),
 ("Secrets of the Dreamers",1413,46.0,36.5,"Scrolls, in the Wailing Caverns entrance cave (52.8 54.7 inside)"),
 ("Geomancy: The Stone-Cold Truth",1441,34.4,40.1,"Scrolls"),("Ka-Boom!",1452,60.7,37.7,"Everlook"),
 ("Defensive Magics 101",1416,48.4,57.6,"Manual"),("A Web of Lies: Debunking Myths and Legends",1417,73.6,65.2,"Scrolls"),
 ("Mummies: A Guide to the Unsavory Undead",1418,56.7,39.9,"Scrolls"),("Conjurer's Codex",1419,55.4,32.2,"Book"),
 ("Stonewrought Design",1428,29.0,28.9,"Blackrock Mountain"),("Magma or Lava?",1428,29.6,28.2,"Blackrock Mountain"),
 ("Crimes Against Anatomy",1431,16.6,28.5,"Spellbook, Raven Hill Crypt"),("A Study of the Light",1423,71.8,48.2,"Light's Hope Chapel"),
 ("Scourge: Undead Menace or Misunderstood?",1423,31.3,21.0,"Near Stratholme"),("The Knight and the Lady",1423,47.3,42.3,"Burnt house by the lake"),
 ("Archmage Theocritus' Research Journal",1429,65.4,70.1,"Tower of Azora"),("Venomous Journeys",1425,36.0,72.8,"Book"),
 ("Archmage Antonidas: The Unabridged Autobiography",1455,75.7,10.5,"Hall of Explorers"),
 ("Rumi of Gnomeregan: The Collected Works",1436,52.7,53.8,"Gnomish Tome, Sentinel Hill"),
 ("Runes of the Sorcerer-Kings",1432,77.4,14.0,"Scrolls, ogre cave"),("A Mind of Metal",1427,37.8,49.3,"Book"),
 ("Ataeric: On Arcane Curiosities",1421,43.4,41.2,"Pyrewood"),("The Dalaran Digest, Vol. 23",1421,63.5,63.1,"Ambermill"),
 ("Basilisks: Should Petrification be Feared?",1434,41.4,50.9,"Research Notes"),
 ("A Luddite's Guide to Caring for Your Demonic Pet",1435,61.4,22.4,"Rusted Key Cage drop"),
 ("Sanguine Sorcery",1435,70.0,51.0,"Top of the Sunken Temple"),("The Apothecary's Metaphysical Primer",1420,59.4,52.3,"Brill"),
 ("Necromancy 101",1422,69.4,72.8,"Scholomance upstairs"),("Undead Potatoes",1422,38.3,54.6,"Farmhouse"),
 ("Bewitchments and Glamours",1436,45.4,70.5,"Spellbook, Moonbrook"),("Goaz Scrolls",1437,33.6,47.9,"Scrolls, excavation"),
]
LIBRARY_EXTRA_SPOTS = {"Rumi of Gnomeregan: The Collected Works": [(1432,35.6,48.9)]}

# The quest each library book is handed in for: Wowhead Forever item pages ("objective of"), 2026-12-21.
# Not read (the site stopped answering): The Liminal and the Arcane, Bewitchments and Glamours, Goaz Scrolls;
# those are recognised by the quest's title instead.
LIBRARY_QUEST = {
 "Archmage Theocritus' Research Journal": 79092,
 "Archmage Antonidas: The Unabridged Autobiography": 79091,
 "Everyday Etiquette": 81952,
 "Nar'thalas Almanac, Vol. 74": 78124,
 "Demons and You": 79950,
 "RwlRwlRwlRwl!": 79952,
 "Northern Kalimdor - A Comprehensive Guide": 84397,
 "The Lessons of Ta'zo": 79094,
 "Fury of the Land": 78149,
 "Legends of the Tidesages": 81949,
 "Arcanic Systems Manual": 78145,
 "Baxtan: On Destructive Magics": 79097,
 "Secrets of the Dreamers": 78143,
 "Geomancy: The Stone-Cold Truth": 79947,
 "Ka-Boom!": 84399,
 "Defensive Magics 101": 79948,
 "A Web of Lies: Debunking Myths and Legends": 79949,
 "Mummies: A Guide to the Unsavory Undead": 79951,
 "Conjurer's Codex": 81956,
 "Stonewrought Design": 81953,
 "Magma or Lava?": 84396,
 "Crimes Against Anatomy": 78147,
 "A Study of the Light": 84398,
 "Scourge: Undead Menace or Misunderstood?": 84401,
 "The Knight and the Lady": 84400,
 "Venomous Journeys": 81954,
 "Rumi of Gnomeregan: The Collected Works": 79093,
 "Runes of the Sorcerer-Kings": 78148,
 "A Mind of Metal": 81955,
 "Ataeric: On Arcane Curiosities": 79096,
 "The Dalaran Digest, Vol. 23": 78127,
 "Basilisks: Should Petrification be Feared?": 79535,
 "A Luddite's Guide to Caring for Your Demonic Pet": 79953,
 "Sanguine Sorcery": 81947,
 "The Apothecary's Metaphysical Primer": 79095,
 "Necromancy 101": 84402,
 "Undead Potatoes": 84395,
}

GENERIC = {"Book","Note","Torn Page","Burnt Page","Carved Stone","Etched Carving","Dark Keeper Nameplate",
           "Gravestone","Sparkle","Torn Scroll","Decorated Headstone","Pteradon Skeleton","Archivists of the Monastery"}

STONE = re.compile(r"Tombstone|Headstone|Gravestone|Altar|Shrine|Monument|Carved Stone|Etched Carving|Inscription|"
                   r"Nameplate|Here Lies|In Loving Memory|Rock of|Relics|Reliefs|^(Alliance|Horde) Military Ranks|^Military Ranks of|Pet Fish|Fossilized|"
                   r"Skeleton|Skull of|Egg|Talon|Astrolabe|Catapult|Geru Strider|Sparkle|Archivists")
NOTE = re.compile(r"^(Note|Etched Note|Torn Page|Burnt Page|Torn Scroll|Book)$|Journal|Missing:|Gnawed")
PEOPLE_PLAQUES = {"Admiral Barean Westwind","Alden Amberhall","Archbishop Alonsus Faol","Archmage Khadgar of the Kirin Tor",
  "Archmage Khadgar","Arellas Fireleaf","Brienne Stormhart","Danath Trollbane","Dorgar Stoenbrow","Fellari Swiftarrow",
  "Fern Crimsonleaf","Ferren Marcus","General Turalyon","Grand Admiral Daelin Proudmoore","Harthal Truesight","Holia Sunshield",
  "Horatio Montgomery, M.D.","Invar One-Arm","King Llane I of the House of Wrynn","Kurdran Wildhammer","Lady Isolde Brightlance",
  "Lady Mara Fordragon","Orman of Stromgarde","Ranger Captain Alleria Windrunner","Roderick the Unbroken","Rosalind Ashwood",
  "Sir Howard Armstrong","Uther the Lightbringer","Valea Twinblades","Yana Bloodspear"}

def cat_of(name):
    if name in PEOPLE_PLAQUES or STONE.search(name): return "stone"
    if NOTE.search(name): return "note"
    return "lore"

def cluster(points, radius=2.0):
    groups = []
    for x, y in points:
        for g in groups:
            if math.hypot(g[0]/g[2]-x, g[1]/g[2]-y) <= radius:
                g[0]+=x; g[1]+=y; g[2]+=1; break
        else:
            groups.append([x, y, 1])
    return [(round(g[0]/g[2],1), round(g[1]/g[2],1)) for g in groups]

entries = {}  # key -> dict
order = []
def get(key, name, cat):
    if key not in entries:
        entries[key] = {"n": name, "c": cat, "s": [], "z": [], "ids": []}
        order.append(key)
    return entries[key]

def key_for(name, where):
    return f"{name}@{where}" if name in GENERIC else name

for oid, name, new, maps in WITH_COORDS:
    where = maps[0][0] if maps else 0
    e = get(key_for(name, where), name, cat_of(name)); e["ids"].append(oid)
    for m, pts in maps:
        p = [tuple(float(v) for v in s.split(",")) for s in pts.split()]
        for x, y in cluster(p):
            if not any(s[0]==m and abs(s[1]-x)<1 and abs(s[2]-y)<1 for s in e["s"]):
                e["s"].append((m, x, y))

for oid, name, new, areas in ZONE_ONLY:
    maps = [AREA[a] for a in areas if a in AREA]
    where = maps[0] if maps else 0
    ids = EXTRA_COPIES.get(name, [oid])
    copies = len(ids)
    for i, oid in enumerate(ids):
        key = key_for(name, where) + (f"#{i+1}" if copies > 1 else "")
        e = get(key, name, cat_of(name)); e["ids"].append(oid)
        if FETCHED.get(oid):
            for m, pts in FETCHED[oid]:
                p = [tuple(float(v) for v in s.split(",")) for s in pts.split()]
                for x, y in cluster(p):
                    if not any(s[0]==m and abs(s[1]-x)<1 and abs(s[2]-y)<1 for s in e["s"]):
                        e["s"].append((m, x, y))
            e["z"] = [m for m in e["z"] if not any(s[0]==m for s in e["s"])]
        for m in maps:
            if m not in e["z"] and not any(s[0]==m for s in e["s"]): e["z"].append(m)

for oid, name in WOWPEDIA_NEW:
    if oid not in FETCHED: continue
    key = next((k for k in order if entries[k]["n"] == name), None) or name
    e = get(key, name, cat_of(name)); e["ids"].append(oid)
    for m, pts in FETCHED[oid]:
        p = [tuple(float(v) for v in s.split(",")) for s in pts.split()]
        for x, y in cluster(p):
            if not any(s[0]==m and abs(s[1]-x)<1 and abs(s[2]-y)<1 for s in e["s"]):
                e["s"].append((m, x, y))
    e["z"] = [m for m in e["z"] if not any(s[0]==m for s in e["s"])]
    if not e["s"] and oid in WOWPEDIA_ZONE and WOWPEDIA_ZONE[oid] not in e["z"]: e["z"].append(WOWPEDIA_ZONE[oid])

for name, m, x, y, note in LIBRARY:
    e = get("LIB:" + name, name, "library"); e["s"].append((m, x, y)); e["h"] = note
    for s in LIBRARY_EXTRA_SPOTS.get(name, []): e["s"].append(s)

for i in range(1, 30):
    e = get(f"Sayge's Fortune #{i}", f"Sayge's Fortune #{i}", "fortune")
    e["h"] = "Darkmoon Faire: open a Darkmoon Faire Fortune from Sayge"

# Found in the full Wowhead Forever object list (Jon approved them, 23 Dec 2026). Not all are certain to show text.
# (name, category, object IDs, quests offered, spots, hint)
CRYSTAL, STARTS, NOWHERE = "An audio crystal.", "Offers a quest: the offer's text is kept.", "Nobody has reported where it is yet."
ADDED = [
 ("On the Shal'nan","lore",[658836],[],[(2521,41.7,23.5)],CRYSTAL),
 ("The Shal'nan's Abdication","lore",[658837],[],[(2521,45.1,44.9),(2521,65.3,32.9)],CRYSTAL),
 ("The Rebellion In Eldre'Thalas, Part 1","lore",[658838],[],[(2521,49.8,56.4),(2521,64.0,34.5)],CRYSTAL),
 ("The Rebellion In Eldre'Thalas, Part 2","lore",[658839],[],[(2521,46.6,82.3),(2521,64.2,34.3)],CRYSTAL),
 ("The Rebellion In Eldre'Thalas, Part 3","lore",[658840],[],[(2521,62.1,72.6),(2521,64.6,35.1)],CRYSTAL),
 ("The Rebellion In Eldre'Thalas, Part 4","lore",[658841],[],[(2521,64.7,34.4),(2521,65.9,50.3)],CRYSTAL),
 ("The Sky-Touched Mystery","lore",[671478],[],[(2521,59.4,34.4)],CRYSTAL),
 ("On the Windlord","lore",[671479],[],[(2521,56.0,58.7),(2521,65.7,34.2)],CRYSTAL),
 ("Research from the Master of Vessels","note",[660991],[],[(2482,49.4,69.3)],None),
 ("Note from the Master of Vessels","note",[660996],[],[(2482,49.4,69.2)],None),
 ("Mysterious Letter","note",[660999],[],[(2482,51.4,72.4)],None),
 ("Letter from Dragha","note",[677339],[],[(2548,26.2,44.2)],None),
 # objects that offer a quest
 ("Lost Journal","lore",[654846],[96630],[(1438,59.1,39.4)],STARTS),
 ("Tattered Spellbook","lore",[671518],[98223],[(1437,53.4,54.4)],STARTS),
 ("Unmarked Grave","stone",[651262],[90702],[(2482,22.4,48.8)],STARTS),
 ("Painted Hide","note",[629761],[95260],[(2548,72.3,61.8)],STARTS),
 ("Bookshelf","lore",[710894],[93521],[(2482,76.9,35.4)],STARTS),
 ("Statue of Malorne","stone",[661778],[86611,86612],[(1448,42.0,47.3)],STARTS),
 ("Catalogue of the Wayward","lore",[176192],[5164],[(1422,39.4,66.8)],STARTS),
 ("Feralas: A History","lore",[142958],[2940],[(1438,55.3,91.4)],STARTS),
 ("A Soggy Scroll","note",[2553],[625,624],[(1435,22.8,48.3)],STARTS),
 ("Crumpled Map","note",[2868],[720],[(1418,53.0,34.1)],STARTS),
 ("Torn Scroll","note",[177667],[],[(1423,23.0,73.1),(1423,27.3,85.3)],None),
 ("Sandy Cookbook","lore",[180503],[8313,8307],[(1451,37.9,45.4)],STARTS),
 ("Woodpaw Battle Map","note",[142195],[2902],[(1444,71.6,55.9)],STARTS),
 ("Bloodsail Correspondence","note",[2083],[597,595],[(1434,27.3,69.5)],STARTS),
 ("Bookie Herod's Records","lore",[287],[200],[(1434,43.7,9.4)],STARTS),
 # small world objects
 ("Northern Crystal Pylon","stone",[164955],[],[(1449,56.4,12.4)],None),
 ("Western Crystal Pylon","stone",[164956],[],[(1449,23.8,59.3)],None),
 ("Eastern Crystal Pylon","stone",[164957],[],[(1449,77.4,50.1)],None),
 ("Malyfous's Catalogue","lore",[175927],[],[(1452,61.0,38.7)],None),
 ("James' Journal","note",[178526],[],[(1429,78.7,67.3)],None),
 ("Syndicate Documents","note",[1738,1739,1740],[510,511],[(1416,58.2,67.9)],STARTS),
 ("Rizzle's Unguarded Plans","note",[20805,179888],[1194],[(1441,77.3,77.4)],STARTS),
 ("Tome of Mel'Thandris","lore",[19027],[],[(1440,50.4,39.0)],None),
 ("Altar of Suntara","stone",[148498],[3372],[(1427,41.4,25.5)],STARTS),
 ("Skeletal Remains of Telmius Dreamseeker","other",[179544],[],[],NOWHERE),
 ("Memorial to Sully Balloo","stone",[139852],[],[],NOWHERE),
 ("Mural of Ta'zo","stone",[405149],[],[(1454,38.2,78.3)],None),
 ("Carving","stone",[613436],[],[(1441,31.9,24.0)],None),
 ("Grave Marker","stone",[649125],[],[(2482,22.4,50.1)],None),
 ("Archival Panel","stone",[650303],[],[],NOWHERE),
 ("Partially Digested Journal","note",[649128],[],[],NOWHERE),
 ("Perfumed Note","note",[630604],[],[],NOWHERE),
 ("Missing: Kyle","note",[703334],[],[],NOWHERE),
]
# Pieces only one race can pick up: the finished quest counts as a find for that race alone, because other races
# can do the quest without the piece (Jon, 23 Dec 2026). The name is the client's own (UnitRace's second value).
QUEST_RACE = {"Lost Journal": "NightElf"}
for name, cat, ids, quests, spots, hint in ADDED:
    assert name not in entries, name
    e = get(name, name, cat)
    e["ids"], e["s"], e["quests"] = ids, spots, quests
    if hint: e["h"] = hint

def q(s): return '"' + s.replace("\\","\\\\").replace('"','\\"') + '"'

lines = ["-- My Little Library: known lore pieces. Generated by gen_data.py; edit there, not here.",
 "-- Sources (2026-12-13): Wowhead WoW Forever object list 'Books' and object pages (map coordinates),",
 "-- Wowhead WoW Forever library book guide with community corrections, Method.gg library book guide.",
 "-- s = spots { uiMapID, x, y }, z = zones where it is known to be but the exact spot is not,",
 "-- c = category, h = hint, qs = the quest a library book is handed in for,",
 "-- o = game objects, q (and qs) with o = the quests the object offers, race = the only race whose done quest counts. Unverified in game: spots marked by the player's own finds override these.",
 "local _, ns = ...", "ns.DATA = {"]
for key in order:
    e = entries[key]
    parts = [f"k={q(key)}", f"n={q(e['n'])}", f"c={q(e['c'])}"]
    if key.startswith("LIB:") and e["n"] in LIBRARY_QUEST: parts.append("qs={%d}" % LIBRARY_QUEST[e["n"]])
    if key in QUEST_RACE: parts.append(f"race={q(QUEST_RACE[key])}")
    if e.get("quests"):
        parts.append("q=%d" % e["quests"][0])
        if e["quests"][1:]: parts.append("qs={" + ",".join(str(x) for x in e["quests"][1:]) + "}")
    if e["s"]: parts.append("s={" + ",".join(f"{{{m},{x},{y}}}" for m,x,y in e["s"]) + "}")
    if e["z"]: parts.append("z={" + ",".join(str(m) for m in e["z"]) + "}")
    if e.get("h"): parts.append(f"h={q(e['h'])}")
    if e["ids"]: parts.append("o={" + ",".join(str(i) for i in e["ids"]) + "}")
    lines.append("\t{" + ", ".join(parts) + "},")
lines.append("}")
open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
from collections import Counter
print(len(order), Counter(entries[k]["c"] for k in order))
