# Waterfox Logo Swap

Swap the logo Waterfox shows for the **Firefox**, **Firefox Nightly** or
**Firefox Developer Edition** logo, and switch back to the original Waterfox logo
whenever you like.

Windows 10 and 11. Works with the current Waterfox release. Nothing to install.

![The About Waterfox window before and after: the Waterfox logo replaced by the Firefox logo](docs/screenshots/hero.png)

## Available logos

![The twelve logos you can choose, in three groups](docs/screenshots/all-logos.png)

- **Current:** Waterfox (original), Firefox, Firefox Nightly, Firefox Developer Edition
- **Firefox through the years:** the official Firefox logos from 2004, 2009, 2013 and 2017
- **More Firefox styles:** Minimal (white, for dark taskbars), Minimal (black, for light
  taskbars), Pixelated and Kit, the alternative icons Firefox offers in its own settings

Switch between them at any time; **Waterfox (original)** puts everything back.

---

## Quick start (one command)

Open **PowerShell** (press **Win + X**, then choose **Terminal** or **Windows PowerShell**),
paste this line and press **Enter**:

```powershell
$f="$env:TEMP\WaterfoxLogoSwap.ps1"; irm https://raw.githubusercontent.com/artmkrvshn/waterfox-logo-swap/main/WaterfoxLogoSwap.ps1 -OutFile $f; powershell -NoProfile -ExecutionPolicy Bypass -File $f
```

