"""Russian: a source for dubs into Polish (docs/languages/ru.md). Written in Cyrillic
with spaces between words, so it shares latin.py's subtitle breaks and word-by-word
QA, with its own letters."""

import re
import unicodedata

from .latin import two_lines as subtitle, compare_words  # noqa: F401

NAME, ISO3, NATIVE = "Russian", "rus", "Русский"

# ---- heard: the source ----

# Whisper's stock hallucinations on hums, music and silence, told the speech is Russian:
# the credits of the amateur subtitles it was trained on, and video sign-offs.
HALLUCINATIONS = (
    "субтитры сделал",
    "субтитры создавал",
    "субтитры подготовил",
    "редактор субтитров",
    "корректор",
    "dimatorzok",
    "продолжение следует",
    "спасибо за просмотр",
    "подписывайтесь на канал",
    "ставьте лайки",
    "amara.org",
)
# Whole phrases it writes on a breath, a laugh or crowd noise: suspect in a recovered phrase.
THANKS = ("спасибо", "спасибо большое", "большое спасибо")
SECOND_OPINIONS = {
    "parakeet": "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8",
    "gigaam": "csukuangfj/sherpa-onnx-nemo-transducer-giga-am-v3-russian-2025-12-16",
}
# The reader of captions and signs: PP-OCRv5's East Slavic recogniser (Cyrillic and Latin).
OCR = ("ESLAV", "MOBILE")


def plain(text):
    """Lowercase, "ё" as "е" (Whisper writes either), stress marks aside. "й" keeps
    its breve, which NFD splits off like an accent."""
    t = unicodedata.normalize("NFD", text.lower())
    return unicodedata.normalize("NFC", "".join(c for c in t if not unicodedata.combining(c) or c == "\u0306"))


def units(text):
    """What second.py compares two transcripts by: plain words, Cyrillic or Latin."""
    return re.findall(r"[а-яa-z0-9]+", plain(text))


# ---- spoken: a dub into Russian (none is tested yet) ----

VOICES = ("actor",)
JOIN = " "  # between Whisper's segments of a take


def speakable(text):
    """A line's text as the voice engine gets it: thousands grouped with a space or a
    point ("150 000") reach it as one number."""
    return re.sub(r"(?<=\d)[. \u00a0\u202f](?=\d{3}\b)", "", text)


ABBREV = {"т": "так", "д": "далее", "ок": "окей", "окей": "окей", "ладн": "ладно"}
NEGATIONS = {"не", "нет", "ни", "никогда", "ничего", "ничто", "никто", "никого", "нигде", "нельзя", "неа"}
# Words that say a number; "один", "одна" and "одно" are left out, as words too ("one of them").
NUMBER = re.compile(
    r"два|две|двух|три|трех|четыре|пять|шесть|семь|восемь|девять|десять|[а-я]+надцать|"
    r"двадцать|тридцать|сорок|пятьдесят|шестьдесят|семьдесят|восемьдесят|девяносто|"
    r"сто|двести|триста|четыреста|[а-я]+сот|тысяч[а-я]*|миллион[а-я]*|миллиард[а-я]*"
)


def words(text, reading="plain"):
    """Normalized words: numbers spelled out in Russian (num2words), read "plain" or
    as "digits"."""
    from num2words import num2words

    t = plain(text)
    t = re.sub(r"(\d+)\s*%", r"\1 процентов", t)
    t = re.sub(r"(?<=\d)[., \u00a0\u202f](?=\d{3}\b)", "", t)  # 1 000, 1.000 or 1,000
    t = re.sub(r"(\d)[.,](\d)", r"\1 целых \2", t)
    t = re.sub(r"(?<=[а-яa-z])(?=\d)|(?<=\d)(?=[а-яa-z])", " ", t)
    out = []
    for w in re.findall(r"[а-яa-z0-9]+", t):
        if w.isdigit() and reading == "digits":
            out += [plain(num2words(int(d), lang="ru")) for d in w]
        elif w.isdigit() and len(w) < 13:
            out += plain(num2words(int(w), lang="ru")).split()
        else:
            out.append(ABBREV.get(w, w))
    return out


def compare(want, got):
    """lineqa.py's check of a take: word by word, like English (latin.compare_words)."""
    return compare_words(want, got, words, ("plain", "digits"), NEGATIONS, NUMBER.fullmatch)


# ---- written: track names and subtitles ----

TITLES = {
    "dub": {"actor": "Русский дубляж (голос актёра)"},
    "subs": {"actor": "Русский (дубляж голосом актёра)"},
    "signs": "Русский (только надписи)",
    "subtitles": "Русский (субтитры)",
    "transcript": "Русский (расшифровка)",
    "original": "Русский (оригинал)",
}
FONT = "Arial"  # has Cyrillic
READING_CPS = 15  # letters a second a subtitle can be read at in comfort (spaces count)
