#requires -Version 7.0
$ErrorActionPreference = 'Stop'

$source = Join-Path (Split-Path $PSScriptRoot -Parent) 'tools/release.ps1'
$temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixture = Join-Path $temp ('azerothroute-release-check-' + [guid]::NewGuid().ToString('N'))
$shell = (Get-Process -Id $PID).Path

function Assert($condition, [string]$message) {
    if (-not $condition) { throw $message }
}

function Invoke-FixtureGit([string[]]$arguments) {
    $result = & git -C $fixture @arguments
    Assert ($LASTEXITCODE -eq 0) "fixture git failed: $($arguments -join ' ')"
    $result
}

function Run-Release([string[]]$arguments = @(), [string]$failure) {
    $output = @(& $shell -NoProfile -File (Join-Path $fixture 'tools/release.ps1') @arguments 2>&1)
    $code = $LASTEXITCODE
    $message = $output -join "`n"
    if ($failure) {
        Assert ($code -ne 0 -and $message.Contains($failure)) "expected $failure; got $message"
    } else {
        Assert ($code -eq 0) "release failed: $message"
    }
}

function Assert-Archive([string]$version) {
    $file = Join-Path $fixture "output/releases/AzerothRoute-$version.zip"
    $zip = [IO.Compression.ZipFile]::OpenRead($file)
    try {
        $files = @($zip.Entries | Where-Object Name | ForEach-Object FullName | Sort-Object)
        $expected = @('AzerothRoute/Core.lua', 'AzerothRoute/AzerothRoute.toc',
            'AzerothRoute_Guides/AzerothRoute_Guides.toc', 'AzerothRoute_Guides/Pack.lua',
            'AzerothRoute_Guides_Alliance/AzerothRoute_Guides_Alliance.toc') | Sort-Object
        Assert (($files -join ';') -ceq ($expected -join ';')) 'ZIP must contain only the tracked installable addon files at its root'
        $reader = [IO.StreamReader]::new($zip.GetEntry('AzerothRoute/AzerothRoute.toc').Open())
        try { Assert ($reader.ReadToEnd().Contains("## Version: $version")) 'ZIP manifest must match the tag version' }
        finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
}

try {
    New-Item -ItemType Directory -Path $fixture | Out-Null
    foreach ($dir in @('tools', 'addon/AzerothRoute', 'addon/AzerothRoute_Guides', 'addon/AzerothRoute_Guides_Alliance')) {
        New-Item -ItemType Directory -Path (Join-Path $fixture $dir) | Out-Null
    }
    Assert (Test-Path -LiteralPath $source -PathType Leaf) 'release script must exist'
    Copy-Item -LiteralPath $source -Destination (Join-Path $fixture 'tools/release.ps1')
    Set-Content -LiteralPath (Join-Path $fixture 'VERSION') -Value '0.8.0'
    Set-Content -LiteralPath (Join-Path $fixture 'README.md') -Value 'Not part of the addon.'
    Set-Content -LiteralPath (Join-Path $fixture 'addon/AzerothRoute/AzerothRoute.toc') -Value @('## Version: 0.8.0', 'Core.lua')
    Set-Content -LiteralPath (Join-Path $fixture 'addon/AzerothRoute/Core.lua') -Value '-- fixture'
    Set-Content -LiteralPath (Join-Path $fixture 'addon/AzerothRoute_Guides/AzerothRoute_Guides.toc') -Value @('## Version: 0.8.0', 'Pack.lua')
    Set-Content -LiteralPath (Join-Path $fixture 'addon/AzerothRoute_Guides_Alliance/AzerothRoute_Guides_Alliance.toc') -Value '## Version: 0.8.0'
    Set-Content -LiteralPath (Join-Path $fixture 'addon/AzerothRoute_Guides/Pack.lua') -Value 'RegisterPack({ version = "0.8.0" })'
    Invoke-FixtureGit @('init','-q')
    Invoke-FixtureGit @('config','user.name','Release Fixture')
    Invoke-FixtureGit @('config','user.email','fixture@example.invalid')
    Invoke-FixtureGit @('config','commit.gpgSign','false')
    Invoke-FixtureGit @('config','tag.gpgSign','false')
    Invoke-FixtureGit @('add','.')
    Invoke-FixtureGit @('commit','-qm','test: initialize release fixture')
    Set-Content -LiteralPath (Join-Path $fixture 'addon/AzerothRoute/not-tracked.lua') -Value '-- must not ship'

    Run-Release
    Assert-Archive '0.8.0'
    Assert (-not (Invoke-FixtureGit @('tag','--list'))) 'packaging alone must not create a tag'
    Run-Release -Failure 'Archive already exists'

    Run-Release @('-Bump','Patch')
    Assert ((Get-Content -Raw (Join-Path $fixture 'VERSION')).Trim() -ceq '0.8.1') 'a patch increments 0.8.0 to 0.8.1'
    foreach ($name in @('AzerothRoute','AzerothRoute_Guides','AzerothRoute_Guides_Alliance')) {
        Assert ((Get-Content -Raw (Join-Path $fixture "addon/$name/$name.toc")).Contains('## Version: 0.8.1')) "manifest not bumped: $name"
    }
    Assert ((Get-Content -Raw (Join-Path $fixture 'addon/AzerothRoute_Guides/Pack.lua')).Contains('version = "0.8.1"')) 'guide pack version not bumped'
    Run-Release @('-Tag') 'Commit the tracked changes first'
    Assert (-not (Test-Path -LiteralPath (Join-Path $fixture 'output/releases/AzerothRoute-0.8.1.zip'))) 'do not package a dirty checkout'
    Assert (-not (Invoke-FixtureGit @('tag','--list'))) 'do not tag a dirty checkout'

    Invoke-FixtureGit @('add','-u')
    Invoke-FixtureGit @('commit','-qm','chore: prepare version 0.8.1')
    Run-Release @('-Tag')
    Assert-Archive '0.8.1'
    Assert ((Invoke-FixtureGit @('cat-file','-t','refs/tags/v0.8.1')) -ceq 'tag') 'require an annotated local tag'
    Assert ((Invoke-FixtureGit @('rev-parse','v0.8.1^{commit}')) -ceq (Invoke-FixtureGit @('rev-parse','HEAD'))) 'tag must identify exactly the packaged commit'
    Run-Release @('-Tag') 'Tag already exists'
    Assert (-not (Invoke-FixtureGit @('remote','-v'))) 'test fixture must have no remote'

    foreach ($step in @(@('Minor','0.9.0'), @('Major','1.0.0'))) {
        Run-Release @('-Bump',$step[0])
        Assert ((Get-Content -Raw (Join-Path $fixture 'VERSION')).Trim() -ceq $step[1]) "wrong $($step[0]) bump"
        Invoke-FixtureGit @('add','-u')
        Invoke-FixtureGit @('commit','-qm',"chore: prepare $($step[1])")
    }

    Set-Content -LiteralPath (Join-Path $fixture 'addon/AzerothRoute_Guides/AzerothRoute_Guides.toc') -Value '## Version: 1.2.3'
    Invoke-FixtureGit @('add','-u')
    Invoke-FixtureGit @('commit','-qm','test: desynchronize a release manifest')
    Run-Release @('-Bump','Patch') 'Expected version 1.0.0'
    Assert ((Get-Content -Raw (Join-Path $fixture 'VERSION')).Trim() -ceq '1.0.0') 'failed preflight must not modify VERSION'
    Write-Output 'release checks: OK'
} finally {
    if (Test-Path -LiteralPath $fixture) {
        $resolved = (Resolve-Path -LiteralPath $fixture).Path
        $prefix = Join-Path $temp 'azerothroute-release-check-'
        if ($resolved -ne $fixture -or -not $resolved.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -or
            ((Get-Item -LiteralPath $resolved).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Refusing to remove unexpected fixture path: $resolved"
        }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
