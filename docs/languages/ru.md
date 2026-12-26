# Russian

What differs when Russian is the source. Everything in the
[directing guide](../directing/README.md) applies; read this beside it, and the other
language's notes ([pl.md](pl.md)). The code is `scripts/dubbing/languages/ru.py`.

## As the source: Russian → Polish

- **The job.** `scripts/dub_anything.py new <video> --source ru --target pl`
  (by hand, `scripts/dub.py prep <video> --source ru --target pl`). A line keeps
  its original in `ru` (captions too), and the delivered file carries the
  Russian transcript (`.ru.srt`). Web downloads often tag the original audio
  English; delivery tags it Russian.
- **Gender in the verb.** Russian past tenses carry the speaker's gender
  ("хотел" or "хотела"), and a final unstressed vowel is easy to lose: on one
  exclamation Whisper's full pass, its focused pass and both second opinions
  split between the two forms. Decide from the character and the other lines,
  and give the line a `listen` note. Polish marks the same gender
  ("chciałem" or "chciałam"), so the choice is audible in the dub.
- **Second opinions.** `audio.py second` runs NVIDIA's Parakeet TDT 0.6B v3
  (multilingual) and Sber's GigaAM v3 transducer (Russian only, about 860 MB
  together). GigaAM writes lowercase without punctuation; the comparison
  ignores both, and `ё` is read as `е`.
- **Hallucinations.** On silence and music Whisper writes the credits of the
  amateur subtitles it learned from ("Субтитры сделал…", "Редактор
  субтитров…") and video sign-offs ("Спасибо за просмотр", "Продолжение
  следует"). `audio.py draft` flags them.
- **Signs.** `media.py signs` reads Cyrillic with PP-OCRv5's East Slavic recogniser
  (`ESLAV`, mobile only; PP-OCRv5 has no server model for it). Burned-in meme
  titles over a whole short are signs: translate them once for the whole part.
- **Interjections.** A bare "О!", "Ой!" or "А?" sounds the same in Polish:
  leave it in the original audio, with a caption if it stands alone.
