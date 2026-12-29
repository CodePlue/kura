# Voice dictation

Kura can turn speech into text without sending the audio to a cloud service. You can use the microphone button in the keyboard, or run the standalone `kura-voice` daemon when you want a global hotkey.

## Start listening

Start the daemon on Linux:

```bash
kura-voice
```

On Windows:

```powershell
kura-voice.cmd
```

The daemon keeps the model warm and uses the same microphone button in Kura, so the model is only loaded once.

You can control it from a terminal or a script:

```bash
kura-voice --toggle           # Start or stop recording
kura-voice --start            # Start recording (push-to-talk key down)
kura-voice --stop             # Finish the current recording
kura-voice --cancel           # Cancel without inserting text
kura-voice --undo             # Undo the last dictated insertion
kura-voice --bind Alt+Space   # Set the global activation hotkey
kura-voice --mode hold        # Use push-to-talk instead of toggle
kura-voice --hotkey           # Show the current hotkey and mode
kura-voice --status           # Show loading, idle, recording, or finalizing
kura-voice --quit             # Stop the daemon
```

### Linux autostart

The Linux installer includes an optional user service. To enable it:

```bash
mkdir -p ~/.config/systemd/user
cp ~/.local/share/kura/kura-voice.service ~/.config/systemd/user/
systemctl --user enable --now kura-voice.service
```

## Hotkeys

`kura-voice` defaults to **Alt+Space** in toggle mode. Open Kura’s Control Center to choose **Toggle** or **Hold**, then press a new key or chord for the Voice key. Escape cancels the picker; Backspace or right-click turns the binding off.

You can also set the binding from the CLI:

```bash
kura-voice --bind F8 --mode hold
```

Kura uses live compositor bindings on Hyprland and Sway, an `evdev` fallback on other Linux sessions, and `RegisterHotKey` on Windows.

If you would rather manage the shortcut yourself, turn off Kura’s binding:

```bash
kura-voice --bind off
```

For Hyprland, for example:

```ini
bind  = , F8, exec, kura-voice --start
bindr = , F8, exec, kura-voice --stop
bind  = SHIFT, F8, exec, kura-voice --cancel
bind  = SHIFT, F9, exec, kura-voice --undo
```

On Sway, Niri, KDE, or GNOME, bind your preferred shortcut to `kura-voice --toggle`.

## Make it sound like you

Create a tab-separated `voice.tsv` file in Kura’s config directory:

- Linux: `~/.config/kura/voice.tsv` (or set `KURA_VOICE_CONFIG`)
- Windows: `%APPDATA%\Kura\voice.tsv`

```tsv
# Microphone source; blank uses the system default
source	default

# natural | polished | notes | code
mode	natural

# off | command | unprefixed
commands	command

# Per-app overrides
app	code	code
app	firefox	polished

# Vocabulary hints (up to 32 phrases)
bias	Kura
bias	Wayland

# Exact replacements
word	kura voice	kura-voice
```

App detection works on Windows, Hyprland, Sway, and Niri.

## Privacy and sensitive fields

Audio is transcribed on your device. Raw PCM is discarded after decoding and is never written to disk. Kura also refuses to insert dictation into password and other sensitive fields on Wayland and Windows.

The voice model downloads on first use to `~/.local/share/kura/models/` on Linux or `%LOCALAPPDATA%\Kura\models\` on Windows. Disable automatic downloads with `KURA_NO_AUTODOWNLOAD=1`, or point `KURA_ASR_MODEL` at a local model file.

## Diagnostics

```bash
kura --voice-levels                  # Check microphone levels for 4.8 seconds
kura --dictate-test 4                # Record and transcribe four seconds
kura --transcribe-file sample.wav    # Transcribe a 16 kHz mono 16-bit WAV
kura --stream-file sample.wav        # Test chunked streaming decoding
kura-voice --preview-png preview.png # Render the voice pill on its own
```