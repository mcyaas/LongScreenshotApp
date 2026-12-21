import AVFoundation
import UIKit

/// 从录制视频中提取关键帧
enum FrameExtractor {

    /// 从视频中按指定帧率提取 UIImage 数组
    static func extract(from url: URL, fps: Int = 8) -> [UIImage] {
        let asset = AVAsset(url: url)

        // 异步加载时长
        let semaphore = DispatchSemaphore(value: 0)
        var loadedDuration: Double = 0
        Task {
            do {
                let duration = try await asset.load(.duration)
                loadedDuration = CMTimeGetSeconds(duration)
            } catch {
                loadedDuration = 0
            }
            semaphore.signal()
        }
        semaphore.wait()

        guard loadedDuration > 0 else {
            print("[FrameExtractor] 无法获取视频时长")
            return []
        }

        let totalFrames = max(1, Int(loadedDuration * Double(fps)))
        let interval = CMTime(value: Int64(1000 / max(1, fps)), timescale: 1000)

        var frames: [UIImage] = []
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        // 限制最大提取分辨率，降低长图拼接时的内存占用
        let native = UIScreen.main.nativeBounds.size
        generator.maximumSize = native

        var times: [NSValue] = []
        for i in 0..<totalFrames {
            times.append(NSValue(time: CMTime(
                value: Int64(i) * interval.value,
                timescale: interval.timescale
            )))
        }

        // 同步提取避免回调死锁
        for timeValue in times {
            do {
                let cgImage = try generator.copyCGImage(
                    at: timeValue.timeValue,
                    actualTime: nil
                )
                frames.append(UIImage(cgImage: cgImage))
            } catch {
                // 跳过无法提取的帧
            }
        }

        print("[FrameExtractor] 提取完成: \(frames.count) / \(totalFrames) 帧")
        return frames
    }
}
