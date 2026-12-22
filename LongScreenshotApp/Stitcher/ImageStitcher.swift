import UIKit
import CoreGraphics

/// 将多帧图像按重叠量拼接成一张长图
class ImageStitcher {

    func stitch(frames: [UIImage], overlaps: [CGFloat]) -> UIImage? {
        guard !frames.isEmpty else { return nil }
        if frames.count == 1 { return frames[0] }

        // 画布宽度取所有帧的最大宽度，避免较宽的帧左侧被裁出画布
        let width = frames.map { $0.size.width }.max() ?? frames[0].size.width
        var totalHeight: CGFloat = frames[0].size.height
        for i in 0..<(frames.count - 1) {
            let overlap = min(overlaps[i], frames[i + 1].size.height)
            totalHeight += frames[i + 1].size.height - overlap
        }

        // 画布超高时整体等比压缩，避免超长位图造成内存压力，或写入相册、分享时失败
        let maxLongSide = ImageResizer.maxLongSide
        let minWidth = ImageResizer.minOutputWidth
        let scale = totalHeight > 0 ? min(1, maxLongSide / totalHeight) : 1
        var canvasWidth = width * scale
        var canvasHeight = totalHeight * scale
        // 宽度保底：压缩后宽度跌破下限，则宽度拉回下限，高度按比例还原
        if canvasWidth < minWidth, width > 0 {
            canvasWidth = minWidth
            canvasHeight = totalHeight * (minWidth / width)
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = frames[0].scale
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: canvasWidth, height: canvasHeight),
            format: format
        )

        let result = renderer.image { _ in
            var currentY: CGFloat = 0
            for i in 0..<frames.count {
                let frame = frames[i]
                let frameWidth = frame.size.width * scale
                let frameHeight = frame.size.height * scale
                // 帧宽不一致时水平居中
                let frameX = (canvasWidth - frameWidth) / 2
                frame.draw(in: CGRect(x: frameX, y: currentY, width: frameWidth, height: frameHeight))

                if i < frames.count - 1 {
                    let overlap = min(overlaps[i], frames[i + 1].size.height)
                    currentY += (frame.size.height - overlap) * scale
                }
            }
        }

        guard let trimmed = trimBlackBorders(result) else { return result }
        return ImageResizer.scaledIfNeeded(trimmed)
    }

    // MARK: - 黑边裁剪

    /// 仅裁掉四周纯黑（近黑）边缘，保留正常内容
    private func trimBlackBorders(_ image: UIImage?) -> UIImage? {
        guard let image = image, let cgImage = image.cgImage else { return image }

        let pixelWidth = CGFloat(cgImage.width)
        let pixelHeight = CGFloat(cgImage.height)

        // 缩到 1/8 做亮度采样，避免逐像素扫描大图
        let sampleScale: CGFloat = 8
        let sampleWidth = max(1, Int(pixelWidth / sampleScale))
        let sampleHeight = max(1, Int(pixelHeight / sampleScale))

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil,
                width: sampleWidth,
                height: sampleHeight,
                bitsPerComponent: 8,
                bytesPerRow: sampleWidth * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return image }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: CGFloat(sampleWidth), height: CGFloat(sampleHeight)))

        guard let rawPtr = context.data else { return image }
        let ptr = rawPtr.bindMemory(to: UInt8.self, capacity: sampleWidth * sampleHeight * 4)

        func rowHasContent(_ y: Int) -> Bool {
            for x in 0..<sampleWidth {
                let i = (y * sampleWidth + x) * 4
                let brightness = Int(ptr[i]) + Int(ptr[i + 1]) + Int(ptr[i + 2])
                if brightness > 60 { return true }
            }
            return false
        }

        func colHasContent(_ x: Int) -> Bool {
            for y in 0..<sampleHeight {
                let i = (y * sampleWidth + x) * 4
                let brightness = Int(ptr[i]) + Int(ptr[i + 1]) + Int(ptr[i + 2])
                if brightness > 60 { return true }
            }
            return false
        }

        var top = 0
        while top < sampleHeight && !rowHasContent(top) { top += 1 }
        var bottom = sampleHeight - 1
        while bottom > top && !rowHasContent(bottom) { bottom -= 1 }

        var left = 0
        while left < sampleWidth && !colHasContent(left) { left += 1 }
        var right = sampleWidth - 1
        while right > left && !colHasContent(right) { right -= 1 }

        // 整图都是黑边时不裁剪，避免输出空白
        guard top <= bottom, left <= right else { return image }

        let scaleX = pixelWidth / CGFloat(sampleWidth)
        let scaleY = pixelHeight / CGFloat(sampleHeight)
        let rect = CGRect(
            x: CGFloat(left) * scaleX,
            y: CGFloat(top) * scaleY,
            width: CGFloat(right - left + 1) * scaleX,
            height: CGFloat(bottom - top + 1) * scaleY
        )
            .intersection(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

        guard let cropped = cgImage.cropping(to: rect) else { return image }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }
}
