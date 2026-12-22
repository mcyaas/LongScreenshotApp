import UIKit

/// 图片尺寸安全缩放工具
enum ImageResizer {

    /// 长图最长边的工程保守上限（像素）。
    /// 超出则等比缩小，保证图片能写入相册，并能通过分享扩展传递。
    static let maxLongSide: CGFloat = 12000

    /// 输出长图的最小宽度（像素）。等比压缩后若宽度低于此值，宽度保底到该值。
    static let minOutputWidth: CGFloat = 1080

    /// 若图片最长边超过上限，等比缩小到上限以内；缩小后宽度不低于 `minOutputWidth`。
    static func scaledIfNeeded(_ image: UIImage, maxLongSide: CGFloat = maxLongSide) -> UIImage {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxLongSide, longest > 0 else { return image }

        var scale = maxLongSide / longest
        var targetWidth = pixelWidth * scale
        var targetHeight = pixelHeight * scale

        // 宽度保底：等比压缩后宽度跌破下限，则宽度拉回下限，高度按比例还原
        if targetWidth < minOutputWidth, pixelWidth > 0 {
            targetWidth = minOutputWidth
            targetHeight = pixelHeight * (minOutputWidth / pixelWidth)
            scale = minOutputWidth / pixelWidth
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: targetWidth, height: targetHeight),
            format: format
        )
        return renderer.image { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
        }
    }
}
