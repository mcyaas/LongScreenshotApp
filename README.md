# 截长图 - iOS 长截图 App

## 本次改造内容（v1.1）

- 🎞️ **上传录屏生成长图**：从相册或「文件」App 选择一段录屏视频，自动提取帧、检测重叠、拼接为一张长图
- 🖼️ **黑边真实检测**：按画面亮度扫描四周近黑边缘，不再固定裁剪左右两侧
- 📐 **结果页显示尺寸**：预览页标注长图像素宽高
- ♻️ 录制与上传共用同一套帧提取 / 重叠检测 / 拼接管线

## 为什么原版无法跨 App 录屏

原版主程序调用的是 `RPScreenRecorder`（ReplayKit）。按苹果公开 API 行为：

- 主程序内的 `RPScreenRecorder` 通常只能采集当前前台 App 的画面；
- 跨 App 录制需要单独的 **Broadcast Upload Extension** 扩展目标，由控制中心发起，并需要对应 entitlement；
- 本项目原本没有扩展目标，自签 IPA 也不具备广播录制 entitlement，因此切到微信、Safari 等其他 App 后录不到画面。

这是架构与签名权限的限制，单纯改代码无法绕过。本版本改为「先用系统录屏，再回 App 上传视频拼接」的流程，绕开跨 App 采集问题。

## 使用流程

1. 打开 iPhone 控制中心，点「屏幕录制」，先录下目标 App 里慢慢滚动的内容；
2. 停止录制，视频会保存到系统相册；
3. 打开本 App，点「从相册选择录屏」（或「从文件选择视频」）；
4. App 自动提取帧、识别重叠区域并拼接成长图；
5. 预览长图，可保存到相册或直接分享。

## 项目结构

```
LongScreenshotApp/
├── App.swift                    # 应用入口
├── ContentView.swift            # 主容器（录制 / 相册 / 文件入口）
├── Recorder/
│   └── ScreenRecorder.swift     # ReplayKit 录制（仅当前页面，受限保留）
├── Stitcher/
│   ├── FrameExtractor.swift      # 视频帧提取（限最大分辨率，降低内存）
│   ├── OverlapDetector.swift     # Vision 重叠检测
│   └── ImageStitcher.swift       # CoreGraphics 拼接 + 黑边裁剪
├── Views/
│   ├── HomeView.swift            # 首页（上传 / 录制入口）
│   ├── ProcessingView.swift       # 处理进度
│   └── ResultView.swift          # 结果预览
├── Utils/
│   ├── ImageSaver.swift          # 保存到相册
│   └── VideoImporter.swift       # 选中视频写入临时文件
├── Info.plist
└── project.yml                   # XcodeGen 配置
```

## 编译与自签

### 方式一：GitHub Actions（沿用原流程）

1. 把本目录代码推送到 fork 仓库的 `master` 分支；
2. Actions 自动编译，在产物里下载 `LongScreenshotApp.ipa`；
3. 用 AltStore / Sideloadly / SideStore 等工具自签安装到 iPhone。

### 方式二：Mac 本地编译

```bash
brew install xcodegen
xcodegen generate
open LongScreenshotApp.xcodeproj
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
- 视频太长时帧数量大，拼接过程会占用较多内存，建议分段录屏、分段生成；
- 拼接结果对快速滑动、页面剧烈切换的画面效果有限，重叠检测可能偏移。
