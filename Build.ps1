[CmdletBinding()]
param([string]$GamePath, [string]$OutputDir = "$env:USERPROFILE\Desktop", [switch]$NoInstall, [switch]$Replace)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
[Console]::OutputEncoding=New-Object System.Text.UTF8Encoding($false)
$root = $PSScriptRoot
$modFolder = 'HE_Companion_Plant_Network_Fix'
$version = [version]'1.15.33.2'
if (!$GamePath) {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
    $libs = @($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        $libs += @([regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"') | ForEach-Object { $_.Groups[1].Value.Replace('\\','\') })
    }
    $GamePath = $libs | ForEach-Object { Join-Path $_ 'steamapps\common\Barotrauma' } | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'Barotrauma.dll') } | Select-Object -First 1
}
if (!$GamePath) { throw 'Barotrauma not found. Specify -GamePath.' }
$GamePath = (Resolve-Path -LiteralPath $GamePath).Path
foreach ($name in @('Barotrauma.dll', 'DedicatedServer.dll')) {
    $file = Join-Path $GamePath $name
    if (!(Test-Path -LiteralPath $file)) { throw "Missing game assembly: $file" }
    $actual = [Reflection.AssemblyName]::GetAssemblyName($file).Version
    if ($actual -ne $version) { throw "Unsupported $name version $actual (expected $version)." }
}
$hashes = Get-Content -LiteralPath (Join-Path $root 'references.sha256.json') -Raw | ConvertFrom-Json
foreach ($entry in $hashes.PSObject.Properties) {
    $path = Join-Path $GamePath $entry.Name
    if (!(Test-Path -LiteralPath $path)) { throw "Missing reference: $path" }
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $entry.Value) {
        throw "Reference differs from the inspected Companion build: $($entry.Name). Requalification needed."
    }
}
$dotnet = (Get-Command dotnet -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$sdk = & $dotnet --list-sdks
if ($LASTEXITCODE -ne 0 -or !($sdk | Where-Object { $_ -match '^8\.' })) {
    throw 'Install the .NET 8 SDK (not only the runtime) from https://dotnet.microsoft.com/download/dotnet/8.0 and retry.'
}
# Pin to an installed .NET 8 SDK without altering the source directory.
$sdk8 = ($sdk | Where-Object { $_ -match '^8\.' } | Select-Object -Last 1) -split ' '
$stage = Join-Path $env:TEMP ("HECompanionBuild-" + [Guid]::NewGuid().ToString('N'))
$buildSource = Join-Path $stage 'src'
$mod = Join-Path $stage $modFolder
$zip = Join-Path $OutputDir "$modFolder.zip"
$destination = Join-Path (Join-Path $GamePath 'LocalMods') $modFolder
if (!$Replace) {
    if (Test-Path -LiteralPath $zip) { throw "ZIP already exists: $zip. Use -Replace." }
    if (!$NoInstall -and (Test-Path -LiteralPath $destination)) { throw "Local mod already exists: $destination. Use -Replace after closing Barotrauma." }
}
New-Item -ItemType Directory -Path $stage -Force | Out-Null
try {
    Copy-Item -LiteralPath (Join-Path $root 'src') -Destination $buildSource -Recurse
    Copy-Item -LiteralPath (Join-Path $root 'mod') -Destination $mod -Recurse
    New-Item -ItemType Directory -Path (Join-Path $mod 'bin') -Force | Out-Null
    @{sdk=@{version=$sdk8[0];rollForward='disable'}} | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $stage 'global.json') -Encoding UTF8
    Push-Location $stage
    try {
        foreach ($side in @('Client','Server')) {
            $project = Join-Path $buildSource "$side\$side.csproj"
            $buildOut = Join-Path $stage "out\$side"
            & $dotnet build $project --configuration Release --output $buildOut "-p:GameDir=$GamePath" --nologo
            if ($LASTEXITCODE -ne 0) { throw "$side build failed. No mod installed." }
            $dllName = "HECompanionPlantNetworkFix.$side.dll"
            $dll = Join-Path $buildOut $dllName
            if (!(Test-Path -LiteralPath $dll)) { throw "Missing build output $dll" }
            $identity = [Reflection.AssemblyName]::GetAssemblyName($dll)
            if ($identity.Name -ne [IO.Path]::GetFileNameWithoutExtension($dllName) -or $identity.Version -ne [version]'0.1.1.0') { throw "Unexpected output identity $identity" }
            Copy-Item -LiteralPath $dll -Destination (Join-Path $mod 'bin')
        }
    } finally { Pop-Location }
    Copy-Item -LiteralPath (Join-Path $root 'WORKSHOP.txt') -Destination $mod
    Copy-Item -LiteralPath (Join-Path $root 'README.txt') -Destination $mod
    $files = @(Get-ChildItem -LiteralPath $mod -File -Recurse)
    if (@($files | Where-Object Extension -eq '.dll').Count -ne 2) { throw 'Unexpected DLL count; refusing to distribute dependencies.' }
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
    $tempZip = Join-Path $stage "$modFolder.zip"
    Compress-Archive -Path $mod -DestinationPath $tempZip -CompressionLevel Optimal
    Copy-Item -LiteralPath $tempZip -Destination $zip -Force
    if (!$NoInstall) {
        New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force | Out-Null
        if (Test-Path -LiteralPath $destination) {
            $backup = Join-Path $env:TEMP ("HECompanionBackup-" + [Guid]::NewGuid().ToString('N'))
            Move-Item -LiteralPath $destination -Destination $backup
            Write-Host "Previous patch backed up: $backup"
            try { Copy-Item -LiteralPath $mod -Destination $destination -Recurse }
            catch { if (Test-Path -LiteralPath $destination) { Remove-Item -LiteralPath $destination -Recurse -Force }; Move-Item -LiteralPath $backup -Destination $destination; throw }
        } else { Copy-Item -LiteralPath $mod -Destination $destination -Recurse }
        Write-Host "LOCAL MOD: $destination" -ForegroundColor Green
    }
    Write-Host "WORKSHOP BUILD: $zip" -ForegroundColor Green
    Get-FileHash -LiteralPath $zip -Algorithm SHA256 | Format-List
    Write-Host 'Build success is not a multiplayer test. See README.txt.' -ForegroundColor Yellow
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
