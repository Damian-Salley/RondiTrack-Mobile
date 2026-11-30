[CmdletBinding()]
param(
    [string] $Tag = $env:GITHUB_REF_NAME,
    [string] $BuildNumber = $env:GITHUB_RUN_NUMBER
)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$repo = (Get-Location).Path
$keyProperties = if ($env:RONDITRACK_KEY_PROPERTIES) {
    $env:RONDITRACK_KEY_PROPERTIES
} else {
    Join-Path $repo 'android/key.properties'
}
if (-not (Test-Path -LiteralPath $keyProperties -PathType Leaf)) {
    throw 'Release refused. Upload signing key.properties is missing.'
}
if ($Tag -cnotmatch '^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$') {
    throw 'Release requires a vX.Y.Z Git tag.'
}
if ($BuildNumber -notmatch '^[1-9][0-9]{0,8}$') {
    throw 'Release requires a positive GitHub Actions run number.'
}
$tagCommit = & git rev-parse --verify "refs/tags/$Tag^{commit}"
if ($LASTEXITCODE -ne 0 -or $tagCommit -ne (& git rev-parse HEAD)) {
    throw 'The release tag must point at the checked out commit.'
}
$expected = ($env:ANDROID_UPLOAD_CERT_SHA256 -replace '[:\s]', '').ToLowerInvariant()
if ($expected -notmatch '^[a-f0-9]{64}$') {
    throw 'Set ANDROID_UPLOAD_CERT_SHA256 to the expected upload certificate fingerprint.'
}
$version = $Tag.Substring(1)
$sdk = if ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { $env:ANDROID_HOME }
if (-not $sdk) { throw 'Set ANDROID_SDK_ROOT or ANDROID_HOME.' }
$apksigner = Get-ChildItem (Join-Path $sdk 'build-tools') -Recurse -File |
    Where-Object Name -In 'apksigner', 'apksigner.bat' |
    Sort-Object FullName -Descending | Select-Object -First 1
if (-not $apksigner) { throw 'Install Android Build Tools to verify the APK.' }

$temporary = Join-Path ([IO.Path]::GetTempPath()) ("ronditrack-release-" + [Guid]::NewGuid())
$artifactRoot = Join-Path $repo 'build/assignment-12.2-release'
if (Test-Path -LiteralPath $artifactRoot) {
    throw 'Move the previous build/assignment-12.2-release out of the way before building again.'
}
New-Item -ItemType Directory -Path $temporary | Out-Null
try {
    foreach ($flavor in 'staging', 'prod') {
        $isStaging = $flavor -eq 'staging'
        $url = if ($isStaging) { $env:STAGING_API_BASE_URL } else { $env:PROD_API_BASE_URL }
        $dsn = if ($isStaging) { $env:STAGING_SENTRY_DSN } else { $env:PROD_SENTRY_DSN }
        if (-not $isStaging -and [string]::IsNullOrWhiteSpace($url)) {
            # Keep the Play theory artifact disconnected until a real prod API is approved.
            $url = (Get-Content -Raw 'config/prod.json' | ConvertFrom-Json).API_BASE_URL
            Write-Warning 'Production bundle uses the reserved example endpoint. Keep it offline.'
        }
        if ($url -notmatch '^https://[^/]+') { throw "Set an HTTPS API URL for $flavor." }
        $kind = if ($isStaging) { 'apk' } else { 'appbundle' }
        $extension = if ($isStaging) { 'apk' } else { 'aab' }
        $definition = Join-Path $temporary "$flavor.json"
        $config = Get-Content -Raw "config/$flavor.json" | ConvertFrom-Json
        $config.API_BASE_URL = $url
        $config | Add-Member -NotePropertyName SENTRY_DSN -NotePropertyValue $dsn -Force
        [IO.File]::WriteAllText($definition, ($config | ConvertTo-Json -Compress))
        $firebasePath = if ($env:RONDITRACK_FIREBASE_DIR) {
            Join-Path $env:RONDITRACK_FIREBASE_DIR "firebase.$flavor.json"
        } else {
            Join-Path $repo "config/firebase.$flavor.json"
        }
        $directory = Join-Path $temporary $flavor
        New-Item -ItemType Directory -Path $directory | Out-Null
        $symbols = Join-Path $directory 'symbols'
        $map = Join-Path $directory 'obfuscation-map.json'
        $arguments = @('build', $kind, '--release', '--flavor', $flavor,
            "--dart-define-from-file=$definition", "--build-name=$version",
            "--build-number=$BuildNumber", '--obfuscate', "--split-debug-info=$symbols",
            "--extra-gen-snapshot-options=--save-obfuscation-map=$map")
        if (Test-Path -LiteralPath $firebasePath -PathType Leaf) {
            $arguments += "--dart-define-from-file=$firebasePath"
        }
        # Windows Gradle wrappers can echo encoded Dart defines, so keep output private.
        & flutter @arguments *> (Join-Path $temporary "$flavor-build.log")
        if ($LASTEXITCODE -ne 0) { throw "$flavor release build failed." }
        $binary = if ($isStaging) {
            'build/app/outputs/flutter-apk/app-staging-release.apk'
        } else {
            'build/app/outputs/bundle/prodRelease/app-prod-release.aab'
        }
        if ($isStaging) {
            $certificate = & $apksigner.FullName verify --print-certs-pem $binary
            if ($LASTEXITCODE -ne 0) { throw 'Staging APK signature verification failed.' }
        } else {
            & jarsigner -verify $binary | Out-Null
            if ($LASTEXITCODE -ne 0) { throw 'Production app bundle signature verification failed.' }
            $certificate = & keytool -printcert -rfc -jarfile $binary
            if ($LASTEXITCODE -ne 0) { throw 'Could not read the production app bundle certificate.' }
        }
        # Hash the verified DER certificate to avoid relying on SDK digest display formats.
        $certificates = [regex]::Matches(
            ($certificate -join "`n"), '-----BEGIN CERTIFICATE-----\s+([A-Za-z0-9+/=\s]+?)-----END CERTIFICATE-----'
        )
        if ($certificates.Count -ne 1) {
            throw "Release refused. Expected one $flavor signing certificate and found $($certificates.Count)."
        }
        $der = [Convert]::FromBase64String($certificates[0].Groups[1].Value)
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $actual = [BitConverter]::ToString($sha.ComputeHash($der)).Replace('-', '').ToLowerInvariant() }
        finally { $sha.Dispose() }
        if ($actual -ne $expected) {
            throw "Release refused. $flavor signer SHA-256 ($actual) differs from the configured upload fingerprint."
        }
        if (-not (Test-Path $map) -or -not (Get-ChildItem $symbols -Filter '*.symbols')) {
            throw "Release refused. $flavor is missing its obfuscation map or symbols."
        }
        Remove-Item -LiteralPath (Join-Path $temporary "$flavor-build.log")
        Copy-Item -LiteralPath $binary -Destination (Join-Path $directory "ronditrack-$flavor-$Tag-$BuildNumber.$extension")
    }
    # Publish the directory only after both signatures and symbol sets pass verification.
    Copy-Item -LiteralPath $temporary -Destination $artifactRoot -Recurse
} finally {
    if (Test-Path -LiteralPath $temporary) {
        # This directory was created above from the system temp path and a fresh GUID.
        $verified = (Resolve-Path -LiteralPath $temporary).Path
        if ($verified -eq $temporary) { Remove-Item -LiteralPath $verified -Recurse -Force }
    }
}
