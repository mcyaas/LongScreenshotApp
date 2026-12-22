import UIKit
import Vision

/// 一对相邻帧的配准诊断信息
struct OverlapSample {
    let index: Int
    let frameHeight: CGFloat
    /// 配准原始 Y 平移（带符号）；nil 表示未取得有效配准结果
    let ty: CGFloat?
    /// 最终采纳的重叠像素数
    let overlap: CGFloat
    /// 是否走保守回退
    let usedFallback: Bool
}

/// 使用 Vision 框架检测相邻帧之间的重叠区域
class OverlapDetector {

    /// 最近一次检测的逐对诊断样本
    private(set) var samples: [OverlapSample] = []

    /// 对全部帧序列计算重叠量
    func findAllOverlaps(in frames: [UIImage]) -> [CGFloat] {
        samples.removeAll()
        guard frames.count > 1 else { return [] }

        var overlaps: [CGFloat] = []
        for i in 0..<(frames.count - 1) {
            let result = findOverlap(top: frames[i], bottom: frames[i + 1])
            overlaps.append(result.overlap)
            samples.append(OverlapSample(
                index: i,
                frameHeight: frames[i].size.height,
                ty: result.ty,
                overlap: result.overlap,
                usedFallback: result.usedFallback
            ))
        }
        return overlaps
    }

    /// 生成诊断摘要，供结果页与历史备注展示
    func diagnosticSummary(frameCount: Int) -> String {
        guard !samples.isEmpty else { return "无配对样本" }
        let registered = samples.filter { !$0.usedFallback }.count
        let avgOverlap = samples.reduce(0.0) { $0 + $1.overlap } / CGFloat(samples.count)
        let baseH = samples.first?.frameHeight ?? 1
        let ratio = Int((avgOverlap / baseH) * 100)
        let tys = samples.compactMap { $0.ty }
        let tyRange: String
        if let minTy = tys.min(), let maxTy = tys.max() {
            tyRange = "\(Int(minTy))~\(Int(maxTy))"
        } else {
            tyRange = "无"
        }
        return "帧 \(frameCount)｜配对 \(samples.count)｜配准 \(registered)/\(samples.count)｜平均重叠 \(ratio)%｜ty \(tyRange)"
    }

    // MARK: - 单对检测

    private func findOverlap(top topImage: UIImage, bottom bottomImage: UIImage) -> (overlap: CGFloat, ty: CGFloat?, usedFallback: Bool) {
        guard let topCG = topImage.cgImage, let bottomCG = bottomImage.cgImage else {
            let fb = fallbackOverlap(top: topImage)
            return (fb, nil, true)
        }

        // 参考图取上一帧底部条带，浮动图取下一帧顶部条带
        guard let referenceCrop = cropBottom(topCG, ratio: 0.6),
              let floatingCrop = cropTop(bottomCG, ratio: 0.6) else {
            let fb = fallbackOverlap(top: topImage)
            return (fb, nil, true)
        }

        // 按官方样例：handler 放参考图，targeted 放浮动图
        let request = VNTranslationalImageRegistrationRequest(targetedCGImage: floatingCrop, orientation: .up)
        let handler = VNImageRequestHandler(cgImage: referenceCrop, options: [:])

        let frameH = CGFloat(topCG.height)
        do {
            try handler.perform([request])
            if let result = request.results?.first {
                let ty = result.alignmentTransform.ty
                // 取绝对值，兼容上滑与下滑两种方向
                let displacement = abs(ty)
                // 位移越出一帧高度视为不可信，回退保守估算
                if displacement <= frameH {
                    // 重叠 = 帧高 - 单帧位移；该换算关系待真机数据标定
                    let overlap = max(0, min(frameH, frameH - displacement))
                    return (overlap, ty, false)
                }
            }
        } catch {
            let fb = fallbackOverlap(top: topImage)
            return (fb, nil, true)
        }

        let fb = fallbackOverlap(top: topImage)
        return (fb, nil, true)
    }

    // MARK: - 辅助

    private func cropBottom(_ cgImage: CGImage, ratio: CGFloat) -> CGImage? {
        let h = CGFloat(cgImage.height)
        let rect = CGRect(x: 0, y: h * (1 - ratio), width: CGFloat(cgImage.width), height: h * ratio)
        return cgImage.cropping(to: rect)
    }

    private func cropTop(_ cgImage: CGImage, ratio: CGFloat) -> CGImage? {
        let w = CGFloat(cgImage.width)
        let h = CGFloat(cgImage.height)
        return cgImage.cropping(to: CGRect(x: 0, y: 0, width: w, height: h * ratio))
    }

    /// 保守回退：取 1/3 帧高作为预估重叠
    private func fallbackOverlap(top: UIImage) -> CGFloat {
        guard let topCG = top.cgImage else { return 0 }
        return CGFloat(topCG.height) / 3.0
    }
}
