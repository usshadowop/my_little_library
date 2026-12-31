"""Generate DataText.lua: the page text of every known book, note and readable item.

The game does not ship page text in the client: the server sends it when a book is opened.
So a piece found before the addon (a library book handed in, a quest letter given away) has no
text unless it comes from somewhere else. The CMaNGOS classic world database (an open-source
vanilla 1.12 server, github.com/cmangos/classic-db) has the page_text table, with item and
object links to it. WoW Forever is built on the same vanilla data, so most text matches;
anything Forever changed is replaced by the player's own copy as soon as they read it.

Usage: python -I gen_text.py <ClassicDB .sql.gz> <ItemSparse.csv> <addon dir> [<Item.csv> <icons listfile>]
The last two (wago.tools Item.csv and the community listfile's interface/icons lines, "id;path") give each
item's icon name, which decides its shape on the bookshelf: book, scroll, letter, stone tablet or trinket.
"""
import csv, gzip, re, sys, os

dump, sparse, addon = sys.argv[1], sys.argv[2], sys.argv[3]
WANT = {"page_text", "item_template", "gameobject_template"}

def rows_of(values):
    """Split the VALUES part of a MySQL INSERT into rows of Python values."""
    i, n = 0, len(values)
    row, rows, tok, instr = [], [], [], False
    while i < n:
        ch = values[i]
        if instr:
            if ch == "\\":
                nx = values[i + 1]
                tok.append({"n": "\n", "r": "", "t": "\t", "0": "", "Z": ""}.get(nx, nx)); i += 2; continue
            if ch == "'":
                if i + 1 < n and values[i + 1] == "'": tok.append("'"); i += 2; continue
                instr = False; i += 1; continue
            tok.append(ch); i += 1; continue
        if ch == "'": instr = True; tok = tok if tok else []; i += 1; continue
        if ch == "(" : row, tok = [], []; i += 1; continue
        if ch == ",":
            if row is not None: row.append("".join(tok))
            tok = []; i += 1; continue
        if ch == ")": row.append("".join(tok)); rows.append(row); row = None; tok = []; i += 1; continue
        if ch in " \n\r;": i += 1; continue
        tok.append(ch); i += 1
    return rows

cols, data = {}, {t: [] for t in WANT}
cur = None
with gzip.open(dump, "rt", encoding="utf-8", errors="replace") as f:
    for line in f:
        m = re.match(r"CREATE TABLE `(\w+)`", line)
        if m: cur = m.group(1); cols[cur] = []; continue
        if cur and line.strip().startswith("`"):
            cm = re.match(r"\s*`(\w+)`\s+[a-z]", line)
            if cm: cols[cur].append(cm.group(1))
            continue
        if line.startswith(") ENGINE"): cur = None; continue
        m = re.match(r"INSERT INTO `(\w+)` VALUES (.*)", line, re.S)
        if m and m.group(1) in WANT:
            data[m.group(1)].extend(rows_of(m.group(2)))

def table(name, fields):
    c = cols[name]; idx = [c.index(x) for x in fields]
    return [[r[j] for j in idx] for r in data[name] if len(r) == len(c)]

pages = {int(e): (t, int(nx)) for e, t, nx in table("page_text", ["entry", "text", "next_page"])}
items = {int(e): (nm, int(p)) for e, nm, p in table("item_template", ["entry", "name", "PageText"])}
objs = {int(e): (nm, int(d0)) for e, ty, nm, d0 in table("gameobject_template", ["entry", "type", "name", "data0"]) if ty == "9"}
# Text objects: data2 is the page material (1 Parchment, 2 Stone, 3 Marble, 4 Silver, 5 Bronze, 6 Valentine).
objmat = {int(e): int(d2) for e, ty, d2 in table("gameobject_template", ["entry", "type", "data2"]) if ty == "9"}
MATNAME = {2: "Stone", 3: "Marble", 4: "Silver", 5: "Bronze", 6: "Valentine"}  # 0/1 = Parchment, the default
print("pages", len(pages), "items with text", sum(1 for v in items.values() if v[1]), "text objects", len(objs))

def norm(s): return re.sub(r"[^a-z0-9 ]", "", s.lower().replace("\u2019", "'").replace("'s", "")).strip()

def chain(pid):
    out, seen = [], set()
    while pid and pid in pages and pid not in seen:
        seen.add(pid); t, pid = pages[pid]
        t = re.sub(r"\$[Bb]", "\n", t).strip()
        out.append(t)
    return out

