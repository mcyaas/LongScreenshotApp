import UIKit
import Foundation

/// 调试用采样帧存取：把拼接前提取的帧序列落盘，便于导出原始帧离线分析配准
enum DebugFrameStore {

    private static let rootName = "DebugFrames"

    private static var rootDir: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent(rootName)
    }

    /// 保存一帧序列，返回会话标识（目录名）；失败返回 nil
    @discardableResult
    static func save(frames: [UIImage]) -> String? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let label = formatter.string(from: Date())

        let dir = rootDir.appendingPathComponent(label)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            for (index, frame) in frames.enumerated() {
                guard let data = frame.pngData() else { continue }
                let name = String(format: "frame_%03d.png", index + 1)
                try data.write(to: dir.appendingPathComponent(name))
            }
            return label
        } catch {
            return nil
        }
    }

    /// 取某会话全部帧文件 URL，按文件名排序
    static func frameURLs(label: String) -> [URL] {
        let dir = rootDir.appendingPathComponent(label)
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else {
            return []
        }
        return names.sorted().map { dir.appendingPathComponent($0) }
    }

    /// 清理除指定会话外的旧调试帧，避免长期占用沙盒空间
    static func clear(except label: String?) {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: rootDir.path) else {
            return
        }
        for name in names where name != label {
            try? FileManager.default.removeItem(at: rootDir.appendingPathComponent(name))
        }
    }
}
