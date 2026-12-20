#Requires -Version 7
$ErrorActionPreference = 'Stop'

$version = '3.50.1'
$expectedHash = '33c1e3d4dd08f1136ddb9c7976cfd2b0ab20296f1565b78ba176a4cbb4e140eb'
$archiveName = "flutter_windows_$version-stable.zip"
$url = "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/$archiveName"
$directory = Join-Path $env:RUNNER_TEMP "nn4k-flutter-$version"
$archive = Join-Path $directory $archiveName
New-Item -ItemType Directory -Path $directory -Force | Out-Null

try {
    & curl.exe --fail --location --silent --show-error --retry 2 $url --output $archive
    if ($LASTEXITCODE -ne 0) { throw "Flutter $version download failed" }
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ine $expectedHash) {
        throw "Flutter $version SHA-256 validation failed"
    }
    & tar.exe -xf $archive -C $directory
    if ($LASTEXITCODE -ne 0) { throw "Flutter $version extraction failed" }
} finally {
    if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive }
}

$flutterBin = Join-Path $directory 'flutter/bin'
$flutter = Join-Path $flutterBin 'flutter.bat'
& $flutter --version
if ($LASTEXITCODE -ne 0) { throw "Flutter $version startup failed" }
$flutterBin >> $env:GITHUB_PATH