# Forever's own PageID for each item, where the item exists in Forever.
fpage, fdesc, fdesc_name, fmat, fid_name = {}, {}, {}, {}, {}
for r in csv.DictReader(open(sparse, encoding="utf-8")):
    fid_name.setdefault(norm(r["Display_lang"]), int(r["ID"]))
    if int(r["PageMaterialID"] or 0) in MATNAME: fmat[int(r["ID"])] = MATNAME[int(r["PageMaterialID"])]
    if int(r["PageID"] or 0): fpage[int(r["ID"])] = int(r["PageID"])
    d = r["Description_lang"].strip()
    if d:
        fdesc[int(r["ID"])] = d
        fdesc_name.setdefault(norm(r["Display_lang"]), d)

by_name = {}
for e, (nm, p) in items.items():
    if p: by_name.setdefault(norm(nm), chain(p))
for e, (nm, p) in objs.items():
    if p: by_name.setdefault(norm(nm), chain(p))

texts, flavor, material, itemid = {}, {}, {}, {}
targets = {}  # key -> Wowhead Forever page ("item123" / "object456") for each text taken from CMaNGOS
cm_item_name = {norm(nm): e for e, (nm, p) in items.items() if p}
cm_obj_name = {norm(nm): e for e, (nm, p) in objs.items() if p}
# Page links known to be wrong: the linked page is another piece's text (checked 19 Dec 2026; Wowhead's
# Forever pages show no text for any of them). Assassination Note (12564) starts a quest when used
# [game, 19 Dec 2026]; its classic page is the Horde Catapult plaque. Note from Neeru (5174) had the
# samophlange manual, Message for Elissa Starbreeze (5353) an Ameth'Aran history, Musty Missive (6280)
# Yuriv's tombstone, Nostro's Compendium (18401) "Foror's" text, Magical Ledger (20949) an empty page.
WRONG_PAGE = {12564, 5174, 5353, 6280, 18401, 20949}
# Classic-only text (no Forever text on Wowhead) is kept only for these, each read and checked against
# its item on 19 Dec 2026. Half of the unchecked ones were another piece's text, so anything new that
# would come only from the classic database is left out (the player's own copy fills it in when read).
CLASSIC_OK = {"item:11108", "item:14679", "item:21037", "item:9330", "item:1356", "item:21142"}
# Items in DataItems.lua: by item ID (Forever's page link first, then the classic one).
for line in open(os.path.join(addon, "DataItems.lua"), encoding="utf-8"):
    m = re.search(r'k="(item:(\d+))"', line)
    if not m: continue
    iid = int(m.group(2))
    if iid in fdesc: flavor[m.group(1)] = fdesc[iid]
    if iid in fmat: material[m.group(1)] = fmat[iid]
    if "r=true" not in line or iid in WRONG_PAGE: continue
    t = chain(fpage.get(iid, 0)) or chain(items.get(iid, ("", 0))[1])
    if t: texts[m.group(1)] = t; targets[m.group(1)] = "item" + str(iid)
# Data.lua: by object ID, then by name (library books and fortunes are items with the same name).
for line in open(os.path.join(addon, "Data.lua"), encoding="utf-8"):
    m = re.search(r'\{k="((?:[^"\\]|\\.)*)", n="((?:[^"\\]|\\.)*)"', line)
    if not m: continue
    key, name = m.group(1).replace('\\"', '"'), m.group(2).replace('\\"', '"')
    t = []
    for oid in re.findall(r"\d+", (re.search(r"o=\{([^}]*)\}", line) or [None, ""])[1]):
        if objmat.get(int(oid)) in MATNAME: material[key] = MATNAME[objmat[int(oid)]]; break
    for oid in re.findall(r"\d+", (re.search(r"o=\{([^}]*)\}", line) or [None, ""])[1]):
        if int(oid) in objs: t = chain(objs[int(oid)][1])
        if t: targets[key] = "object" + oid; break
    if not t:
        t = by_name.get(norm(name), [])
        if t:
            n2 = norm(name)
            if n2 in fid_name: targets[key] = "item" + str(fid_name[n2])
            elif n2 in cm_item_name: targets[key] = "item" + str(cm_item_name[n2])
            elif n2 in cm_obj_name: targets[key] = "object" + str(cm_obj_name[n2])
    if t: texts[key] = t
    # by name only for library books and fortunes, which are items; a world object of the same name is not one
    # (the Pet Fish carving had a companion's line, a book in the world an item's "Chapter I")
    if re.search(r'c="(library|fortune)"', line) and norm(name) in fdesc_name: flavor[key] = fdesc_name[norm(name)]
    if re.search(r'c="(library|fortune)"', line) and norm(name) in fid_name: itemid[key] = fid_name[norm(name)]

