"""Polish: a target for dubs from Russian (docs/languages/pl.md)."""

import re
import unicodedata

from .latin import two_lines as subtitle, compare_words  # noqa: F401

NAME, ISO3, NATIVE = "Polish", "pol", "Polski"


def plain(text):
    """Lowercase without diacritics (Whisper writes "zolw" or "żółw"): "ł", which has
    no decomposition, as "l"."""
    t = unicodedata.normalize("NFD", text.lower().replace("ł", "l"))
    return "".join(c for c in t if not unicodedata.combining(c))


# ---- heard: a Polish source (none is tested yet) ----

# Whisper's stock hallucinations on hums, music and silence, told the speech is Polish.
HALLUCINATIONS = (
    "napisy wykonane przez",
    "napisy stworzone przez",
    "dziękuję za uwagę",
    "dzięki za obejrzenie",
    "subskrybuj",
    "amara.org",
)
THANKS = ("dziękuję", "dzięki", "dziękuję bardzo")
SECOND_OPINIONS = {"parakeet": "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8"}
# The reader of captions and signs: PP-OCRv5's Latin recogniser, which has Polish letters.
OCR = ("LATIN", "MOBILE")


def units(text):
    """What second.py compares two transcripts by: plain words."""
    return re.findall(r"[a-z0-9]+", plain(text))


# ---- spoken: the dub ----

VOICES = ("actor",)
JOIN = " "  # between Whisper's segments of a take


def speakable(text):
    """A line's text as the voice engine gets it. VoiceStudio spells numbers out in
    Polish; thousands grouped with a space or a point ("150 000") reach it as one
    number rather than two."""
    return re.sub(r"(?<=\d)[. \u00a0\u202f](?=\d{3}\b)", "", text)


ABBREV = {"ok": "okej", "okay": "okej", "okey": "okej", "dr": "doktor", "p": "pan", "prof": "profesor"}
NEGATIONS = {"nie", "nigdy", "nic", "niczego", "nikt", "nikogo", "nigdzie", "ani", "zaden", "zadna", "zadne"}
# Words that say a number, diacritics aside; "jeden", "jedna" and "jedno" are left out,
# as words too ("one of them").
NUMBER = re.compile(
    r"dwa|dwie|dwoch|dwu|trzy|trzech|cztery|czterech|piec|szesc|siedem|osiem|dziewiec|dziesiec|"
    r"[a-z]+nascie|[a-z]+dziesci|[a-z]+dziesiat|sto|dwiescie|[a-z]+sta|[a-z]+set|"
    r"tysiac|tysiace|tysiecy|milion[a-z]*|miliard[a-z]*"
)


def words(text, reading="plain"):
    """Normalized words without diacritics: numbers spelled out in Polish (num2words),
    read "plain" or as "digits"."""
    from num2words import num2words

    t = plain(text)
    t = re.sub(r"(\d+)\s*%", r"\1 procent", t)
    t = re.sub(r"(?<=\d)[., \u00a0\u202f](?=\d{3}\b)", "", t)  # 1 000, 1.000 or 1,000
    t = re.sub(r"(\d)[.,](\d)", r"\1 przecinek \2", t)
    t = re.sub(r"(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])", " ", t)
    out = []
    for w in re.findall(r"[a-z0-9]+", t):
        if w.isdigit() and reading == "digits":
            out += [plain(num2words(int(d), lang="pl")) for d in w]
        elif w.isdigit() and len(w) < 13:
            out += plain(num2words(int(w), lang="pl")).split()
        else:
            out.append(ABBREV.get(w, w))
    return out


def compare(want, got):
    """lineqa.py's check of a take: word by word, like English (latin.compare_words)."""
    return compare_words(want, got, words, ("plain", "digits"), NEGATIONS, NUMBER.fullmatch)


# ---- written: track names and subtitles ----

TITLES = {
    "dub": {"actor": "Dubbing polski (głos aktora)"},
    "subs": {"actor": "Polski (dubbing głosem aktora)"},
    "signs": "Polski (tylko napisy ekranowe)",
    "subtitles": "Polski (napisy)",
    "transcript": "Polski (transkrypcja)",
    "original": "Polski (oryginał)",
}
FONT = "Arial"  # has ą, ę, ł, ń, ó, ś, ź and ż
READING_CPS = 15  # letters a second a subtitle can be read at in comfort (spaces count)
