# dictation-pause

Pauses your music or video while the **Claude** desktop app is recording (for example during dictation), then resumes it.

- It only resumes what it paused. Media you had already paused stays paused.
- Other apps using the microphone are ignored.
- No permission prompts, no menu bar icon.

## Install with Homebrew

```bash
brew install NoahArram/tap/dictation-pause
```

```bash
brew services start dictation-pause
```

This builds from source, so you need the Command Line Tools. To remove it, run `brew services stop dictation-pause` and then `brew uninstall dictation-pause`.

Use Homebrew or the script below, not both, or the tool runs twice.

## Install from source

Tested on macOS 27.0.1 on Apple silicon; other versions are untested. Needs the Command Line Tools (`xcode-select --install`), and [Homebrew](https://brew.sh) (the installer adds [media-control](https://github.com/ungive/media-control)).

```bash
git clone https://github.com/NoahArram/dictation-pause.git
```

```bash
./dictation-pause/install.sh
```

The script builds from source, runs the tests (where there are any), installs, and starts it at login.


## How it works

Core Audio tells it when a process whose bundle ID starts with `com.anthropic.` starts or stops using the microphone, so there is no polling. To use it with a different app, change `prefix` in `main.swift` and reinstall.

Activity is logged to `~/Library/Logs/dictation-pause.log`.

`test/run.sh` checks the installed tool with a fake player and a fake microphone user. Close real media first; it briefly records from your microphone and discards the audio.

This is an independent project, not affiliated with or endorsed by Anthropic.

## Uninstall

```bash
./dictation-pause/uninstall.sh
```

## Files

- `main.swift`: the whole tool
- `test/`: the end-to-end test

## License

[MIT](LICENSE)
