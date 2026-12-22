import UIKit
import Photos

/// 图片保存到相册
enum ImageSaver {
    /// 强引用持有完成回调代理，避免局部对象在保存回调前被释放
    /// 仅在主线程读写，避免并发竞态
    private static var retainedProxies = Set<ImageSaverProxy>()

    /// 保存 UIImage 到相册
    /// - Parameters:
    ///   - image: 要保存的图片
    ///   - completion: 完成回调，success 表示是否成功
    static func save(image: UIImage, completion: @escaping (Bool) -> Void) {
        // 请求相册权限
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            DispatchQueue.main.async {
                guard status == .authorized || status == .limited else {
                    completion(false)
                    return
                }

                // 超大图先缩到安全尺寸，避免写入相册失败
                let scaled = ImageResizer.scaledIfNeeded(image)

                // UIImageWriteToSavedPhotosAlbum 需要 target-action 回调
                let saver = ImageSaverProxy()
                saver.completion = { success in
                    retainedProxies.remove(saver)
                    completion(success)
                }
                retainedProxies.insert(saver)

                UIImageWriteToSavedPhotosAlbum(
                    scaled,
                    saver,
                    #selector(ImageSaverProxy.image(_:didFinishSavingWithError:contextInfo:)),
                    nil
                )
            }
        }
    }
}

/// UIImageWriteToSavedPhotosAlbum 的代理对象
private class ImageSaverProxy: NSObject {
    var completion: ((Bool) -> Void)?

    @objc func image(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer?) {
        completion?(error == nil)
        completion = nil
    }
}
