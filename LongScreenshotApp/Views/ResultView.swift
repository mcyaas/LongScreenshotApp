import SwiftUI

/// 拼接结果预览页面
struct ResultView: View {
    let image: UIImage
    let onBack: () -> Void
    var diagnosticText: String? = nil
    var debugFrameLabel: String? = nil
    var onExportFrames: (() -> Void)? = nil

    @State private var showSavedAlert = false
    @State private var showSaveFailedAlert = false

    private var dimensionText: String {
        let width = Int(image.size.width * image.scale)
        let height = Int(image.size.height * image.scale)
        return "\(width) × \(height) px"
    }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具栏
            HStack {
                Button(action: onBack) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Text("长图预览")
                    .font(.headline)

                Spacer()

                // 占位保持标题居中
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(.clear)
            }
            .padding()

            // 图片可缩放滚动
            ScrollView([.vertical, .horizontal]) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            }
            .background(Color(.systemGroupedBackground))

            // 尺寸信息
            Text(dimensionText)
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)

            // 配准诊断摘要（调试用）
            if let diagnosticText {
                Text(diagnosticText)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 2)
            }

            // 调试：导出本次采样帧
            if debugFrameLabel != nil {
                Button {
                    onExportFrames?()
                } label: {
                    Text("导出采样帧")
                        .font(.caption2)
                        .foregroundColor(.blue)
                        .padding(.top, 4)
                }
            }

            // 底部操作栏
            HStack(spacing: 40) {
                Button(action: { onBack() }) {
                    VStack(spacing: 4) {
                        Image(systemName: "arrow.left").font(.title3)
                        Text("返回").font(.caption)
                    }
                    .foregroundColor(.secondary)
                }

                Button(action: saveToPhotos) {
                    VStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.down.fill").font(.title3)
                        Text("保存").font(.caption)
                    }
                    .foregroundColor(.blue)
                }

                Button(action: share) {
                    VStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up.fill").font(.title3)
                        Text("分享").font(.caption)
                    }
                    .foregroundColor(.blue)
                }
            }
            .padding()
            .background(.regularMaterial)
        }
        .navigationBarHidden(true)
        .alert("已保存", isPresented: $showSavedAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("长图已保存到相册")
        }
        .alert("保存失败", isPresented: $showSaveFailedAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("图片可能过大，或相册权限不足，请重试")
        }
    }

    private func saveToPhotos() {
        ImageSaver.save(image: image) { success in
            if success {
                showSavedAlert = true
            } else {
                showSaveFailedAlert = true
            }
        }
    }

    private func share() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = windowScene.windows.first?.rootViewController else { return }
        let scaled = ImageResizer.scaledIfNeeded(image)
        // 传图片 Data，避免裸位图过大导致分享扩展崩溃
        let items: [Any]
        if let data = scaled.pngData() {
            items = [data]
        } else {
            items = [scaled]
        }
        let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
        activityVC.popoverPresentationController?.sourceView = root.view
        root.present(activityVC, animated: true)
    }
}
