#!/bin/bash
# iOS 录屏长图 App 构建脚本
# 在 Mac 上运行此脚本以编译项目

set -e

PROJECT_NAME="ScreenLong"
SCHEME_NAME="ScreenLong"
CONFIGURATION="Release"

echo "=== 创建 Xcode 项目 ==="

# 从 base64 解码 App 图标（仓库不提交 PNG）
ICON_SRC="scripts/AppIcon-1024.png.b64"
ICON_DST="LongScreenshotApp/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
if [ -f "$ICON_SRC" ] && [ ! -f "$ICON_DST" ]; then
    echo "解码 App 图标..."
    base64 -D -i "$ICON_SRC" -o "$ICON_DST"
fi

# 使用 xcodegen 生成 xcodeproj（需要安装 xcodegen）
if command -v xcodegen &> /dev/null; then
    echo "使用 XcodeGen 生成项目..."
    xcodegen generate
    xcodebuild -project "${PROJECT_NAME}.xcodeproj" \
               -scheme "${SCHEME_NAME}" \
               -configuration "${CONFIGURATION}" \
               -sdk iphoneos \
               -archivePath "build/${PROJECT_NAME}.xcarchive" \
               archive
    echo "✅ 构建完成: build/${PROJECT_NAME}.xcarchive"
else
    echo "请安装 XcodeGen: brew install xcodegen"
    echo "或手动在 Xcode 中创建项目并导入以下源文件:"
    find LongScreenshotApp -name "*.swift"
fi
