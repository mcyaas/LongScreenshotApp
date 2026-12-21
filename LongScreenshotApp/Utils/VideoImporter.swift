import Foundation

/// 把选中的视频数据写入临时目录，返回本地文件 URL
enum VideoImporter {

    /// 写入临时视频文件（后缀固定为 .mp4，供 AVAsset / AVAssetImageGenerator 读取）
    static func writeTemporaryFile(data: Data, fileExtension: String = "mp4") -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("picked_\(UUID().uuidString)")
            .appendingPathExtension(fileExtension)
        try? data.write(to: url)
        return url
    }
}
