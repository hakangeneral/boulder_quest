#!/bin/bash
# BOULDER QUEST - Local PC Build Script (run on Windows/Linux/macOS with Godot 4.3)
# Usage: ./build_local.sh [debug|release]

set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$PROJECT_DIR/builds"
GODOT_BIN="godot"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

mkdir -p "$BUILD_DIR"

echo -e "${GREEN}======================================${NC}"
echo -e "${GREEN}  BOULDER QUEST - Local Builder${NC}"
echo -e "${GREEN}======================================${NC}"

# Check Godot
if ! command -v $GODOT_BIN &> /dev/null; then
    echo -e "${RED}Godot not found! Install Godot 4.3+ and add to PATH.${NC}"
    echo "Download: https://godotengine.org/download"
    exit 1
fi

# Verify Godot version
VERSION=$($GODOT_BIN --headless --version 2>/dev/null | head -1)
echo -e "${YELLOW}Using: $VERSION${NC}"

BUILD_TYPE=${1:-debug}

case $BUILD_TYPE in
    debug)
        echo -e "${GREEN}Building Debug APK...${NC}"
        $GODOT_BIN --headless --export-debug "Android" "$BUILD_DIR/boulder_quest_debug.apk"
        echo -e "${GREEN}✓ Debug APK: $BUILD_DIR/boulder_quest_debug.apk${NC}"
        ;;
    
    release)
        if [ ! -f "$PROJECT_DIR/boulder_quest.keystore" ]; then
            echo -e "${RED}Keystore not found!${NC}"
            echo "Create it first:"
            echo "  keytool -genkey -v -keystore boulder_quest.keystore -alias boulderquest -keyalg RSA -keysize 2048 -validity 10000"
            exit 1
        fi
        
        read -s -p "Keystore password: " KEYSTORE_PASS
        echo
        
        echo -e "${GREEN}Building Release APK...${NC}"
        $GODOT_BIN --headless --export-release "Android" "$BUILD_DIR/boulder_quest_release.apk" \
            --export-android-keystore-release="$PROJECT_DIR/boulder_quest.keystore" \
            --export-android-keystore-release-user=boulderquest \
            --export-android-keystore-release-password="$KEYSTORE_PASS"
        echo -e "${GREEN}✓ Release APK: $BUILD_DIR/boulder_quest_release.apk${NC}"
        ;;
    
    pc)
        echo -e "${GREEN}Building PC Export...${NC}"
        $GODOT_BIN --headless --export-release "PC" "$BUILD_DIR/boulder_quest_pc"
        echo -e "${GREEN}✓ PC Build: $BUILD_DIR/boulder_quest_pc${NC}"
        ;;
    
    *)
        echo -e "${RED}Invalid argument!${NC}"
        echo "Usage: $0 [debug|release|pc]"
        exit 1
        ;;
esac

# Show file size
if [ -f "$BUILD_DIR/boulder_quest_${BUILD_TYPE}.apk" ]; then
    SIZE=$(du -h "$BUILD_DIR/boulder_quest_${BUILD_TYPE}.apk" | cut -f1)
    echo -e "${GREEN}File size: $SIZE${NC}"
elif [ -f "$BUILD_DIR/boulder_quest_release.apk" ] && [ "$BUILD_TYPE" = "release" ]; then
    SIZE=$(du -h "$BUILD_DIR/boulder_quest_release.apk" | cut -f1)
    echo -e "${GREEN}File size: $SIZE${NC}"
fi

echo -e "${GREEN}======================================${NC}"
echo -e "${GREEN}  Build complete!${NC}"
echo -e "${GREEN}======================================${NC}"