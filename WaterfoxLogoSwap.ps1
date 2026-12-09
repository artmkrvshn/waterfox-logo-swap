<#
.SYNOPSIS
    Swap the logo Waterfox shows for a Firefox-family logo, or put the original back.

.DESCRIPTION
    Changes the logo in two places:

      In the browser  - About dialog, New Tab / Home page logo, and the small logo
                        in tabs and the address bar on browser pages.
                        Done with userChrome.css / userContent.css in your Waterfox
                        profile, so it survives Waterfox updates and needs no admin rights.

      App icon        - Waterfox shortcuts (taskbar pin, Desktop, Start Menu) and the
                        icon file those shortcuts and the taskbar button use.

    Not changed: the window icon in Alt+Tab and the title bar. Waterfox takes it from
    inside waterfox.exe, and this tool does not modify Waterfox's program files.

    Logo files are downloaded from Mozilla's official source repository at a pinned
    commit and checked against SHA-256 hashes before use. Nothing is bundled.

    Every change is reversible: choose "Waterfox (original)" to undo everything.

.PARAMETER Logo
    Skip the menu and apply this logo: waterfox, firefox, nightly, developer,
    retro2004, retro2009, retro2013, retro2017, minimal-white, minimal-black,
    pixelated, kit. "waterfox" restores the original look.

.PARAMETER Parts
    With -Logo: which places to change, comma-separated. Default is all of them:
    browser, newtab, shortcuts. Places left out are set back to the original.

.PARAMETER ProfilePath
    Full path of the Waterfox profile folder to change. By default the profile
    Waterfox opens with is used.

.PARAMETER Status
    Show what is currently applied and exit.

.EXAMPLE
    .\WaterfoxLogoSwap.ps1
    Shows the menu: pick a logo with ( ), tick places to change with [x], then choose [ Apply ].

.EXAMPLE
    .\WaterfoxLogoSwap.ps1 -Logo nightly
    Applies the Firefox Nightly logo everywhere. Windows asks for permission for the Start Menu shortcut.

.EXAMPLE
    .\WaterfoxLogoSwap.ps1 -Logo firefox -Parts browser,newtab
    Changes only the in-browser logos; shortcut icons stay original.
#>
[CmdletBinding()]
param(
    [ValidateSet('waterfox', 'firefox', 'nightly', 'developer', 'retro2004', 'retro2009', 'retro2013', 'retro2017', 'minimal-white', 'minimal-black', 'pixelated', 'kit')]
    [string]$Logo,
    [string[]]$Parts,
    [string]$ProfilePath,
    [switch]$Status,
    # Internal: used when the tool restarts itself with administrator rights.
    [string]$StateDir,
    [switch]$Elevated
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

$ToolVersion   = '0.4.0'
$MozillaCommit = '79ef9b8f93e4522d4c0984b37e54ece74c0795d4'
$MozillaRaw    = "https://raw.githubusercontent.com/mozilla-firefox/firefox/$MozillaCommit/browser/branding"

$DataDir    = if ($StateDir) { $StateDir } else { Join-Path $env:LOCALAPPDATA 'WaterfoxLogoSwap' }
$StatePath  = Join-Path $DataDir 'state.json'
$AssetDir   = 'waterfox-logo-swap'   # folder created inside <profile>\chrome

# The places the tool can change, in menu order.
$PartNames = [ordered]@{
    browser   = 'Browser logos: About dialog, Add-ons page, panels, tab and address bar icons'
    newtab    = 'New Tab page logo'
    shortcuts = 'Taskbar, Desktop and Start Menu shortcut icons'
}
$BlockStart = '/* >>> waterfox-logo-swap: managed block, do not edit by hand >>> */'
$BlockEnd   = '/* <<< waterfox-logo-swap <<< */'
$PrefTag    = '// waterfox-logo-swap'
$PrefLine   = 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true); ' + $PrefTag

# Local file name -> path inside browser/branding/<folder>/ in Mozilla's repo.
$AssetMap = [ordered]@{
    'about-logo.png'            = 'content/about-logo.png'
    'about-logo@2x.png'         = 'content/about-logo@2x.png'
    'icon16.png'                = 'default16.png'
    'icon32.png'                = 'default32.png'
    'app.ico'                   = 'firefox.ico'
}

