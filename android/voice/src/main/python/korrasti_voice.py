"""What the coach says, as phonemes for its Egyptian voice (tiny-voca).

The makers' own front end does the reading (arz_frontend, dizione, tiny_voca:
Apache-2.0, fetched by tool/build_voice.sh and left as they are). This file
only fits it to a phone: the big word lists come from a small database made
beforehand instead of being read into memory, and NumPy, which would only
guess at unknown English words, is left out (those are spelled letter by letter).
"""

import os
import re
import sqlite3
import sys
import types

_ready = False


class _Words:
    """A dict of the lexicon that stays on disk."""

    def __init__(self, db, column):
        self.db = db
        self.sql = f"SELECT {column} FROM words WHERE word = ? AND {column} IS NOT NULL"

    def get(self, word, default=None):
        row = self.db.execute(self.sql, (word,)).fetchone()
        return row[0] if row else default

    def __contains__(self, word):
        return self.get(word) is not None


def _lexicon(path, lexicon):
    db = sqlite3.connect(f"file:{path}?mode=ro", uri=True, check_same_thread=False)
    lex = lexicon.Lexicon()
    lex.source = "db"
    lex.readings = _Words(db, "readings")
    lex.ambiguous = _Words(db, "ambiguous")
    lex.tags = _Words(db, "tags")
    lex.shadda_only = _Words(db, "shadda_only")
    sets = {name: value.split("\n") for name, value in db.execute("SELECT name, value FROM sets")}
    lex.adjectives = frozenset(sets["adjectives"])
    lex.verbs = frozenset(sets["verbs"])
    return lex, [sets[k] for k in ("k_stem", "t_noun", "t_verb")]


def setup(data, reader):
    """data: the unpacked voice folder. reader: the espeak-ng program."""
    global _ready
    if _ready:
        return
    os.environ["ARZ_ESPEAK_ROOT"] = data
    os.environ["DIZIONE_DATA"] = os.path.join(data, "english")
    try:
        import numpy  # noqa: F401
    except ImportError:
        sys.modules["numpy"] = types.ModuleType("numpy")
    from arz_frontend import gender, lexicon, phonemize, pipeline
    phonemize.resolve_espeak = pipeline.resolve_espeak = lambda root=None: (data, reader)
    pipeline.verify_arz_voice = lambda root=None: None
    lex, words = _lexicon(os.path.join(data, "lexicon.db"), lexicon)
    lexicon.for_root = lambda root: lex
    lexicon.live_word_sets = lambda root: None
    gender.use_word_sets(*words)

    from tiny_voca import text as front
    egyptian = front._egyptian

    def with_phrases(*args, **kwargs):
        said = egyptian(*args, **kwargs)
        for plain, phrase in _PHRASES:
            said = [ipa.replace(plain, phrase) for ipa in said]
        return said

    front._egyptian = with_phrases
    _ready = True


# The next three follow tiny_voca/infer.py, which can't be used without PyTorch.
_SENTENCE_END = re.compile(r"""(?:(?<=[.!?؟…])|(?<=[.!?؟…]["')\]»]))\s+(?=\S)|\n+""")
_NOT_AN_END = re.compile(r"(?:^|[\s(])(?:[\u0621-\u064A]\.)+$|\b(?:mr|mrs|dr|vs|etc|no)\.$", re.IGNORECASE)
_CLAUSE_END = re.compile(r"(?<=[,;:—،؛])\s+")
_MOST = 500  # phonemes in one go


def _sentences(text):
    parts, current = [], ""
    for piece in _SENTENCE_END.split(text.strip()):
        current = f"{current} {piece}" if current else piece
        if not _NOT_AN_END.search(current):
            parts.append(current)
            current = ""
    parts.append(current)
    # Without a mark at the end the voice breaks off.
    return [p if p.rstrip("\"'”’)]»")[-1] in ".!?؟…،,؛;:" else p + "." for p in parts if any(c.isalnum() for c in p)]


def _shorter(text):
    pieces = _CLAUSE_END.split(text)
    if len(pieces) > 1:
        return pieces
    words = text.split(" ")
    half = (len(words) + 1) // 2
    return [" ".join(words[:half]), " ".join(words[half:])] if len(words) > 1 else []


# Words of this app that the front end takes for others (wird, not warrad),
# spelled out; "K" is "your", said to a man or a woman.
_SAY = {
    "وردك": "وِرْدK", "ورد": "وِرْد", "الورد": "الوِرْد", "وردي": "وِرْدي",
    "الوتر": "الوِتْر", "وتر": "وِتْر",
}
# Phrases said as one, in the voice's phonemes.
_PHRASES = (
    ("lˈaʔ ʔilˈaːh ʔˈilla ʔallˈaːh", "laː ʔilˈaːha ʔillallˈaːh"),
    ("tˈaɣfar ʔallˈaːh", "tˈaɣfiru llˈaːh"),
    ("subħˈaːn ʔallˈaːh", "subħˈaːn allˈaːh"),
)


def _respell(text, addressee="m"):
    your = "ِك" if addressee == "f" else "َك"
    text = re.sub(r"[\u0621-\u0652]+", lambda m: _SAY.get(m[0], m[0]).replace("K", your), text)
    return text.replace("سورة الملك", "سورة المُلْك")


def phonemes(text, addressee):
    """[(ids, stresses)] sentence by sentence. addressee, "m" or "f", is who
    hears it: «عاملة إيه» or «عامل إيه»."""
    from tiny_voca.text import NothingToPronounce, phonemize

    out = []

    def read(piece):
        try:
            p = phonemize(piece, addressee=addressee)
        except (NothingToPronounce, ValueError):
            return
        if len(p) <= _MOST:
            out.append((list(p.ids), list(p.stress)))
        else:
            for part in _shorter(piece):
                read(part)

    for sentence in _sentences(_respell(text, addressee)):
        read(sentence)
    return out
