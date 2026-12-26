#!/usr/bin/env python3
"""Writes DataMail.lua: the letters that people of Azeroth and holiday events send by mail.

Texts: the Forever client's own MailTemplate table (tools/mail_templates.csv, from
https://wago.tools/db2/MailTemplate/csv?build=1.60.1.71619). Jon's Greatfather Winter letter (screenshot,
26 Dec 2026) reads the same as row 118 of it, word for word.
The table holds no sender, subject or quest. Those are written below, from:
  - the signature in the letter itself;
  - quest -> letter links in the CMaNGOS classic world database (quest_template.RewMailTemplateId): general and
    unchecked for Forever, except that the quests are in Forever's QuestV2 table or on Wowhead's Forever pages;
  - Wowhead's Forever quest pages (comments of players who got the letter) and Warcraft Wiki (subjects).
Rows left out (SKIP) are the developers' tests and customer support's mails.

Run: python3 -I tools/gen_mail.py   (from the MyLittleLibrary folder)
"""
import csv, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SKIP = {83, 105, 106, 162, 165, 166, 167, 169, 170, 178, 179,   # tests, and a line of unknown origin (106)
        403, 417, 641,                                          # the developers and customer support
        660, 663, 664}                                          # tests

R = lambda s: [int(x) for x in s.split()]
# (first row, title, sender, quests whose turn-in brings it, hint, not seen in Forever yet)
LETTERS = [
    (102, "Letter from Greatfather Winter", "Greatfather Winter", [7025, 6962],
     "Feast of Winter Veil: comes a day after Treats for Greatfather Winter."),
    (108, "Letter from Greatfather Winter: Sacks is free", "Greatfather Winter", [7043, 6983],
     "Feast of Winter Veil: comes a day after You're a Mean One..."),
    (122, "Letter from Kaymard Copperpinch", "Kaymard Copperpinch", [8746],
     "Feast of Winter Veil (Horde): comes two days after Metzen the Reindeer."),
    (161, "Letter from Wulmort Jinglepocket", "Wulmort Jinglepocket", [8762],
     "Feast of Winter Veil (Alliance): comes two days after Metzen the Reindeer."),
    (84, "Letter from an Elder: not forgotten", "An elder of the Lunar Festival",
     R("8619 8635 8642 8643 8644 8646 8647 8648 8649 8651 8652 8653 8654 8670 8671 8672 8866"),
     "Lunar Festival: some elders write a few hours after you visit them."),
    (86, "Letter from an Elder: a small token", "An elder of the Lunar Festival",
     R("8636 8645 8650 8674 8679 8680 8681 8682 8683 8684 8720 8721 8722 8723 8724 8727"),
     "Lunar Festival: some elders write a few hours after you visit them."),
    (131, "Letter from an Elder: a festival gift", "An elder of the Lunar Festival",
     R("8673 8675 8676 8677 8678 8685 8686 8688 8713 8714 8715 8716 8717 8718 8719 8725 8726"),
     "Lunar Festival: some elders write a few hours after you visit them."),
    (111, "Letter from Javnir Nashak", "Javnir Nashak", [8150],
     "Harvest Festival (Horde): comes a day after Honoring a Hero."),
    (113, "Letter from Wagner Hammerstrike", "Wagner Hammerstrike", [8149],
     "Harvest Festival (Alliance): comes a day after Honoring a Hero."),
    (171, "Letter from the Argent Dawn: your help is needed", "Argent Emissary", [],
     "Scourge Invasion: the Argent Dawn writes to everyone when it begins."),
    (172, "Letter from the Keeper of the Rolls", "Keeper of the Rolls", R("9295 9299 9300 9301 9302 9304"),
     "Scourge Invasion: comes some days after you bring the Argent Dawn a paper from the front."),
    (87, "Letter from Gubber Blump", "Gubber Blump", [1141],
     "Darkshore: comes two days after The Family and the Fishing Pole."),
    (112, "Letter from Mathrengyl Bearwalker: one with the Claw", "Mathrengyl Bearwalker", [6001],
     "Night elf druids: comes a few hours after Body and Heart."),
    (116, "Letter from Turak Runetotem: one with the Claw", "Turak Runetotem", [6002],
     "Tauren druids: comes a few hours after Body and Heart."),
    (115, "Letter from Mathrengyl Bearwalker: a reminder", "Mathrengyl Bearwalker", [],
     "Night elf druids, before the aquatic form."),
    (114, "Letter from Turak Runetotem: a reminder", "Turak Runetotem", [],
     "Tauren druids, before the aquatic form."),
    (652, "Letter from Lotheluum Starbreeze", "Lotheluum Starbreeze", [],
     "Zephras Isle: from the druid trainer, after you help Ur'seris."),
    (612, "Letter from C: An Offer", "C", [78261, 78307],
     "Rogues, around level 20: read it in a major city to begin The Horn of Xelthos."),
    (613, "Letter from C: payment for the Horn", "C", [],
     "Rogues: comes in a major city after The Horn of Xelthos."),
    (614, "Letter from C: Return Customer", "C", [78676, 78699],
     "Rogues, around level 30: read it in a major city to begin The Eye of Bhossca."),
    (615, "Letter from C: payment for the Eye", "C", [],
     "Rogues: comes in a major city after The Eye of Bhossca."),
    (623, "Letter from Fahrad: An Urgent Matter", "Fahrad", [80526],
     "Rogues, around level 45: it leads to Fool Me Twice."),
    (616, "Letter about Raszel's plan", None, [], "It calls you to the Barrens.", True),
    (624, "Letter from Katherine the Pure", "Katherine the Pure", [],
     "Alliance: word of the man sought in The Missing Diplomat."),
    (107, "Letter from Commander Ashlam Valorfist", "Commander Ashlam Valorfist", [5237],
     "Western Plaguelands (Alliance): comes after Mission Accomplished!"),
    (101, "Letter from High Executor Derrington", "High Executor Derrington", [5238],
     "Western Plaguelands (Horde): comes after Mission Accomplished!"),
    (98, "Letter from Kelek Skykeeper", "Kelek Skykeeper", [5128],
     "Felwood: comes a day after Words of the High Chief."),
    (119, "Letter from Pratt McGrubben", "Pratt McGrubben", [7733],
     "Feralas (Alliance): comes after Improved Quality."),
    (120, "Letter from Jangdor Swiftstrider", "Jangdor Swiftstrider", [7734],
     "Feralas (Horde): comes after Improved Quality."),
    (109, "Letter from Vinchaxa", "Vinchaxa", [8240], "Zul'Gurub: comes a day after A Bijou for Zanza."),
    (93, "Letter from Hermit Ortell", "Hermit Ortell", [8323], "Silithus: comes a few hours after True Believers."),
    (94, "Letter from Hermit Ortell: still sneaking", "Hermit Ortell", [],
     "Silithus: comes when you bring Hermit Ortell more texts after True Believers."),
    (110, "Letter from Commander Mar'alith", "Commander Mar'alith", [8287],
     "Silithus: comes a day after A Terrible Purpose."),
    (123, "Letter from Narain Soothfancy", "Narain Soothfancy", [8728],
     "Tanaris: comes after The Good News and The Bad News."),
    (661, "Letter from Sergeant Danneth", "Sergeant Danneth", [96812],
     "Dalaran: comes about three days after Thicker Than Water."),
    (662, "Letter from the Supreme Magister", None, [98471],
     "It holds the Message from the Supreme Magister, which sends you to Alterac."),
    (99, "Letter from the Mechanical Engineering Guild", "The Mechanical Engineering Guild", [],
     "Gnomish engineers: for renewing the membership card.", True),
    (103, "Letter from the Goblin Experimental Engineering Korporation", "The Goblin Experimental Engineering Korporation", [],
     "Goblin engineers: for renewing the membership card.", True),
    (642, "Letter from the Scarlet Crusade: a pure and holy Azeroth", "The Scarlet Crusade", [], "A call to arms.", True),
    (643, "Letter from the Scarlet Crusade: take up arms", "The Scarlet Crusade", [], "A call to arms.", True),
    (644, "Letter from the Scarlet Crusade: the grass of Tyr's Hand", "The Scarlet Crusade", [], "A call to arms.", True),
]