$Presets = [ordered]@{
    waterfox  = @{ Name = 'Waterfox (original)'; Group = 'current' }
    firefox   = @{
        Name   = 'Firefox'
        Group  = 'current'
        Folder = 'official'
        Hashes = @{
            'about-logo.png'            = '30a20609a2ecd370a4623c4e95467d074f467688bf6756f46bb21876bf32c5da'
            'about-logo@2x.png'         = '310bc31d4b036d47c84fc020005b08e7b1a2a5582bd9ff54781b647cc0ff3ba3'
            'icon16.png'                = '742a5ed5a88075540a018629b6c4ee7f39a6fc89f4d75c2c136e002204ac024b'
            'icon32.png'                = 'e4e889d71d93c2a171cbd92ca2fba2fca3a04ab61e6fc8a703683cf4e3d83ba1'
            'app.ico'                   = 'fc73cd8d65c449fefaa5fe5f18b4e800e3ef73e63908a375686bd2db2c0adab4'
        }
    }
    nightly   = @{
        Name   = 'Firefox Nightly'
        Group  = 'current'
        Folder = 'nightly'
        Hashes = @{
            'about-logo.png'            = '396954350c8a71f3feadf926cb5b9162b877766ec33e2ab1542b9040c6a2a3b8'
            'about-logo@2x.png'         = '5d086c08ad6279e1ecce547bd7c4d4948177fb06bca15e3c52857ad5fce5ce56'
            'icon16.png'                = '28a8bac75a9dec5069d4a3928ac4664d351d32b911a5f0e57201ba0118bef35e'
            'icon32.png'                = 'ff812f4183820bb9c1934256c52289f0fbd8922ff0eb374d029508617ccd2a9b'
            'app.ico'                   = 'fedb2dcfe10df220f0a37dab8008a1f343c75d81275279833467afcef19e9635'
        }
    }
    developer = @{
        Name   = 'Firefox Developer Edition'
        Group  = 'current'
        Folder = 'aurora'
        Hashes = @{
            'about-logo.png'            = 'a17b4afd57cda613c3ffdd3da126770193c483a4140e83a8a384e72ef1199e1a'
            'about-logo@2x.png'         = '16174fe03e2e5f4e23ccac5b44e69ebd0404dae91549237b61d40b2372d900e4'
            'icon16.png'                = '85f62d636f894d6100851b45bfe9020b8301172f5470d286e0578fc9aa5917da'
            'icon32.png'                = 'ef3675f73e639822035fa22bf7b306dcd6c4d7aa6b92267d7ca580c9cf119fc9'
            'app.ico'                   = '793e8d4cf3b3f8f411dcb7c0fb3a084defa69d22c9a359888f44ec432eab7587'
        }
    }
    # Icon-based presets: one .ico (plus, for the old logos, a 256 px PNG). The browser
    # images are made from it locally. Ico/Large are paths inside Mozilla's repository.
    retro2004 = @{
        Name = 'Firefox 2004'; Group = 'years'; Commit = $MozillaCommit
        Ico = 'browser/components/shell/icons/retro2004.ico'
        Hashes = @{ 'app.ico' = '24aba8c15b00db817b0d1cfe9183104a32bba319eade3622f7b9a4cab9bf4f0d' }
    }
    retro2009 = @{
        Name = 'Firefox 2009'; Group = 'years'; Commit = 'b0d7a6f9099f3519e05f0ca8ef0c87d4d2ae4038'
        Ico = 'browser/branding/official/firefox.ico'; Large = 'browser/branding/official/default256.png'
        Hashes = @{
            'app.ico'   = '44c59cc8f23f3f7079f761d19ff1cdb9d272d64d4d31329df35a79c264087c6d'
            'large.png' = 'b48cc993fc31b4248b45239a57ab838e09b5199ca3e235b8cd21c16abc61a7be'
        }
    }
    retro2013 = @{
        Name = 'Firefox 2013'; Group = 'years'; Commit = '6df995264e6714975a55e49d05e3364cdb548118'
        Ico = 'browser/branding/official/firefox.ico'; Large = 'browser/branding/official/default256.png'
        Hashes = @{
            'app.ico'   = '5aaf9e8916a0ac4e34cbdaa2da204417be2682933db8a22f8cbe67f26a5da0ef'
            'large.png' = '7df0d234616fd166e2051707e07843152ca451ba4a3dd59e706e0d5ca55cbb99'
        }
    }
    retro2017 = @{
        Name = 'Firefox 2017'; Group = 'years'; Commit = $MozillaCommit
        Ico = 'browser/components/shell/icons/retro2017.ico'
        Hashes = @{ 'app.ico' = '441f088f2d0f75f51be4a8b8eebe285a42556dda0e5ae1c09bfc4850fab7ed95' }
    }
    'minimal-white' = @{
        Name = 'Firefox Minimal, white'; Group = 'styles'; Commit = $MozillaCommit
        Ico = 'browser/components/shell/icons/minimal-dark.ico'
        Hashes = @{ 'app.ico' = '3c4140e240f2939045207ab4986b7afac5215c91c4c63af113b10fdc21af4e58' }
    }
    'minimal-black' = @{
        Name = 'Firefox Minimal, black'; Group = 'styles'; Commit = $MozillaCommit
        Ico = 'browser/components/shell/icons/minimal-light.ico'
        Hashes = @{ 'app.ico' = '32948da40985989aecdf44e80b1e389c8e2d45068de5e77fb4ebf8941802c48c' }
    }
    pixelated = @{
        Name = 'Firefox Pixelated'; Group = 'styles'; Commit = $MozillaCommit
        Ico = 'browser/components/shell/icons/pixelated.ico'
        Hashes = @{ 'app.ico' = '4bf65d4e73d53dbc375c58e9bb7b36410d699d0873233f89d32dcaf7ab3bce9a' }
    }
    kit = @{
        Name = 'Firefox Kit'; Group = 'styles'; Commit = $MozillaCommit
        Ico = 'browser/components/shell/icons/kit.ico'
        Hashes = @{ 'app.ico' = 'bb64b27cdafd7bceb4b282209547bf7379601b0abaae9affc8ce9a24d1c818e1' }
    }
}

# Headings shown above each group in the menu.
$GroupNames = [ordered]@{
    current = ''
    years   = 'Firefox through the years'
    styles  = 'More Firefox styles'
}

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------

function Write-Step([string]$Text) { Write-Host "  > $Text" }
function Write-Ok([string]$Text)   { Write-Host "  OK  $Text" -ForegroundColor Green }
function Write-Note([string]$Text) { Write-Host "  !   $Text" -ForegroundColor Yellow }

$Utf8NoBom = New-Object System.Text.UTF8Encoding $false

function Write-TextFile([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8NoBom)
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal $id).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-Sha256([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $stream = [System.IO.File]::OpenRead($Path)
    try { $bytes = $sha.ComputeHash($stream) } finally { $stream.Dispose(); $sha.Dispose() }
    return ([System.BitConverter]::ToString($bytes) -replace '-', '').ToLowerInvariant()
}

# ---------------------------------------------------------------------------
# Finding Waterfox and its profiles
# ---------------------------------------------------------------------------

function Read-Ini([string]$Path) {
    $ini = [ordered]@{}
    $section = $null
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        $t = $line.Trim()
        if ($t -match '^\[(.+)\]$') { $section = $Matches[1]; $ini[$section] = @{}; continue }
        if ($section -and $t -match '^([^=;#]+)=(.*)$') { $ini[$section][$Matches[1].Trim()] = $Matches[2].Trim() }
    }
    return $ini
}

