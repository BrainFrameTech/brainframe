<#
.SYNOPSIS
    BrainFrame dev-environment setup / validation (Windows / PowerShell port).

.DESCRIPTION
    The Windows counterpart to the Debian/Ubuntu playbook,
    ansible/dev-environment.yml (which `make setup` runs). Same tool
    checks, same exit contract. What winget can install quickly (Node, uv,
    make) it installs; Flutter, Visual Studio and Developer Mode it checks,
    and says how to set up:

        scripts\install.ps1            set up the environment (install missing
                                       tooling, wire git hooks)
        scripts\install.ps1 -Check     validate only; change nothing; exit
                                       non-zero if anything is missing (good
                                       for CI / a quick "am I ready?" check)

    Runs on Windows PowerShell 5.1 and PowerShell 7+. The playbook is the
    tested path on Linux; this file keeps the two in step on Windows.
#>
[CmdletBinding()]
param(
    [switch]$Check
)

Set-StrictMode -Version Latest

# We shell out to native CLIs (git, node, flutter, dart, npm, pre-commit) that
# routinely write progress and notices to stderr — e.g. `npm notice ...`. Under
# $ErrorActionPreference = 'Stop', Windows PowerShell 5.1 turns any native
# stderr line into a terminating NativeCommandError and aborts the whole script,
# and a `*>` redirect can't catch it (it's thrown, not written to a stream). So
# leave this at the default 'Continue' and gate on $LASTEXITCODE instead.
$ErrorActionPreference = 'Continue'

# Decode native-tool stdout as UTF-8 so Flutter's bullet separators (•) and
# similar characters don't render as mojibake on the default OEM code page.
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$NodeMinMajor = 20   # markdownlint-cli2 needs Node 20+ (uses the regex /v flag)

# ---- output helpers ------------------------------------------------------
# Write-Host with -ForegroundColor renders on both 5.1 and 7+ regardless of
# VT support, so we lean on it instead of raw ANSI escapes.
function Write-Ok   { param([string]$Msg) Write-Host '  ok   ' -ForegroundColor Green      -NoNewline; Write-Host $Msg }
function Write-Warn { param([string]$Msg) Write-Host '  warn ' -ForegroundColor Yellow     -NoNewline; Write-Host $Msg }
function Write-Fail { param([string]$Msg) Write-Host '  fail ' -ForegroundColor Red        -NoNewline; Write-Host $Msg }
function Write-Hint { param([string]$Msg) Write-Host "       $Msg"                          -ForegroundColor DarkGray }

$script:Problems = 0
function Add-Problem { $script:Problems++ }

