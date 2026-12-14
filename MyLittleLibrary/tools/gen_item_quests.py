"""Write tools/item_quests_classic.txt: for each item, the quests that hand it out or need it.

A completed quest that gave an item (start item, required item, quest drop, reward) means the
character once carried that item. The game keeps completed quests, so this lets the addon count
lore items found before it was installed. Source: CMaNGOS classic world database quest_template
(vanilla quest and item IDs, which WoW Forever keeps).

Usage: python -I gen_item_quests.py <ClassicDB .sql.gz> <out txt>
"""
import gzip, re, sys

dump, out = sys.argv[1], sys.argv[2]

def rows_of(values):
    i, n = 0, len(values)
    row, rows, tok, instr = None, [], [], False
    while i < n:
        ch = values[i]
        if instr:
            if ch == "\\": tok.append(values[i + 1]); i += 2; continue
            if ch == "'":
                if i + 1 < n and values[i + 1] == "'": tok.append("'"); i += 2; continue
                instr = False; i += 1; continue
            tok.append(ch); i += 1; continue
        if ch == "'": instr = True; i += 1; continue
        if ch == "(": row, tok = [], []; i += 1; continue
        if ch == ",":
            if row is not None: row.append("".join(tok))
            tok = []; i += 1; continue
        if ch == ")": row.append("".join(tok)); rows.append(row); row = None; tok = []; i += 1; continue
        if ch in " \n\r;": i += 1; continue
        tok.append(ch); i += 1
    return rows

cols, rows, cur = [], [], None
with gzip.open(dump, "rt", encoding="utf-8", errors="replace") as f:
    for line in f:
        m = re.match(r"CREATE TABLE `(\w+)`", line)
        if m: cur = m.group(1); continue
        if cur == "quest_template" and line.strip().startswith("`"):
            cm = re.match(r"\s*`(\w+)`\s+[a-z]", line)
            if cm: cols.append(cm.group(1))
            continue
        if line.startswith(") ENGINE"): cur = None; continue
        if line.startswith("INSERT INTO `quest_template` VALUES"):
            rows.extend(rows_of(line[len("INSERT INTO `quest_template` VALUES"):]))

fields = [c for c in cols if re.match(r"(SrcItemId|ReqItemId\d|ReqSourceId\d|RewItemId\d)$", c)]
print("quest columns used:", fields)
ei = cols.index("entry")
links = {}
for r in rows:
    if len(r) != len(cols): continue
    q = int(r[ei])
    for c in fields:
        it = int(r[cols.index(c)] or 0)
        if it > 0: links.setdefault(it, set()).add(q)
with open(out, "w", encoding="utf-8", newline="\n") as f:
    f.write("# itemID|questID,questID  (CMaNGOS classic quest_template: start, required, quest drop, fixed reward; choice rewards left out)\n")
    for it in sorted(links):
        f.write(f"{it}|{','.join(str(q) for q in sorted(links[it]))}\n")
print("quests", len(rows), "items linked", len(links))
