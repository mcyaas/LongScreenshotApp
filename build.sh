#!/bin/bash
# iOS 录屏长图 App 构建脚本
# 在 Mac 上运行此脚本以编译项目

set -e

PROJECT_NAME="ScreenLong"
SCHEME_NAME="ScreenLong"
CONFIGURATION="Release"

echo "=== 创建 Xcode 项目 ==="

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
