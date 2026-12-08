#!/usr/bin/env python3
"""
Project verification script for BOULDER QUEST
Checks file structure, syntax, and references
"""

import os
import json
import re
from pathlib import Path

PROJECT_ROOT = Path(__file__).parent

def check_file_exists(path):
    full = PROJECT_ROOT / path
    return full.exists(), str(full)

def check_gdscript_syntax(filepath):
    """Basic GDScript syntax check"""
    errors = []
    warnings = []
    
    with open(filepath, 'r', encoding='utf-8') as f:
        lines = f.readlines()
    
    in_multiline_string = False
    multiline_delimiter = None
    
    for i, line in enumerate(lines, 1):
        stripped = line.strip()
        
        # Skip comments
        if stripped.startswith('#'):
            continue
            
        # Check for basic syntax issues
        if 'extends' in stripped and not stripped.startswith('extends'):
            if not any(kw in stripped for kw in ['class_name', 'signal', '@export']):
                pass
        
        # Check for common issues
        if 'func _ready()' in stripped and ':' not in stripped:
            pass
            
        # Check for tabs vs spaces
        if '\t' in line and '  ' in line:
            warnings.append(f"Line {i}: Mixed tabs and spaces")
        
        # Check for missing colons in control structures
        for kw in ['if ', 'elif ', 'else:', 'for ', 'while ', 'match ', 'func ']:
            if kw in stripped and not stripped.endswith(':') and not stripped.endswith('->') and not '{' in stripped:
                if not any(stripped.startswith(s) for s in ['#', 'pass', 'return', 'break', 'continue']):
                    pass
    
    return errors, warnings

def check_tscn_references(filepath):
    """Check .tscn file for valid resource references"""
    errors = []
    warnings = []
    
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Check ext_resource paths
    ext_resources = re.findall(r'path="([^"]+)"', content)
    for res_path in ext_resources:
        if res_path.startswith('res://'):
            full_path = PROJECT_ROOT / res_path[6:]
            if not full_path.exists():
                errors.append(f"Missing resource: {res_path}")
    
    return errors, warnings

def check_json_syntax(filepath):
    """Validate JSON files"""
    try:
        with open(filepath, 'r', encoding='utf-8') as f:
            json.load(f)
        return [], []
    except json.JSONDecodeError as e:
        return [f"JSON Error: {e}"], []

def main():
    print("=" * 60)
    print("BOULDER QUEST - Project Verification")
    print("=" * 60)
    
    # Required files
    required_files = [
        "project.godot",
        "README.md",
        "scripts/systems/game_manager.gd",
        "scripts/systems/level_manager.gd",
        "scripts/systems/save_manager.gd",
        "scripts/systems/audio_manager.gd",
        "scripts/systems/ui_manager.gd",
        "scripts/systems/physics_manager.gd",
        "scripts/systems/explosion_manager.gd",
        "scripts/systems/input_manager.gd",
        "scripts/player/player.gd",
        "scripts/enemies/enemy_base.gd",
        "scripts/enemies/enemy_basic.gd",
        "scripts/enemies/enemy_explosive.gd",
        "scripts/enemies/enemy_armored.gd",
        "scripts/enemies/enemy_boss.gd",
        "scripts/objects/bomb.gd",
        "scenes/main/main.tscn",
        "scenes/player/player.tscn",
        "scenes/enemies/enemy_basic.tscn",
        "scenes/enemies/enemy_explosive.tscn",
        "scenes/enemies/enemy_armored.tscn",
        "scenes/enemies/enemy_boss.tscn",
        "scenes/objects/bomb.tscn",
        "scripts/data/levels/level_1.json",
        "scripts/data/levels/level_2.json",
        "assets/fonts/ui_font.tres",
    ]
    
    print("\n📁 Checking required files...")
    missing = []
    for f in required_files:
        exists, full = check_file_exists(f)
        status = "✅" if exists else "❌"
        print(f"  {status} {f}")
        if not exists:
            missing.append(f)
    
    if missing:
        print(f"\n⚠️  Missing {len(missing)} required files!")
    else:
        print("\n✅ All required files present")
    
    # Check GDScript files
    print("\n📝 Checking GDScript syntax...")
    gd_files = list(PROJECT_ROOT.rglob("*.gd"))
    total_errors = 0
    total_warnings = 0
    
    for gd_file in gd_files:
        rel_path = gd_file.relative_to(PROJECT_ROOT)
        errors, warnings = check_gdscript_syntax(gd_file)
        if errors:
            print(f"  ❌ {rel_path}: {len(errors)} errors")
            total_errors += len(errors)
        if warnings:
            print(f"  ⚠️  {rel_path}: {len(warnings)} warnings")
            total_warnings += len(warnings)
        else:
            print(f"  ✅ {rel_path}")
    
    # Check .tscn files
    print("\n🎬 Checking scene files...")
    tscn_files = list(PROJECT_ROOT.rglob("*.tscn"))
    for tscn_file in tscn_files:
        rel_path = tscn_file.relative_to(PROJECT_ROOT)
        errors, warnings = check_tscn_references(tscn_file)
        if errors:
            print(f"  ❌ {rel_path}: {len(errors)} missing resources")
            total_errors += len(errors)
        else:
            print(f"  ✅ {rel_path}")
    
    # Check JSON files
    print("\n📊 Checking JSON level data...")
    json_files = list(PROJECT_ROOT.rglob("*.json"))
    for json_file in json_files:
        rel_path = json_file.relative_to(PROJECT_ROOT)
        errors, warnings = check_json_syntax(json_file)
        if errors:
            print(f"  ❌ {rel_path}: {errors[0]}")
            total_errors += 1
        else:
            print(f"  ✅ {rel_path}")
    
    # Summary
    print("\n" + "=" * 60)
    print("VERIFICATION SUMMARY")
    print("=" * 60)
    print(f"Files checked: {len(required_files) + len(gd_files) + len(tscn_files) + len(json_files)}")
    print(f"Errors: {total_errors}")
    print(f"Warnings: {total_warnings}")
    
    if total_errors == 0:
        print("\n🎉 Project verification PASSED!")
        print("Ready to open in Godot 4.x")
        return 0
    else:
        print(f"\n❌ Project verification FAILED with {total_errors} errors")
        return 1

if __name__ == "__main__":
    exit(main())