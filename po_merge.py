"""Adds the blocks of po_tmp.txt to nl.po, skipping keys that exist. Prints what happened."""
import re, collections, sys
p = "game/i18n/nl.po"
t = open(p, encoding="utf8").read()
have = set(re.findall(r'^msgid "(.+)"', t, re.M))
new = open("po_tmp.txt", encoding="utf8").read().strip().split("\n\n")
add = [b for b in new if re.match(r'msgid "(.+)"', b).group(1) not in have]
t = t.rstrip("\n") + "\n\n" + "\n\n".join(add) + "\n"
open(p, "w", encoding="utf8", newline="\n").write(t)
keys = re.findall(r'^msgid "(.+)"', t, re.M)
print("added", len(add), "of", len(new), "double", [k for k, c in collections.Counter(keys).items() if c > 1])