def key(text):
    """As Mail.lua compares letters: letters and digits only, without the reader's name."""
    return re.sub(r"[^a-z0-9]", "", re.sub(r"\$[nb]", "", text.lower()))


def lua(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def main():
    rows = {}
    for r in csv.DictReader(open(os.path.join(HERE, "mail_templates.csv"), newline="", encoding="utf-8")):
        rows[int(r["ID"])] = re.sub(r"\$[Bb]", "\n", r["Body_lang"].replace("\r", "")).replace("$n", "$N").strip()
    byKey, out = {}, []
    for L in LETTERS:
        first, title, sender, quests, hint = L[:5]
        k = key(rows[first])
        if k in byKey: sys.exit(f"{first} reads the same as {byKey[k]}")
        byKey[k] = first
        e = f'k="mail:{first}", n={lua(title)}, c="mail", mail={first}'
        if sender: e += f", from={lua(sender)}"
        if quests: e += ", qs={" + ",".join(map(str, quests)) + "}"
        e += f", h={lua(hint)}"
        if len(L) > 5: e += ", u=true"
        out.append("\t{" + e + ",\n\t t=" + lua(rows[first]) + "},")
    left = [i for i, t in sorted(rows.items()) if i not in SKIP and key(t) not in byKey]
    if left: sys.exit(f"rows with no letter: {left}")
    with open(os.path.join(HERE, "..", "DataMail.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("-- My Little Library: letters sent by people and holiday events. Generated by tools/gen_mail.py; edit there.\n"
                "-- Texts: the Forever client's own mail table (MailTemplate) for build 1.60.1.71619, via wago.tools.\n"
                "-- One entry per text (rows that read the same are one letter). mail = its first row, from = the sender,\n"
                "-- qs = quests whose turn-in brings it, h = hint, t = text ($N is the reader's name),\n"
                "-- u = not seen in Forever: left out of the lists and counts until found.\n"
                "local _, ns = ...\nns.DATA_MAIL = {\n" + "\n".join(out) + "\n}\n"
                "for _, e in ipairs(ns.DATA_MAIL) do ns.TEXT[e.k] = { e.t }; e.t = nil end\n")
    print(len(out), "letters from", len(rows) - len(SKIP), "rows")


main()
