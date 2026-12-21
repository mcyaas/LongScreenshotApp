import SwiftUI
import PhotosUI

struct ContentView: View {
    @EnvironmentObject var recorder: ScreenRecorder

    @State private var isProcessing = false
    @State private var processingProgress: Double = 0
    @State private var processingError: String?
    @State private var resultImage: UIImage?

    @State private var showRecorderAlert = false
    @State private var recorderAlertMessage = ""

    // 从相册选择的视频（PhotosPicker）
    @State private var pickedItem: PhotosPickerItem?
    // 从「文件」App 选择的视频
    @State private var showFileImporter = false

    var body: some View {
        NavigationStack {
            Group {
                if isProcessing {
                    ProcessingView(progress: processingProgress, errorMessage: processingError)
                        .onTapGesture {
                            if processingError != nil { resetToHome() }
                        }
                } else if let image = resultImage {
                    ResultView(image: image, onBack: resetToHome)
                } else {
                    HomeView(
                        isRecording: recorder.isRecording,
                        pickedItem: $pickedItem,
                        onStart: {
                            recorder.startRecording()
                            if let err = recorder.errorMessage {
                                recorderAlertMessage = err
                                showRecorderAlert = true
                            }
                        },
                        onStop: {
                            recorder.stopRecording { videoURL in
                                guard let url = videoURL else {
                                    showError(recorder.errorMessage ?? "录制失败，未获取到视频文件")
                                    return
                                }
                                startProcessing(url)
                            }
                        },
                        onPickFiles: { showFileImporter = true }
                    )
                }
            }
            .navigationBarHidden(true)
            .alert("录制失败", isPresented: $showRecorderAlert) {
                Button("确定", role: .cancel) {
                    recorder.errorMessage = nil
                }
            } message: {
                Text(recorderAlertMessage)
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
                showError("无法读取所选视频：\(error.localizedDescription)")
            }
        }
    }

    // MARK: - 文件 App 选择

    private func processImportedFile(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let source = urls.first else { return }
            let accessing = source.startAccessingSecurityScopedResource()
            defer {
                if accessing { source.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: source)
                let url = VideoImporter.writeTemporaryFile(data: data)
                startProcessing(url)
            } catch {
                showError("无法读取所选文件：\(error.localizedDescription)")
            }
        case .failure(let error):
            showError("选择文件失败：\(error.localizedDescription)")
        }
    }

    // MARK: - 视频拼接（录制与上传共用）

    private func processVideo(url: URL) {
        DispatchQueue.global(qos: .userInitiated).async {
            // Step 1: 提取帧 (0% -> 25%)
            DispatchQueue.main.async { processingProgress = 0.05 }
            let frames = FrameExtractor.extract(from: url, fps: 8)
            guard !frames.isEmpty else {
                DispatchQueue.main.async {
                    processingError = "未能从视频中提取到有效帧"
                }
                return
            }

            // Step 2: 检测重叠 (25% -> 50%)
            DispatchQueue.main.async { processingProgress = 0.3 }
            let detector = OverlapDetector()
            let overlaps = detector.findAllOverlaps(in: frames)

            // Step 3: 拼接 (50% -> 85%)
            DispatchQueue.main.async { processingProgress = 0.55 }
            let stitcher = ImageStitcher()
            let result = stitcher.stitch(frames: frames, overlaps: overlaps)

            // Step 4: 完成 (85% -> 100%)
            DispatchQueue.main.async { processingProgress = 0.9 }
            try? FileManager.default.removeItem(at: url)

            DispatchQueue.main.async {
                if let finalImage = result {
                    isProcessing = false
                    resultImage = finalImage
                } else {
                    processingError = "图像拼接失败"
                }
            }
        }
    }
}
