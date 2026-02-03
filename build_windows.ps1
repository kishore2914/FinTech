# Build script for Windows that automatically fixes Firebase install errors
param(
    [string]$Mode = "debug"
)

# Configure Visual Studio path for CMake
$vsPath = "D:\Program Files\Microsoft Visual Studio\2022\Community"
if (Test-Path $vsPath) {
    $env:CMAKE_GENERATOR_INSTANCE = $vsPath
    Write-Host "Configured CMake to use Visual Studio at: $vsPath" -ForegroundColor Green
} else {
    # Try alternative paths
    $altPaths = @(
        "D:\Program Files\Microsoft Visual Studio\2022\Professional",
        "C:\Program Files\Microsoft Visual Studio\2022\Community"
    )
    $found = $false
    foreach ($path in $altPaths) {
        if (Test-Path $path) {
            $env:CMAKE_GENERATOR_INSTANCE = $path
            Write-Host "Found Visual Studio at: $path" -ForegroundColor Green
            $found = $true
            break
        }
    }
    if (-not $found) {
        Write-Host "Warning: Visual Studio path not configured. CMake will try to auto-detect." -ForegroundColor Yellow
    }
}

Write-Host "Building Windows application..." -ForegroundColor Cyan
Write-Host ""

# Build the app
if ($Mode -eq "release") {
    flutter build windows --release
} else {
    flutter build windows --debug
}

$buildExitCode = $LASTEXITCODE

# Check if build generated files (even if install failed)
if (Test-Path "build\windows\x64\runner\Debug\jewel_finance_app.exe" -or Test-Path "build\windows\x64\runner\Release\jewel_finance_app.exe") {
    Write-Host ""
    Write-Host "Build succeeded! Executable created." -ForegroundColor Green
    Write-Host ""
    Write-Host "Fixing Firebase install errors..." -ForegroundColor Cyan
    
    # Run the fix script
    & ".\windows\fix_install_error.ps1"
    
    Write-Host ""
    Write-Host "Build complete! You can now run the app." -ForegroundColor Green
    Write-Host "  Executable: build\windows\x64\runner\$Mode\jewel_finance_app.exe" -ForegroundColor Yellow
    Write-Host "  Or use: flutter run -d windows" -ForegroundColor Yellow
    
    exit 0
} else {
    Write-Host ""
    Write-Host "Build failed. Please check the errors above." -ForegroundColor Red
    exit $buildExitCode
}