function Get-WaterfoxInstall {
    $candidates = @()
    foreach ($root in 'HKLM:', 'HKCU:') {
        $key = "$root\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\waterfox.exe"
        $item = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
        if ($item -and $item.'(default)') { $candidates += $item.'(default)'.Trim('"') }
    }
    $candidates += (Join-Path $env:ProgramFiles 'Waterfox\waterfox.exe')
    $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\Waterfox\waterfox.exe')

    foreach ($exe in $candidates) {
        if (Test-Path -LiteralPath $exe -PathType Leaf) {
            $dir = Split-Path -Parent $exe
            $version = 'unknown'
            $appIni = Join-Path $dir 'application.ini'
            if (Test-Path -LiteralPath $appIni) {
                $ini = Read-Ini $appIni
                if ($ini.Contains('App') -and $ini['App'].ContainsKey('Version')) { $version = $ini['App']['Version'] }
            }
            return [pscustomobject]@{
                Exe        = (Resolve-Path -LiteralPath $exe).Path
                Dir        = $dir
                Version    = $version
                WindowIcon = Join-Path $dir 'browser\chrome\icons\default\main-window.ico'
            }
        }
    }
    return $null
}

function Get-WaterfoxProfiles {
    $root = Join-Path $env:APPDATA 'Waterfox'
    $iniPath = Join-Path $root 'profiles.ini'
    if (-not (Test-Path -LiteralPath $iniPath)) { return @() }
    $ini = Read-Ini $iniPath

    $installDefaults = @()
    foreach ($name in $ini.Keys) {
        if ($name -like 'Install*' -and $ini[$name].ContainsKey('Default')) {
            $installDefaults += (Join-Path $root ($ini[$name]['Default'] -replace '/', '\'))
        }
    }

    $profiles = @()
    foreach ($name in $ini.Keys) {
        if ($name -notmatch '^Profile\d+$' -or -not $ini[$name].ContainsKey('Path')) { continue }
        $s = $ini[$name]
        $p = $s['Path'] -replace '/', '\'
        if ($s['IsRelative'] -eq '1') { $p = Join-Path $root $p }
        if (-not (Test-Path -LiteralPath $p -PathType Container)) { continue }
        $profiles += [pscustomobject]@{
            Name      = $s['Name']
            Path      = (Resolve-Path -LiteralPath $p).Path
            InUse     = ($installDefaults -contains $p)
            IsDefault = ($s['Default'] -eq '1')
        }
    }
    # Profile Waterfox actually opens with first, then the legacy default.
    return @($profiles | Sort-Object @{ Expression = { -not $_.InUse } }, @{ Expression = { -not $_.IsDefault } })
}

function Select-WaterfoxProfile([bool]$Interactive) {
    if ($ProfilePath) {
        if (-not (Test-Path -LiteralPath $ProfilePath -PathType Container)) { throw "Profile folder not found: $ProfilePath" }
        return (Resolve-Path -LiteralPath $ProfilePath).Path
    }
    $profiles = Get-WaterfoxProfiles
    if ($profiles.Count -eq 0) { throw 'No Waterfox profile found. Start Waterfox once, close it, then run this again.' }
    if ($profiles.Count -eq 1 -or -not $Interactive) { return $profiles[0].Path }

    Write-Host ''
    Write-Host 'Which Waterfox profile should get the new logo?'
    for ($i = 0; $i -lt $profiles.Count; $i++) {
        $tag = ''
        if ($profiles[$i].InUse) { $tag = '  (the one Waterfox opens)' }
        Write-Host ("  {0}) {1}{2}" -f ($i + 1), $profiles[$i].Name, $tag)
    }
    while ($true) {
        $answer = Read-Host "Choose 1-$($profiles.Count) [Enter = 1]"
        if ([string]::IsNullOrWhiteSpace($answer)) { return $profiles[0].Path }
        $n = 0
        if ([int]::TryParse($answer, [ref]$n) -and $n -ge 1 -and $n -le $profiles.Count) { return $profiles[$n - 1].Path }
        Write-Note 'Please type one of the numbers shown.'
    }
}

# ---------------------------------------------------------------------------
# State (what we changed, so it can be undone)
# ---------------------------------------------------------------------------

function Get-State {
    $state = @{ logo = 'waterfox'; profiles = @(); shortcuts = @(); windowIconBackup = $null; appliedIconHash = $null; waterfoxVersion = $null }
    if (Test-Path -LiteralPath $StatePath) {
        $saved = Get-Content -LiteralPath $StatePath -Raw | ConvertFrom-Json
        foreach ($p in $saved.PSObject.Properties) { $state[$p.Name] = $p.Value }
        $state.profiles  = @($state.profiles)
        $state.shortcuts = @($state.shortcuts | ForEach-Object { @{ path = $_.path; originalIcon = $_.originalIcon } })
    }
    return $state
}

function Save-State($State) {
    New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
    $State.toolVersion = $ToolVersion
    $State.updatedAt = (Get-Date).ToString('s')
    Write-TextFile $StatePath ($State | ConvertTo-Json -Depth 5)
}

# ---------------------------------------------------------------------------
# Downloading logo files
# ---------------------------------------------------------------------------

# Download a file unless a copy with the expected SHA-256 is already cached.
function Get-VerifiedFile([string]$Url, [string]$Dest, [string]$Expected) {
    if ((Test-Path -LiteralPath $Dest) -and (Get-Sha256 $Dest) -eq $Expected) { return }
    $tmp = "$Dest.download"
    try {
        Invoke-WebRequest -Uri $Url -OutFile $tmp -UseBasicParsing
    } catch {
        throw "Could not download $(Split-Path -Leaf $Url) from Mozilla ($Url). Check your internet connection and try again."
    }
    if ((Get-Sha256 $tmp) -ne $Expected) {
        Remove-Item -LiteralPath $tmp -Force
        throw "Downloaded file $(Split-Path -Leaf $Url) does not match its expected checksum. Nothing was changed."
    }
    Move-Item -LiteralPath $tmp -Destination $Dest -Force
}

# Copy the 256 px PNG image stored inside an .ico file out to its own file.
function Export-IcoPng([string]$IcoPath, [string]$Dest) {
    $d = [System.IO.File]::ReadAllBytes($IcoPath)
    $count = [BitConverter]::ToUInt16($d, 4)
    for ($i = 0; $i -lt $count; $i++) {
        $entry = 6 + 16 * $i
        $size = [BitConverter]::ToUInt32($d, $entry + 8)
        $offset = [BitConverter]::ToUInt32($d, $entry + 12)
        if ($d[$entry] -eq 0 -and $d[$offset] -eq 0x89 -and $d[$offset + 1] -eq 0x50) {
            $png = New-Object byte[] $size
            [Array]::Copy($d, $offset, $png, 0, $size)
            [System.IO.File]::WriteAllBytes($Dest, $png)
            return
        }
    }
    throw "No 256 px image found in $IcoPath."
}

# Save one size from an .ico file as a PNG (used for the 16 and 32 px browser icons).
function Export-IcoSize([string]$IcoPath, [int]$Size, [string]$Dest) {
    Add-Type -AssemblyName System.Drawing
    $icon = New-Object System.Drawing.Icon $IcoPath, $Size, $Size
    $bmp = $icon.ToBitmap()
    try { $bmp.Save($Dest, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $bmp.Dispose(); $icon.Dispose() }
}

function Get-PresetFiles([string]$Key) {
    $preset = $Presets[$Key]
    $cache = Join-Path $DataDir "cache\$Key"
    New-Item -ItemType Directory -Force -Path $cache | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $files = @{}
    if ($preset.ContainsKey('Ico')) {
        # Icon-based preset: verify the downloads, then make the browser images from them.
        $raw = "https://raw.githubusercontent.com/mozilla-firefox/firefox/$($preset.Commit)"
        $ico = Join-Path $cache 'app.ico'
        Get-VerifiedFile "$raw/$($preset.Ico)" $ico $preset.Hashes['app.ico']
        $large = Join-Path $cache 'large.png'
        if ($preset.ContainsKey('Large')) { Get-VerifiedFile "$raw/$($preset.Large)" $large $preset.Hashes['large.png'] }
        else { Export-IcoPng $ico $large }
        foreach ($name in 'about-logo.png', 'about-logo@2x.png') {
            Copy-Item -LiteralPath $large -Destination (Join-Path $cache $name) -Force
        }
        Export-IcoSize $ico 16 (Join-Path $cache 'icon16.png')
        Export-IcoSize $ico 32 (Join-Path $cache 'icon32.png')
        foreach ($name in $AssetMap.Keys) { $files[$name] = Join-Path $cache $name }
        return $files
    }

    foreach ($name in $AssetMap.Keys) {
        $dest = Join-Path $cache $name
        Get-VerifiedFile "$MozillaRaw/$($preset.Folder)/$($AssetMap[$name])" $dest $preset.Hashes[$name]
        $files[$name] = $dest
    }
    return $files
}

# ---------------------------------------------------------------------------
# In-browser logos (profile CSS)
# ---------------------------------------------------------------------------

# Rules are limited to the main window and the About dialog on purpose: some other
# Waterfox screens (welcome/upgrade dialogs) only allow built-in images, and a
# replaced logo there would show up blank instead of falling back to the original.
function Get-UserChromeCss {
    $a = "$AssetDir/about-logo@2x.png"
    $i16 = "$AssetDir/icon16.png"
    $i32 = "$AssetDir/icon32.png"
    return @"
@-moz-document url("chrome://browser/content/browser.xhtml"), url("chrome://browser/content/aboutDialog.xhtml") {
  /* Any picture of the Waterfox logo: About dialog, Extensions panel, and similar */
  *|img[src^="chrome://branding/content/about-logo"],
  #aboutLogo {
    content: url("$a") !important;
  }
  #fxms-bmb-button {
    list-style-image: url("$a") !important;
  }
  /* Small logo icons: tabs, menus, panels */
  *|img[src^="chrome://branding/content/icon"] {
    content: url("$i32") !important;
  }
  /* Small logo in the address bar on browser pages such as New Tab */
  #identity-box[pageproxystate="valid"].chromeUI #identity-icon {
    list-style-image: url("$i16") !important;
  }
  @media (min-resolution: 1.1dppx) {
    #identity-box[pageproxystate="valid"].chromeUI #identity-icon {
      list-style-image: url("$i32") !important;
    }
  }
}
"@
}

