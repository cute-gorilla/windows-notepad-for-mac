# Windows Notepad for Mac

[한국어](README.ko.md) · [Screenshot comparison](#compare-with-windows-10)

Windows Notepad for Mac is a native macOS text editor inspired by the Korean edition of Windows 10 Notepad. It supports Windows keyboard shortcuts, legacy Korean text files (CP949), and instant switching between English and Korean. Built with Swift and AppKit.

![The English View menu and a Korean note](docs/english.png)

## Build and run

Requires macOS 13 or newer on Intel or Apple Silicon. Install Xcode 16 or newer or the corresponding Command Line Tools with the macOS 15 SDK or newer. There are no external dependencies.

```sh
git clone https://github.com/cute-gorilla/windows-notepad-for-mac.git
cd windows-notepad-for-mac
make run
```

Move `outputs/WindowsNotepadForMac.app` to Applications to launch it directly. The local build uses an ad hoc signature and has not been notarized by Apple.

## Change the language and font

On first launch, the app uses Korean if it’s your preferred language and English otherwise. Choose **View → Language · 한국어** or **보기 → 언어 변경 · English** inside the document window. All open windows update immediately. The choice persists across launches. The macOS file and font panels follow the system language.

Windows Notepad for Mac looks for Malgun Gothic on this Mac, including locally installed Microsoft Office fonts. It falls back to Apple SD Gothic Neo. Fonts are not bundled. **Help → About Windows Notepad for Mac** shows the current font. Choose **Format → Font** to change it or **View → Restore Default Font** to reset it.

**View → Classic Text Rendering** samples glyphs at three times their horizontal resolution and reduces them to a neutral grayscale mask. Turn it off for standard macOS rendering. The editor uses the system renderer while composing text.

## Recover unsaved work

About one second after an edit, the app writes a local recovery copy. It also checks for a pending edit when the window loses focus. After an unexpected exit, relaunch Windows Notepad for Mac. Each draft opens in its own **(Recovered)** window with its saved insertion point, encoding and line endings. Use **Save** to choose the destination. The original file stays untouched until you explicitly save to it.

Successful saves and confirmed discards remove the corresponding draft. Cancelling Quit keeps pending drafts available. Changes after the last snapshot may be lost. Recovery copies are unencrypted JSON files in a user-only session folder under `~/Library/Application Support/WindowsNotepadForMac/Recovery/`. Other processes running as your user can read them. If recovery fails, a warning appears and unreadable drafts stay in place.

## Editing

| Action | Shortcut |
| --- | --- |
| New, Open, Save | ⌘ or Ctrl with N, O, S |
| New Window, Save As | ⌘ or Ctrl with Shift and N, S |
| Find, Replace | ⌘F or Ctrl+F, Ctrl+H |
| Find Next, Go to Line | ⌘G, Ctrl+G |
| Zoom in, out, reset | Ctrl+=, Ctrl+-, Ctrl+0 |
| Insert time and date | F5 |
| File, Edit, Format, View, Help | Option with F, E, O, V, H |

New files use UTF-8 and Windows CRLF. Click the status bar to change encoding or line endings for the next save. Supported encodings include UTF-8 with or without BOM, UTF-16 LE/BE with BOM, and CP949. Supported line endings are CRLF, LF and CR. Opening files is limited to 32 MiB. Windows Notepad for Mac asks before overwriting externally changed files or normalizing mixed line endings.

## Compare with Windows 10

[Windows 10 reference by CodeOmni](https://codeomni.tistory.com/268) · [Windows Notepad for Mac capture](docs/comparison.png)

Type **가나다** into a blank Korean window, leave zoom at 100%, and open the Format menu. Both status bars show line 1, column 4, Windows CRLF and UTF-8. The reference has a green accent bar and a highlighted menu entry. Windows Notepad for Mac uses a white title bar. The reference display scale and font configuration are unknown, so this only compares the layout and appearance. Pixel equivalence to ClearType has not been established.

![Korean interface with the Format menu open](docs/comparison.png)

## Testing

`make verify` checks the bundle, signature and CPU architectures. `make test` runs the editor, encoding, language and recovery checks. A separate test process is deliberately terminated with SIGKILL after writing two synthetic drafts inside a temporary test folder. Tests use a separate recovery directory. The screenshots appear under `work/`.

## License

The source and original icon are available under the [MIT license](LICENSE). Windows Notepad for Mac is independent of Microsoft.
