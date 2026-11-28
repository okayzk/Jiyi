<!-- Modified by Targo contributors. -->
<div align="center">
  <img src="docs/icon.png" alt="寄译" width="120" />
  <h1>寄译 Targo</h1>
  <p>macOS 菜单栏轻量翻译工具。</p>
  <p><sub>名字出自《礼记·王制》：“五方之民，言语不通……东方曰寄，南方曰象，西方曰狄鞮，北方曰译。”英文名 Targo 取自阿卡德语 <i>targumannu</i>（译员），也可读作 Target + Go。</sub></p>
  <p><a href="README.md">English</a> · 简体中文</p>
  <p>
    <a href="https://github.com/okayzk/Targo/releases/latest">下载</a> ·
    <a href="#功能">功能</a> ·
    <a href="#常见问题">常见问题</a>
  </p>
  <a href="https://github.com/okayzk/Targo/releases"><img src="https://img.shields.io/github/v/tag/okayzk/Targo?label=version&style=flat-square" alt="版本"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B-black?style=flat-square&logo=apple" alt="macOS 15+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT%20%2B%20Apache--2.0-blue.svg?style=flat-square" alt="MIT 与 Apache 2.0"></a>
  <p><sub>同一作者的另一款 App：<a href="https://github.com/okayzk/Kamira">Kamira</a>，轻量的 macOS 截图与录屏工具。寄译的截图都是 AI 使用 Kamira 自主拍摄的。</sub></p>
</div>

<p align="center">
  <img src="docs/zh-Hans/translation.webp" alt="选中文字旁的翻译窗口：英语 → 简体中文，下方折叠着另外 2 个结果" width="622" />
</p>

## 特点

1. **一个快捷键，随处可用。**选中文字按 `⌥D`，译文出现在旁边，原来的 App 不会失去焦点。
2. **不用 Key。** Google、微软、DeepL，以及 macOS 26 上的 Apple 本机翻译开箱即用，结果并排显示。
3. **想用 AI 也行。**接上任意 OpenAI 兼容接口，就有多个义项、音标和简短解释；也支持 Index-Translate 这类翻译专用模型。
4. **注重隐私。**文字只发给已开启的翻译和词典服务；截图识别和语言判断都在本机完成。不需要账号，不收集使用数据。
5. **原生、轻量。**纯 Swift 和 AppKit。macOS 26 上用液态玻璃，macOS 15 上用系统原生材质。

## 快速上手

需要 **macOS 15 或更高版本**，支持 Apple 芯片和 Intel。

1. [下载最新版本](https://github.com/okayzk/Targo/releases/latest)，打开 `Targo.dmg`，把 App 拖进「应用程序」。
2. 打开寄译，菜单栏会出现一只飞雁。
3. 按提示允许**辅助功能**（系统设置 → 隐私与安全性 → 辅助功能），快捷键需要它。
4. 选中一段文字，按 `⌥D`。

<details>
<summary><b>首次打开提示“Apple 无法验证……”</b></summary>

寄译用开发者自己的证书签名，不是 Apple Developer ID。如果 macOS 拦下了第一次打开，到**系统设置 → 隐私与安全性**点「仍要打开」，或在终端运行：

```bash
xattr -dr com.apple.quarantine /Applications/Targo.app
```

每个版本都用同一张证书签名，所以更新后权限不会丢。
</details>

## 功能

<table>
<tr>
  <td width="50%" align="center" valign="top">
    <img src="docs/zh-Hans/services.webp" alt="展开的翻译窗口：主结果下方是 Microsoft 和 DeepL 的结果" width="420" /><br/>
    <sub><b>多个服务</b><br/>其他结果在主结果下方展开。</sub>
  </td>
  <td width="50%" align="center" valign="top">
    <img src="docs/zh-Hans/dictionary.webp" alt="ephemeral 的词典卡片：英美音标、按词性分组的释义和例句" width="340" /><br/>
    <sub><b>词典</b><br/>单词和短语显示音标、释义和例句。</sub>
  </td>
</tr>
</table>

- **划词翻译**：`⌥D` 翻译选中的文字；没有选中时，弹出输入框，可以直接输入或粘贴。
- **截图翻译**：按 `⌥S` 框选文字，在本机识别后像划词一样翻译。
- **反向翻译**：原文已经是目标语言时，改译成第二目标语言（默认中英互译）。
- **词典**：单词和短语显示英美音标、发音和例句，来自有道或 macOS 词典。
- **多个服务**：每条结果都能切换服务或折叠；某个服务失败时，可以自动改用其他服务。
- **便签**：把译文固定成浮动便签，所有操作照常可用。
- **PopClip**：选中文字后在 [PopClip](https://www.popclip.app/) 里点寄译（见 [`PopClip-plugin/`](PopClip-plugin/)）。
- **缓存与更新**：重复查询直接读本地缓存；更新从 GitHub 安装，可以关闭。

## 快捷键

| 操作 | 快捷键 |
|---|---|
| 翻译选中的文字，或输入翻译 | `⌥D` |
| 截图翻译 | `⌥S` |
| 关闭窗口 | `Esc` |

可在**设置 → 快捷键**中修改。

## 常见问题

- **快捷键没反应。**没有允许辅助功能，或者别的 App 开了安全键盘输入（密码输入框、1Password 自动填充、终端的相应选项）。**设置 → 快捷键**里两者都会提示。
- **截图没识别出文字。**先检查屏幕录制权限，再打开 `/tmp/jiyi-last-screenshot.png` 看实际截到了什么。识别语言可在**设置 → 高级 → 识别语言**中添加。
- **数据存在哪里？**缓存在 `~/Library/Caches/io.github.okayzk.Jiyi/`，设置在 `~/Library/Preferences/io.github.okayzk.Jiyi.plist`，AI Key 在登录钥匙串。删除 App 不会清掉它们，需要时手动删除。
- **报告问题。**请附上 `/tmp/jiyi.log`，其中包含译文的开头部分。

## 从源码构建

需要 macOS 15 SDK 或更新版本（液态玻璃需要 Xcode 26）。

```bash
git clone https://github.com/okayzk/Targo.git
cd Targo
make build && open build/Targo.app
make check
```

## 许可

okayzk 的原创内容和修改采用 [MIT 许可](LICENSE)。寄译基于 [@itaober](https://github.com/itaober) 的 [atst](https://github.com/itaober/atst) 开发，继承自它的代码仍采用 [Apache 2.0](LICENSE-APACHE)，详见 [NOTICE](NOTICE)。更新功能使用 [Sparkle](https://sparkle-project.org)（MIT）。
