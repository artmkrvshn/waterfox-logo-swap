<#
.SYNOPSIS
    Swap the logo Waterfox shows for a Firefox-family logo, or put the original back.

.DESCRIPTION
    Changes the logo in two places:

      In the browser  - About dialog, New Tab / Home page logo, and the small logo
                        in tabs and the address bar on browser pages.
                        Done with userChrome.css / userContent.css in your Waterfox
                        profile, so it survives Waterfox updates and needs no admin rights.

      App icon        - Waterfox shortcuts (taskbar pin, Desktop, Start Menu) and, when
                        run as administrator, the window icon Waterfox ships with.

    Logo files are downloaded from Mozilla's official source repository at a pinned
    commit and checked against SHA-256 hashes before use. Nothing is bundled.

    Every change is reversible: choose "Waterfox (original)" to undo everything.

.PARAMETER Logo
    Skip the menu and apply this logo: waterfox, firefox, nightly, developer.
    "waterfox" restores the original look.

.PARAMETER ProfilePath
    Full path of the Waterfox profile folder to change. By default the profile
    Waterfox opens with is used.

.PARAMETER Status
    Show what is currently applied and exit.

.EXAMPLE
    .\WaterfoxLogoSwap.ps1
    Shows the menu.

.EXAMPLE
    .\WaterfoxLogoSwap.ps1 -Logo nightly
    Applies the Firefox Nightly logo without asking.
#>
[CmdletBinding()]
param(
    [ValidateSet('waterfox', 'firefox', 'nightly', 'developer')]
    [string]$Logo,
    [string]$ProfilePath,
    [switch]$Status
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

$ToolVersion   = '0.1.0'
$MozillaCommit = '79ef9b8f93e4522d4c0984b37e54ece74c0795d4'
$MozillaRaw    = "https://raw.githubusercontent.com/mozilla-firefox/firefox/$MozillaCommit/browser/branding"

$DataDir    = Join-Path $env:LOCALAPPDATA 'WaterfoxLogoSwap'
$StatePath  = Join-Path $DataDir 'state.json'
$AssetDir   = 'waterfox-logo-swap'   # folder created inside <profile>\chrome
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
    waterfox  = @{ Name = 'Waterfox (original)' }
    firefox   = @{
        Name   = 'Firefox'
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
        Folder = 'aurora'
        Hashes = @{
            'about-logo.png'            = 'a17b4afd57cda613c3ffdd3da126770193c483a4140e83a8a384e72ef1199e1a'
            'about-logo@2x.png'         = '16174fe03e2e5f4e23ccac5b44e69ebd0404dae91549237b61d40b2372d900e4'
            'icon16.png'                = '85f62d636f894d6100851b45bfe9020b8301172f5470d286e0578fc9aa5917da'
            'icon32.png'                = 'ef3675f73e639822035fa22bf7b306dcd6c4d7aa6b92267d7ca580c9cf119fc9'
            'app.ico'                   = '793e8d4cf3b3f8f411dcb7c0fb3a084defa69d22c9a359888f44ec432eab7587'
        }
    }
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

function Get-PresetFiles([string]$Key) {
    $preset = $Presets[$Key]
    $cache = Join-Path $DataDir "cache\$Key"
    New-Item -ItemType Directory -Force -Path $cache | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $files = @{}
    foreach ($name in $AssetMap.Keys) {
        $dest = Join-Path $cache $name
        $expected = $preset.Hashes[$name]
        if (-not ((Test-Path -LiteralPath $dest) -and (Get-Sha256 $dest) -eq $expected)) {
            $url = "$MozillaRaw/$($preset.Folder)/$($AssetMap[$name])"
            $tmp = "$dest.download"
            try {
                Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
            } catch {
                throw "Could not download $name from Mozilla ($url). Check your internet connection and try again."
            }
            if ((Get-Sha256 $tmp) -ne $expected) {
                Remove-Item -LiteralPath $tmp -Force
                throw "Downloaded file $name does not match its expected checksum. Nothing was changed."
            }
            Move-Item -LiteralPath $tmp -Destination $dest -Force
        }
        $files[$name] = $dest
    }
    return $files
}

# ---------------------------------------------------------------------------
# In-browser logos (profile CSS)
# ---------------------------------------------------------------------------

function Get-UserChromeCss {
    $a = $AssetDir
    return @"
/* About dialog (Help > About Waterfox) */
#aboutLogo {
  content: url("$a/about-logo@2x.png") !important;
}
/* Small logo in the address bar on browser pages such as New Tab */
#identity-box[pageproxystate="valid"].chromeUI #identity-icon {
  list-style-image: url("$a/icon16.png") !important;
}
@media (min-resolution: 1.1dppx) {
  #identity-box[pageproxystate="valid"].chromeUI #identity-icon {
    list-style-image: url("$a/icon32.png") !important;
  }
}
/* Tab icon for pages that use the browser logo */
.tab-icon-image[src^="chrome://branding/content/icon"] {
  content: url("$a/icon32.png") !important;
}
"@
}

