#!/bin/bash
# BOULDER QUEST - Android Build Script
# Usage: ./build_android.sh [debug|release|aab]

set -e

PROJECT_DIR="/mnt/sdcard/oyun-projem/boulder_quest"
BUILD_DIR="$PROJECT_DIR/builds"
GODOT_BIN="godot"

# Renkli çıktı
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

mkdir -p "$BUILD_DIR"

echo -e "${GREEN}======================================${NC}"
echo -e "${GREEN}  BOULDER QUEST - Android Builder${NC}"
echo -e "${GREEN}======================================${NC}"

# Godot kontrolü
if ! command -v $GODOT_BIN &> /dev/null; then
    echo -e "${RED}Godot bulunamadı! PATH'e ekleyin.${NC}"
    exit 1
fi

# Export template kontrolü
echo -e "${YELLOW}Export template kontrol ediliyor...${NC}"
$GODOT_BIN --headless --version

# Build türü
BUILD_TYPE=${1:-debug}

case $BUILD_TYPE in
    debug)
        echo -e "${GREEN}Debug APK oluşturuluyor...${NC}"
        $GODOT_BIN --headless --export-debug "Android" "$BUILD_DIR/boulder_quest_debug.apk"
        echo -e "${GREEN}✓ Debug APK hazır: $BUILD_DIR/boulder_quest_debug.apk${NC}"
        ;;
    
    release)
        if [ ! -f "$PROJECT_DIR/boulder_quest.keystore" ]; then
            echo -e "${RED}Keystore bulunamadı!${NC}"
            echo "Önce keystore oluşturun:"
            echo "  keytool -genkey -v -keystore boulder_quest.keystore -alias boulderquest -keyalg RSA -keysize 2048 -validity 10000"
            exit 1
        fi
        
        read -s -p "Keystore şifresi: " KEYSTORE_PASS
        echo
        
        echo -e "${GREEN}Release APK oluşturuluyor...${NC}"
        $GODOT_BIN --headless --export-release "Android" "$BUILD_DIR/boulder_quest_release.apk" \
            --export-android-keystore-release="$PROJECT_DIR/boulder_quest.keystore" \
            --export-android-keystore-release-user=boulderquest \
            --export-android-keystore-release-password="$KEYSTORE_PASS"
        echo -e "${GREEN}✓ Release APK hazır: $BUILD_DIR/boulder_quest_release.apk${NC}"
        ;;
    
    aab)
        if [ ! -f "$PROJECT_DIR/boulder_quest.keystore" ]; then
            echo -e "${RED}Keystore bulunamadı!${NC}"
            exit 1
        fi
        
        read -s -p "Keystore şifresi: " KEYSTORE_PASS
        echo
        
        echo -e "${GREEN}Android App Bundle (AAB) oluşturuluyor...${NC}"
        $GODOT_BIN --headless --export-release "Android" "$BUILD_DIR/boulder_quest.aab" \
            --export-android-keystore-release="$PROJECT_DIR/boulder_quest.keystore" \
            --export-android-keystore-release-user=boulderquest \
            --export-android-keystore-release-password="$KEYSTORE_PASS"
        echo -e "${GREEN}✓ AAB hazır: $BUILD_DIR/boulder_quest.aab${NC}"
        ;;
    
    *)
        echo -e "${RED}Geçersiz argüman!${NC}"
        echo "Kullanım: $0 [debug|release|aab]"
        exit 1
        ;;
esac

# Dosya boyutu
if [ -f "$BUILD_DIR/boulder_quest_${BUILD_TYPE}.apk" ]; then
    SIZE=$(du -h "$BUILD_DIR/boulder_quest_${BUILD_TYPE}.apk" | cut -f1)
    echo -e "${GREEN}Dosya boyutu: $SIZE${NC}"
elif [ -f "$BUILD_DIR/boulder_quest.aab" ]; then
    SIZE=$(du -h "$BUILD_DIR/boulder_quest.aab" | cut -f1)
    echo -e "${GREEN}Dosya boyutu: $SIZE${NC}"
fi

echo -e "${GREEN}======================================${NC}"
echo -e "${GREEN}  Build tamamlandı!${NC}"
echo -e "${GREEN}======================================${NC}"