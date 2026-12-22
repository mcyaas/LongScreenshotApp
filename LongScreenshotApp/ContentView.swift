import SwiftUI
import PhotosUI

struct ContentView: View {
    @State private var isProcessing = false
    @State private var processingProgress: Double = 0
    @State private var processingError: String?
    @State private var resultImage: UIImage?
    @State private var diagnosticText: String?
    @State private var debugFrameLabel: String?

    // 从相册选择的视频（PhotosPicker）
    @State private var pickedItem: PhotosPickerItem?
    // 从「文件」App 选择的视频
    @State private var showFileImporter = false
    // 历史长图页
    @State private var showHistory = false

    var body: some View {
        NavigationStack {
            Group {
                if isProcessing {
                    ProcessingView(progress: processingProgress, errorMessage: processingError)
                        .onTapGesture {
                            if processingError != nil { resetToHome() }
                        }
                } else if let image = resultImage {
                    ResultView(
                        image: image,
                        onBack: resetToHome,
                        diagnosticText: diagnosticText,
                        debugFrameLabel: debugFrameLabel,
                        onExportFrames: exportDebugFrames
                    )
                } else {
                    HomeView(
                        pickedItem: $pickedItem,
                        onPickFiles: { showFileImporter = true },
                        onShowHistory: { showHistory = true }
                    )
                }
            }
            .navigationDestination(isPresented: $showHistory) {
                HistoryView()
            }
            .onChange(of: pickedItem) { item in
                processPickedPhotosItem(item)
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.movie],
                allowsMultipleSelection: false
            ) { result in
                processImportedFile(result)
            }
        }
    }

    private func resetToHome() {
        isProcessing = false
        processingProgress = 0
        processingError = nil
        resultImage = nil
        diagnosticText = nil
        debugFrameLabel = nil
        pickedItem = nil
    }

    private func showError(_ message: String) {
        DispatchQueue.main.async {
            isProcessing = true
            processingError = message
        }
    }

    private func startProcessing(_ url: URL) {
        DispatchQueue.main.async {
            isProcessing = true
            processingProgress = 0
            processingError = nil
            processVideo(url: url)
        }
    }

    // MARK: - 相册选择

    private func processPickedPhotosItem(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    showError("无法读取所选视频")
                    return
                }
                let url = VideoImporter.writeTemporaryFile(data: data)
                startProcessing(url)
            } catch {
                showError("无法读取所选视频：" + error.localizedDescription)
            }
        }
    }

    // MARK: - 文件 App 选择

    private func processImportedFile(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let source = urls.first else { return }
            // 大文件读取放到后台队列，避免阻塞主线程
            DispatchQueue.global(qos: .userInitiated).async {
                let accessing = source.startAccessingSecurityScopedResource()
                defer {
                    if accessing { source.stopAccessingSecurityScopedResource() }
                }
                do {
                    let data = try Data(contentsOf: source)
                    let url = VideoImporter.writeTemporaryFile(data: data)
                    DispatchQueue.main.async { startProcessing(url) }
                } catch {
                    DispatchQueue.main.async {
                        showError("无法读取所选文件：" + error.localizedDescription)
                    }
                }
            }
        case .failure(let error):
            showError("选择文件失败：" + error.localizedDescription)
        }
    }

    // MARK: - 调试帧导出

    private func exportDebugFrames() {
        guard let label = debugFrameLabel else { return }
        let urls = DebugFrameStore.frameURLs(label: label)
        guard !urls.isEmpty else { return }
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = windowScene.windows.first?.rootViewController else { return }
        let activityVC = UIActivityViewController(activityItems: urls, applicationActivities: nil)
        activityVC.popoverPresentationController?.sourceView = root.view
        root.present(activityVC, animated: true)
    }

    // MARK: - 视频拼接

    private func processVideo(url: URL) {
        DispatchQueue.global(qos: .userInitiated).async {
            // 无论成功失败，退出前清理临时文件
            defer { try? FileManager.default.removeItem(at: url) }

            // Step 1: 提取帧 (0% -> 25%)
            DispatchQueue.main.async { processingProgress = 0.05 }
            let frames = FrameExtractor.extract(from: url, fps: 4)
            guard !frames.isEmpty else {
                DispatchQueue.main.async {
                    processingError = "未能从视频中提取到有效帧"
                }
                return
            }

            // 调试：落盘本次采样帧，供导出原始帧离线分析
            let frameLabel = DebugFrameStore.save(frames: frames)
            DebugFrameStore.clear(except: frameLabel)

            // Step 2: 检测重叠 (25% -> 50%)
            DispatchQueue.main.async { processingProgress = 0.3 }
            let detector = OverlapDetector()
            let overlaps = detector.findAllOverlaps(in: frames)
            let summary = detector.diagnosticSummary(frameCount: frames.count)

            // Step 3: 拼接 (50% -> 85%)
            DispatchQueue.main.async { processingProgress = 0.55 }
            let stitcher = ImageStitcher()
            let result = stitcher.stitch(frames: frames, overlaps: overlaps, fixedTop: detector.fixedTopInset)

            // Step 4: 完成 (85% -> 100%)
            DispatchQueue.main.async { processingProgress = 0.9 }

            DispatchQueue.main.async {
                if let finalImage = result {
                    HistoryStore.add(image: finalImage, sourceName: summary)
                    diagnosticText = summary
                    debugFrameLabel = frameLabel
                    isProcessing = false
                    resultImage = finalImage
                } else {
                    processingError = "图像拼接失败"
                }
            }
        }
    }
}
