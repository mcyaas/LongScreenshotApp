import UIKit

/// 图片尺寸安全缩放工具
enum ImageResizer {

    /// 长图最长边的工程保守上限（像素）。
    /// 超出则等比缩小，保证图片能写入相册，并能通过分享扩展传递。
    static let maxLongSide: CGFloat = 12000

    /// 若图片最长边超过上限，等比缩小到上限以内；否则返回原图。
    static func scaledIfNeeded(_ image: UIImage, maxLongSide: CGFloat = maxLongSide) -> UIImage {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxLongSide, longest > 0 else { return image }

        let scale = maxLongSide / longest
        let targetWidth = pixelWidth * scale
        let targetHeight = pixelHeight * scale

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