# Pages like New Tab run in a sandboxed content process, so their images are
# embedded as data: URIs instead of being loaded from the profile folder.
function Get-DataUri([string]$Path) {
    return 'data:image/png;base64,' + [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($Path))
}

# Each browser page only accepts images from certain sources (its Content-Security-Policy),
# so every rule below uses a source that page allows. Pages that allow neither data:
# nor file: images (Private Browsing, the welcome dialog) are left alone on purpose.
function Get-UserContentCss($Files, [string[]]$Parts) {
    $logo1 = Get-DataUri $Files['about-logo.png']
    $logo2 = Get-DataUri $Files['about-logo@2x.png']
    $css = ''
    if ($Parts -contains 'newtab') {
        $css += @"
/* New Tab and Home page */
@-moz-document url("about:home"), url("about:newtab") {
  .logo-and-wordmark .logo {
    background-image: image-set(url("$logo1"), url("$logo2") 2x) !important;
  }
}

"@
    }
    if ($Parts -contains 'browser') {
        $css += @"
/* Heading logo on Add-ons (allows file: images, not data:) */
@-moz-document url-prefix("about:addons") {
  .page-nav-heading-wrapper > .logo {
    background-image: url("$AssetDir/about-logo@2x.png") !important;
  }
}
/* Heading logo on Firefox View and Policies */
@-moz-document url-prefix("about:firefoxview"), url-prefix("about:policies") {
  .page-nav-heading-wrapper > .logo {
    background-image: url("$logo2") !important;
  }
}

"@
    }
    return $css
}