# Pages like New Tab run in a sandboxed content process, so their images are
# embedded as data: URIs instead of being loaded from the profile folder.
function Get-DataUri([string]$Path) {
    return 'data:image/png;base64,' + [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($Path))
}

function Get-UserContentCss($Files) {
    $logo1  = Get-DataUri $Files['about-logo.png']
    $logo2  = Get-DataUri $Files['about-logo@2x.png']
    return @"
/* New Tab and Home page */
@-moz-document url("about:home"), url("about:newtab") {
  .logo-and-wordmark .logo {
    background-image: image-set(url("$logo1"), url("$logo2") 2x) !important;
  }
}
"@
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

function Install-ProfileLogo([string]$ProfileDir, $Files) {
    $chrome = Join-Path $ProfileDir 'chrome'
    $assets = Join-Path $chrome $AssetDir
    New-Item -ItemType Directory -Force -Path $assets | Out-Null
    foreach ($name in $Files.Keys) {
        if ($name -like 'icon*.png' -or $name -eq 'about-logo.png' -or $name -eq 'about-logo@2x.png') { Copy-Item -LiteralPath $Files[$name] -Destination (Join-Path $assets $name) -Force }
    }
    Set-ManagedBlock (Join-Path $chrome 'userChrome.css') (Get-UserChromeCss)
    Set-ManagedBlock (Join-Path $chrome 'userContent.css') (Get-UserContentCss $Files)
    Set-StylesheetPref $ProfileDir $true
}

function Uninstall-ProfileLogo([string]$ProfileDir) {
    if (-not (Test-Path -LiteralPath $ProfileDir)) { return }
    $chrome = Join-Path $ProfileDir 'chrome'
    Set-ManagedBlock (Join-Path $chrome 'userChrome.css') $null
    Set-ManagedBlock (Join-Path $chrome 'userContent.css') $null
    $assets = Join-Path $chrome $AssetDir
    if (Test-Path -LiteralPath $assets) { Remove-Item -LiteralPath $assets -Recurse -Force }
    if ((Test-Path -LiteralPath $chrome) -and -not (Get-ChildItem -LiteralPath $chrome -Force)) { Remove-Item -LiteralPath $chrome -Force }
    # The stylesheet pref is left at its current value in prefs.js on purpose:
    # other userChrome.css tweaks the user has may rely on it.
    Set-StylesheetPref $ProfileDir $false
}

# ---------------------------------------------------------------------------
# App icon (shortcuts and window icon)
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

function Install-AppIcon($Install, [string]$Key, $Files, $State, [bool]$IsAdmin) {
    $iconDir = Join-Path $DataDir 'icons'
    New-Item -ItemType Directory -Force -Path $iconDir | Out-Null
    # A different file name per logo stops Windows from showing a stale cached icon.
    $ico = Join-Path $iconDir "$Key.ico"
    Copy-Item -LiteralPath $Files['app.ico'] -Destination $ico -Force

    $skipped = 0
    foreach ($path in Find-WaterfoxShortcuts $Install.Exe) {
        $entry = $State.shortcuts | Where-Object { $_.path -eq $path } | Select-Object -First 1
        $original = if ($entry) { $entry.originalIcon } else { (New-Object -ComObject WScript.Shell).CreateShortcut($path).IconLocation }
        try {
            Set-ShortcutIcon $path "$ico,0"
            if (-not $entry) { $State.shortcuts += @{ path = $path; originalIcon = $original } }
            Write-Ok "Shortcut: $path"
        } catch {
            $skipped++
            Write-Note "Shortcut needs administrator rights, skipped: $path"
        }
    }

    if ($IsAdmin -and (Test-Path -LiteralPath $Install.WindowIcon)) {
        $backup = Join-Path $DataDir 'backup\main-window.ico'
        if (-not (Test-Path -LiteralPath $backup)) {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $backup) | Out-Null
            Copy-Item -LiteralPath $Install.WindowIcon -Destination $backup -Force
        }
        Copy-Item -LiteralPath $ico -Destination $Install.WindowIcon -Force
        $State.windowIconBackup = $backup
        $State.appliedIconHash = Get-Sha256 $ico
        Write-Ok 'Window icon (title bar and Alt+Tab)'
    } else {
        $skipped++
        Write-Note 'Window icon (title bar and Alt+Tab) needs administrator rights, skipped.'
    }
    return $skipped
}

