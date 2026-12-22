import AVFoundation
import UIKit

/// 从录制视频中提取关键帧
enum FrameExtractor {

    /// 单次提取的最大帧数，超出后按时间间隔抽样，控制内存占用
    static let maxFrameCount = 120
    /// 帧画面长边上限（像素），超过则等比缩小
    static let maxLongSide: CGFloat = 1280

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

        let requestedFrames = max(1, Int(loadedDuration * Double(fps)))
        let totalFrames = min(Self.maxFrameCount, requestedFrames)

        var frames: [UIImage] = []
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        // 限制最大提取分辨率，降低长图拼接时的内存占用
        let native = UIScreen.main.nativeBounds.size
        let nativeLongSide = max(native.width, native.height)
        if nativeLongSide > Self.maxLongSide {
            let scale = Self.maxLongSide / nativeLongSide
            generator.maximumSize = CGSize(width: native.width * scale,
                                           height: native.height * scale)
        } else {
            generator.maximumSize = native
        }

        // 按总帧数均分时间点，避免长视频帧数超出上限
        let timescale: Int32 = 1000
        var times: [NSValue] = []
        for i in 0..<totalFrames {
            let seconds = totalFrames == 1 ? 0 : loadedDuration * Double(i) / Double(totalFrames - 1)
            times.append(NSValue(time: CMTime(seconds: seconds, preferredTimescale: timescale)))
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