# Replace (or remove, when $Css is $null) our marked block in a CSS file,
# leaving everything else in the file untouched.
function Set-ManagedBlock([string]$Path, [string]$Css) {
    $text = ''
    if (Test-Path -LiteralPath $Path) { $text = [System.IO.File]::ReadAllText($Path) }
    $pattern = '(\r?\n)?' + [regex]::Escape($BlockStart) + '.*?' + [regex]::Escape($BlockEnd) + '(\r?\n)?'
    $text = [regex]::Replace($text, $pattern, "`r`n", 'Singleline').TrimEnd()
    if ($Css) {
        $block = "$BlockStart`r`n$($Css.Trim())`r`n$BlockEnd`r`n"
        if ($text) { $text = "$text`r`n`r`n$block" } else { $text = $block }
    }
    if ([string]::IsNullOrWhiteSpace($text)) {
        if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    } else {
        Write-TextFile $Path ($text.TrimEnd() + "`r`n")
    }
}

function Set-StylesheetPref([string]$ProfileDir, [bool]$Enable) {
    $userJs = Join-Path $ProfileDir 'user.js'
    $lines = @()
    if (Test-Path -LiteralPath $userJs) {
        $lines = @([System.IO.File]::ReadAllLines($userJs) | Where-Object { -not $_.TrimEnd().EndsWith($PrefTag) })
    }
    if ($Enable) { $lines += $PrefLine }
    if (@($lines | Where-Object { $_.Trim() }).Count -eq 0) {
        if (Test-Path -LiteralPath $userJs) { Remove-Item -LiteralPath $userJs -Force }
    } else {
        Write-TextFile $userJs (($lines -join "`r`n") + "`r`n")
    }
}

function Install-ProfileLogo([string]$ProfileDir, $Files, [string[]]$Parts) {
    $chrome = Join-Path $ProfileDir 'chrome'
    $assets = Join-Path $chrome $AssetDir
    $wantBrowser = $Parts -contains 'browser'
    $wantNewTab  = $Parts -contains 'newtab'
    if ($wantBrowser -or $wantNewTab) { New-Item -ItemType Directory -Force -Path $chrome | Out-Null }

    if ($wantBrowser) {
        New-Item -ItemType Directory -Force -Path $assets | Out-Null
        foreach ($name in $Files.Keys) {
            if ($name -like '*.png') { Copy-Item -LiteralPath $Files[$name] -Destination (Join-Path $assets $name) -Force }
        }
        Set-ManagedBlock (Join-Path $chrome 'userChrome.css') (Get-UserChromeCss)
    } else {
        Set-ManagedBlock (Join-Path $chrome 'userChrome.css') $null
        if (Test-Path -LiteralPath $assets) { Remove-Item -LiteralPath $assets -Recurse -Force }
    }

    if ($wantBrowser -or $wantNewTab) {
        Set-ManagedBlock (Join-Path $chrome 'userContent.css') (Get-UserContentCss $Files $Parts)
    } else {
        Set-ManagedBlock (Join-Path $chrome 'userContent.css') $null
    }

    if ((Test-Path -LiteralPath $chrome) -and -not (Get-ChildItem -LiteralPath $chrome -Force)) { Remove-Item -LiteralPath $chrome -Force }
    # When turning off, the pref stays at its current value in prefs.js on purpose:
    # other userChrome.css tweaks the user has may rely on it.
    Set-StylesheetPref $ProfileDir ($wantBrowser -or $wantNewTab)
}

function Uninstall-ProfileLogo([string]$ProfileDir) {
    if (Test-Path -LiteralPath $ProfileDir) { Install-ProfileLogo $ProfileDir @{} @() }
}

# ---------------------------------------------------------------------------
# App icon (shortcuts)
# ---------------------------------------------------------------------------

