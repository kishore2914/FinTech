#!/usr/bin/env python3
"""
Script to extract DMG file and copy SF Pro fonts to appropriate folders.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

def extract_with_py7zr(dmg_path, extract_dir):
    """Try to extract using py7zr library."""
    try:
        import py7zr
        with py7zr.SevenZipFile(str(dmg_path), mode='r') as archive:
            archive.extractall(path=str(extract_dir))
        return True
    except ImportError:
        pass
    except Exception as e:
        print(f"   py7zr extraction failed: {e}")
    return False

def extract_with_7zip(dmg_path, extract_dir):
    """Try to extract using 7-Zip command line."""
    try:
        # Try 7z command
        result = subprocess.run(
            ['7z', 'x', str(dmg_path), f'-o{extract_dir}', '-y'],
            capture_output=True,
            text=True
        )
        if result.returncode == 0:
            return True
    except FileNotFoundError:
        pass
    
    try:
        # Try 7za command
        result = subprocess.run(
            ['7za', 'x', str(dmg_path), f'-o{extract_dir}', '-y'],
            capture_output=True,
            text=True
        )
        if result.returncode == 0:
            return True
    except FileNotFoundError:
        pass
    
    return False

def find_font_files(root_dir):
    """Recursively find SF Pro font files."""
    font_files = {
        'display': [],
        'text': []
    }
    
    for root, dirs, files in os.walk(root_dir):
        for file in files:
            if file.endswith('.otf') or file.endswith('.ttf'):
                file_lower = file.lower()
                if 'display' in file_lower:
                    font_files['display'].append(os.path.join(root, file))
                elif 'text' in file_lower:
                    font_files['text'].append(os.path.join(root, file))
    
    return font_files

def copy_fonts(font_files, target_display_dir, target_text_dir):
    """Copy font files to target directories."""
    copied = {'display': [], 'text': []}
    
    # Copy Display fonts
    for font_path in font_files['display']:
        filename = os.path.basename(font_path)
        target_path = os.path.join(target_display_dir, filename)
        try:
            shutil.copy2(font_path, target_path)
            copied['display'].append(filename)
            print(f"✅ Copied: {filename} → SFProDisplay/")
        except Exception as e:
            print(f"❌ Error copying {filename}: {e}")
    
    # Copy Text fonts
    for font_path in font_files['text']:
        filename = os.path.basename(font_path)
        target_path = os.path.join(target_text_dir, filename)
        try:
            shutil.copy2(font_path, target_path)
            copied['text'].append(filename)
            print(f"✅ Copied: {filename} → SFProText/")
        except Exception as e:
            print(f"❌ Error copying {filename}: {e}")
    
    return copied

def main():
    script_dir = Path(__file__).parent
    dmg_path = script_dir / 'SF-Pro.dmg'
    extract_dir = script_dir / 'extracted'
    target_display_dir = script_dir / 'SFProDisplay'
    target_text_dir = script_dir / 'SFProText'
    
    # Create directories
    extract_dir.mkdir(exist_ok=True)
    target_display_dir.mkdir(exist_ok=True)
    target_text_dir.mkdir(exist_ok=True)
    
    # Check if already extracted
    if extract_dir.exists() and any(extract_dir.iterdir()):
        print(f"📂 Found existing extracted files in: {extract_dir}")
        print("   Using existing extraction...")
    elif dmg_path.exists():
        print(f"📦 Found DMG file: {dmg_path}")
        print(f"📂 Extracting to: {extract_dir}")
        
        # Try to extract with py7zr first, then 7-Zip
        print("\n🔍 Attempting to extract DMG file...")
        extracted = False
        
        # Try py7zr library
        if extract_with_py7zr(dmg_path, extract_dir):
            print("✅ Successfully extracted with py7zr!")
            extracted = True
        # Try 7-Zip command line
        elif extract_with_7zip(dmg_path, extract_dir):
            print("✅ Successfully extracted with 7-Zip!")
            extracted = True
        
        if not extracted:
            print("⚠️  Could not extract DMG automatically.")
            print("\n   Please extract the DMG file manually:")
            print("   1. Download 7-Zip from: https://www.7-zip.org/")
            print("   2. Install 7-Zip")
            print(f"   3. Right-click on {dmg_path}")
            print("   4. Select '7-Zip' → 'Extract Here' or 'Extract to SF-Pro/'")
            print("   5. If extracted to a different location, copy contents to:")
            print(f"      {extract_dir}")
            print("   6. Run this script again to copy fonts")
            print("\n   The script will automatically find fonts if you extract manually.")
            sys.exit(1)
    else:
        print(f"❌ Error: {dmg_path} not found!")
        print(f"   Please ensure SF-Pro.dmg is in: {script_dir}")
        sys.exit(1)
    
    # Find font files
    print("\n🔍 Searching for font files...")
    font_files = find_font_files(extract_dir)
    
    print(f"   Found {len(font_files['display'])} Display fonts")
    print(f"   Found {len(font_files['text'])} Text fonts")
    
    if not font_files['display'] and not font_files['text']:
        print("❌ No font files found in extracted DMG!")
        print(f"   Please check: {extract_dir}")
        sys.exit(1)
    
    # Copy fonts
    print("\n📋 Copying font files...")
    copied = copy_fonts(font_files, target_display_dir, target_text_dir)
    
    print(f"\n✅ Done! Copied {len(copied['display'])} Display fonts and {len(copied['text'])} Text fonts")
    print(f"\n📁 Fonts are now in:")
    print(f"   {target_display_dir}")
    print(f"   {target_text_dir}")

if __name__ == '__main__':
    main()

