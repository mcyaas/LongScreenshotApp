import SwiftUI
import PhotosUI

struct HomeView: View {
    let isRecording: Bool
    @Binding var pickedItem: PhotosPickerItem?
    let onStart: () -> Void
    let onStop: () -> Void
    let onPickFiles: () -> Void

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 28) {
                // 图标
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.1))
                        .frame(width: 110, height: 110)

                    Image(systemName: "photo.stack")
                        .font(.system(size: 44))
                        .foregroundColor(.blue)
                }
                .padding(.top, 24)

                // 标题
                VStack(spacing: 8) {
                    Text("截长图")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("上传一段录屏，自动拼接成一张长图")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }

                // 上传入口
                VStack(spacing: 14) {
                    PhotosPicker(
                        selection: $pickedItem,
                        matching: .videos,
                        photoLibrary: .shared()
                    ) {
                        PickerButton(
                            icon: "photo.on.rectangle",
                            title: "从相册选择录屏",
                            subtitle: "系统录屏保存在相册后从这里选",
                            style: .primary
                        )
                    }

                    Button(action: onPickFiles) {
                        PickerButton(
                            icon: "folder",
                            title: "从文件选择视频",
                            subtitle: "支持「文件」App 中的本地视频",
                            style: .secondary
                        )
                    }
                }
                .padding(.horizontal, 24)

                // 本机录制（受限）
                VStack(spacing: 12) {
                    Divider()
                        .padding(.horizontal, 24)

                    Button(action: {
                        if isRecording { onStop() } else { onStart() }
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: isRecording ? "stop.fill" : "record.circle")
                                .font(.title2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isRecording ? "停止录制" : "本机屏幕录制")
                                    .font(.title3)
                                    .fontWeight(.semibold)
                                Text(isRecording ? "录制中，点击停止" : "受系统限制，通常只能录制当前页面")
                                    .font(.caption2)
                                    .foregroundColor(.white.opacity(0.85))
                            }
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(isRecording ? Color.red : Color.gray)
                        .clipShape(Capsule())
                    }

                    if isRecording {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 8, height: 8)
                                .modifier(PulseAnimation())
                            Text("录制中")
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                    }
                }

                // 使用说明
                VStack(spacing: 6) {
                    Text("使用方法")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    Text("先用系统自带录屏，切到目标 App 慢慢滚动；\n停止后回到本 App，选刚录的视频即可拼接长图。")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
                .padding(.bottom, 30)
            }
        }
        .background(Color(.systemGroupedBackground))
    }
}

/// 选择入口按钮
struct PickerButton: View {
    enum Style {
        case primary, secondary
    }

    let icon: String
    let title: String
    let subtitle: String
    let style: Style

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(style == .primary ? .white : .blue)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(style == .primary ? .white : .primary)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(style == .primary ? .white.opacity(0.85) : .secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(style == .primary ? Color.blue : Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// 录制中脉冲动画
struct PulseAnimation: ViewModifier {
    @State private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .opacity(scale)
            .animation(.easeInOut(duration: 0.8).repeatForever(), value: scale)
            .onAppear { scale = 0.3 }
    }
}
