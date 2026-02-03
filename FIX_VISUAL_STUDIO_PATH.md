# Fix Visual Studio Path Error for Windows Builds

## Problem
CMake is looking for Visual Studio 2022 at:
```
C:/Program Files/Microsoft Visual Studio/2022/Community
```

But your Visual Studio is installed at:
```
D:/Program Files/Microsoft Visual Studio/2022/Community
```

## Solution Options

### Option 1: Use the Fix Script (Recommended)

Run this in PowerShell from the project root (`jewel_finance_app`):

```powershell
# Set execution policy for this session (if needed)
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process

# Run the fix script
.\fix_vs_path.ps1

# Then run your Flutter command
flutter run -d windows
```

### Option 2: Manual Environment Variable (Quick Fix)

Run these commands in PowerShell **before** running Flutter:

```powershell
cd D:\FinTech\jewel_finance_app
$env:CMAKE_GENERATOR_INSTANCE = "D:\Program Files\Microsoft Visual Studio\2022\Community"

# Clean build cache
if (Test-Path "build\windows") {
    Remove-Item -Path "build\windows" -Recurse -Force
}

# Run Flutter
flutter run -d windows
```

### Option 3: Create Junction (Permanent Fix - Requires Admin)

If you have administrator rights, create a junction so CMake can find Visual Studio at the expected path:

```powershell
# Run PowerShell as Administrator, then:
New-Item -ItemType Junction -Path "C:\Program Files\Microsoft Visual Studio\2022" -Target "D:\Program Files\Microsoft Visual Studio\2022"
```

**Warning:** This creates a system-level junction. Only do this if you're comfortable with it.

### Option 4: Use the Wrapper Scripts

Use the provided scripts that automatically set the environment variable:

```powershell
# To run the app
.\run_windows.ps1

# To build
.\build_windows.ps1
```

## Verify Visual Studio Installation

Check if Visual Studio is installed correctly:

```powershell
Get-ChildItem "D:\Program Files\Microsoft Visual Studio\2022" | Select-Object Name
```

You should see `Community` or `Professional` folder.

## If Still Not Working

1. **Clean everything:**
   ```powershell
   flutter clean
   Remove-Item -Path "build" -Recurse -Force -ErrorAction SilentlyContinue
   ```

2. **Verify Visual Studio C++ tools are installed:**
   - Open Visual Studio Installer
   - Make sure "Desktop development with C++" workload is installed

3. **Try specifying the generator explicitly:**
   ```powershell
   $env:CMAKE_GENERATOR = "Visual Studio 17 2022"
   flutter run -d windows
   ```

## Notes

- The environment variable `CMAKE_GENERATOR_INSTANCE` needs to be set **before** running Flutter commands
- If you open a new terminal, you'll need to set the variable again
- To make it permanent, add it to your PowerShell profile or system environment variables

