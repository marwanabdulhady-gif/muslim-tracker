"""Makes lexicon.db, the Egyptian word lists korrasti_voice.py looks words up in.

build_lexicon.py <tiny-voca code> <espeak-ng source, built in build/> <lexicon.db>
"""

import os
import sqlite3
import sys

code, espeak, out = sys.argv[1:]
sys.path.insert(0, code)
from arz_frontend import lexicon  # noqa: E402

root = os.path.join(espeak, "build")
lex = lexicon.for_root(root)
assert lex.source == "tree" and len(lex.tags) > 100_000, "the word lists were not made"

if os.path.exists(out):
    os.remove(out)
db = sqlite3.connect(out)
db.execute("CREATE TABLE words (word TEXT PRIMARY KEY, tags INT, readings TEXT, ambiguous INT, shadda_only INT) WITHOUT ROWID")
db.executemany("INSERT INTO words VALUES (?, ?, ?, ?, ?)", (
    (w, lex.tags.get(w), lex.readings.get(w), 1 if w in lex.ambiguous else None, 1 if w in lex.shadda_only else None)
    for w in sorted({*lex.tags, *lex.readings, *lex.ambiguous, *lex.shadda_only})))
db.execute("CREATE TABLE sets (name TEXT PRIMARY KEY, value TEXT)")
k_stem, t_noun, t_verb = lexicon.live_word_sets(root)
db.executemany("INSERT INTO sets VALUES (?, ?)", [(n, "\n".join(sorted(s))) for n, s in (
    ("adjectives", lex.adjectives), ("verbs", lex.verbs), ("k_stem", k_stem), ("t_noun", t_noun), ("t_verb", t_verb))])
db.commit()
db.execute("VACUUM")
db.close()
