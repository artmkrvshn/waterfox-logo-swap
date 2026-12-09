# Waterfox Logo Swap

Swap the logo Waterfox shows for the **Firefox**, **Firefox Nightly** or
**Firefox Developer Edition** logo, and switch back to the original Waterfox logo
whenever you like.

Windows 10 and 11. Works with the current Waterfox release. Nothing to install.

---

## How to use it

1. **Download** this project: click the green **Code** button, then **Download ZIP**.
2. **Extract** the ZIP: right-click it, choose **Extract All...**.
3. **Double-click `WaterfoxLogoSwap.cmd`**.
4. Choose with the keyboard:

   ```
     Waterfox Logo Swap  v0.2.0
     Waterfox 153.9.0   |   Current logo: Waterfox (original)

     Logo
      ( ) Waterfox (original)
    > (*) Firefox
      ( ) Firefox Nightly
      ( ) Firefox Developer Edition

     Change
      [x] Browser logos: About dialog, panels, tab and address bar icons
      [x] New Tab page logo
      [x] Taskbar, Desktop and Start Menu shortcut icons
      [x] Window icon: title bar and Alt+Tab (Windows asks for permission)

      [ Apply ]    [ Quit ]

     Up/Down: move   Enter or Space: select   Esc: quit
   ```

   Pick a logo, untick anything you want to keep as it is, then move down to
   **[ Apply ]** and press **Enter**. Nothing changes until you press Apply.

5. **Restart Waterfox.** Done.

**To undo everything**, run it again, select **Waterfox (original)** and press **Enter**.
Anything you untick is also set back to the original.

> **"Windows protected your PC"?** Windows shows this for files downloaded from the internet.
> Click **More info**, then **Run anyway**.

### Window icon (Alt+Tab, title bar) and Start Menu icon

These live in protected Windows folders, so when they are ticked Windows asks for
permission. Click **Yes**. If you click No, everything else still changes.

Close Waterfox completely and open it again afterwards. Windows only picks up the new
window icon when Waterfox starts.

---

## What gets changed

| Where | Changed? | Needs administrator? |
|---|---|---|
| About Waterfox window (logo) | Yes | No |
| Extensions panel and other logo pictures in the browser window | Yes | No |
| New Tab / Home page logo (when Waterfox shows one) | Yes | No |
| Tab icon and address-bar icon on browser pages | Yes | No |
| Taskbar pin and Desktop shortcut icon | Yes | No |
| Start Menu shortcut icon | Yes | **Yes** |
| Window icon (title bar, Alt+Tab, unpinned taskbar button) | Yes | **Yes** |
| Private Browsing page logo | No, see [Limitations](#limitations) | - |
| "Welcome to Waterfox" upgrade dialog | No, see [Limitations](#limitations) | - |
| The Waterfox installer | No | - |

## After a Waterfox update

- **In-browser logos and shortcut icons** are kept. They live in your profile and
  shortcuts, which updates don't touch.
- **The window icon** is reset by updates. Run the tool again and allow the permission prompt.

Run `WaterfoxLogoSwap.cmd -Status` to see what is applied and whether an update undid anything.

## Limitations

- **Private Browsing page and the "Welcome to Waterfox" upgrade dialog:** Waterfox locks
  these screens to its own built-in images, so a profile cannot change their logo. Changing it would mean modifying Waterfox's program
  files, which this tool deliberately does not do.
- **New Tab logo:** only shows if Waterfox displays a logo on your New Tab page at all.
- **Windows icon cache:** if the taskbar still shows the old icon, sign out and back in.
- **Other places Windows shows `waterfox.exe`'s built-in icon** (for example Windows
  Search results) are not changed. Changing them would require editing the program itself.

---

## Command-line use

```powershell
.\WaterfoxLogoSwap.cmd                                      # menu
.\WaterfoxLogoSwap.cmd -Logo nightly                        # everywhere: waterfox | firefox | nightly | developer
.\WaterfoxLogoSwap.cmd -Logo firefox -Parts browser,newtab  # only some places: browser, newtab, shortcuts, window
.\WaterfoxLogoSwap.cmd -Status                              # show what is applied
.\WaterfoxLogoSwap.cmd -Logo firefox -ProfilePath "C:\Users\me\AppData\Roaming\Waterfox\Profiles\abcd.default-release"
```

If you have several Waterfox profiles, the menu asks which one to change.

## How it works

- **In-browser logos:** adds a clearly marked block to `userChrome.css` and
  `userContent.css` in your profile's `chrome` folder and turns on
  `toolkit.legacyUserProfileCustomizations.stylesheets` through `user.js`.
  Anything you already had in those files is left alone. Undo removes only the marked block.
- **Shortcut icons:** finds every shortcut that points to your `waterfox.exe` (Start Menu,
  Desktop, taskbar pins), remembers its original icon, and points it at the new `.ico`.
- **Window icon:** replaces `browser\chrome\icons\default\main-window.ico` in the Waterfox
  folder, after backing up the original. The tool restarts itself with administrator
  rights for this step only, after asking you.
- **Logo files** are downloaded straight from Mozilla's official
  [firefox repository](https://github.com/mozilla-firefox/firefox/tree/main/browser/branding)
  at a fixed commit, and each file is checked against a SHA-256 hash before use.
  No logo files are included in this repository.
- **Backups and state** are kept in `%LOCALAPPDATA%\WaterfoxLogoSwap`.

The tool is a single PowerShell 5.1 script with no dependencies. Read it before you run
it: [`WaterfoxLogoSwap.ps1`](WaterfoxLogoSwap.ps1).

## Trademarks

Firefox, Firefox Nightly and Firefox Developer Edition logos are trademarks of the
Mozilla Foundation. Waterfox is a trademark of BrowserWorks. This project is not
affiliated with or endorsed by either. It does not distribute their logos. It
downloads them from Mozilla's public source repository onto your own computer for
personal customization.

## License

[MIT](LICENSE)
