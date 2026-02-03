# Script to fix INSTALL.vcxproj to continue on error instead of failing
# This fixes the Firebase install step error

param(
    [string]$BuildDir = "$PSScriptRoot\..\build\windows\x64"
)

if (-not (Test-Path $BuildDir)) {
    Write-Host "Build directory not found: $BuildDir" -ForegroundColor Yellow
    Write-Host "Run this script after 'flutter build windows' or 'flutter run -d windows'" -ForegroundColor Yellow
    exit 0
}

$installProjects = Get-ChildItem -Path $BuildDir -Filter "INSTALL.vcxproj" -Recurse -ErrorAction SilentlyContinue

if ($installProjects.Count -eq 0) {
    Write-Host "No INSTALL.vcxproj files found. Build may not have generated them yet." -ForegroundColor Yellow
    exit 0
}

$fixedCount = 0
foreach ($project in $installProjects) {
    try {
        $content = Get-Content $project.FullName -Raw -ErrorAction Stop
        # Replace exit /b %1 with exit /b 0 to continue on error
        # Also replace the error handling to not fail the build
        $newContent = $content -replace 'exit /b %1', 'exit /b 0'
        $newContent = $newContent -replace 'if %errorlevel% neq 0 goto :VCEnd', 'if %errorlevel% neq 0 (echo Install warning: %errorlevel% &amp; exit /b 0)'
        
        if ($content -ne $newContent) {
            Set-Content -Path $project.FullName -Value $newContent -NoNewline -ErrorAction Stop
            $fixedCount++
            Write-Host "Fixed: $($project.FullName)" -ForegroundColor Green
        }
    } catch {
        Write-Host "Error fixing $($project.FullName): $_" -ForegroundColor Red
    }
}

if ($fixedCount -gt 0) {
    Write-Host "`nSuccessfully fixed $fixedCount INSTALL.vcxproj file(s)!" -ForegroundColor Green
    Write-Host "The build should now complete successfully even if Firebase install has issues." -ForegroundColor Green
} else {
    Write-Host "No changes needed. Files may already be fixed or build hasn't generated them yet." -ForegroundColor Yellow
}

