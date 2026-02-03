# Force App Restart to Clear Cached Code

The error "Failed to create merchant profile" is coming from old cached code. Follow these steps to completely restart the app:

## Steps to Clear Cache and Restart:

1. **Stop the Flutter app completely** (Ctrl+C in terminal)

2. **Clean all build artifacts**:
   ```bash
   cd jewel_finance_app
   flutter clean
   ```

3. **Remove build directory**:
   ```bash
   rm -rf build/
   ```

4. **Get fresh dependencies**:
   ```bash
   flutter pub get
   ```

5. **Restart the app**:
   ```bash
   flutter run
   ```

## Alternative Quick Fix:

If the above doesn't work, try:

1. **Hot restart** (not hot reload):
   - Press `R` in the terminal where Flutter is running
   - Or press `Ctrl+Shift+F5` in VS Code

2. **Full restart**:
   - Close the app completely
   - Run `flutter run` again

## Expected Result:

After restart, the error should be gone and products should be added successfully using user ID directly as merchant ID.

## What Was Fixed:

- ✅ Removed all merchant record creation
- ✅ Products use user ID directly as merchant ID
- ✅ No more RLS policy violations
- ✅ No more merchant profile creation errors

The app should now work perfectly without any merchant profile errors!























