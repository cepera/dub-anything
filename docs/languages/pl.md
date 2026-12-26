# Polish

What differs when Polish is the target. Everything in the
[directing guide](../directing/README.md) applies; read this beside it, and the other
language's notes ([ru.md](ru.md), [en.md](en.md)). The code is `scripts/dubbing/languages/pl.py`.

## As the target: Russian → Polish, English → Polish

- **The job.** Takes are made and heard in Polish (`seg_pl_<id>.wav`), and the
  delivered file carries the Polish dub and subtitles and the Russian
  transcript. There is one voice, the actor's, speaking Polish with the actor's
  accent.
- **Per-line references stay on** for both sources. From Russian
  ([finding 30](../research/languages.md#finding-30)) the takes were cleaner,
  ended nearer the actor and sounded more Polish to Whisper. From English
  ([finding 31](../research/languages.md#finding-31)) they followed the actors'
  delivery far more closely; without them the voices matched a little better.
- **Length.** Russian and Polish are close in rhythm, and lines of about the
  same length fit the same windows. Polish runs about a quarter longer than
  English: a first draft written out in full came out `OVER?` or `risk` on a
  third of the lines of a fast cartoon. Join a speaker's adjacent lines when
  nobody else speaks between them, drop fillers and intensifiers, prefer a plain
  noun to its diminutive, and shorten a run of repeated words.
- **Register.** Translate slang into Polish slang of the same weight (a mild
  Russian euphemism as "kurczę", not a stronger curse), and diminutives into
  diminutives where the line has room. Polish internet meme captions often keep
  English "be like:", the counterpart of Russian "типо:". English swearing
  takes Polish swearing of the same strength ("kurwa", "pieprzyć"); note it in
  the line's `listen`. Fairy-tale quotes take the Polish tale's wording ("żeby
  cię lepiej zjeść").
- **What QA mishears.** Whisper writes "tępa" as "tempa" (ę before p is said
  "em"): that is the right pronunciation. A written stammer can come back as
  another short word. A shouted two-word line can come back as a stock
  phrase ("Dzięki za oglądanie!"): reword it rather than re-rolling.
- **Grammar the clone can break.** Without per-line references one take turned
  "tę" into "tą", a common colloquial form that QA's match lets pass. Read
  `qa.py lines <part> --all` for such case endings as well as the flags.
- **QA** compares Polish word by word, diacritics aside (Whisper writes "zolw"
  or "żółw"; `ł` counts as `l`), numbers spelled out in Polish (num2words), and
  "negation differs" counting nie, nigdy, nic, nikt, nigdzie, ani and żaden.
- **Numbers.** VoiceStudio spells digits out in Polish. A number grouped with a
  space or a point ("150 000") reaches the engine as one number (`speakable`).
- **Subtitles and signs** stay in Arial, which has ą, ę, ł, ń, ó, ś, ź and ż.
