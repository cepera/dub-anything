---
name: dub-video
description: Dub one video - a local file or a web link (YouTube and anything yt-dlp reads) - into another language with Dub Anything, end to end - download, intake, casting, translation, timing, render, QA and verified delivery. Use when the user asks to dub, translate or voice a specific video, or to add a dub track to one.
---

# Dub a video

`AGENTS.md` and `docs/directing/README.md` are the rules; read the pages they
list before writing a script. This skill is the order of work, with the traps
met on real jobs. Run everything from the repo root with
`PY=vendor/VoiceStudio/.venv/bin/python`. If `$PY` or the backend is missing,
use the `setup-from-scratch` skill first.

## 1. Get the video

- **Local file:** use its path as the library input. In WSL, copy a file from
  `/mnt/c/...` into `videos/` first and tell the user where the dub will be.
- **A link:** download it into a folder of its own, plus the uploader's own
  captions (not the automatic ones), which are often the exact script:
  ```bash
  mkdir -p videos/<id> && cd videos/<id>
  ../../vendor/VoiceStudio/.venv/bin/yt-dlp -f "bv*[height<=1080]+ba/b" --merge-output-format mkv \
    -o "%(title).80s [%(id)s].%(ext)s" <url>
  ../../vendor/VoiceStudio/.venv/bin/yt-dlp --skip-download --write-subs --sub-langs "<src>.*" \
    -o "%(title).80s [%(id)s].%(ext)s" <url>      # a 429 here only loses the captions
  ```
  Move the `.vtt`/`.srt` files into the job's `scratch/` once it exists. They
  can hold narration that is never spoken: compare them with the audio.
- Note the length (`ffprobe`), and look at 8-10 frames across it
  (`$PY scripts/media.py frames <out.jpg> <video> t1 t2 ...`): speakers, burned-in
  text, credits.

## 2. Intake

- **The pair** must be in `PAIRS` (`docs/languages/README.md`). If not, add the
  language modules and the pair first ("Adding a language"), dub this video
  with per-line references, then an A/B copy without them (step 6), and record
  a research finding. Tell the user.
- **Blocks that stay original** (credits, a channel jingle): find the cut with
  a scene change and `$PY scripts/media.py cuts --lang <src> <video> <t>`, then give every
  part as `--whole A-B`.
- **Text options:** `--signs` when the picture has text the viewer needs;
  `--captions` for burned-in captions of the speech.
- ```bash
  $PY scripts/dub_anything.py new <video> --director-model "<your model id>" \
    --source <src> --target <tgt> --voices actor --signs --whole 0-A --whole A-END --slug <lowercase_with_underscores>
  $PY scripts/dub_anything.py hold <slug> --reason "audit before delivery"
  ```
  Then start `$PY scripts/dub_anything.py run <slug> --watch` in the
  background and watch its log for `ok (`, `FAILED`, `BLOCKED` and `PROBLEM`.
- Start `work/jobs/<slug>/NOTES.md`: source link or path, story, cast, word choices.

## 3. Cast

- Read `bulk/logs/draft-<part>.log`. Run `$PY scripts/cast.py cluster <part> ...`;
  each cluster is one person, but one character can form several (calm and
  shouting).
- Settle doubtful lines with frames, the uploader's captions and the dialogue.
  A short, doubtful sound (a gasp, a name, "what?") stays original.
- Build each voice from clean clips: `cast.py voices spans` first, cut at loudness
  dips (`$PY scripts/audio.py energy <part> t0 t1 --step 0.1`) where the VAD merges turns,
  `cast.py voices add`, then `cast.py voices check`: every clip must transcribe as its
  `ref_text`, with nothing of the next line in it.

## 4. Translate and time

- Write `parts/NN/script.json` from `draft.json`: corrected source text in the
  source field (`en`, `ru`, ...), the translation in `text`, the render block
  from the pair (`line_ref`, `ref_prefix: false`, `fill`, `dips`, `cast_lines`,
  `predict_speed`). Parts that stay original get `{"lines": []}`.
- Translate for meaning, the character's voice and running jokes; keep swears
  at the same strength and note them in `listen`. Screams, laughs and gasps
  stay original; brief originals that matter get a `captions` entry.
- `$PY scripts/qa.py check <part>` and fix every `!`: join a speaker's adjacent
  lines when nobody speaks between them, cut fillers, prefer short words.
  `qa.py check` moves windows (`audio.py edges --apply`): find lines by text afterwards,
  not by start time. Never pad a `SHORT?` line.
- Signs: write them to a JSON list and `media.py signs <part> --set <file>` (OCR
  environment, see `docs/setup/environments.md`), then `--preview` and look at
  every sheet. OCR misses stylised title cards: check the shot thumbnails.
- `$PY scripts/qa.py check <part> --ready`.

## 5. Render and QA

- The runner renders, runs QA and re-rolls. On `BLOCKED`, fix the line it
  names (shorter text) and check whether the runner is still alive by its
  PID (`pgrep -f` can match your own shell); restart `run --watch` if it exited.
- `$PY scripts/qa.py lines <part> --all`: read every take. Accept
  pronunciation-correct spellings (Polish "tępa" heard as "tempa"); reword a
  take that comes back as a stock phrase or loses meaning. Put near-misses in
  `listen` notes (they render nothing).

## 6. A/B (new pairs only)

```bash
cd scripts && $PY -c "from dubbing.rendering.part_setup import fork; fork('<slug>-01.nolr', source='<slug>-01')"; cd ..
# copy parts/01/script.json to parts/01.nolr/, drop "ready" and "signs", set render.line_ref false
$PY scripts/dub.py generate <slug>-01.nolr --match-level
$PY eval/timing.py <slug>-01 <slug>-01.nolr
$PY eval/score.py ref=<slug>-01 noref=<slug>-01.nolr
```
Keep both MP4s in `scratch/ab/`, then move `parts/01.nolr` into `scratch/ab/`
and delete its files from `bulk/split/dubbed/` before delivery.

## 7. Deliver and report

- `$PY scripts/dub_anything.py hold <slug> --release`, then run `run --watch`
  until it exits 0. Check the published file with `ffprobe` (stream languages,
  titles, `DUB_*` metadata) and copy the SHA-256 from `report.md` into the
  job notes.
- Tell the user, in their language: the library path, the listen list in film
  time (from `report.md`), what stayed original and why, and anything you
  could not hear yourself.
- Cleanup waits for their verdict: `dub_anything.py cleanup <slug>`, then
  `--delete` only after they accept.