It downloads the script to your Temp folder and opens the menu described in step 4 below.
You can add any [command-line option](#command-line-use) to the end, for example `-Logo firefox`.

Prefer not to paste commands? Use the steps below instead.

## How to use it

1. **Download** this project: click the green **Code** button, then **Download ZIP**.
2. **Extract** the ZIP: right-click it, choose **Extract All...**.
3. **Double-click `WaterfoxLogoSwap.cmd`**.
4. Choose with the keyboard:

   ![The Waterfox Logo Swap menu: pick a logo, tick where to change it, then Apply](docs/screenshots/menu.png)

   Pick a logo, untick anything you want to keep as it is, then move down to
   **[ Apply ]** and press **Enter**. Nothing changes until you press Apply.

5. **Restart Waterfox.** Done.

**To undo everything**, run it again, select **Waterfox (original)** and press **Enter**.
Anything you untick is also set back to the original.

> **"Windows protected your PC"?** Windows shows this for files downloaded from the internet.
> Click **More info**, then **Run anyway**.

### Taskbar and Start Menu icon

The Start Menu shortcut and the icon file the taskbar uses live in protected folders,
so Windows asks for permission when shortcut icons are ticked. Click **Yes**. If you
click No, everything else still changes.

---

## What gets changed

| Where | Changed? | Needs administrator? |
|---|---|---|
| About Waterfox window (logo) | Yes | No |
| Add-ons page, Firefox View and Policies page headings | Yes | No |
| Extensions panel and other logo pictures in the browser window | Yes | No |
| New Tab / Home page logo (when Waterfox shows one) | Yes | No |
| Tab icon and address-bar icon on browser pages | Yes | No |
| Taskbar pin and Desktop shortcut icon | Yes | No |
| Taskbar button of the running Waterfox | Yes | **Yes** |
| Start Menu shortcut icon | Yes | **Yes** |
| Window icon in Alt+Tab and the title bar | No, see [Limitations](#limitations) | - |
| Private Browsing page logo | No, see [Limitations](#limitations) | - |
| "Welcome to Waterfox" upgrade dialog | No, see [Limitations](#limitations) | - |
| The Waterfox installer | No | - |

### Before and after

| | Before | After |
|---|---|---|
| Add-ons page | ![Add-ons heading with the Waterfox logo](docs/screenshots/addons-before.png) | ![Add-ons heading with the Firefox logo](docs/screenshots/addons-after.png) |
| Extensions panel | ![Extensions panel with the Waterfox logo](docs/screenshots/extensions-before.png) | ![Extensions panel with the Firefox logo](docs/screenshots/extensions-after.png) |

**Tab icon:**

![Tab bar with the Waterfox logo on the New Tab tab](docs/screenshots/tabs-before.png)
![Tab bar with the Firefox logo on the New Tab tab](docs/screenshots/tabs-after.png)

## After a Waterfox update

- **In-browser logos and shortcut icons** are kept. They live in your profile and
  shortcuts, which updates don't touch.
- **The taskbar button icon** is reset by updates. Run the tool again and allow the
  permission prompt.

Run `WaterfoxLogoSwap.cmd -Status` to see what is applied and whether an update undid anything.

## Limitations

- **Alt+Tab and the title bar:** Waterfox takes its window icon from inside `waterfox.exe`.
  Changing it would mean editing the program file, which breaks its digital signature
  and is undone by every update, so this tool does not do it.
- **Private Browsing page and the "Welcome to Waterfox" upgrade dialog:** Waterfox locks
  these screens to its own built-in images, so a profile cannot change their logo.
- **New Tab logo:** only shows if Waterfox displays a logo on your New Tab page at all.
- **Windows icon cache:** if the taskbar still shows the old icon, sign out and back in.
- **Other places Windows shows `waterfox.exe`'s built-in icon** (for example Windows
  Search results) are not changed. Changing them would require editing the program itself.

---

## Command-line use

```powershell
.\WaterfoxLogoSwap.cmd                                      # menu
.\WaterfoxLogoSwap.cmd -Logo nightly                        # everywhere (see the list below)
.\WaterfoxLogoSwap.cmd -Logo firefox -Parts browser,newtab  # only some places: browser, newtab, shortcuts
.\WaterfoxLogoSwap.cmd -Status                              # show what is applied
.\WaterfoxLogoSwap.cmd -Logo firefox -ProfilePath "C:\Users\me\AppData\Roaming\Waterfox\Profiles\abcd.default-release"
```

Logo names for `-Logo`: `waterfox`, `firefox`, `nightly`, `developer`, `retro2004`,
`retro2009`, `retro2013`, `retro2017`, `minimal-white`, `minimal-black`, `pixelated`, `kit`.

If you have several Waterfox profiles, the menu asks which one to change.

## How it works

- **In-browser logos:** adds a clearly marked block to `userChrome.css` and
  `userContent.css` in your profile's `chrome` folder and turns on
  `toolkit.legacyUserProfileCustomizations.stylesheets` through `user.js`.
  Anything you already had in those files is left alone. Undo removes only the marked block.
- **Shortcut icons:** finds every shortcut that points to your `waterfox.exe` (Start Menu,
  Desktop, taskbar pins), remembers its original icon, and points it at the new `.ico`.
- **Taskbar button:** Waterfox's own shortcuts use the icon file
  `browser\chrome\icons\default\main-window.ico`, and the taskbar button of a running
  Waterfox follows it. The tool backs that file up and replaces it. It is a plain icon
  file, not the signed `waterfox.exe`.
- **Start Menu shortcut and taskbar icon file** need administrator rights, so the tool
  asks Windows for permission and restarts itself with those rights for those steps only.
- **Logo files** are downloaded straight from Mozilla's official
  [firefox repository](https://github.com/mozilla-firefox/firefox/tree/main/browser/branding)
  at fixed commits (older commits for the 2009 and 2013 logos), and each file is checked
  against a SHA-256 hash before use. For the icon-only logos, the tool makes the browser
  images from the downloaded `.ico` on your computer.
  No logo files are included in this repository; the screenshots only show the result.
- **Backups and state** are kept in `%LOCALAPPDATA%\WaterfoxLogoSwap`.

The tool is a single PowerShell 5.1 script with no dependencies. Read it before you run
it: [`WaterfoxLogoSwap.ps1`](WaterfoxLogoSwap.ps1).

## Trademarks

Firefox, Firefox Nightly and Firefox Developer Edition logos are trademarks of the
Mozilla Foundation. Waterfox is a trademark of BrowserWorks. This project is not
affiliated with or endorsed by either. It does not distribute their logo files: it
downloads them from Mozilla's public source repository onto your own computer for
personal customization. The screenshots in `docs/screenshots` show the result of
using the tool.

## License

[MIT](LICENSE)
