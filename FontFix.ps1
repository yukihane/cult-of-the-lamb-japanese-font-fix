[CmdletBinding()]
param(
    [ValidateSet('Install','Build','Status','Remove','Verify','Baseline')]
    [string]$Action = 'Status',
    [string]$GameDir = (Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Steam\steamapps\common\Cult of the Lamb')
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (!(Test-Path -LiteralPath $GameDir -PathType Container)) {
    throw "Game folder not found: $GameDir. Specify the game's installation folder with -GameDir."
}
$GameDir = (Get-Item -LiteralPath $GameDir).FullName
$exe = Join-Path $GameDir 'Cult Of The Lamb.exe'
$managed = Join-Path $GameDir 'Cult Of The Lamb_Data\Managed'
$plugin = 'BepInEx\plugins\CotlJapaneseFont.dll'
$dll = Join-Path $GameDir $plugin
$cache = Join-Path $PSScriptRoot '.cache'
$zip = Join-Path $cache 'bep.zip'
$version = '5.4.23.6'
$sha = '6C57A714A892EFB4E9E1FEF63D608A3391F30EC984031C465404E4EE381A0755'
$url = "https://github.com/BepInEx/BepInEx/releases/download/v$version/BepInEx_win_x64_$version.zip"
$receipt = Join-Path $GameDir 'BepInEx\CotlJapaneseFont.json'
$core = Join-Path $GameDir 'BepInEx\core\BepInEx.dll'
$loader = Join-Path $GameDir 'winhttp.dll'
if (!(Test-Path -LiteralPath $exe -PathType Leaf) -or !(Test-Path -LiteralPath "$managed\Assembly-CSharp.dll")) {
    throw 'Expected the Windows Mono version of Cult of the Lamb. Check -GameDir.'
}

function Get-FileDigest($Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Test-GameStopped {
    if (Get-Process -Name 'Cult Of The Lamb' -ErrorAction SilentlyContinue) { throw 'Close the game first.' }
}

if ($Action -eq 'Status') {
    [pscustomobject]@{
        Game = $GameDir
        BepInEx = (Test-Path -LiteralPath $core) -and (Test-Path -LiteralPath $loader)
        Plugin = Test-Path -LiteralPath $dll
        ManagedInstall = Test-Path -LiteralPath $receipt
    }
    return
}
if ($Action -ne 'Build') { Test-GameStopped }
if ($Action -in 'Verify','Baseline') {
    if (!(Test-Path -LiteralPath $dll) -or !(Test-Path -LiteralPath $core) -or !(Test-Path -LiteralPath $loader)) {
        throw 'Install the plugin and BepInEx first.'
    }
    $log = Join-Path $cache "$Action.log"
    [void][IO.Directory]::CreateDirectory($cache)
    [IO.File]::WriteAllText($log, '')
    $proc = Start-Process -FilePath $exe -WorkingDirectory $GameDir -WindowStyle Hidden -PassThru `
        -ArgumentList "-batchmode -cotlFont$Action -logFile `"$log`""
    if (!$proc.WaitForExit(90000)) { throw 'Timed out. Check game and BepInEx logs. Game was not forcibly closed.' }
    $lines = @(Select-String -LiteralPath $log -Pattern '\[CotlFont\]' | ForEach-Object { $_.Line })
    $lines
    if ($proc.ExitCode -ne 0 -or !($lines -match 'CHECK OK')) { throw "Check failed. See $log" }
    return
}

$owned = @{}
if (Test-Path -LiteralPath $receipt) {
    $record = Get-Content -LiteralPath $receipt -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($entry in $record.PSObject.Properties) {
        if ($entry.Name -cne $plugin -and $entry.Name -notmatch '^(winhttp\.dll|doorstop_config\.ini|\.doorstop_version|BepInEx\\core\\[\w.]+\.(dll|xml))$') {
            throw 'Unexpected file in install receipt.'
        }
        $owned[$entry.Name] = $entry.Value
    }
}
if ($Action -eq 'Remove') {
    if (!$owned.ContainsKey($plugin)) { Write-Output 'No managed installation.'; return }
    $others = @(foreach ($dir in 'plugins','patchers') {
        $folder = Join-Path $GameDir "BepInEx\$dir"
        if (Test-Path -LiteralPath $folder) {
            Get-ChildItem -LiteralPath $folder -File -Recurse -Filter '*.dll' | Where-Object FullName -NE $dll
        }
    })
    $keepLoader = $others.Count -gt 0
    foreach ($rel in $owned.Keys) {
        $path = Join-Path $GameDir $rel
        if ((Test-Path -LiteralPath $path) -and (Get-FileDigest $path) -ne $owned[$rel]) {
            if ($rel -eq $plugin) { throw 'Plugin was modified. Refusing to delete it.' }
            $keepLoader = $true
        }
    }
    if ($keepLoader) { Write-Warning 'Keeping BepInEx because of other mods or changed files.' }
    foreach ($rel in $owned.Keys) {
        if ($rel -ne $plugin -and $keepLoader) { continue }
        $path = Join-Path $GameDir $rel
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
    Remove-Item -LiteralPath $receipt
    Write-Output 'Removed CotlJapaneseFont. Generated logs, caches and user configuration were preserved.'
    return
}

[void][IO.Directory]::CreateDirectory($cache)
$needsLoader = !(Test-Path -LiteralPath $core)
$reference = $core
if ($needsLoader) {
    if (!(Test-Path -LiteralPath $zip)) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    }
    if ((Get-FileDigest $zip) -ne $sha) { throw "BepInEx checksum mismatch. Check $zip" }
    $stage = Join-Path $cache "BepInEx-$version"
    $extracted = Expand-Archive -LiteralPath $zip -DestinationPath $stage -Force -PassThru
    $reference = Join-Path $stage 'BepInEx\core\BepInEx.dll'
} elseif ([Reflection.AssemblyName]::GetAssemblyName($core).Version.Major -ne 5 -or !(Test-Path -LiteralPath $loader)) {
    throw 'Existing installation is not a supported BepInEx 5 setup.'
}
$target = Join-Path $cache 'CotlJapaneseFont.dll'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$refs = foreach ($lib in 'mscorlib','System','System.Core','netstandard','UnityEngine','UnityEngine.CoreModule',
    'UnityEngine.UI','UnityEngine.UIModule','UnityEngine.TextRenderingModule','UnityEngine.TextCoreFontEngineModule',
    'Unity.TextMeshPro','Assembly-CSharp') { "/reference:$managed\$lib.dll" }
& $csc /nologo /noconfig /nostdlib /target:library /optimize+ "/out:$target" "/reference:$reference" @refs "$PSScriptRoot\CotlJapaneseFont.cs"
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
if ($Action -eq 'Build') { Write-Output $target; return }

$files = [ordered]@{}
if ($needsLoader) {
    foreach ($rel in 'doorstop_config.ini','.doorstop_version') { $files[$rel] = Join-Path $stage $rel }
    foreach ($file in $extracted | Where-Object DirectoryName -EQ "$stage\BepInEx\core") {
        $files["BepInEx\core\$($file.Name)"] = $file.FullName
    }
    $files['winhttp.dll'] = Join-Path $stage 'winhttp.dll'
}
$files[$plugin] = $target
foreach ($rel in $files.Keys) {
    $path = Join-Path $GameDir $rel
    if ((Test-Path -LiteralPath $path) -and (!$owned.ContainsKey($rel) -or (Get-FileDigest $path) -ne $owned[$rel])) {
        throw "Refusing to overwrite $path"
    }
    $owned[$rel] = Get-FileDigest $files[$rel]
}
Test-GameStopped
[void][IO.Directory]::CreateDirectory((Split-Path $dll))
$written = @{}
try {
    foreach ($rel in $files.Keys) {
        $path = Join-Path $GameDir $rel
        [void][IO.Directory]::CreateDirectory((Split-Path $path))
        $written[$path] = $null
        if (Test-Path -LiteralPath $path) { $written[$path] = [IO.File]::ReadAllBytes($path) }
        Copy-Item -LiteralPath $files[$rel] -Destination $path
    }
    $written[$receipt] = $null
    if (Test-Path -LiteralPath $receipt) { $written[$receipt] = [IO.File]::ReadAllBytes($receipt) }
    $owned | ConvertTo-Json | Set-Content -LiteralPath $receipt -Encoding UTF8
} catch {
    foreach ($path in $written.Keys) {
        if ($null -ne $written[$path]) { [IO.File]::WriteAllBytes($path, $written[$path]) }
        elseif (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
    throw
}
Write-Output "Installed $dll"