# Check every CMaNGOS text against Wowhead's Forever page (tools/fetched_forever.json, captured from the live
# Forever servers) and use Forever's text wherever Wowhead has it.
import json as _j, html as _h
def _clean(p):
    p = re.sub(r"<br\s*/?>", "\n", p, flags=re.I)
    p = _h.unescape(re.sub(r"<[^>]+>", "", p)).replace("\xa0", " ")
    return re.sub(r"[ \t]+\n", "\n", p).strip()
def _flat(ps): return re.sub(r"\s+", " ", " ".join(ps)).strip().lower()
classic_keys, changed, same, missing = set(), [], 0, []
_fp = os.path.join(addon, "tools", "fetched_forever.json")
fv = _j.load(open(_fp, encoding="utf-8")) if os.path.exists(_fp) else {}
for key, page in targets.items():
    got = fv.get(page)
    if isinstance(got, list) and any(_clean(p) for p in got):
        new = [_clean(p) for p in got if _clean(p)]
        old = texts[key]
        cmp_old = _flat(re.sub(r"\$[Nn]", "<name>", re.sub(r"\$[Cc]", "<class>", re.sub(r"\$[Rr]", "<race>", "\n".join(old)))).split("\n"))
        if _flat(new) != cmp_old: changed.append((key, page))
        else: same += 1
        texts[key] = new
    else:
        classic_keys.add(key); missing.append((key, page))
if fv:
    with open(os.path.join(addon, "tools", "forever_check.txt"), "w", encoding="utf-8") as rf:
        rf.write("Changed to Forever text (%d):\n" % len(changed)); rf.writelines("  %s  (%s)\n" % x for x in changed)
        rf.write("\nSame as classic (%d)\n\nNo Forever text on Wowhead, classic text kept (%d):\n" % (same, len(missing)))
        rf.writelines("  %s  (%s)\n" % x for x in missing)
    print("forever check: changed", len(changed), "same", same, "kept classic", len(missing))
else:
    classic_keys = set(targets)
if fv:  # only when Forever's text was checked: drop classic text nobody has checked
    for key in [k for k in classic_keys if k not in CLASSIC_OK]:
        del texts[key]; classic_keys.discard(key)
_j.dump(targets, open(os.path.join(addon, "tools", "wh_targets.json"), "w"), indent=0)
print("cmangos texts to check", len(targets), "of", len(texts))
# Text Wowhead shows for Forever-only books and items (tools/fetched_text.json, fetched 2026-12-13).
wh = {}
_wp = os.path.join(addon, "tools", "fetched_text.json")
if os.path.exists(_wp):
    import json, html
    for k, pages in json.load(open(_wp, encoding="utf-8"))["text"].items():
        clean = []
        for p in pages:
            p = re.sub(r"<br\s*/?>", "\n", p, flags=re.I)
            p = html.unescape(re.sub(r"<[^>]+>", "", p)).strip()
            if p: clean.append(p)
        if clean: wh[k] = clean
    for line in open(os.path.join(addon, "DataItems.lua"), encoding="utf-8"):
        m = re.search(r'k="(item:(\d+))"', line)
        if m and m.group(1) not in texts and ("item" + m.group(2)) in wh: texts[m.group(1)] = wh["item" + m.group(2)]
    for line in open(os.path.join(addon, "Data.lua"), encoding="utf-8"):
        m = re.search(r'\{k="((?:[^"\\]|\\.)*)"', line)
        if not m: continue
        key = m.group(1).replace('\\"', '"')
        if key in texts: continue
        for oid in re.findall(r"\d+", (re.search(r"o=\{([^}]*)\}", line) or [None, ""])[1]):
            if ("object" + oid) in wh: texts[key] = wh["object" + oid]; break

# Text read off the player's own screenshots, where Wowhead has none.
OWN = {"Lost Journal": ["The Adventurer\n\n<The journal appears to be quite plain, detailing the life and adventures of "
                        "someone you've never heard of.\n\nThere are multiple entries mentioning camping. It seems to be "
                        "quite... fun.>\n\nQuest Objectives\nBring the journal to Lyreena Duskblade near Dolanaar."]}
for key, pages in OWN.items(): texts.setdefault(key, pages)