function Find-WaterfoxShortcuts([string]$Exe) {
    $roots = @(
        [Environment]::GetFolderPath('StartMenu'),
        [Environment]::GetFolderPath('CommonStartMenu'),
        [Environment]::GetFolderPath('Desktop'),
        [Environment]::GetFolderPath('CommonDesktopDirectory'),
        (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique

    $shell = New-Object -ComObject WScript.Shell
    $found = @()
    foreach ($root in $roots) {
        foreach ($lnk in Get-ChildItem -LiteralPath $root -Filter '*.lnk' -Recurse -File -Force -ErrorAction SilentlyContinue) {
            try { $target = $shell.CreateShortcut($lnk.FullName).TargetPath } catch { continue }
            if ($target -and [string]::Equals($target, $Exe, [StringComparison]::OrdinalIgnoreCase)) { $found += $lnk.FullName }
        }
    }
    return $found
}

function Set-ShortcutIcon([string]$Path, [string]$IconLocation) {
    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut($Path)
    $lnk.IconLocation = $IconLocation
    $lnk.Save()
}

# Copy the logo's .ico to a stable place. A different file name per logo stops
# Windows from showing a stale cached icon.
function Get-AppIcon([string]$Key, $Files) {
    $iconDir = Join-Path $DataDir 'icons'
    New-Item -ItemType Directory -Force -Path $iconDir | Out-Null
    $ico = Join-Path $iconDir "$Key.ico"
    Copy-Item -LiteralPath $Files['app.ico'] -Destination $ico -Force
    return $ico
}

# Each Install/Restore function returns how many items still need administrator rights.

function Install-ShortcutIcons($Install, [string]$Ico, $State) {
    $needsAdmin = 0
    foreach ($path in Find-WaterfoxShortcuts $Install.Exe) {
        $entry = $State.shortcuts | Where-Object { $_.path -eq $path } | Select-Object -First 1
        $original = if ($entry) { $entry.originalIcon } else { (New-Object -ComObject WScript.Shell).CreateShortcut($path).IconLocation }
        try {
            Set-ShortcutIcon $path "$Ico,0"
            if (-not $entry) { $State.shortcuts += @{ path = $path; originalIcon = $original } }
            Write-Ok "Shortcut icon: $path"
        } catch {
            $needsAdmin++
        }
    }
    return $needsAdmin
}

function Restore-ShortcutIcons($State) {
    $needsAdmin = 0
    $remaining = @()
    foreach ($entry in $State.shortcuts) {
        if (-not (Test-Path -LiteralPath $entry.path)) { continue }
        try {
            Set-ShortcutIcon $entry.path $entry.originalIcon
            Write-Ok "Shortcut icon restored: $($entry.path)"
        } catch {
            $needsAdmin++
            $remaining += $entry
        }
    }
    $State.shortcuts = $remaining
    return $needsAdmin
}

# Waterfox's own shortcuts point at browser\chrome\icons\default\main-window.ico, and the
# taskbar button of a running Waterfox follows that file. (The Alt+Tab / title bar icon
# does not: Waterfox takes that from inside waterfox.exe.) Swapping this plain .ico file
# needs administrator rights and is undone by Waterfox updates.
function Install-TaskbarIcon($Install, [string]$Ico, $State, [bool]$IsAdmin) {
    if (-not (Test-Path -LiteralPath $Install.WindowIcon)) { return 0 }
    if ((Get-Sha256 $Install.WindowIcon) -eq (Get-Sha256 $Ico)) { return 0 }
    if (-not $IsAdmin) { return 1 }
    $backup = Join-Path $DataDir 'backup\main-window.ico'
    # Keep the first backup: it is the original Waterfox icon.
    if (-not (Test-Path -LiteralPath $backup)) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $backup) | Out-Null
        Copy-Item -LiteralPath $Install.WindowIcon -Destination $backup -Force
    }
    Copy-Item -LiteralPath $Ico -Destination $Install.WindowIcon -Force
    $State.windowIconBackup = $backup
    $State.appliedIconHash = Get-Sha256 $Ico
    Write-Ok 'Taskbar icon file (main-window.ico) in the Waterfox folder'
    return 0
}

function Restore-TaskbarIcon($Install, $State, [bool]$IsAdmin) {
    if (-not $State.windowIconBackup) { return 0 }
    if (-not $IsAdmin) { return 1 }
    if (Test-Path -LiteralPath $State.windowIconBackup) {
        Copy-Item -LiteralPath $State.windowIconBackup -Destination $Install.WindowIcon -Force
        Remove-Item -LiteralPath $State.windowIconBackup -Force
    }
    $State.windowIconBackup = $null
    $State.appliedIconHash = $null
    Write-Ok 'Original taskbar icon file (main-window.ico) put back'
    return 0
}

function Update-IconCache {
    $ie4uinit = Join-Path $env:SystemRoot 'System32\ie4uinit.exe'
    if (Test-Path -LiteralPath $ie4uinit) {
        try { Start-Process -FilePath $ie4uinit -ArgumentList '-show' -WindowStyle Hidden -Wait } catch { }
    }
}

# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

# Make Waterfox match the selection: the chosen logo in the ticked places, and the
# original Waterfox look everywhere else. Logo "waterfox" restores everything.
function Invoke-Apply([string]$Key, [string[]]$Parts, [bool]$Interactive) {
    $ProfileDir = $null
    $Parts = @($Parts | Where-Object { $_ })
    if ($Key -eq 'waterfox') { $Parts = @() }
    if ($Parts.Count -eq 0) { $Key = 'waterfox' }
    $install = Get-WaterfoxInstall
    if (-not $install) { throw 'Waterfox was not found on this computer.' }
    $isAdmin = Test-IsAdmin
    $state = Get-State
    $needsAdmin = 0

    Write-Host ''
    if ($Key -eq 'waterfox') { Write-Host 'Restoring the original Waterfox logo...' }
    else { Write-Host "Applying the $($Presets[$Key].Name) logo..." }

    $files = $null
    $ico = $null
    if ($Key -ne 'waterfox') {
        $ProfileDir = Select-WaterfoxProfile $Interactive
        Write-Step 'Downloading logo files from Mozilla and checking them'
        $files = Get-PresetFiles $Key
        $ico = Get-AppIcon $Key $files
    }

    # In-browser logos: only the chosen profile keeps them.
    foreach ($p in @($state.profiles)) {
        if ($p -and $p -ne $ProfileDir) { Uninstall-ProfileLogo $p }
    }
    $state.profiles = @()
    if ($ProfileDir) {
        Install-ProfileLogo $ProfileDir $files $Parts
        if (($Parts -contains 'browser') -or ($Parts -contains 'newtab')) { $state.profiles = @($ProfileDir) }
        if ($Parts -contains 'browser') { Write-Ok 'Browser logos: About dialog, Add-ons page, panels, tab and address bar icons' }
        if ($Parts -contains 'newtab')  { Write-Ok 'New Tab page logo' }
    }

    # Shortcuts
    if ($Parts -contains 'shortcuts') { $needsAdmin += Install-ShortcutIcons $install $ico $state }
    else { $needsAdmin += Restore-ShortcutIcons $state }

    if ($Parts -contains 'shortcuts') { $needsAdmin += Install-TaskbarIcon $install $ico $state $isAdmin }
    else { $needsAdmin += Restore-TaskbarIcon $install $state $isAdmin }

    $state.logo = $Key
    $state.parts = @($Parts)
    $state.waterfoxVersion = $install.Version
    Save-State $state
    Update-IconCache
    if ($Elevated) { return }

    $adminFailed = $false
    if ($needsAdmin -gt 0 -and -not $isAdmin) {
        Write-Step 'Windows will now ask for permission to change the Start Menu shortcut and taskbar icon.'
        if (Invoke-ElevatedApply $Key $Parts $ProfileDir) {
            Write-Ok 'Start Menu shortcut and taskbar icon done'
        } else {
            $adminFailed = $true
            Write-Note 'Permission was not given, so the Start Menu shortcut and taskbar icon were not changed.'
        }
    }

    Write-Host ''
    Write-Host 'Done. Close Waterfox completely and open it again to see the change.' -ForegroundColor Green
    if ($adminFailed) { Write-Note 'Run this tool again and click Yes on the permission prompt to include it.' }
    Write-Host 'If the taskbar icon has not changed, sign out and back in (Windows caches icons).'
}

