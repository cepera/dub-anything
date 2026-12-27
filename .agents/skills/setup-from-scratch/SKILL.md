---
name: setup-from-scratch
description: Set up a machine for Dub Anything from nothing - WSL2 and the NVIDIA driver on Windows, or the driver on native Ubuntu, then the tools, VoiceStudio, the models and a verified backend. Use when the user asks to install, set up or repair Dub Anything, or when a dub fails because something is missing (no ffmpeg, no CUDA, no backend, model_licence_required).
---

# Set up Dub Anything from scratch

Follow `docs/setup/checklist.md` step by step. It is the source of truth; this
skill is the order of work and the rules that keep you out of trouble.

## Order

1. **Find out where you are.** `cat /proc/version` (WSL says `microsoft`),
   `nvidia-smi`, `command -v git ffmpeg uv cc`, `df -h ~`. Read
   `work/NOTES.md` if the repo is already cloned. Reuse whatever works.
2. **Step 0 only if needed:** 0A for Windows + WSL2 (driver on Windows only,
   `wsl --install -d Ubuntu-24.04`, `.wslconfig`), 0B for native Ubuntu
   (`ubuntu-drivers install`). These need the user: give them the exact
   commands and wait. On Windows the driver is one command in an administrator
   PowerShell: `scripts/windows/install_nvidia_driver.ps1` (the checklist gives
   the one-line form); it detects the card and installs silently. From inside
   WSL you can read the result with `powershell.exe -c nvidia-smi`, but don't
   start the installer yourself.
3. **Clone under `~/`** (never `/mnt/c` in WSL), turn on the hooks
   (`git config core.hooksPath .githooks`).
4. **`python3 scripts/setup.py` in the background** (5-15 min). Ask the user to
   install missing system packages meanwhile.
5. **Backend, models, pyannote, the ASR quality profile, model terms**, as in
   checklist steps 4-5. Downloads run in the background; poll the install
   status, don't sleep in the foreground.
6. **Verify** with checklist step 6: speech synthesis returns 200, the
   transcription returns the sentence, the unit tests pass.
7. **Write `work/NOTES.md`**: GPU and driver, OS/WSL, paths, what was
   installed, what failed harmlessly, and the user's licence decisions with
   the date.
8. **Report** in the user's language: what works, what was skipped and why,
   what they must still do.

## Rules

- **Never install a Linux NVIDIA driver or CUDA package inside WSL.** The
  Windows driver provides CUDA there.
- **Anything with `sudo`, an administrator PowerShell, a reboot, a Hugging Face
  login or a licence is the user's.** You can't type their password. Ask them
  to run the command (`! <command>` in harnesses that support it) and check the
  result yourself afterwards.
- **Licences need an explicit yes.** OmniVoice's weights are non-commercial;
  record acceptance (`/models/licenses/accept`) only after the user says they
  accept. "Do it without that" is not acceptance, and there is no bypass.
- **Harmless:** the audio.cpp runtime failing its self-check (old glibc; pyannote
  replaces it), `device: unknown` before the first model loads, a 409 when
  setting the diarisation performance profile, "torch.compile disabled ...
  nvcc" in the backend log.
- **Don't fight the pin.** Don't upgrade torch, CUDA or VoiceStudio by hand; a
  full `setup.py` restores the locked packages.
- **Don't kill processes by pattern** (`pkill -f`) from the same shell command
  that contains the pattern: it kills your own shell. Use the PID.