# Shelf shapes from each item's icon (optional inputs).
shape = {}
if len(sys.argv) > 5:
    icon_of = {int(r["ID"]): int(r["IconFileDataID"] or 0) for r in csv.DictReader(open(sys.argv[4], encoding="utf-8"))}
    path_of = {}
    for line in open(sys.argv[5], encoding="utf-8"):
        fid, _, p = line.strip().partition(";")
        if fid.isdigit(): path_of[int(fid)] = p.rsplit("/", 1)[-1].replace(".blp", "")
    # Jon's picks (14 Dec, from docs/trinket-icon-picker.html): icons that read as books, scrolls or letters.
    ICON_SHAPE = {
        "inv_misc_bandage_07": "book", "inv_misc_bandage_10": "book",
        "inv_misc_leatherscrap_08": "scroll", "inv_misc_leatherscrap_03": "scroll",
        "inv_inscription_modified_craftingreagent03": "scroll", "inv_inscription_modified_craftingreagent04": "scroll",
        "inv_inscription_modified_craftingreagent06": "scroll", "inv_inscription_modified_craftingreagent07": "scroll",
        "inv_misc_bandage_18": "letter", "ability_spy": "letter", "inv_holiday_tow_spicebandage": "letter",
        "inv_leatherworking_90_leatherhide": "letter", "inv_misc_leatherscrap_02": "letter",
        "inv_misc_savageleatherscraps": "letter", "inv_valentinescard02": "letter",
    }
    def shape_for(iid):
        n = path_of.get(icon_of.get(iid, 0), "")
        if not n: return None
        if n in ICON_SHAPE: return ICON_SHAPE[n]
        if "stonetablet" in n: return "tablet"
        if any(w in n for w in ("book", "tome", "codex")): return "book"
        if "letter" in n or "envelope" in n: return "letter"
        if any(w in n for w in ("note", "scroll", "map", "parchment", "paper", "ticket_tarot")): return "scroll"
        return "trinket"
    for line in open(os.path.join(addon, "DataItems.lua"), encoding="utf-8"):
        m = re.search(r'k="(item:(\d+))"', line)
        if m:
            s = shape_for(int(m.group(2)))
            if s: shape[m.group(1)] = s
    for k, iid in itemid.items():
        s = shape_for(iid)
        if s and s != "trinket": shape[k] = s
    print("shapes", __import__("collections").Counter(shape.values()))

def lua(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\r", "").replace("\n", "\\n") + '"'

with open(os.path.join(addon, "DataText.lua"), "w", encoding="utf-8", newline="\n") as f:
    f.write("-- My Little Library: page text for pieces found before the addon, or no longer readable.\n")
    f.write("-- Generated by tools/gen_text.py from Wowhead's WoW Forever pages (text captured from the live Forever\n-- servers), with the CMaNGOS classic world database (vanilla 1.12) where Wowhead has none.\n")
    f.write("-- Shown only for pieces you have found; your own copy (read in game) always wins.\n")
    f.write("local _, ns = ...\nns.TEXT = {\n")
    for k in sorted(texts):
        f.write("\t[" + lua(k) + "] = {" + ", ".join(lua(p) for p in texts[k]) + "},\n")
    f.write("}\n-- Tooltip flavour text (the yellow quoted line) from the Forever client's item table.\nns.FLAVOR = {\n")
    for k in sorted(flavor):
        f.write("\t[" + lua(k) + "] = " + lua(flavor[k]) + ",\n")
    f.write("}\n-- Texts still taken from the classic database (Wowhead has no Forever text for them).\nns.TEXT_CLASSIC = {\n")
    for k in sorted(classic_keys):
        f.write("\t[" + lua(k) + "] = true,\n")
    f.write("}\n-- Shelf shape from the item's icon: book, scroll, tablet or trinket.\nns.SHAPE = {\n")
    for k in sorted(shape):
        f.write("\t[" + lua(k) + "] = \"" + shape[k] + "\",\n")
    f.write("}\n-- Item IDs of library books and fortunes (for their icons).\nns.ITEMID = {\n")
    for k in sorted(itemid):
        f.write("\t[" + lua(k) + "] = " + str(itemid[k]) + ",\n")
    f.write("}\n-- Page material (the background the game draws behind the text); Parchment when not listed.\nns.MATERIAL = {\n")
    for k in sorted(material):
        f.write("\t[" + lua(k) + "] = \"" + material[k] + "\",\n")
    f.write("}\n")
total = sum(1 for l in open(os.path.join(addon, "Data.lua"), encoding="utf-8") if l.strip().startswith("{k="))
ritems = sum(1 for l in open(os.path.join(addon, "DataItems.lua"), encoding="utf-8") if "r=true" in l)
print("flavor", len(flavor)); print("material", len(material), __import__("collections").Counter(material.values())); print("texts", len(texts), "of", total, "world/library pieces +", ritems, "readable items")
