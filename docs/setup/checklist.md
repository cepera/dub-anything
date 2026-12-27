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

Starting from a bare machine, do step 0 first: [0A](#0a-a-windows-pc-wsl2-and-the-gpu-driver)
for Windows with WSL2, [0B](#0b-native-linux-the-gpu-driver) for Ubuntu installed
directly. A machine that already passes [step 1](#1-look-before-installing) skips it.

## 0A. A Windows PC: WSL2 and the GPU driver

Dub Anything then runs inside Ubuntu in WSL2, on the Windows NVIDIA driver. The
steps on the Windows side need an administrator and sometimes a reboot: an
agent inside WSL can't do them. Give the user the commands and wait for their
answer at each **ask** below.

1. **Check from where you are.** In WSL, `cat /proc/version` mentions
   `microsoft` and `nvidia-smi` may already work: then go to step 5 below. From
   Windows PowerShell, `wsl --status` and `wsl -l -v` show whether WSL and a
   distribution exist (`VERSION` must be `2`).
2. **The GPU driver goes on Windows only.** **Ask** the user to open PowerShell
   as administrator (Win+X, "Terminal (Admin)") and run one command. It finds
   the card (desktop or notebook, GeForce or RTX/Quadro), fetches
   TinyNvidiaUpdateChecker (a pinned release, checked by SHA-256) and the .NET 10
   runtime it needs, and has it install NVIDIA's recommended driver silently
   ([`scripts/windows/install_nvidia_driver.ps1`](../../scripts/windows/install_nvidia_driver.ps1)):
   ```powershell
   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/cepera/dub-anything/main/scripts/windows/install_nvidia_driver.ps1)))
   ```
   A downloaded copy needs Windows' script policy lifted:
   `powershell -ExecutionPolicy Bypass -File install_nvidia_driver.ps1`.
   `-DryRun` only finds the card and the driver, `-Studio` picks the Studio
   driver, `-Force` reinstalls. It does nothing when the driver is already 570
   or newer, so after the reboot run it again to check. Its log is
   `%TEMP%\dub-anything-nvidia\install.log`: ask for it when something fails.
   The manual way is the driver from nvidia.com, the NVIDIA App or the laptop
   maker's support page. In PowerShell, `nvidia-smi` must then show the card and a driver
   of version 570 or newer (the CUDA 12.8 PyTorch needs it). An AMD or Intel
   GPU: stop, see [Windows](windows.md) or the [cloud guide](../cloud/README.md).
3. **WSL and Ubuntu.** **Ask** the user to run, in PowerShell as administrator,
   `wsl --install -d Ubuntu-24.04`, reboot if asked, open "Ubuntu" from the
   Start menu once and choose a Linux user name and password. That password is
   the one `sudo` asks for later. If `wsl --install` reports that virtualization
   is off, it must be turned on in the firmware (BIOS/UEFI) first. Already
   installed: `wsl --update`, and `wsl --set-version <distro> 2` for a version 1
   distribution.
4. **Memory for WSL.** WSL gets half the PC's RAM by default. With 32 GB or
   more it is enough; with 16 GB **ask** the user to create
   `%UserProfile%\.wslconfig` with
   ```ini
   [wsl2]
   memory=12GB
   swap=16GB
   ```
   and to run `wsl --shutdown` afterwards. WSL's disk lives on the Windows
   system drive: it needs the free space of step 1 there too (`Get-PSDrive C`).
5. **Inside Ubuntu: never a Linux GPU driver.** Run
   ```bash
   nvidia-smi
   ls /usr/lib/wsl/lib/libcuda.so*
   ```
   **Pass:** the same card and driver as on Windows. Do not `apt install` any
   `nvidia-driver-*`, `nvidia-utils-*` or `cuda` package inside WSL: they
   replace the WSL libraries and break CUDA. PyTorch brings its own CUDA
   runtime; the CUDA toolkit isn't needed. If `nvidia-smi` is missing or fails,
   the Windows driver is missing or too old, or WSL is version 1: back to
   steps 2-3. A reboot restarts WSL with the new driver; only a driver installed
   without one needs `wsl --shutdown` in PowerShell before WSL sees it.
6. **Base packages.** **Ask** the user to run (it needs their password):
   ```bash
   sudo apt update && sudo apt upgrade -y
   sudo apt install -y git ffmpeg psmisc build-essential curl python3 python3-venv
   ```
   A harness that runs user commands in the session takes them as
   `! sudo apt install ...`. To dub into Japanese, Korean or Chinese, add
   `fonts-noto-cjk`.
7. **Work in the Linux filesystem.** Clone under `~/` (e.g. `~/ws`), never under
   `/mnt/c`: reading the Windows drive is many times slower.
   ```bash
   mkdir -p ~/ws && cd ~/ws
   git clone <repository URL> dub-anything && cd dub-anything
   ```
   Use the URL the user gave (a fork of theirs, or upstream
   `https://github.com/swax/dub-anything.git`), and the branch they name
   (`git clone -b <branch> ...`). VoiceStudio comes from the URL in
   `.gitmodules` in step 3; don't change it.
   Videos from Windows are copied in first (`cp "/mnt/c/Users/<name>/Videos/film.mkv" ~/ws/dub-anything/videos/`),
   and the dubbed file copied back the same way.
8. **Keep WSL running.** WSL may stop the distribution once no terminal or
   command runs in it. `scripts/dub_anything.py run --watch` keeps it alive while
   it works; for a long dub the user should leave a WSL terminal open and keep
   the PC from sleeping. Run one backend at a time: a WSL backend on port 3900
   also answers on Windows.

Then continue with step 1.

## 0B. Native Linux: the GPU driver

On Ubuntu installed directly (not WSL):

```bash
nvidia-smi || ubuntu-drivers devices
```

If `nvidia-smi` fails, **ask** the user to run
`sudo ubuntu-drivers install` (or `sudo apt install -y nvidia-driver-570`, or
newer) and reboot; with Secure Boot on, the installer asks them to enroll a
key at the next boot. **Pass:** `nvidia-smi` shows the card with a driver of 570
or newer. Then install the base packages of 0A step 6, clone as in 0A step 7
and continue with step 1.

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
- **`nvidia-smi` missing or failing:** go back to [0A](#0a-a-windows-pc-wsl2-and-the-gpu-driver)
  (WSL) or [0B](#0b-native-linux-the-gpu-driver) (Linux). No NVIDIA GPU at all:
  stop and ask the user; see the [cloud guide](../cloud/README.md).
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
