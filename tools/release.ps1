#requires -Version 7.0
<#
.SYNOPSIS
Prepares a version bump, or packages the committed addon with an optional local Git tag.
.EXAMPLE
./tools/release.ps1 -Bump Patch
.EXAMPLE
./tools/release.ps1 -Tag
#>
[CmdletBinding(DefaultParameterSetName = 'Package')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Bump')]
    [ValidateSet('Patch', 'Minor', 'Major')]
    [string]$Bump,

    [Parameter(ParameterSetName = 'Package')]
    [string]$OutputDirectory = 'output/releases',

    [Parameter(ParameterSetName = 'Package')]
    [switch]$Tag
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$repo = Split-Path $PSScriptRoot -Parent

function Invoke-RepoGit([string[]]$arguments) {
    $result = & git -C $repo @arguments
    if ($LASTEXITCODE -ne 0) { throw "Git failed: git $($arguments -join ' ')" }
    $result
}

function Get-VersionEdit([string]$path, [string]$pattern, [string]$expected, [string]$next) {
    $loc = Join-Path $repo $path
    $before = [IO.File]::ReadAllText($loc)
    $hits = [regex]::Matches($before, $pattern)
    if ($hits.Count -ne 1 -or $hits[0].Value -cne $expected) {
        throw "Expected version $expected exactly once in $path."
    }
    $match = $hits[0]
    $after = $before.Substring(0, $match.Index) + $next + $before.Substring($match.Index + $match.Length)
    @{ Path = $loc; Before = $before; After = $after }
}

function Write-VersionFile([string]$path, [string]$text) {
    $stage = "$path.release-$([guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllText($stage, $text)
        [IO.File]::Move($stage, $path, $true)
    } finally {
        Remove-Item -LiteralPath $stage -ErrorAction SilentlyContinue
    }
}

$gitRoot = Invoke-RepoGit @('rev-parse', '--show-toplevel')
if ([IO.Path]::GetFullPath($gitRoot) -ne $repo) { throw 'Run the release script from the AzerothRoute checkout.' }
if (Invoke-RepoGit @('status', '--porcelain', '--untracked-files=no')) {
    throw 'Commit the tracked changes first. The release must match a Git commit.'
}
$commit = Invoke-RepoGit @('rev-parse', '--verify', 'HEAD')
$current = (Invoke-RepoGit @('show', "${commit}:VERSION")).Trim()
if ($current -cnotmatch '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$') {
    throw 'VERSION must contain MAJOR.MINOR.PATCH.'
}
$major, $minor, $patch = $Matches[1], $Matches[2], $Matches[3]
switch ($Bump) {
    'Patch' { $version = "$major.$minor.$([int]$patch + 1)" }
    'Minor' { $version = "$major.$([int]$minor + 1).0" }
    'Major' { $version = "$([int]$major + 1).0.0" }
    default { $version = $current }
}

$addonTree = "${commit}:addon"
$folders = @(Invoke-RepoGit @('ls-tree', '--name-only', $addonTree))
$addonFiles = @(Invoke-RepoGit @('ls-tree', '-r', '--name-only', $addonTree))
if ($folders -cnotcontains 'AzerothRoute') { throw 'Missing the main addon in the commit.' }
$manifests = foreach ($folder in $folders) {
    if ($folder -cnotmatch '^AzerothRoute(?:_[A-Za-z0-9]+)*$' -or $addonFiles -cnotcontains "$folder/$folder.toc") {
        throw "Unexpected addon archive entry: $folder"
    }
    "addon/$folder/$folder.toc"
}

if ($Bump) {
    $edits = @(Get-VersionEdit 'VERSION' '(?<!\S)\d+\.\d+\.\d+(?!\S)' $current $version)
    foreach ($manifest in $manifests) {
        $edits += Get-VersionEdit $manifest '(?m)(?<=^## Version: )[^\s]+(?=[ \t]*\r?$)' $current $version
    }
    foreach ($pack in @('AzerothRoute_Guides/Pack.lua', 'AzerothRoute_Experimental/Pack.lua')) {
        if ($addonFiles -ccontains $pack) {
            $edits += Get-VersionEdit "addon/$pack" '(?<=\bversion = ")[^"\r\n]+(?=")' $current $version
        }
    }
    $written = [Collections.Generic.List[hashtable]]::new()
    try {
        foreach ($edit in $edits) {
            Write-VersionFile $edit.Path $edit.After
            $written.Add($edit)
        }
    } catch {
        foreach ($edit in $written) { Write-VersionFile $edit.Path $edit.Before }
        throw
    }
    Write-Output "Prepared $current -> $version. Update the changelog and commit the release before packaging."
    return
}

foreach ($manifest in $manifests) {
    $lines = @(Invoke-RepoGit @('show', "${commit}:$manifest") | Where-Object { $_ -cmatch '^## Version:' })
    if ($lines.Count -ne 1 -or $lines[0].TrimEnd() -cne "## Version: $version") {
        throw "Expected version $version exactly once in $manifest."
    }
}

$tagName = "v$version"
if ($Tag -and (Invoke-RepoGit @('tag', '--list', $tagName))) { throw "Tag already exists: $tagName" }
$output = [IO.Path]::GetFullPath($OutputDirectory, $repo)
$zip = Join-Path $output "AzerothRoute-$version.zip"
if (Test-Path -LiteralPath $zip) { throw "Archive already exists: $zip" }
$null = [IO.Directory]::CreateDirectory($output)
$stage = Join-Path $output ('.release-' + [guid]::NewGuid().ToString('N') + '.zip')
try {
    # Archive the frozen addon tree, not the whole repository or the worktree.
    Invoke-RepoGit @('archive', '--format=zip', "--output=$stage", $addonTree)
    [IO.File]::Move($stage, $zip)
} finally {
    Remove-Item -LiteralPath $stage -ErrorAction SilentlyContinue
}
Write-Output "Created $zip from $commit."
if ($Tag) {
    Invoke-RepoGit @('tag', '-a', $tagName, $commit, '-m', "AzerothRoute $version")
    Write-Output "Created local tag $tagName. No push or GitHub release was performed."
}