function Uninstall-AppIcon($Install, $State, [bool]$IsAdmin) {
    $skipped = 0
    $remaining = @()
    foreach ($entry in $State.shortcuts) {
        if (-not (Test-Path -LiteralPath $entry.path)) { continue }
        try {
            Set-ShortcutIcon $entry.path $entry.originalIcon
            Write-Ok "Shortcut restored: $($entry.path)"
        } catch {
            $skipped++
            $remaining += $entry
            Write-Note "Shortcut needs administrator rights, not restored yet: $($entry.path)"
        }
    }
    $State.shortcuts = $remaining

    if ($State.windowIconBackup) {
        if ($IsAdmin -and $Install -and (Test-Path -LiteralPath $State.windowIconBackup)) {
            Copy-Item -LiteralPath $State.windowIconBackup -Destination $Install.WindowIcon -Force
            Remove-Item -LiteralPath $State.windowIconBackup -Force
            $State.windowIconBackup = $null
            $State.appliedIconHash = $null
            Write-Ok 'Window icon restored'
        } else {
            $skipped++
            Write-Note 'Window icon needs administrator rights to restore, skipped.'
        }
    }
    return $skipped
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

function Invoke-Apply([string]$Key, [bool]$Interactive) {
    $install = Get-WaterfoxInstall
    if (-not $install) { throw 'Waterfox was not found on this computer.' }
    $isAdmin = Test-IsAdmin
    $state = Get-State
    $skipped = 0

    if ($Key -eq 'waterfox') {
        Write-Host ''
        Write-Host 'Restoring the original Waterfox logo...'
        foreach ($p in $state.profiles) { Uninstall-ProfileLogo $p; Write-Ok "Browser logos restored in profile: $p" }
        $state.profiles = @()
        $skipped += Uninstall-AppIcon $install $state $isAdmin
        $state.logo = 'waterfox'
    } else {
        $ProfileDir = Select-WaterfoxProfile $Interactive
        Write-Host ''
        Write-Host "Applying the $($Presets[$Key].Name) logo..."
        Write-Step 'Downloading logo files from Mozilla and checking them'
        $files = Get-PresetFiles $Key
        Install-ProfileLogo $ProfileDir $files
        if ($state.profiles -notcontains $ProfileDir) { $state.profiles += $ProfileDir }
        Write-Ok "Browser logos (About dialog, New Tab, tab and address bar icons) in profile: $ProfileDir"
        $skipped += Install-AppIcon $install $Key $files $state $isAdmin
        $state.logo = $Key
    }

    $state.waterfoxVersion = $install.Version
    Save-State $state
    Update-IconCache

    Write-Host ''
    Write-Host "Done. Restart Waterfox to see the change." -ForegroundColor Green
    if ($skipped -gt 0) {
        Write-Note 'Some items need administrator rights. To include them, right-click'
        Write-Note 'WaterfoxLogoSwap.cmd, choose "Run as administrator", and pick the same option.'
    }
    Write-Host 'If the taskbar icon has not changed, sign out and back in (Windows caches icons).'
}

function Show-Status {
    $install = Get-WaterfoxInstall
    $state = Get-State
    Write-Host ''
    if ($install) { Write-Host "Waterfox:      $($install.Version) at $($install.Dir)" } else { Write-Host 'Waterfox:      not found' }
    Write-Host "Current logo:  $($Presets[$state.logo].Name)"
    if ($state.logo -ne 'waterfox') {
        foreach ($p in $state.profiles) { Write-Host "Profile:       $p" }
        Write-Host "Shortcuts:     $(@($state.shortcuts).Count) changed"
        if ($state.windowIconBackup -and $install -and (Test-Path -LiteralPath $install.WindowIcon)) {
            if ((Get-Sha256 $install.WindowIcon) -eq $state.appliedIconHash) {
                Write-Host 'Window icon:   changed'
            } else {
                Write-Note 'Window icon was reset, probably by a Waterfox update. Run this tool again as administrator to reapply.'
            }
        } else {
            Write-Host 'Window icon:   not changed (needs administrator)'
        }
        if ($install -and $state.waterfoxVersion -and $state.waterfoxVersion -ne $install.Version) {
            Write-Note "Waterfox was updated since the logo was applied ($($state.waterfoxVersion) -> $($install.Version)). Run the tool again if anything looks off."
        }
    }
}

function Show-Menu {
    $install = Get-WaterfoxInstall
    $state = Get-State
    Write-Host ''
    Write-Host '=====================================' -ForegroundColor Cyan
    Write-Host "  Waterfox Logo Swap  v$ToolVersion" -ForegroundColor Cyan
    Write-Host '=====================================' -ForegroundColor Cyan
    if (-not $install) { throw 'Waterfox was not found on this computer.' }
    Write-Host "Waterfox $($install.Version) found."
    Write-Host "Current logo: $($Presets[$state.logo].Name)"
    if (-not (Test-IsAdmin)) { Write-Host 'Running without administrator rights: Start Menu shortcut and window icon will be skipped.' -ForegroundColor DarkGray }
    Write-Host ''
    $keys = @($Presets.Keys)
    for ($i = 0; $i -lt $keys.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $Presets[$keys[$i]].Name) }
    Write-Host '  S) Show status'
    Write-Host '  Q) Quit'
    while ($true) {
        $answer = (Read-Host 'Choose an option').Trim()
        if ($answer -match '^[Qq]$') { return }
        if ($answer -match '^[Ss]$') { Show-Status; return }
        $n = 0
        if ([int]::TryParse($answer, [ref]$n) -and $n -ge 1 -and $n -le $keys.Count) {
            Invoke-Apply $keys[$n - 1] $true
            return
        }
        Write-Note "Please type 1-$($keys.Count), S or Q."
    }
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

# Allow ". .\WaterfoxLogoSwap.ps1" to load the functions without running anything (used for testing).
if ($MyInvocation.InvocationName -eq '.') { return }

try {
    if ($Status) { Show-Status }
    elseif ($Logo) { Invoke-Apply $Logo $false }
    else { Show-Menu }
    $exitCode = 0
} catch {
    Write-Host ''
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
}
if (-not $Logo -and -not $Status) { Write-Host ''; Read-Host 'Press Enter to close' | Out-Null }
exit $exitCode
