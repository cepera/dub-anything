# Setup checklist for agents

[Setup overview](README.md) · [Linux and WSL](linux.md) · [Windows](windows.md) · [macOS](macos.md) · [Models](models.md)

A linear version of the [setup guide](README.md) for agents that work best from
explicit steps. Run every step from the repository root, in order. Each step
says what to run, what a pass looks like, and when to stop and ask the user.
Do not skip a check because an earlier step printed no error.

Commands are for Linux and WSL. On Windows and macOS use the commands on the
platform page for the same step; the checks are the same.

`PY` below means VoiceStudio's Python: `vendor/VoiceStudio/.venv/bin/python`
(`.\vendor\VoiceStudio\.venv\Scripts\python.exe` on Windows). It exists after
step 3.

## 1. Look before installing

```bash
for c in git ffmpeg uv cc nvidia-smi; do printf "%s: " $c; command -v $c || echo MISSING; done
nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv
df -h ~
```

- **Pass:** every tool is found, the GPU has 6 GB or more, and at least 60 GB
  are free (models take about 15 GB, the tool environments about 15 GB, a
  dub's media several more).
- **Missing uv:** `curl -LsSf https://astral.sh/uv/install.sh | sh`, then open
  a new shell.
- **Missing git, ffmpeg, cc or fuser:** they need the system package manager
  (`sudo apt install git ffmpeg psmisc build-essential`). If `sudo` asks for a
  password, **stop and ask the user** to run it, e.g. as `! sudo apt install -y
  ffmpeg` in a harness that supports it. Continue with step 3 meanwhile; only
  the dub itself needs ffmpeg.
- **No NVIDIA GPU on Linux:** stop and ask the user; see the
  [cloud guide](../cloud/README.md).
- In WSL, keep the clone, the videos and the data under `~/`, never `/mnt/c`.

Then, in the clone:

```bash
git config core.hooksPath .githooks
git config blame.ignoreRevsFile .git-blame-ignore-revs
```

## 2. Reuse what is there

Read `work/NOTES.md` if it exists: it records this machine's paths. If
`OMNIVOICE_DATA_DIR` or `OMNIVOICE_CACHE_DIR` are set, keep them. Otherwise
use the defaults (`~/.omnivoice` and `~/.cache/huggingface/hub`) and do not
set anything.

## 3. Install VoiceStudio

```bash
python3 scripts/setup.py                  # 5-15 minutes; run it in the background
$PY -c "import torch; print(torch.__version__, torch.cuda.is_available())"
```

- **Pass:** the last line of setup says `VoiceStudio ready at ...`, and torch
  prints `True` on NVIDIA (`mps` is used on Apple Silicon instead).
- **False on NVIDIA:** restart the shell and check `nvidia-smi`; see
  [troubleshooting](../directing/troubleshooting.md). Do not reinstall torch by hand.

## 4. Start the backend

```bash
$PY scripts/backend.py start
curl -s http://127.0.0.1:3900/health
```

- **Pass:** `"status":"ok"`. Right after a fresh install `device` can read
  `unknown` until a model loads; recheck after step 5, where it must name the
  GPU (`cuda (...)` or `mps`).

## 5. Install the models

Post the three core installs from [Models](models.md#core-models-about-15-gb),
then wait until `curl -s http://127.0.0.1:3900/models/install/status` shows no
job `downloading`. Run the wait in the background; it takes 5-30 minutes.

- **audio.cpp runtime fails its self-check** (for example "GLIBC_2.43 is
  missing"): harmless. It only provides Sortformer diarisation; pyannote below
  replaces it. Do not try to upgrade the system's C library.

### Diarisation (pyannote)

```bash
$PY -c "from huggingface_hub import whoami; print(whoami()['name'])"
```

If that fails, **stop and ask the user** to accept the licences of
`pyannote/speaker-diarization-3.1` and `pyannote/segmentation-3.0` on Hugging
Face and to log in with a read token (`vendor/VoiceStudio/.venv/bin/hf auth
login`). Then install and select it as [Models](models.md#speaker-diarization)
shows. **Pass:** the select call answers `{"active":"pyannote",...}`.

### Keep large-v3 selected

```bash
curl -s -X PUT http://127.0.0.1:3900/api/settings/performance-profile \
  -H "Content-Type: application/json" -d '{"tier":"quality","family":"asr"}'
```

**Pass:** the answer's `selections.asr.model` is
`Systran/faster-whisper-large-v3`. A 409 for the `diarisation` family means it
has nothing else to choose from; that is fine.

### Model terms

```bash
curl -s http://127.0.0.1:3900/models/licenses/acceptance/k2-fsa/OmniVoice
```

If `"accepted":false`, every dub fails with `model_licence_required`. **Stop
and ask the user**: show the licence (`/models/licenses/details/k2-fsa/OmniVoice`:
non-commercial weights) and record acceptance only after they explicitly say
they accept:

```bash
curl -s -X POST http://127.0.0.1:3900/models/licenses/accept -H "Content-Type: application/json" \
  -d '{"repo_id":"k2-fsa/OmniVoice","fingerprint":"<fingerprint from the acceptance call>","accepted":true}'
```

The user saying "go ahead without it" is not acceptance; there is no way
around it.

## 6. Check the installation

```bash
curl -s -o /tmp/t.wav -w "%{http_code}\n" -X POST http://127.0.0.1:3900/v1/audio/speech \
  -H "Content-Type: application/json" -d '{"model":"omnivoice","input":"This is a short test.","response_format":"wav"}'
curl -s -X POST http://127.0.0.1:3900/v1/audio/transcriptions -F file=@/tmp/t.wav -F model=whisper-1
$PY -m unittest discover -s tests
```

- **Pass:** `200`, the transcription returns the sentence, and the tests end in `OK`.
- Record the machine in `work/NOTES.md`: GPU, paths, what was installed, what
  failed and why it doesn't matter, and the user's licence decisions with the date.

## 7. Before the first dub

- Check the [language pair](../languages/README.md#supported-dubs). A pair not
  in the table needs a language module and an A/B test first
  ([adding a language](../languages/README.md#adding-a-language)); tell the user.
- The first run of each tool installs its own environment (separation, OCR,
  second opinions): expect 5-10 extra minutes and several GB of downloads on
  the first part.
- Continue with the [directing workflow](../directing/README.md).
