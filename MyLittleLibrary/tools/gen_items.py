"""Generate DataItems.lua: every lore-bearing item in the WoW Forever client.

Input: Item.csv and ItemSparse.csv exported from the Forever client's DB2 files for the build
the player runs (wago.tools/db2/<table>/csv?build=1.60.1.71542). This is the game's own item
table, so it lists exactly what exists in Forever, no retail-only items.

Kept:
  readable  - PageID > 0: the item opens a page of text ("<Right Click to Read>").
  quest     - quest items (class 12 or bind-on-quest) with flavour text (Description), and written items
              that start a quest (StartQuestID, e.g. the Damp Note): they have no pages, but using one opens
              the quest offer, whose text the addon keeps as the item's page.
Same-name copies of a quest-starting item, and those in MERGE, become one entry: a = the other item IDs.
Left out: names that mark dead or test items (Deprecated, [PH], Test, OLD, Monster -, ...).

Usage: python -I gen_items.py <dir with Item.csv and ItemSparse.csv> <out DataItems.lua>
"""
import csv, os, re, sys

src, out = sys.argv[1], sys.argv[2]
# Quest-starting items kept: written ones by name, plus any listed in START_OK (Jon's picks from
# /mnt/project-files/quest-items/items-to-approve.md). Gift vouchers are left out (Jon, 21 Dec 2026).
# The crafting orders ("Craftsman's Writ: Mageweave Bag") are in, at Jon's ask (21 Dec 2026): the shelf gives
# them their own section, apart from the Argent Dawn writs ("Craftsman's Writ - Baked Salmon"). So are the
# Ahn'Qiraj war effort's Task Briefings and the Darkmoon Faire's card decks (Jon, 21 Dec 2026), each shown
# in a section of their own.
WRITTEN = re.compile(r"\b(note|notes|notebook|letter|letters|missive|scroll|tablet|journal|diary|book|tome|page|map|orders|"
                     r"report|document|parchment|plans|log|codex|ledger|message|envelope|deed|contract|schedule|handbook|"
                     r"scrawlings|drawing|license|application|label|correspondence|riddle|history|summons|decree)\b", re.I)
CRAFT_WRIT = re.compile(r"^Craftsman's Writ: |Task Briefing|^(Beasts|Elementals|Portals|Warlords|Wilds|Plagues|Dunes|Nightmares) Deck$")
NOT_STARTER = re.compile(r"gift voucher", re.I)
# Group A, quest-starting objects (heads, pendants, black boxes...), approved by Jon on 21 Dec 2026.
START_OK = {
    4613, 4614, 4854, 4903, 4926, 5099, 5102, 5103, 5138, 5179, 5877, 6172, 6196, 7666, 8623, 8704, 8705,
    9326, 10000, 10441, 10590, 11463, 11668, 11818, 12558, 12771, 12780, 13250, 13920, 16303, 16304, 16305,
    16408, 16782, 17409, 18513, 18706, 18969, 18972, 19016, 19018, 19802, 20310, 20741, 20742, 21220, 21221,
    21230, 22520, 22727, 23179, 23180, 23181, 23182, 23183, 23184, 221345, 221976, 228695, 239092, 241655,
    241656, 243203, 246888, 247826, 247862, 249698, 253711, 254695, 255155, 257215, 259461, 259893, 260247,
    266889, 267137, 267138, 268535, 268548, 268579, 268812, 268825, 271612, 271613, 271870, 274776, 275521,
    275722, 275723, 275985, 277154, 277190, 277661, 278049, 278744, 279275, 280390, 280438, 280459, 281142,
    281143, 281145, 281147, 281331, 285963,
}
# Written items with a flavour line that are neither quest items nor readable (Jon, 23 Dec 2026).
WRITTEN_FLAVOUR = {247840, 247841, 247846, 249905, 210188, 18234, 18365, 18228, 258526, 274974, 249397, 281306, 21103, 21104, 21105, 21106, 21107,
                   21108, 21109, 21110}
# Items that are also an object in the world: the object's ID and its spots.
IN_WORLD = {272313: (676059, [(2521, 58.1, 24.1)]), 6278: (2555, [(1445, 31.1, 66.1)])}
# The coins fished up in the City of Dalaran, each with a wish on its tooltip (Jon, 23 Dec 2026).
COINS = range(286263, 286329)
COIN = re.compile(r" (Copper|Silver|Gold) Coin$")
COIN_HINT = "Fished up in the City of Dalaran."
# Same-name items whose flavour text is identical: one entry for all copies (Jon, 23 Dec 2026).
MERGE = {"Ancient Rune Etched Stave", "Gatehouse Shipment", "iCoke Prize Voucher", "Moonlit Lantern", "Nordrassil's Hope",
         "Ring of the Fallen Soldier", "Splinter of Nordrassil", "Titan Relic", "Tortured Soul", "Treated Ancient Blade",
         "Withered Scarf", "Wooden Figurine"}
MAGE_SCROLL = re.compile(r"^Scroll: [A-Z' ]+$")
JUNK = re.compile(r"deprecated|\[ph\]|^test|\btest\b|^old |\(old\d*\)|^monster -|unused|zzold|^zz|placeholder|\bdnd\b|^qa ", re.I)

cls = {}
for r in csv.DictReader(open(f"{src}/Item.csv", encoding="utf-8")):
    cls[int(r["ID"])] = int(r["ClassID"])

