---
name: voice-mac-setup
description: Bring up and verify the local voice interface (whisper.cpp + llama.cpp servers, Hammerspoon recorder, Emacs voice.el) on one of the personal Macs, especially MacBook14M1Max (Apple Silicon), where it has never run. Use when asked to set up, check, debug or smoke-test voice dictation, live dictation, spoken controls, voice hints or dictation repair on a Mac.
---

# Voice on a personal Mac

Everything was built and tested on **iMac27Intel** (Intel, AMD GPU, so mostly
CPU). **MacBook14M1Max** imports the same `Darwin/programs/voice.nix` but has
never run any of it. Expect Apple Silicon differences: Metal instead of CPU,
full-precision whisper, `/opt/homebrew` instead of `/usr/local`.

## House rules (from the user)

- Personal Macs only (iMac27Intel, MacBook14M1Max). Never add voice to
  WorkMacBook1/2. Without `~/.config/voice/config.json` everything stays inert.
- 100% local: servers bind 127.0.0.1. No cloud speech or LLM APIs.
- **Commit only with the user's explicit OK.** Never stage the user's own
  uncommitted work: `git add` only the files you changed. FennelMachine and the
  LambdaMachine root usually have unrelated dirty files, such as
  NeovimConfig and dots.
- **Never run commands in the agent-shell buffer, and don't steal focus.**
- Emacs: no stubs or advice left in the live Emacs. Never `setq voice--state`.
  Reload voice files with `(load-library "voice")` only when `voice--state` is
  nil. Test in hidden buffers (`" *name*"`).
- Hammerspoon: editing any FennelMachine file reloads the live Hammerspoon.
  First check `hs -q -c 'return tostring(require("voice").recording())'` is
  `nil`/`false`. Edit scratch copies in /tmp and copy them in at once. Don't
  call `hs` while it's reloading: a racing IPC call crashed it once (SIGILL in
  CFMessagePort). Wait about 8 s after copying files in.
- Use `/usr/bin/curl` (nix curl lacks CA certs), `git --no-pager`, and
  `</dev/null` for `say`/`hs`/`curl`/`ffmpeg` inside loops.

## Where things are

| Piece | File |
|---|---|
| Servers, models, config.json | `Darwin/programs/voice.nix` |
| Recorder, global dictation, spoken controls, live dictation | `ExternalConfigs/FennelMachine/voice.fnl` |
| HUD | `FennelMachine/voice-hud.fnl` |
| Pure libs (unit tested) | `FennelMachine/lib/voice-{text,stream,audio,hints}.fnl`, `FennelMachine/test/voice-*-test.fnl` |
| Voice hints | `FennelMachine/hints.fnl` (`show-voice-hints`) |
| Emacs client | `ExternalConfigs/ELispMachine/lisp/voice.el`, `voice-intent.el`, `voice-repair.el` |

### Ports (all 127.0.0.1)

| Port | Server | Model |
|---|---|---|
| 8178 | whisper-server | large-v3-turbo (f16 on Apple Silicon), final transcripts |
| 8181 | whisper-listener | small-q5_1 + VAD, live text and spoken controls |
| 8182 | whisper-hints | medium-q5_0 + VAD, voice hints |
| 8179 | llama-chat | Qwen3-4B, free phrasing to commands |
| 8180 | llama-embeddings | EmbeddingGemma |
| 8183 | llama-repair | Qwen3-30B-A3B on Apple Silicon (~19 GB); Qwen3-8B via Vulkan on the iMac |

Logs are in `~/Library/Logs/<agent>.log`.

### Keys

- Emacs: `C-s-l` / `SPC a v v` dictate (toggle), `C-s-k` / `avc` voice command,
  `avq` cancel, `avr` repair.
- Global: `Ctrl-Cmd-L` dictate into the front app (hands over to Emacs when
  Emacs is in front). Under the Hammerspoon leader: `Cmd-SPC v` is the voice
  menu, and `Cmd-SPC j v` shows voice hints.

## Steps

### 1. Update and switch

```sh
cd ~/LambdaMachine && git pull --recurse-submodules && git submodule update
darwin-rebuild switch --flake ~/LambdaMachine#MacBook14M1Max   # the user may prefer to run this
```

The first switch downloads about 24 GB of models, ~18.6 GB of which is the
30B repair model.

### 2. Memory check (do this before or right after switching)

Run `sysctl -n hw.memsize`. On Apple Silicon every model goes to the GPU
(`--n-gpu-layers 99`, Metal), about 25 GB in all. macOS lets the GPU use
~65–75 % of RAM.

- **64 GB:** fine.
- **32 GB:** the repair model won't fit beside the rest. Propose a host
  override in `Darwin/MacBook14M1Max/home.nix`: `voice.llm.repair.enable =
  false;`, or a smaller repair model, as the iMac uses Qwen3-8B. Ask before
  changing it.

Also check free disk space.

### 3. Servers

```sh
launchctl list | grep -E 'whisper|llama'
for p in 8178 8181 8182 8179 8180 8183; do printf "$p "; /usr/bin/curl -s -o /dev/null -w '%{http_code}\n' 127.0.0.1:$p/health; done
cat ~/.config/voice/config.json
```

