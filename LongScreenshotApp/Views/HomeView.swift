import SwiftUI
import PhotosUI

struct HomeView: View {
    @Binding var pickedItem: PhotosPickerItem?
    let onPickFiles: () -> Void
    let onShowHistory: () -> Void

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 32) {
                Spacer(minLength: 70)

                // 图标
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.1))
                        .frame(width: 124, height: 124)

                    Image(systemName: "photo.stack")
                        .font(.system(size: 50))
                        .foregroundColor(.blue)
                }

                // 标题
                VStack(spacing: 10) {
                    Text("录屏长图")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("上传一段录屏，自动拼接成一张长图")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }

                // 上传入口
                VStack(spacing: 16) {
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

                    Button(action: onShowHistory) {
                        PickerButton(
                            icon: "clock.arrow.circlepath",
                            title: "历史长图",
                            subtitle: "查看之前拼接保存的长图",
                            style: .secondary
                        )
                    }
                }
                .padding(.horizontal, 24)

                Spacer(minLength: 50)
            }
            .frame(maxWidth: .infinity)
        }
        .navigationBarHidden(true)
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
