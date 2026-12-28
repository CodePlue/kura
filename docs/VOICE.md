# Kura Voice Dictation (`kura-voice`)

Kura includes **100% local, offline voice dictation** powered on-device by Cohere Transcribe 2 Nano — available both from the microphone button inside the keyboard overlay and as a standalone always-ready daemon (`kura-voice`).

## Quick Start

Start the daemon (keeps the voice model warm in RAM and sits at 0% CPU when idle):

```bash
# Linux
kura-voice

# Windows
kura-voice.cmd
```

When `kura-voice` is running, Kura's top-bar microphone button automatically delegates to the shared daemon so the voice model is only loaded once in RAM.

### Optional systemd User Service (Linux)

The Linux installer ships an optional `kura-voice.service` unit template at `~/.local/share/kura/kura-voice.service`:

```bash
mkdir -p ~/.config/systemd/user
cp ~/.local/share/kura/kura-voice.service ~/.config/systemd/user/
systemctl --user enable --now kura-voice.service
```

Control the running daemon from any hotkey or script:

```bash
kura-voice --toggle           # Start or stop recording
kura-voice --start            # Start recording (push-to-talk key down)
kura-voice --stop             # Stop & finish insertion (push-to-talk key up)
kura-voice --cancel           # Cancel current recording without inserting
kura-voice --undo             # Undo the last dictated insertion
kura-voice --bind Alt+Space   # Bind global activation hotkey (or F8, RightAlt, Ctrl+Shift+V, off)
kura-voice --mode hold        # Switch between toggle and hold (push-to-talk)
kura-voice --hotkey           # Show current hotkey and mode
kura-voice --status           # Print loading | idle | recording | finalizing
kura-voice --quit             # Stop the daemon
```

### Global Activation Hotkey (Linux & Windows)

`kura-voice` binds **`Alt+Space`** (toggle mode) automatically when running:
- **Settings UI**: Open Kura's Control Center menu, choose **Toggle** or **Hold**, and click the **Voice key** button to press any key or chord (`Esc` cancels, `Backspace` or right-click disables).
- **CLI**: `kura-voice --bind F8 --mode hold` (updates `config.json` and reloads the running daemon live).
- **Backends**: Live compositor bindings on **Hyprland** (`hyprctl`) and **Sway** (`swaymsg`), Linux `evdev` (`/dev/input/event*`) fallback on other Wayland/X11 sessions, and native Win32 `RegisterHotKey` on **Windows**.

### Manual Compositor Hotkeys (Optional)

If you prefer managing shortcuts in your compositor config instead, disable Kura's built-in binding (`kura-voice --bind off`) and bind directly:

- **Hyprland**:
  ```ini
  bind  = , F8, exec, kura-voice --start
  bindr = , F8, exec, kura-voice --stop
  bind  = SHIFT, F8, exec, kura-voice --cancel
  bind  = SHIFT, F9, exec, kura-voice --undo
  ```
- **Sway / Niri / KDE / GNOME**: Bind any custom shortcut to `kura-voice --toggle`.

## Configuration (`voice.tsv`)

Create a tab-separated `voice.tsv` file in your Kura config directory:
- **Linux**: `~/.config/kura/voice.tsv` (override with `KURA_VOICE_CONFIG`)
- **Windows**: `%APPDATA%\Kura\voice.tsv`

```tsv
# Microphone source name (optional; blank uses system default)
source	default

# Formatting mode: natural | polished | notes | code
mode	natural

# Spoken editing commands: off | command | unprefixed
commands	command

# Per-app mode overrides (auto-detected on Windows, Hyprland, Sway, Niri)
app	code	code
app	firefox	polished

# Custom vocabulary bias hints (up to 32 phrases)
bias	Kura
bias	Wayland

# Exact word/phrase replacements
word	kura voice	kura-voice
```

## Privacy & Safety

- **Zero cloud calls**: Audio is transcribed strictly on-device. Raw PCM is discarded immediately after decoding and never written to disk.
- **Password field protection**: Dictation automatically refuses to insert into password/sensitive inputs (via Wayland `zwp_text_input` content purpose on Linux and Win32 Edit/RichEdit `ES_PASSWORD` inspection on Windows).
- **Model location**: Downloaded automatically on first use to `~/.local/share/kura/models/` (Linux) or `%LOCALAPPDATA%\Kura\models\` (Windows). Set `KURA_NO_AUTODOWNLOAD=1` to disable auto-download or `KURA_ASR_MODEL=/path/to/model.gguf` to use a custom path.

## Diagnostics

```bash
kura --voice-levels                  # Check microphone levels for 4.8s
kura --dictate-test 4                # Record 4 seconds and transcribe offline
kura --transcribe-file sample.wav    # Transcribe a 16 kHz mono 16-bit WAV
kura --stream-file sample.wav        # Test live chunked streaming decode
kura-voice --preview-png preview.png # Render standalone voice pill preview
```