Then check the logs:

- Whisper on Metal is **untested on M1**. Look for the Metal device in
  `whisper-server.log`. Then transcribe a `say` clip and check the text is
  right:
  ```sh
  say -v Samantha -o /tmp/v.aiff "Hello world, this is a test." && ffmpeg -loglevel error -y -i /tmp/v.aiff -ar 16000 -ac 1 -c:a pcm_s16le /tmp/v.wav
  /usr/bin/curl -s -F file=@/tmp/v.wav -F language=en -F response_format=json 127.0.0.1:8178/inference
  ```
  Repeat on 8181 and 8182, and in Korean (`say -v Yuna`) and Japanese
  (`say -v Kyoko`). If the output is garbage on Metal, `voice.useGpu = false`
  falls back to CPU.
- Note the latencies. Live dictation's pacing (`live-step` 0.5 s in
  voice.fnl, the `audio_ctx` formula) was tuned on the iMac's CPU, where a pass
  takes ~0.3–1.6 s. The M1 should be much faster; report the numbers.

### 4. Permissions (TCC, set on each Mac)

These need the user to click. Tell them what to grant:

- **Hammerspoon:** Microphone, and Accessibility (paste, take-back, fixing
  dictation in place, hints).
- **Emacs** (Homebrew `emacs-mac@30exp`, unsigned): TCC grants don't stick
  without a signature. Ad-hoc sign it, then have the user re-grant what Emacs
  needs (Screen Recording / Accessibility). Redo this after every Homebrew
  rebuild of Emacs:
  ```sh
  codesign --force --deep -s - /opt/homebrew/Cellar/emacs-mac@30exp/*/Emacs.app
  codesign -dv /opt/homebrew/Cellar/emacs-mac@30exp/*/Emacs.app 2>&1 | grep Signature
  ```
  Restarting Emacs ends the session the user is in. Ask before you do it.

### 5. Tests that don't need the mic

- Unit tests (this talks to the live Hammerspoon, so not mid-reload):
  `cd ExternalConfigs/FennelMachine && ./run-test test/*-test.fnl </dev/null`.
  All should pass; there were 83 when last run on the iMac.
- Emacs compile: `cd ExternalConfigs/ELispMachine/lisp`, copy `voice*.el` to a
  /tmp dir, run `Emacs --batch -L . --eval '(setq byte-compile-error-on-warn t)'
  -f batch-byte-compile voice.el` there, then delete the `.elc`.
- **End-to-end with a WAV instead of the mic:** `voice.test_input(PATH)` makes
  the *next* recording read PATH in real time (`ffmpeg -re`). Clear it right
  after starting. Example clip:
  ```sh
  say -v Samantha -o /tmp/em.aiff "Thanks for the quick review question mark. [[slnc 600]] I fixed the typo backspace bug in the parser, and the tests pass now period. [[slnc 1000]] Stop dictation. [[slnc 2500]]" </dev/null
  ffmpeg -loglevel error -y -i /tmp/em.aiff -ar 16000 -ac 1 -c:a pcm_s16le /tmp/em.wav </dev/null
  ```
  To test the Emacs side:
  1. `hs -q -c 'return require("voice").test_input(_cli.args[2])' -- /tmp/em.wav`
  2. Start dictation from a **hidden** buffer:
     `emacsclient -e '(with-current-buffer (get-buffer-create " *voice-e2e*") (voice-dictate))'`
  3. `hs -q -c 'return require("voice").test_input("")'`
  4. Poll that buffer's text and its `voice` overlay's `after-string` with a
     timer. Text should appear word by word with a grey preview. The spoken
     "stop dictation" should stop it. The final text should be
     "Thanks for the quick review? I fixed the bug in the parser, and the tests
     pass now."
  5. Kill the buffer and any timer afterwards.

  To test the global recorder, call `require("voice").start(hint, "", on_stop_fn, "live")`
  from `hs`. A clip with "Pause dictation … Resume dictation" should pause and
  resume, and drop the paused part.
- Delete the test clips afterwards. Recordings are temporary
  (`$TMPDIR/voice-*.wav`, deleted after use, swept after 15 minutes), but check
  `ls $TMPDIR | grep voice` is empty when you're done.

### 6. Hand over to the user for live tests

Ask the user to try these by voice, since the agent can't speak into the mic:

- Emacs `C-s-l`: "Hello world comma new line … question mark … backspace …
  scratch that … stop dictation". Try pause/resume dictation, and Korean and
  Japanese (`C-u C-s-l` picks the language).
- `Ctrl-Cmd-L` in another app: the HUD shows live text, and the final text is
  pasted at stop.
- Voice hints (`Cmd-SPC j v`), voice commands (`C-s-k`), repair
  (`avr`).

## Known per-Mac state that doesn't sync

- Learned corrections: `~/.local/share/voice/corrections.json`.
- The chosen language: Hammerspoon setting `voice.language`.
- TCC grants and Emacs's ad-hoc signature.

## Report back

Report memory and disk, which servers came up, Metal or CPU, the latencies per
server (2 s and 10 s clips), test results, and anything that differed from
the iMac. Commit nothing without the user's OK.