# `command -v` equivalent: does this command resolve on PATH?
function Test-Cmd {
    param([string]$Name)
    [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

# Add the PATH entries an installer has just saved to this session, which still
# has the PATH it started with.
function Update-SessionPath {
    foreach ($scope in @('Machine', 'User')) {
        foreach ($dir in ([string][Environment]::GetEnvironmentVariable('Path', $scope) -split ';')) {
            if ($dir -and ($env:PATH -split ';') -notcontains $dir) { $env:PATH += ";$dir" }
        }
    }
}

# Put a directory on PATH, for this session and for good. Not with setx, which
# cuts the value off at 1024 characters. The registry value is read unexpanded
# so that entries such as %USERPROFILE%\bin stay as they are.
function Add-ToPath {
    param([string]$Dir)
    if (($env:PATH -split ';') -notcontains $Dir) { $env:PATH += ";$Dir" }
    $saved = @(foreach ($scope in @('Machine', 'User')) {
        [string][Environment]::GetEnvironmentVariable('Path', $scope) -split ';' | ForEach-Object { $_.TrimEnd('\') }
    })
    if ($saved -contains $Dir.TrimEnd('\')) { return }
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    try {
        $raw = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $new = (@($raw.TrimEnd(';'), $Dir) | Where-Object { $_ }) -join ';'
        $key.SetValue('Path', $new, [Microsoft.Win32.RegistryValueKind]::ExpandString)
    }
    finally { $key.Close() }
    # Deleting a variable, even one that does not exist, announces the change,
    # so terminals opened from now on see it.
    [Environment]::SetEnvironmentVariable('BRAINFRAME_SETUP', [NullString]::Value, 'User')
    Write-Ok "added $Dir to your PATH"
    $script:PathChanged = $true
}
$script:PathChanged = $false

# Install a package, unless -Check was given or there is no winget. Its output
# is left visible: it may ask you to accept its terms. The caller tests for the
# tool afterwards, which says more than winget's exit code.
function Install-WithWinget {
    param([string]$Id)
    if ($Check -or -not (Test-Cmd winget)) { return }
    Write-Warn "installing $Id via winget..."
    winget install --id $Id --exact --source winget
    Update-SessionPath
    $script:PathChanged = $true
}

# ---- 0. must be inside the repo -----------------------------------------
git rev-parse --is-inside-work-tree 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Fail 'Not inside a git repository — run this from your BrainFrame checkout.'
    exit 1
}
$Root = (git rev-parse --show-toplevel).Trim()
Set-Location $Root
Write-Host "BrainFrame environment check" -ForegroundColor White -NoNewline
Write-Host "  ($Root)"

# ---- 1. Node >= 20 -------------------------------------------------------
if (-not (Test-Cmd node)) { Install-WithWinget 'OpenJS.NodeJS.LTS' }
if (-not (Test-Cmd node)) {
    Write-Fail 'node not found.'
    Write-Hint "Install Node ${NodeMinMajor}+, e.g. via winget:  winget install OpenJS.NodeJS.LTS"
    Add-Problem
}
else {
    $nodeVer = (node -v).Trim()                       # e.g. v20.11.1
    $nodeMajor = 0
    [int]::TryParse($nodeVer.TrimStart('v').Split('.')[0], [ref]$nodeMajor) | Out-Null
    if ($nodeMajor -lt $NodeMinMajor) {
        Write-Fail "node $nodeVer is too old — need ${NodeMinMajor}+."
        Write-Hint 'Install a newer LTS:  winget install OpenJS.NodeJS.LTS  (then restart the shell)'
        Add-Problem
    }
    else {
        Write-Ok "node $nodeVer"
    }
}

# ---- 2. Flutter SDK -----------------------------------------------------
# Flutter isn't installed from here (it's a large SDK), so we only validate it.
# The analyze (pre-commit) and coverage (pre-push) git hooks depend on it, and
# its bundled `dart` is what installs coverde below. pubspec.yaml pins the
# version: another one formats files differently and rewrites pubspec.lock.
$FlutterPin = [string](Select-String -LiteralPath 'pubspec.yaml' -Pattern '^\s+flutter:\s*(\d+\.\d+\.\d+)\s*$' |
    Select-Object -First 1 | ForEach-Object { $_.Matches[0].Groups[1].Value })
$FlutterOk = $false
if (-not $FlutterPin) {
    Write-Fail 'no exact environment.flutter version in pubspec.yaml.'
    Add-Problem
}
elseif (Test-Cmd flutter) {
    # A new SDK prints its own download progress before the JSON.
    $flutterJson = (flutter --version --machine 2>$null) -join "`n"
    $flutterVer = [regex]::Match($flutterJson, '"frameworkVersion":\s*"([^"]+)"').Groups[1].Value
    if ($flutterVer -eq $FlutterPin) {
        Write-Ok "Flutter $flutterVer"
        $FlutterOk = $true
    }
    else {
        if (-not $flutterVer) { $flutterVer = 'of an unknown version' }
        $flutterRoot = Split-Path (Split-Path (Get-Command flutter | Select-Object -First 1).Source)
        Write-Fail "Flutter $flutterVer found, but pubspec.yaml pins $FlutterPin."
        Write-Hint "git -C `"$flutterRoot`" fetch origin tag $FlutterPin"
        Write-Hint "git -C `"$flutterRoot`" checkout $FlutterPin"
        Add-Problem
    }
}
else {
    Write-Fail 'flutter not found — required by the analyze and coverage git hooks.'
    Write-Hint "git clone --depth 1 --branch $FlutterPin https://github.com/flutter/flutter.git `"$HOME\flutter`""
    Write-Hint "then add $HOME\flutter\bin to your PATH, reopen the terminal and re-run this script"
    Add-Problem
}

# ---- 2a. Developer Mode --------------------------------------------------
# Flutter links each plugin into the project, and Windows lets an ordinary user
# create symlinks only in Developer Mode. Without it `flutter pub get` fails.
$devMode = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' `
    -Name AllowDevelopmentWithoutDevLicense -ErrorAction SilentlyContinue
$DevModeOk = [bool]($devMode -and $devMode.AllowDevelopmentWithoutDevLicense -eq 1)
if ($DevModeOk) {
    Write-Ok 'Developer Mode is on'
}
else {
    Write-Fail 'Developer Mode is off — Flutter needs it to link plugins.'
    Write-Hint 'Turn it on in the window this opens:  start ms-settings:developers'
    Add-Problem
}

# ---- 2b. Visual Studio C++ tools ----------------------------------------
# `flutter build windows` compiles with them. These are the requirements
# Flutter itself looks for: either workload, with both components, in Visual
# Studio 2019 (16) or newer. VS Code is a different product and does not count.
$vsName = ''
$programFiles = ${env:ProgramFiles(x86)}
if (-not $programFiles) { $programFiles = [string]$env:ProgramFiles }
$vswhere = "$programFiles\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path -LiteralPath $vswhere) {
    foreach ($workload in @('NativeDesktop', 'VCTools')) {
        if ($vsName) { break }
        $vsName = [string](& $vswhere -products '*' -latest -prerelease -version 16 -property displayName `
            -requires "Microsoft.VisualStudio.Workload.$workload" `
                'Microsoft.VisualStudio.Component.VC.Tools.x86.x64' `
                'Microsoft.VisualStudio.Component.VC.CMake.Project' | Select-Object -First 1)
    }
}
if ($vsName) {
    Write-Ok "$vsName with the C++ tools"
}
else {
    Write-Fail 'Visual Studio C++ tools not found — Windows builds need them.'
    Write-Hint 'In the Visual Studio Installer, add the "Desktop development with C++" workload,'
    Write-Hint 'or install only the build tools (several GB):'
    Write-Hint 'winget install --id Microsoft.VisualStudio.2022.BuildTools --exact --override "--passive --wait --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"'
    Add-Problem
}

# ---- 3. coverde (Dart global) -------------------------------------------
# The pre-push coverage gate (tool/coverage.sh) uses coverde to filter the
# trace and enforce the 90% threshold. `dart pub global activate` drops
# coverde.bat into the pub cache, which must be on PATH for the git hook to find
# it — so we test that `coverde` actually resolves, not just that it was
# activated. `dart` ships with Flutter (checked above).
$PubCache = if ($env:PUB_CACHE) { $env:PUB_CACHE } else { "$env:LOCALAPPDATA\Pub\Cache" }
$PubCacheBin = "$PubCache\bin"
if (-not $Check -and (Test-Path -LiteralPath "$PubCacheBin\coverde.bat")) { Add-ToPath $PubCacheBin }
function Get-CoverdeVersion {
    $line = dart pub global list 2>$null | Where-Object { $_ -match '^coverde\s' } | Select-Object -First 1
    if ($line) { ($line -split '\s+')[1] }
}
if (Test-Cmd coverde) {
    $ver = if (Test-Cmd dart) { Get-CoverdeVersion }
    if (-not $ver) { $ver = 'present' }
    Write-Ok "coverde $ver"
}
elseif ($Check) {
    Write-Fail 'coverde not found on PATH — the pre-push coverage gate needs it.'
    Write-Hint 'dart pub global activate coverde'
    Write-Hint "and add to PATH:  $PubCacheBin"
    Add-Problem
}
elseif (Test-Cmd dart) {
    Write-Warn 'coverde missing — installing via dart pub global activate...'
    dart pub global activate coverde 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { Add-ToPath $PubCacheBin }
    if (Test-Cmd coverde) {
        Write-Ok 'coverde installed'
    }
    else {
        Write-Fail 'dart pub global activate coverde failed — install it manually.'
        Add-Problem
    }
}
else {
    Write-Fail 'coverde missing and dart not found to install it — install Flutter.'
    Add-Problem
}

# ---- 4. markdownlint-cli2 ------------------------------------------------
$mdlOk = $false
if (Test-Cmd markdownlint-cli2) {
    markdownlint-cli2 --version 2>&1 | Out-Null
    $mdlOk = ($LASTEXITCODE -eq 0)
}
if ($mdlOk) {
    $verLine = (markdownlint-cli2 --version 2>$null | Select-Object -First 1)
    $m = [regex]::Match($verLine, 'v[0-9.]+')
    $ver = if ($m.Success) { $m.Value } else { 'present' }
    Write-Ok "markdownlint-cli2 $ver"
}
elseif ($Check) {
    Write-Fail 'markdownlint-cli2 not available.'
    Write-Hint 'npm install -g markdownlint-cli2'
    Add-Problem
}
elseif (Test-Cmd npm) {
    Write-Warn 'markdownlint-cli2 missing — installing via npm...'
    npm install -g markdownlint-cli2 2>&1 | Out-Null
    $npmOk = ($LASTEXITCODE -eq 0)
    # On Windows npm puts global commands in the prefix itself, not in bin.
    $npmPrefix = [string](npm prefix -g 2>$null | Select-Object -Last 1)
    if ($npmOk -and $npmPrefix) { Add-ToPath $npmPrefix.Trim() }
    if ($npmOk -and (Test-Cmd markdownlint-cli2)) {
        Write-Ok 'markdownlint-cli2 installed'
    }
    else {
        Write-Fail 'npm install of markdownlint-cli2 failed — install it manually.'
        Add-Problem
    }
}
else {
    Write-Fail 'markdownlint-cli2 missing and npm not found to install it.'
    Add-Problem
}

# ---- 5. pre-commit -------------------------------------------------------
function Install-PreCommit {
    # Prefer uv (self-contained, manages its own tool bin), then pipx, then a
    # Python pip. On Windows the bare `pip` command is often absent even when
    # Python is installed, so fall back to `python -m pip` and the `py` launcher.
    if     (Test-Cmd uv) {
        uv tool install pre-commit 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { return $false }
        $uvBin = [string](uv tool dir --bin 2>$null | Select-Object -Last 1)
        if ($uvBin) { Add-ToPath $uvBin.Trim() }
        return $true
    }
    elseif (Test-Cmd pipx)   { pipx install pre-commit            2>&1 | Out-Null; return ($LASTEXITCODE -eq 0) }
    elseif (Test-Cmd pip)    { pip install --user pre-commit      2>&1 | Out-Null; return ($LASTEXITCODE -eq 0) }
    elseif (Test-Cmd python) { python -m pip install --user pre-commit 2>&1 | Out-Null; return ($LASTEXITCODE -eq 0) }
    elseif (Test-Cmd py)     { py -m pip install --user pre-commit     2>&1 | Out-Null; return ($LASTEXITCODE -eq 0) }
    else                     { return $false }
}
if (Test-Cmd pre-commit) {
    $pcVer = ((pre-commit --version) -split '\s+')[1]
    Write-Ok "pre-commit $pcVer"
}
elseif ($Check) {
    Write-Fail 'pre-commit not installed.'
    Write-Hint 'Easiest on Windows:  winget install astral-sh.uv  then  uv tool install pre-commit'
    Write-Hint 'Or with Python:  py -m pip install --user pre-commit'
    Add-Problem
}
else {
    Write-Warn 'pre-commit missing — installing...'
    if (-not (Test-Cmd uv)) { Install-WithWinget 'astral-sh.uv' }
    if ((Install-PreCommit) -and (Test-Cmd pre-commit)) {
        Write-Ok 'pre-commit installed'
    }
    else {
        Write-Fail 'could not install pre-commit automatically (no uv / pipx / pip / python found, or it landed off PATH).'
        Write-Hint 'Easiest on Windows:  winget install astral-sh.uv  then re-run this script.'
        Write-Hint 'If you installed via pip --user, add its Scripts dir to PATH, then re-run.'
        Add-Problem
    }
}

# ---- 6. repo config files ------------------------------------------------
foreach ($f in @('.pre-commit-config.yaml', '.markdownlint-cli2.jsonc')) {
    if (Test-Path -LiteralPath $f) { Write-Ok "found $f" } else { Write-Fail "missing $f"; Add-Problem }
}

# ---- 7. wire the git hooks ----------------------------------------------
# pre-commit stage: markdownlint, dart format, flutter analyze, the l10n gate.
# pre-push stage: the coverage gate (flutter test --coverage + coverde 90%
# threshold).
# Resolve the real hooks dir: honor core.hooksPath if set, else the git-common
# dir — `git rev-parse` gets this right inside a worktree, where .git is a file
# rather than a directory and a literal ".git\hooks" path would not resolve.
$HooksDir = (git config --get core.hooksPath 2>$null)
if (-not $HooksDir) { $HooksDir = git rev-parse --git-path hooks 2>$null }
$HooksDir = if ($HooksDir) { $HooksDir.Trim() } else { '' }

if (Test-Cmd pre-commit) {
    if ($Check) {
        foreach ($hook in @('pre-commit', 'pre-push')) {
            $hookFile = Join-Path $HooksDir $hook
            if ((Test-Path -LiteralPath $hookFile) -and
                (Select-String -LiteralPath $hookFile -Pattern 'pre-commit' -Quiet)) {
                Write-Ok "git $hook hook installed"
            }
            else {
                Write-Fail "git $hook hook not installed."
                Write-Hint 'pre-commit install --hook-type pre-commit --hook-type pre-push'
                Add-Problem
            }
        }
    }
    else {
        pre-commit install --hook-type pre-commit --hook-type pre-push 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Ok 'git pre-commit and pre-push hooks installed'
        }
        else {
            Write-Fail 'pre-commit install failed.'
            Add-Problem
        }
    }
}

# ---- 8. make (builds) ---------------------------------------------------
# The Makefile holds the build targets. Nothing else needs it, so a missing
# make is a warning. It needs GNU make 4: the GnuWin32 package is 3.81, too old
# for the multi-line recipes. Run make from Git Bash, which supplies the shell.
$MakeMinMajor = 4
$MakeInstall = 'winget install --id ezwinports.make -e'

if (-not (Test-Cmd make)) { Install-WithWinget 'ezwinports.make' }
if (Test-Cmd make) {
    $makeLine = [string](make --version 2>$null | Select-Object -First 1)   # e.g. GNU Make 4.4.1
    if ($makeLine -match '^GNU Make (\d+)' -and [int]$Matches[1] -ge $MakeMinMajor) {
        Write-Ok "$makeLine (run it from Git Bash)"
    }
    else {
        Write-Warn "the make on PATH is not GNU make ${MakeMinMajor} or newer: $makeLine"
        Write-Hint "Found at $((Get-Command make).Source)"
        Write-Hint "Remove it or move it later on PATH, then:  $MakeInstall"
    }
}
else {
    Write-Warn 'make not found: the Makefile build targets need it.'
    Write-Hint "$MakeInstall   (then reopen your terminals)"
}

# ---- 9. blame skips bulk reformats --------------------------------------
# .git-blame-ignore-revs lists formatting-only commits. GitHub honors it on
# its own; local `git blame` needs this per-clone setting. A warning rather
# than a problem: blame without it is noisier, not wrong.
$IgnoreRevs = (git config --get blame.ignoreRevsFile 2>$null)
if ($IgnoreRevs -and $IgnoreRevs.Trim() -eq '.git-blame-ignore-revs') {
    Write-Ok 'git blame skips the commits in .git-blame-ignore-revs'
}
elseif ($Check) {
    Write-Warn 'git blame does not skip bulk reformats.'
    Write-Hint 'git config blame.ignoreRevsFile .git-blame-ignore-revs'
}
else {
    git config blame.ignoreRevsFile .git-blame-ignore-revs 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Ok 'git blame set to skip the commits in .git-blame-ignore-revs'
    }
    else {
        Write-Warn 'could not set blame.ignoreRevsFile.'
        Write-Hint 'git config blame.ignoreRevsFile .git-blame-ignore-revs'
    }
}

# ---- 10. the app's packages ----------------------------------------------
# `flutter pub get` also generates the git-ignored lib/l10n/gen, without which
# nothing compiles. --enforce-lockfile keeps it from changing pubspec.lock.
function Test-PackagesReady {
    $map = '.dart_tool\package_config.json'
    (Test-Path -LiteralPath 'lib\l10n\gen\app_localizations.dart') -and (Test-Path -LiteralPath $map) -and
        (Select-String -LiteralPath $map -SimpleMatch "`"flutterVersion`": `"$FlutterPin`"" -Quiet)
}
if (Test-PackagesReady) {
    Write-Ok 'app packages fetched'
}
elseif ($Check) {
    Write-Fail "the app's packages are not fetched for Flutter $FlutterPin."
    Write-Hint 'flutter pub get --enforce-lockfile'
    Add-Problem
}
elseif (-not ($FlutterOk -and $DevModeOk)) {
    Write-Fail "the app's packages are not fetched: fix Flutter and Developer Mode above first."
    Add-Problem
}
else {
    Write-Warn 'fetching the app packages...'
    $pubGet = flutter pub get --enforce-lockfile 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Ok 'app packages fetched'
    }
    else {
        Write-Fail 'flutter pub get --enforce-lockfile failed:'
        $pubGet | Select-Object -Last 8 | ForEach-Object { Write-Hint "$_" }
        Add-Problem
    }
}

# ---- summary -------------------------------------------------------------
Write-Host ''
if ($script:PathChanged) {
    Write-Hint 'Close and reopen your terminals, Git Bash and your editor included, to pick up what was installed.'
}
if ($script:Problems -eq 0) {
    Write-Host 'Environment ready.' -ForegroundColor Green -NoNewline
    Write-Host ' Lint + analyze on commit, tests + coverage gate on push.'
    Write-Hint 'Lint everything now:  pre-commit run --all-files'
    exit 0
}
Write-Host "$($script:Problems) issue(s) need attention" -ForegroundColor Red -NoNewline
Write-Host ' — see the fixes above.'
exit 1
