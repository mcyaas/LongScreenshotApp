import UIKit
import Vision

/// 一对相邻帧的配准诊断信息
struct OverlapSample {
    let index: Int
    let frameHeight: CGFloat
    /// 配准原始 Y 平移（带符号）；nil 表示未取得有效配准结果
    let ty: CGFloat?
    /// 配准置信度（0~1）；Vision 部分请求可能恒为 1，仅作参考
    let confidence: CGFloat?
    /// 最终采纳的重叠像素数
    let overlap: CGFloat
    /// 是否走保守回退（配准判为不可信）
    let usedFallback: Bool
}

/// 使用 Vision 框架检测相邻帧之间的重叠区域
class OverlapDetector {

    /// 单帧垂直位移上限（占帧高比例）。超过即判配准不可信，回退保守重叠。
    private let maxDisplacementRatio: CGFloat = 0.35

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
                confidence: result.confidence,
                overlap: result.overlap,
                usedFallback: result.usedFallback
            ))
        }
        return overlaps
    }

    /// 生成诊断摘要，供结果页与历史备注展示
    func diagnosticSummary(frameCount: Int) -> String {
        guard !samples.isEmpty else { return "无配对样本" }
        let fallbackCount = samples.filter { $0.usedFallback }.count
        let adopted = samples.count - fallbackCount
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

        let confs = samples.compactMap { $0.confidence }
        let confText: String
        if confs.isEmpty {
            confText = "无置信"
        } else {
            let avgConf = confs.reduce(0.0, +) / CGFloat(confs.count)
            confText = String(format: "%.2f", avgConf)
        }

        return "帧 \(frameCount)｜配对 \(samples.count)｜采纳 \(adopted)｜回退 \(fallbackCount)｜重叠 \(ratio)%｜ty \(tyRange)｜置信 \(confText)"
    }

    // MARK: - 单对检测

    private func findOverlap(top topImage: UIImage, bottom bottomImage: UIImage)
        -> (overlap: CGFloat, ty: CGFloat?, confidence: CGFloat?, usedFallback: Bool) {

        guard let topCG = topImage.cgImage, let bottomCG = bottomImage.cgImage else {
            let fb = fallbackOverlap(top: topImage)
            return (fb, nil, nil, true)
        }

        // 整帧配准：handler 持参考图（上一帧），targeted 持浮动图（下一帧）
        let request = VNTranslationalImageRegistrationRequest(
            targetedCGImage: bottomCG, orientation: .up)
        let handler = VNImageRequestHandler(cgImage: topCG, options: [:])

        let frameH = CGFloat(topCG.height)
        let maxDisplacement = frameH * maxDisplacementRatio

        do {
            try handler.perform([request])
            if let result = request.results?.first {
                let ty = result.alignmentTransform.ty
                let confidence = CGFloat(result.confidence)
                let displacement = abs(ty)

                // 位移在合理范围内才采纳；超出上限视为误匹配，回退保守重叠
                if displacement <= maxDisplacement {
                    let overlap = max(0, min(frameH, frameH - displacement))
                    return (overlap, ty, confidence, false)
                }
                let fb = fallbackOverlap(top: topImage)
                return (fb, ty, confidence, true)
            }
        } catch {
            let fb = fallbackOverlap(top: topImage)
            return (fb, nil, nil, true)
        }

        let fb = fallbackOverlap(top: topImage)
        return (fb, nil, nil, true)
    }

    /// 保守回退：取 1/3 帧高作为预估重叠
    private func fallbackOverlap(top: UIImage) -> CGFloat {
        guard let topCG = top.cgImage else { return 0 }
        return CGFloat(topCG.height) / 3.0
    }
}