def lua(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\r", "").replace("\n", "\\n") + '"'

rows = []
for r in csv.DictReader(open(f"{src}/ItemSparse.csv", encoding="utf-8")):
    iid = int(r["ID"])
    name = r["Display_lang"].strip()
    if not name or JUNK.search(name):
        continue
    desc = r["Description_lang"].strip()
    page = int(r["PageID"] or 0)
    bond = int(r["Bonding"] or 0)
    sq = int(r["StartQuestID"] or 0)
    c = cls.get(iid, -1)
    isquest = c == 12 or bond == 4
    if page > 0:
        cat = "quest" if isquest else "note"
    elif isquest and desc:
        cat = "quest"
    elif sq and not NOT_STARTER.search(name) and (WRITTEN.search(name) or CRAFT_WRIT.search(name) or iid in START_OK):
        cat = "quest"
    elif MAGE_SCROLL.match(name):  # the scrolls a Mage deciphers with Comprehension ("Scroll: VOCE WELL")
        cat = "quest" if isquest else "note"
    elif iid in WRITTEN_FLAVOUR:
        cat = "note"
        if name == "Draconic for Dummies":  # eight items of one name: the flavour line says which chapter
            name = f"{name}, {desc}"
    elif iid in COINS and COIN.search(name):
        cat = "other"
    else:
        continue
    rows.append((name.lower(), iid, name, cat, page > 0, sq, desc))

rows.sort()

# Items that may not exist in Forever (see the file's own heading).
unconfirmed = set()
for line in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "unconfirmed_items.txt"), encoding="utf-8"):
    if not line.startswith("#") and "|" in line: unconfirmed.add(int(line.split("|", 1)[0]))

# Quests that hand out or need each item (tools/item_quests_*.txt): if one is done, the item was carried.
qlinks = {}
here = os.path.dirname(os.path.abspath(__file__))
for fn in ("item_quests_classic.txt", "item_quests_forever.txt"):
    p = os.path.join(here, fn)
    if not os.path.exists(p): continue
    for line in open(p, encoding="utf-8"):
        if line.startswith("#") or "|" not in line: continue
        it, qs = line.strip().split("|", 1)
        for q in qs.split(","):
            if q.strip(): qlinks.setdefault(int(it), set()).add(int(q))
# A quest-starting item with no pages or flavour text that shares its name with another kept item
# (a second Tome of Divinity, the starter copy of A Bloodstained Envelope) joins that item's entry:
# its ID goes into a=, its quest into qs=. Other same-name items stay apart, as before.
alias, merged, first, descof, startsof = {}, set(), {}, {}, {}
for row in rows:
    _, iid, name, cat, readable, sq, desc = row
    descof[iid] = desc
    if name.lower() in first and not readable and (sq or name in MERGE) and (not desc or desc == descof[first[name.lower()]]):
        alias.setdefault(first[name.lower()], []).append(iid)
        qlinks.setdefault(first[name.lower()], set()).update(({sq} if sq else set()) | qlinks.get(iid, set()))
        if sq: startsof.setdefault(first[name.lower()], set()).add(sq)
        merged.add(iid)
    else:
        first.setdefault(name.lower(), iid)
rows = [r for r in rows if r[1] not in merged]
with open(out, "w", encoding="utf-8", newline="\n") as f:
    f.write("-- My Little Library: lore-bearing items in WoW Forever. Generated by tools/gen_items.py; edit there.\n")
    f.write("-- Source: the Forever client's own item tables (Item, ItemSparse) for build 1.60.1.71619, via wago.tools.\n")
    f.write("-- i = itemID, r = readable (has pages), q = quest it starts, qs = quests that give or need it,\n-- a = other item IDs with the same name (copies that share this entry), aq = the quests those copies start, h = hint, coin = a Dalaran wish coin,\n-- u = Wowhead has not seen it in Forever: left out of the lists and counts until found\n-- (a done quest in q or qs means the item was carried: used to count items found before the addon).\n")
    f.write("-- Where each item drops is not in the client, so these have no map spots.\n")
    f.write("local _, ns = ...\nns.DATA_ITEMS = {\n")
    for _, iid, name, cat, readable, sq, _ in rows:
        parts = [f'k="item:{iid}"', f"n={lua(name)}", f'c="{cat}"', f"i={iid}"]
        if readable:
            parts.append("r=true")
        if sq:
            parts.append(f"q={sq}")
        more = sorted(qlinks.get(iid, set()) - {sq})
        if more:
            parts.append("qs={" + ",".join(str(q) for q in more) + "}")
        if iid in alias:
            parts.append("a={" + ",".join(str(a) for a in alias[iid]) + "}")
        if iid in startsof:
            parts.append("aq={" + ",".join(str(x) for x in sorted(startsof[iid])) + "}")
        if iid in IN_WORLD:
            o, spots = IN_WORLD[iid]
            parts.append("s={" + ",".join("{%d,%s,%s}" % sp for sp in spots) + "}, o={%d}" % o)
        if all(x in unconfirmed for x in [iid] + alias.get(iid, [])):
            parts.append("u=true")
        if iid in COINS:
            parts.append(f"h={lua(COIN_HINT)}, coin=true")
        f.write("\t{" + ", ".join(parts) + "},\n")
    f.write("}\n")
from collections import Counter
print(len(rows), Counter((r[3], r[4]) for r in rows), "merged copies", len(merged))