# Re-run this script with administrator rights for the parts that need them.
# State folder and profile are passed explicitly so an elevated run under a
# different administrator account still updates this user's files.
function Invoke-ElevatedApply([string]$Key, [string[]]$Parts, [string]$ProfileDir) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"",
                 '-Logo', $Key, '-StateDir', "`"$DataDir`"", '-Elevated')
    if ($Parts.Count -gt 0) { $argList += @('-Parts', ($Parts -join ',')) }
    if ($ProfileDir) { $argList += @('-ProfilePath', "`"$ProfileDir`"") }
    try {
        $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs -WindowStyle Hidden -Wait -PassThru
    } catch {
        return $false   # user clicked "No" on the permission prompt
    }
    return ($p.ExitCode -eq 0)
}

function Show-Status {
    $install = Get-WaterfoxInstall
    $state = Get-State
    Write-Host ''
    if ($install) { Write-Host "Waterfox:      $($install.Version) at $($install.Dir)" } else { Write-Host 'Waterfox:      not found' }
    Write-Host "Current logo:  $($Presets[$state.logo].Name)"
    if ($state.logo -ne 'waterfox') {
        foreach ($k in $PartNames.Keys) {
            $mark = if (@($state.parts) -contains $k) { '[x]' } else { '[ ]' }
            Write-Host "  $mark $($PartNames[$k])"
        }
        if ($state.windowIconBackup -and $install -and (Test-Path -LiteralPath $install.WindowIcon) -and
            (Get-Sha256 $install.WindowIcon) -ne $state.appliedIconHash) {
            Write-Note 'The taskbar icon was reset, probably by a Waterfox update. Run this tool again to reapply.'
        }
        if ($install -and $state.waterfoxVersion -and $state.waterfoxVersion -ne $install.Version) {
            Write-Note "Waterfox was updated since the logo was applied ($($state.waterfoxVersion) -> $($install.Version)). Run the tool again if anything looks off."
        }
    }
}

# ---------------------------------------------------------------------------
# Menu
# ---------------------------------------------------------------------------

function Test-KeyboardMenu {
    try { return (-not [Console]::IsInputRedirected) -and ($Host.Name -eq 'ConsoleHost') } catch { return $false }
}

# Separate function so tests can feed key presses.
function Read-MenuKey { return [Console]::ReadKey($true).Key }

function Write-MenuRow([string]$Text, [bool]$Focused, [bool]$Dimmed) {
    if ($Focused) { Write-Host (' > ' + $Text + ' ') -ForegroundColor Black -BackgroundColor Cyan }
    elseif ($Dimmed) { Write-Host ('   ' + $Text) -ForegroundColor DarkGray }
    else { Write-Host ('   ' + $Text) }
}

