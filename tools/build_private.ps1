param(
    [string]$Godot
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (-not $Godot) {
    $Godot = Join-Path $root 'local\tools\godot\4.8-standard\Godot_v4.8-stable_win64_console.exe'
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$version = (& $Godot --version) -join ''
if ($LASTEXITCODE -ne 0 -or $version -ne '4.8.stable.official.6b1d9928d') {
    throw "Expected the verified Godot 4.8 Standard build; found $version."
}
$gui = Join-Path (Split-Path -Parent $Godot) 'Godot_v4.8-stable_win64.exe'
if (-not (Test-Path -LiteralPath $gui -PathType Leaf)) {
    throw 'Keep the original Godot executable and its console companion together.'
}

$head = & git -C $root rev-parse --verify HEAD
if ($LASTEXITCODE -ne 0) { throw 'Could not identify the Git base commit.' }
$status = @(& git -C $root status --porcelain --untracked-files=normal)
if ($LASTEXITCODE -ne 0) { throw 'Could not determine whether the worktree is dirty.' }
$paths = @(& git -C $root ls-files --cached --others --exclude-standard -- game)
if ($LASTEXITCODE -ne 0) { throw 'Could not read the Git source allowlist.' }
$ignored = @(& git -C $root check-ignore --no-index -- @paths)
if ($LASTEXITCODE -notin @(0, 1)) { throw 'Could not verify the Git source allowlist.' }
if ($ignored.Count -gt 0) {
    throw "Tracked paths outside the source allowlist: $($ignored -join ', ')"
}
$required = @('game/project.godot', 'game/export_presets.cfg', 'game/bootstrap.tscn',
    'game/map.cfg', 'game/rules.cfg', 'game/art/building_hq.tscn')
foreach ($entry in $required) {
    if ($entry -notin $paths) { throw "Required source is outside the allowlist: $entry" }
}

$localPath = Join-Path $root 'local'
& git -C $root check-ignore --quiet --no-index -- local/
if ($LASTEXITCODE -ne 0) { throw 'The build output directory must be ignored by Git.' }
if (-not (Test-Path -LiteralPath $localPath)) {
    $null = New-Item -ItemType Directory -Path $localPath
}
$local = Get-Item -LiteralPath $localPath -Force
if (-not $local.PSIsContainer -or $local.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'The build requires a plain local directory.'
}
$build = New-Item -ItemType Directory -Path (Join-Path $local.FullName ('private-build-' + [guid]::NewGuid().ToString('N')))
$stage = New-Item -ItemType Directory -Path (Join-Path $build.FullName 'source-stage')
$pack = Join-Path $build.FullName 'rts-prototype.pck'

function Invoke-GodotBuild([string]$Name, [string[]]$Arguments) {
    $log = & $Godot @Arguments 2>&1
    $code = $LASTEXITCODE
    $log | Set-Content -LiteralPath (Join-Path $build.FullName "$Name.log")
    if ($code -ne 0 -or $log -match '^\s*(SCRIPT ERROR|ERROR):') {
        throw "Godot $Name failed (exit $code). See $($build.FullName)."
    }
}

try {
    $sourceHashes = @(
        foreach ($entry in ($paths | Sort-Object -Unique)) {
            if ($entry -match '(?:_test\.gd(?:\.uid)?|\.gitkeep)$') { continue }
            if ($entry -notmatch '^game/(?:art/)?[a-z_][a-z0-9_]*(?:\.gd(?:\.uid)?|\.tscn|\.cfg|\.godot)$') {
                throw "Unexpected runtime path: $entry"
            }
            $relative = $entry.Substring(5).Replace('/', '\')
            $source = Get-Item -LiteralPath (Join-Path $root $entry.Replace('/', '\')) -Force
            if ($source.PSIsContainer -or $source.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Runtime source is not a plain file: $entry"
            }
            for ($parent = $source.Directory; $parent.FullName -ne $root; $parent = $parent.Parent) {
                if ($parent.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                    throw "Runtime source passes through a link: $entry"
                }
            }
            $target = Join-Path $stage.FullName $relative
            $null = New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target)
            Copy-Item -LiteralPath $source.FullName -Destination $target
            [ordered]@{ path = $entry; sha256 = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant() }
        }
    )
    Invoke-GodotBuild 'import' @('--headless', '--path', $stage.FullName, '--import')
    Invoke-GodotBuild 'export' @('--headless', '--path', $stage.FullName, '--export-pack', 'Private Windows Pack', $pack)
    if (-not (Test-Path -LiteralPath $pack -PathType Leaf) -or (Get-Item -LiteralPath $pack).Length -eq 0) {
        throw 'Godot did not create a nonempty pack.'
    }
}
finally {
    Remove-Item -LiteralPath $stage.FullName -Recurse -Force
}

$link = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $build.FullName 'Play RTS Prototype.lnk'))
$link.TargetPath = $gui
$link.Arguments = "--main-pack `"$pack`" --rendering-method gl_compatibility --resolution 1152x648"
$link.WorkingDirectory = $build.FullName
$link.Description = 'Private skirmish build; uses the locally installed Godot engine.'
$link.Save()

@'
This private data pack uses a separately installed copy of Godot Engine 4.8.
Godot Engine: https://godotengine.org/license/
Pinned third-party notices: https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt
Game content is project-authored. No public project license or distribution approval is implied.
'@ | Set-Content -LiteralPath (Join-Path $build.FullName 'NOTICE.txt')

$manifest = [ordered]@{
    artifact = 'rts-prototype.pck'
    sha256 = (Get-FileHash -LiteralPath $pack -Algorithm SHA256).Hash.ToLowerInvariant()
    head = $head
    dirty_worktree = $status.Count -gt 0
    source_files = $sourceHashes
    supported_os = 'Windows 11 x64 (tested); other platforms unverified'
    engine = $version
    dependencies = @('Runtime: existing Godot Standard Windows x64 engine; not bundled',
        'Build: Godot console companion, PowerShell 7, and Git')
    rendering = 'Compatibility; OpenGL; default 1152x648 launcher'
    build_command = 'pwsh -NoProfile -File .\tools\build_private.ps1'
    launch = 'Open Play RTS Prototype.lnk in place or run the installed Godot with --main-pack <absolute pack path>'
    controls = @('Mouse: left click/drag select, right click command, wheel zoom',
        'Keyboard: arrows pan, +/- zoom, F1 help, Home HQ, F selection, W next worker, M map',
        'C pick, Space command, D/B/K place, T train, R research, Esc cancel, Tab/Shift+Tab/Enter buttons')
    known_issues = @('Single skirmish; no campaigns, multiplayer, or exact legacy parity claim',
        'One save slot and HUD settings shared with the development project in Godot user data',
        'Save compatibility depends on the same simulation revision and data',
        'Only the documented performance fixtures measured; no general capacity guarantee',
        'Same-source exports can differ in bytes; verify each pack against its own manifest',
        'This pack needs the existing engine and is not approved for redistribution')
}
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $build.FullName 'manifest.json')
Write-Output $build.FullName
