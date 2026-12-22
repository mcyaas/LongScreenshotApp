# 录屏长图（ScreenLong）

## 功能

- 🎞️ **上传录屏生成长图**：从相册或「文件」App 选择一段录屏视频，自动提取帧、检测重叠、拼接为一张长图
- 🖼️ **黑边真实检测**：按画面亮度扫描四周近黑边缘，不再固定裁剪左右两侧
- 📐 **结果页显示尺寸**：预览页标注长图像素宽高
- 🎨 **自带 App 图标**：Assets.xcassets 内置 AppIcon 与 AccentColor

## 关于跨 App 录屏

本版本不内置屏幕录制功能。系统层面，主程序内的 `RPScreenRecorder` 通常只能采集当前前台 App 画面；跨 App 录制需要 Broadcast Upload Extension 扩展目标与对应 entitlement，自签包一般不具备。

因此流程是：先用系统自带录屏，再回到本 App 上传视频拼接长图。

## 使用流程

1. 打开 iPhone 控制中心，点「屏幕录制」，录下目标 App 里慢慢滚动的内容；
2. 停止录制，视频保存到系统相册；
3. 打开本 App，点「从相册选择录屏」（或「从文件选择视频」）；
4. App 自动提取帧、识别重叠区域并拼接成长图；
5. 预览长图，可保存到相册或直接分享。

## 项目结构

```
LongScreenshotApp/
├── App.swift                    # 应用入口
├── ContentView.swift            # 主容器（相册 / 文件入口）
├── Assets.xcassets/              # AppIcon、AccentColor
├── Stitcher/
│   ├── FrameExtractor.swift      # 视频帧提取（限最大分辨率，降低内存）
│   ├── OverlapDetector.swift     # Vision 重叠检测
│   └── ImageStitcher.swift       # CoreGraphics 拼接 + 黑边裁剪
├── Views/
│   ├── HomeView.swift            # 首页（上传入口）
│   ├── ProcessingView.swift      # 处理进度
│   └── ResultView.swift          # 结果预览
├── Utils/
│   ├── ImageSaver.swift           # 保存到相册
│   └── VideoImporter.swift        # 选中视频写入临时文件
├── Info.plist
└── project.yml                    # XcodeGen 配置（target: ScreenLong）
```

## 编译与自签

### 方式一：GitHub Actions（沿用原流程）

1. 把代码推送到 fork 仓库的 `master` 分支；
2. Actions 自动编译，在产物里下载 `ScreenLong.ipa`；
3. 用 AltStore / Sideloadly / SideStore 等工具自签安装到 iPhone。

### 方式二：Mac 本地编译

```bash
brew install xcodegen
base64 -D -i scripts/AppIcon-1024.png.b64 -o LongScreenshotApp/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
xcodegen generate
open ScreenLong.xcodeproj
# 在 Xcode 中选择 Signing Team 并 Build
```

## 技术栈与适配

| 组件 | 技术 |
|------|------|
| UI | SwiftUI（iOS 16.0+） |
| 视频选择 | PhotosUI（PhotosPicker）、UIDocumentPicker |
| 视频处理 | AVFoundation |
| 图像配准 | Vision（VNTranslationalImageRegistrationRequest） |
| 图像合成 | CoreGraphics / UIGraphicsImageRenderer |

## 使用建议

- 录屏时滚动速度尽量均匀、缓慢，相邻画面留出重叠区域，拼接成功率更高；
- 单段视频最多提取 120 帧，过长视频会按时间均分抽样，建议分段录屏、分段生成；
- 拼接结果对快速滑动、页面剧烈切换的画面效果有限，重叠检测可能偏移。
