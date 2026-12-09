# Build the store app (com.daira.circles, "Daira") as a signed Android App Bundle.
#   1. Set ODOO_URL in config/prod.json to the production server (HTTPS).
#   2. Raise "version:" in pubspec.yaml (e.g. 2.0.1+2 - the number after + must grow every upload).
#   3. .\tool\release.ps1   -> build\app\outputs\bundle\release\app-release.aab
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$config = Get-Content 'config/prod.json' -Raw | ConvertFrom-Json
if ($config.ODOO_URL -notmatch '^https://' -or $config.ODOO_URL -match 'CHANGE-ME') {
  throw 'Set the production HTTPS address in config/prod.json (ODOO_URL) first.'
}
if (-not (Test-Path 'android/key.properties')) { throw 'No signing key. Run .\tool\make-keystore.ps1 once.' }
if (-not (Test-Path 'android/app/google-services.json')) { throw 'android/app/google-services.json is missing (Firebase).' }
flutter analyze
if ($LASTEXITCODE -ne 0) { throw 'Fix the analyzer issues first.' }
flutter test
if ($LASTEXITCODE -ne 0) { throw 'Tests failed.' }
flutter build appbundle --release --dart-define-from-file=config/prod.json --split-debug-info=build/symbols
if ($LASTEXITCODE -ne 0) { throw 'The build failed (see above): nothing to upload. Gradle needs Java 21 (docs/RELEASE-1.4.md, section 2).' }
# Crash symbols of this build: needed to read Dart crash reports, and different for every build.
$version = ((Get-Content 'pubspec.yaml' | Select-String '^version:\s*(\S+)').Matches[0].Groups[1].Value)
$zip = "build\symbols-$version.zip"
Compress-Archive -Path 'build\symbols\*' -DestinationPath $zip -Force
$appId = ((Get-Content 'android/app/google-services.json' -Raw | ConvertFrom-Json).client[0].client_info.mobilesdk_app_id)
Write-Host ''
Write-Host 'Upload: build\app\outputs\bundle\release\app-release.aab'
Write-Host "Crash symbols: $zip"
Write-Host "  1. Crashlytics: firebase crashlytics:symbols:upload --app=$appId build\symbols"
Write-Host "  2. Backup: GitHub -> daira-mobile -> Releases -> tag v$($version.Split('+')[0]) -> attach $zip"