# One screen: pick a logo with ( ) and tick the places to change with [x].
# Returns @{ Logo = ...; Parts = @(...) }, or $null when the user quits.
function Show-Menu {
    $install = Get-WaterfoxInstall
    if (-not $install) { throw 'Waterfox was not found on this computer.' }
    $state = Get-State

    $logoKeys = @($Presets.Keys)
    $partKeys = @($PartNames.Keys)
    $logo = if ($state.logo -ne 'waterfox') { $state.logo } else { 'firefox' }
    $checked = @{}
    foreach ($k in $partKeys) {
        $checked[$k] = if ($state.logo -ne 'waterfox' -and $state.Contains('parts')) { @($state.parts) -contains $k } else { $true }
    }

    if (-not (Test-KeyboardMenu)) { return (Show-SimpleMenu $install $state $logoKeys $partKeys) }

    $rows = @($logoKeys | ForEach-Object { @{ Type = 'logo'; Key = $_ } }) +
            @($partKeys | ForEach-Object { @{ Type = 'part'; Key = $_ } }) +
            @(@{ Type = 'button'; Key = 'apply' }, @{ Type = 'button'; Key = 'quit' })
    $cursor = [array]::IndexOf($logoKeys, $logo)
    $message = ''
    $oldCursor = $true
    try { $oldCursor = [Console]::CursorVisible; [Console]::CursorVisible = $false } catch { }
    try {
        while ($true) {
            Clear-Host
            Write-Host ''
            Write-Host "  Waterfox Logo Swap  v$ToolVersion" -ForegroundColor Cyan
            Write-Host "  Waterfox $($install.Version)   |   Current logo: $($Presets[$state.logo].Name)" -ForegroundColor DarkGray
            Write-Host ''
            Write-Host '  Logo' -ForegroundColor Yellow
            for ($i = 0; $i -lt $rows.Count; $i++) {
                $row = $rows[$i]
                if ($row.Type -eq 'part' -and $row.Key -eq $partKeys[0]) {
                    Write-Host ''
                    if ($logo -eq 'waterfox') { Write-Host '  Change  (the original logo comes back everywhere)' -ForegroundColor Yellow }
                    else { Write-Host '  Change' -ForegroundColor Yellow }
                }
                if ($row.Type -eq 'logo') {
                    # Group heading when a new group starts (kept to one line so the
                    # whole menu fits a standard 30-line console window).
                    $group = $Presets[$row.Key].Group
                    if ($i -gt 0 -and $Presets[$rows[$i - 1].Key].Group -ne $group -and $GroupNames[$group]) {
                        Write-Host "    $($GroupNames[$group])" -ForegroundColor DarkYellow
                    }
                    $mark = if ($row.Key -eq $logo) { '(*)' } else { '( )' }
                    Write-MenuRow "$mark $($Presets[$row.Key].Name)" ($i -eq $cursor) $false
                } elseif ($row.Type -eq 'part') {
                    $mark = if ($checked[$row.Key]) { '[x]' } else { '[ ]' }
                    Write-MenuRow "$mark $($PartNames[$row.Key])" ($i -eq $cursor) ($logo -eq 'waterfox')
                }
            }
            # Buttons share one line.
            Write-Host ''
            Write-Host '   ' -NoNewline
            foreach ($b in @(@{ Key = 'apply'; Label = '[ Apply ]' }, @{ Key = 'quit'; Label = '[ Quit ]' })) {
                $focused = ($rows[$cursor].Type -eq 'button' -and $rows[$cursor].Key -eq $b.Key)
                if ($focused) { Write-Host (' ' + $b.Label + ' ') -NoNewline -ForegroundColor Black -BackgroundColor Cyan }
                elseif ($b.Key -eq 'apply') { Write-Host (' ' + $b.Label + ' ') -NoNewline -ForegroundColor Green }
                else { Write-Host (' ' + $b.Label + ' ') -NoNewline }
                Write-Host '   ' -NoNewline
            }
            Write-Host ''
            Write-Host ''
            Write-Host '  Up/Down: move   Enter or Space: select   Esc: quit' -ForegroundColor DarkGray
            if ($message) { Write-Host ''; Write-Host "  $message" -ForegroundColor Yellow; $message = '' }

            switch (Read-MenuKey) {
                'UpArrow'    { $cursor = ($cursor - 1 + $rows.Count) % $rows.Count }
                'LeftArrow'  { $cursor = ($cursor - 1 + $rows.Count) % $rows.Count }
                'DownArrow'  { $cursor = ($cursor + 1) % $rows.Count }
                'RightArrow' { $cursor = ($cursor + 1) % $rows.Count }
                'Tab'        { $cursor = [array]::IndexOf(@($rows | ForEach-Object { $_.Key }), 'apply') }
                { $_ -eq 'Enter' -or $_ -eq 'Spacebar' } {
                    $row = $rows[$cursor]
                    if ($row.Type -eq 'logo') {
                        $logo = $row.Key
                    } elseif ($row.Type -eq 'part') {
                        if ($logo -eq 'waterfox') { $message = 'Pick a logo other than "Waterfox (original)" to choose places.' }
                        else { $checked[$row.Key] = -not $checked[$row.Key] }
                    } elseif ($row.Key -eq 'quit') {
                        Clear-Host; return $null
                    } else {
                        $parts = @($partKeys | Where-Object { $checked[$_] })
                        if ($logo -eq 'waterfox') { $parts = @() }
                        if ($logo -ne 'waterfox' -and $parts.Count -eq 0) {
                            $message = 'Tick at least one place to change, or pick "Waterfox (original)".'
                        } else {
                            Clear-Host
                            return @{ Logo = $logo; Parts = $parts }
                        }
                    }
                }
                'Escape' { Clear-Host; return $null }
            }
        }
    } finally {
        try { [Console]::CursorVisible = $oldCursor } catch { }
    }
}

# Fallback for consoles that cannot read single key presses.
function Show-SimpleMenu($Install, $State, $LogoKeys, $PartKeys) {
    Write-Host ''
    Write-Host "Waterfox Logo Swap v$ToolVersion - Waterfox $($Install.Version), current logo: $($Presets[$State.logo].Name)"
    Write-Host 'Logo:'
    for ($i = 0; $i -lt $LogoKeys.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $Presets[$LogoKeys[$i]].Name) }
    $answer = (Read-Host "Choose 1-$($LogoKeys.Count), or Q to quit").Trim()
    $n = 0
    if (-not ([int]::TryParse($answer, [ref]$n) -and $n -ge 1 -and $n -le $LogoKeys.Count)) { return $null }
    $logo = $LogoKeys[$n - 1]
    if ($logo -eq 'waterfox') { return @{ Logo = $logo; Parts = @() } }
    Write-Host 'Change:'
    for ($i = 0; $i -lt $PartKeys.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $PartNames[$PartKeys[$i]]) }
    $answer = (Read-Host 'Numbers to change, e.g. 1,2,3 [Enter = all]').Trim()
    if (-not $answer) { return @{ Logo = $logo; Parts = $PartKeys } }
    $parts = @($answer -split '[,\s]+' | ForEach-Object {
        $j = 0
        if ([int]::TryParse($_, [ref]$j) -and $j -ge 1 -and $j -le $PartKeys.Count) { $PartKeys[$j - 1] }
    } | Select-Object -Unique)
    if ($parts.Count -eq 0) { return $null }
    return @{ Logo = $logo; Parts = $parts }
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

# Allow ". .\WaterfoxLogoSwap.ps1" to load the functions without running anything (used for testing).
if ($MyInvocation.InvocationName -eq '.') { return }

try {
    if ($Status) {
        Show-Status
    } elseif ($Logo) {
        $selected = @($Parts | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ })
        if ($selected.Count -eq 0) { $selected = @($PartNames.Keys) }
        $bad = @($selected | Where-Object { -not $PartNames.Contains($_) })
        if ($bad.Count -gt 0) { throw "Unknown part(s): $($bad -join ', '). Use: $(@($PartNames.Keys) -join ', ')." }
        Invoke-Apply $Logo $selected $false
    } else {
        $choice = Show-Menu
        if ($choice) { Invoke-Apply $choice.Logo $choice.Parts $true }
    }
    $exitCode = 0
} catch {
    Write-Host ''
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
}
if (-not $Logo -and -not $Status) { Write-Host ''; Read-Host 'Press Enter to close' | Out-Null }
exit $exitCode
