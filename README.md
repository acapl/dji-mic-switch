<div align="center">

<img src="docs/hero.png" alt="DJI Mic Switch: one button on your collar, two voice apps on your Mac" width="100%">

<br>

[![CI](https://github.com/acapl/dji-mic-switch/actions/workflows/ci.yml/badge.svg)](https://github.com/acapl/dji-mic-switch/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-3b82f6.svg)](LICENSE)
![macOS 15+](https://img.shields.io/badge/macOS-15%2B-111827?logo=apple)
![Swift](https://img.shields.io/badge/Swift-native-f05138?logo=swift&logoColor=white)

**Use the button on your DJI Mic Mini to talk to your Mac.**<br>
Start [Wispr Flow](https://wisprflow.ai) dictation or [Skydive](https://help.openai.com/en/articles/20001745-using-skydive-on-your-mac) in ChatGPT, without your keyboard.

[Install](#install) · [Use](#use) · [Settings](#settings) · [Problems](#problems) · [How it works](#how-it-works) · [Privacy](#privacy)

</div>

---

<div align="center">
<img src="docs/demo.gif" alt="Press the button, wait for an icon to light up, press again, then speak" width="760">
</div>

## Why

The DJI Mic Mini has one button. A fast double press is not available for shortcuts, because it changes the connection mode of the mic. DJI Mic Switch uses time instead: the first press opens a small selector, and the second press picks the app that is lit.

- **One button, two apps.** Pick Skydive or Wispr Flow from across the room.
- **One press to stop.** The button knows which app listens.
- **Your keyboard stays the same.** The rule applies only to the DJI receiver.
- **Local and small.** Three Swift programs, two short scripts, and one Karabiner rule. Your Mac builds them.

## What you need

| Item | Notes |
|---|---|
| Mac with macOS 15 or later | Skydive needs macOS 26 |
| DJI Mic Mini with its **USB receiver** | The button does not work through this tool over Bluetooth |
| [Wispr Flow](https://wisprflow.ai) | Hands-free shortcut on **Fn+Space**, or [set your own](#settings) |
| [ChatGPT app](https://chatgpt.com/download) with Skydive | Optional. Without it, the installer selects Flow-only mode |
| Command Line Tools and [Homebrew](https://brew.sh) | `xcode-select --install` |

The installer adds [Karabiner-Elements](https://karabiner-elements.pqrs.org) if you do not have it.

## Install

```bash
git clone https://github.com/acapl/dji-mic-switch.git
cd dji-mic-switch
./install.sh
```

Or use one line:

```bash
curl -fsSL https://raw.githubusercontent.com/acapl/dji-mic-switch/main/install.sh | bash
```

Then complete these steps one time:

1. **Karabiner:** allow the driver, Input Monitoring, and Accessibility when macOS asks.
2. **DJI Skydive:** turn it on in **System Settings → Privacy & Security → Accessibility**.
3. **Receiver:** connect it to your Mac by USB.
4. **Wispr Flow:** select the microphone **Wireless Mic Rx**.

Check the result. This command changes nothing:

```bash
./scripts/doctor.sh
```

The installer keeps your other Karabiner rules and makes a backup before each change.

## Use

| When | Press the button | Result |
|---|---|---|
| Nothing listens | Once | The selector opens |
| **Skydive** is lit, first 2 seconds | Once | Skydive opens and listens |
| **Wispr Flow** is lit, next 2 seconds | Once | Flow starts to listen |
| Flow listens | Once | Flow stops and inserts your text |
| Skydive listens | Once | Skydive stops |
| The selector is open | Do nothing | The selector closes |

> [!IMPORTANT]
> Wait until an icon lights up before you press again. Two fast presses change the connection mode of the mic. If this occurs, reconnect the mic to the receiver.

> [!NOTE]
> The stop press uses **Stop Skydive**, which also ends a task that Skydive runs at that moment.

## Settings

Edit `~/.config/karabiner/dji-selector/config.json`, then run `./install.sh` again.

| Setting | Default | Meaning |
|---|---|---|
| `mode` | `"both"` | `"flow"` removes the selector: one press starts and stops Flow |
| `slot_ms` | `2000` | Time that each icon stays lit |
| `safe_ms` | `600` | Time before the second press counts. The minimum is 550 |
| `overlay_delay_ms` | `350` | Correction for the start time of the selector |
| `flow_key`, `flow_modifiers` | `"spacebar"`, `["fn"]` | Your hands-free shortcut in Wispr Flow, with [Karabiner key names](https://karabiner-elements.pqrs.org/docs/json/complex-modifications-manipulator-definition/from/modifiers/) |

To change the mode quickly, run `./install.sh --flow-only` or `./install.sh --both`.

## Problems

Run `./scripts/doctor.sh` first. It shows what to fix and where.

<details>
<summary><b>The selector does not open</b></summary>

- Connect the receiver by USB.
- Open **Karabiner-EventViewer** and press the button. A `volume_increment` or `volume_decrement` line must appear.
- Check that Karabiner has the Input Monitoring permission.
</details>

<details>
<summary><b>Skydive opens, but it does not listen</b></summary>

- Turn on **DJI Skydive** in **Privacy & Security → Accessibility**.
- Open Skydive by hand one time and complete its microphone setup.
- Read `~/.config/karabiner/dji-selector/skydive.log`. It shows which buttons the helper found.
- The helper looks for the English button names in Skydive.
</details>

<details>
<summary><b>The selector picks Flow when I do not expect it, or the reverse</b></summary>

- If you start Flow with the DJI button, stop it with the DJI button. The rule cannot see a stop from the keyboard.
- If your Mac is slow to show the selector, increase `overlay_delay_ms`.
</details>

<details>
<summary><b>The selector does not open while I record my screen</b></summary>

Skydive uses the macOS service `replayd` for its audio. A screen recorder with a microphone can use the same service. While Skydive is on the screen, the button can then act as if Skydive listens.
</details>

## How it works

```mermaid
flowchart LR
    A[Button on the mic] -->|DJI radio| B[USB receiver]
    B -->|volume key| C[Karabiner rule]
    C -->|first press| D[Selector]
    C -->|Skydive is lit| E[Helper app]
    C -->|Flow is lit| F[Fn+Space]
    E -->|opens and presses the mic button| G[Skydive]
    F --> H[Wispr Flow]
```

The receiver sends a volume key when you press the button, because DJI made it as a camera remote. Karabiner catches that key from the DJI receiver only and measures the time between presses.

| File | Purpose |
|---|---|
| [`scripts/rule.py`](scripts/rule.py) | Makes the Karabiner rule and merges it into your configuration |
| [`src/selector.swift`](src/selector.swift) | Shows the floating selector |
| [`src/skydive.swift`](src/skydive.swift) | Opens Skydive, starts its voice, and stops it |
| [`src/listening.swift`](src/listening.swift) | Checks if Skydive uses the microphone |
| [`scripts/build.sh`](scripts/build.sh) | Builds and signs the programs on your Mac |

Run the tests with `python3 -m unittest discover tests`.

## Privacy

- The tool makes no network requests after the installation. It does not record, read, or send audio.
- It writes two small local logs: the time of each press, and the names of the Skydive buttons that it found.
- The Accessibility permission lets the helper press buttons in Skydive. The helper sends input only to Skydive.
- The installer makes a signing certificate on your Mac, so macOS keeps the permission after an update. The certificate stays in `~/.config/karabiner/dji-selector` and is not trusted for anything else.

Wispr Flow and ChatGPT process your voice under their own terms.

## Remove

```bash
./uninstall.sh
```

This removes the rule, the programs, the certificate, and the permission. Karabiner-Elements stays.

## Tested hardware

| Device | Status |
|---|---|
| DJI Mic Mini, USB receiver `2CA3:4011` | Works |
| DJI Mic Mini 2 | Not tested. It has the same USB ID, so it can work |

Did you test another model? [Open an issue](https://github.com/acapl/dji-mic-switch/issues) with the model and the result.

## Credits

- [caezium/dji-mic-wispr-flow](https://github.com/caezium/dji-mic-wispr-flow) showed the path from the DJI button to Karabiner.
- [Misakago/dji-vibe-mic](https://github.com/Misakago/dji-vibe-mic) gave the idea of a timed selector. It is a full app with more actions and Bluetooth support.
- [Karabiner-Elements](https://karabiner-elements.pqrs.org) does the key work.

## License

[MIT](LICENSE). This is an independent project. DJI, OpenAI, and Wispr do not sponsor or support it. Their names and icons belong to them.
