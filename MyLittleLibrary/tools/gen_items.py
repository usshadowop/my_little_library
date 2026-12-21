"""Generate DataItems.lua: every lore-bearing item in the WoW Forever client.

Input: Item.csv and ItemSparse.csv exported from the Forever client's DB2 files for the build
the player runs (wago.tools/db2/<table>/csv?build=1.60.1.71542). This is the game's own item
table, so it lists exactly what exists in Forever, no retail-only items.

Kept:
  readable  - PageID > 0: the item opens a page of text ("<Right Click to Read>").
  quest     - quest items (class 12 or bind-on-quest) with flavour text (Description), and written items
              that start a quest (StartQuestID, e.g. the Damp Note): they have no pages, but using one opens
              the quest offer, whose text the addon keeps as the item's page.
Same-name copies of a quest-starting item become one entry: a = the other item IDs.
Left out: names that mark dead or test items (Deprecated, [PH], Test, OLD, Monster -, ...).

Usage: python -I gen_items.py <dir with Item.csv and ItemSparse.csv> <out DataItems.lua>
"""
import csv, re, sys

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
START_OK = set()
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
    else:
        continue
    rows.append((name.lower(), iid, name, cat, page > 0, sq, desc))

rows.sort()

# Quests that hand out or need each item (tools/item_quests_*.txt): if one is done, the item was carried.
import os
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
alias, merged, first, descof = {}, set(), {}, {}
for row in rows:
    _, iid, name, cat, readable, sq, desc = row
    descof[iid] = desc
    if name.lower() in first and sq and not readable and (not desc or desc == descof[first[name.lower()]]):
        alias.setdefault(first[name.lower()], []).append(iid)
        qlinks.setdefault(first[name.lower()], set()).update({sq} | qlinks.get(iid, set()))
        merged.add(iid)
    else:
        first.setdefault(name.lower(), iid)
rows = [r for r in rows if r[1] not in merged]
with open(out, "w", encoding="utf-8", newline="\n") as f:
    f.write("-- My Little Library: lore-bearing items in WoW Forever. Generated by tools/gen_items.py; edit there.\n")
    f.write("-- Source: the Forever client's own item tables (Item, ItemSparse) for build 1.60.1.71542, via wago.tools.\n")
    f.write("-- i = itemID, r = readable (has pages), q = quest it starts, qs = quests that give or need it,\n-- a = other item IDs with the same name (copies of a quest-starting item)\n-- (a done quest in q or qs means the item was carried: used to count items found before the addon).\n")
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
        f.write("\t{" + ", ".join(parts) + "},\n")
    f.write("}\n")
from collections import Counter
print(len(rows), Counter((r[3], r[4]) for r in rows), "merged copies", len(merged))
