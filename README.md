<!-- Modified by Targo contributors. -->
<div align="center">
  <img src="docs/icon.png" alt="Targo" width="120" />
  <h1>Targo</h1>
  <p>A tiny menu-bar translator for macOS.</p>
  <p><sub>The name comes from <i>targumannu</i>, Akkadian for interpreter, and reads as Target + Go. Its Chinese name, 寄译, joins two old words for interpreters from the <i>Book of Rites</i>: those of the east were called <i>ji</i>, those of the north <i>yi</i>.</sub></p>
  <p>English · <a href="README.zh-CN.md">简体中文</a></p>
  <p>
    <a href="https://github.com/okayzk/Targo/releases/latest">Download</a> ·
    <a href="#features">Features</a> ·
    <a href="#faq">FAQ</a>
  </p>
  <a href="https://github.com/okayzk/Targo/releases"><img src="https://img.shields.io/github/v/tag/okayzk/Targo?label=version&style=flat-square" alt="Version"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B-black?style=flat-square&logo=apple" alt="macOS 15+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT%20%2B%20Apache--2.0-blue.svg?style=flat-square" alt="MIT and Apache 2.0"></a>
  <p><sub>Also by okayzk: <a href="https://github.com/okayzk/Kamira">Kamira</a>, a light screenshot and screen-recording app for macOS. Targo's screenshots were taken by AI, using Kamira on its own.</sub></p>
</div>

<p align="center">
  <img src="docs/en/translation.webp" alt="The translation window beside the selection: Chinese → English, with two more results folded below" width="494" />
</p>

## Highlights

1. **One hotkey, anywhere.** Select text and press `⌥D`: the translation appears beside it, and the app you were in keeps focus.
2. **No key needed.** Google, Microsoft, DeepL and, on macOS 26, Apple's on-device translation work out of the box, side by side.
3. **Your own AI, if you want it.** Any OpenAI-compatible endpoint adds several meanings, phonetics and short explanations. Translation-only models such as Index-Translate work too.
4. **Private.** Text goes only to the translation and dictionary services that are on. Screenshots are read, and languages detected, on your Mac. No account, no analytics.
5. **Native and light.** Pure Swift and AppKit. Liquid Glass on macOS 26, the native material on macOS 15.

## Quick start

Requires **macOS 15 or later**, on Apple silicon or Intel.

1. [Download the latest release](https://github.com/okayzk/Targo/releases/latest), open `Targo.dmg`, and drag the app into Applications.
2. Open Targo. A flying goose appears in the menu bar.
3. Allow **Accessibility** when asked (System Settings → Privacy & Security → Accessibility). The hotkeys need it.
4. Select some text and press `⌥D`.

<details>
<summary><b>First launch: "Apple could not verify…"</b></summary>

Targo is signed with its developer's own certificate, not an Apple Developer ID. If macOS blocks the first launch, click **Open Anyway** in **System Settings → Privacy & Security**, or run:

```bash
xattr -dr com.apple.quarantine /Applications/Targo.app
```

Every release uses the same certificate, so updates keep your permissions.
</details>

## Features

<table>
<tr>
  <td width="50%" align="center" valign="top">
    <img src="docs/en/services.webp" alt="The translation window unfolded: the main result, then Microsoft and DeepL below it" width="380" /><br/>
    <sub><b>Several services</b><br/>The other results unfold below the main one.</sub>
  </td>
  <td width="50%" align="center" valign="top">
    <img src="docs/en/dictionary.webp" alt="A dictionary card for ephemeral: UK and US phonetics, senses by part of speech and an example" width="380" /><br/>
    <sub><b>Dictionary</b><br/>Words and short phrases get phonetics, senses and examples.</sub>
  </td>
</tr>
</table>

- **Selection**: `⌥D` translates the selection; with nothing selected, it opens a box to type or paste into.
- **Screenshots**: `⌥S`, drag over text; it is recognised on your Mac and translated like a selection.
- **Reverse translation**: text already in your target language goes to a second language (Chinese ⇄ English by default).
- **Dictionary**: single words and short phrases get UK/US phonetics, pronunciation and examples, from Youdao or the macOS dictionary.
- **Several services**: switch or collapse each result; a failing service can fall back to the others.
- **Pinned notes**: pin a translation as a floating note that keeps all its controls.
- **PopClip**: select text and click Targo in [PopClip](https://www.popclip.app/) (see [`PopClip-plugin/`](PopClip-plugin/)).
- **Cache and updates**: repeat lookups come from a local cache; updates install from GitHub and can be turned off.

## Shortcuts

| Action | Shortcut |
|---|---|
| Translate the selection, or type to translate | `⌥D` |
| Translate a screenshot | `⌥S` |
| Close the window | `Esc` |

Change them under **Settings → Shortcuts**.

## FAQ

- **The hotkeys do nothing.** Accessibility isn't allowed, or another app has turned on Secure Keyboard Entry (a password field, 1Password autofill, Terminal's option). **Settings → Shortcuts** shows both.
- **A screenshot gives no text.** Check Screen Recording permission, then open `/tmp/jiyi-last-screenshot.png` to see what was captured. Add its language under **Settings → Advanced → Recognition Languages**.
- **Where is my data?** Cache in `~/Library/Caches/io.github.okayzk.Jiyi/`, settings in `~/Library/Preferences/io.github.okayzk.Jiyi.plist`, the AI key in the login keychain. Deleting the app leaves them; delete them by hand to remove everything.
- **Reporting a bug.** Attach `/tmp/jiyi.log`. It contains the start of translated text.

## Build from source

Requires the macOS 15 SDK or later (Xcode 26 for Liquid Glass).

```bash
git clone https://github.com/okayzk/Targo.git
cd Targo
make build && open build/Targo.app
make check
```

## License

Original work and modifications by okayzk are under the [MIT License](LICENSE). Code from [atst](https://github.com/itaober/atst) by [@itaober](https://github.com/itaober), on which Targo is built, stays under [Apache 2.0](LICENSE-APACHE); see [NOTICE](NOTICE). Updates use [Sparkle](https://sparkle-project.org) (MIT).
