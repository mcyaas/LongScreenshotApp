import UIKit
import CoreGraphics

/// 一对相邻帧的配准诊断信息
struct OverlapSample {
    let index: Int
    let frameHeight: CGFloat
    /// 单帧垂直位移（帧高 - 重叠，原始像素）；nil 表示未取得有效结果
    let ty: CGFloat?
    /// 灰度匹配置信度（0~1）；nil 表示未计算
    let confidence: CGFloat?
    /// 最终采纳的重叠像素数
    let overlap: CGFloat
    /// 是否走保守回退（匹配判为不可信）
    let usedFallback: Bool
}

/// 灰度小图网格，用于确定性的纵向重叠匹配
private struct GrayGrid {
    let width: Int
    let height: Int
    let gray: [UInt8]

    init?(cgImage: CGImage, targetWidth: Int) {
        let w = max(24, min(targetWidth, cgImage.width))
        let h = max(16, Int(round(Double(cgImage.height) * Double(w) / Double(max(1, cgImage.width)))))

        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &rgba,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .low
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))

        var gray = [UInt8](repeating: 0, count: w * h)
        for i in 0..<(w * h) {
            let o = i * 4
            gray[i] = UInt8((Int(rgba[o]) * 299 + Int(rgba[o + 1]) * 587 + Int(rgba[o + 2]) * 114) / 1000)
        }
        self.width = w
        self.height = h
        self.gray = gray
    }
}

/// 使用灰度小图逐行搜索相邻帧重叠，替代 Vision 全局平移配准
class OverlapDetector {

    /// 网格匹配宽度（像素）。越小越快，过大反而受噪声影响
    private let gridTargetWidth = 260

    /// 细节归一化误差的可接受上限（离线标定：两页面准对 0.37~0.63，坏对 ≥0.77）
    private let maxAcceptableError: Double = 0.75

    /// 最优与次优结果的误差分离度，仅用于置信度加权与诊断，不作硬门槛
    private let minSeparation: Double = 0.12

    /// 匹配不可信时的回退重叠比例。回退宁可多重叠（位移偏小），避免上一帧内容残留重复。
    /// 离线微信样本：回退位移约帧高 5%，平均偏差 14px；旧 12% 兜底平均偏差 47px。
    private let fallbackOverlapRatio: CGFloat = 0.95

    /// 候选重叠下限（比例）。位移上限 = 帧高 × (1 - 该比例)，收窄到慢滚合理范围。
    private let minOverlapRatio: Double = 0.70

    /// 顶部固定栏裁除高度的安全上限（占帧高比例）；超出则判定检测不可靠，不裁固定栏。
    private let fixedTopMaxRatio: CGFloat = 0.20

    /// 整帧平均灰度差低于该值判为静止帧（位移 0），不跑重叠匹配。
    /// 离线标定：静止帧整帧 MAE ≤0.002，活动帧 ≥0.011。
    private let staticFrameMae: Double = 0.005

    /// 最近一次检测的逐对诊断样本
    private(set) var samples: [OverlapSample] = []

    /// 后续帧顶部需裁除的固定栏高度（原始帧高点数）；0 表示不裁。
    private(set) var fixedTopInset: CGFloat = 0

    /// 对全部帧序列计算重叠量
    func findAllOverlaps(in frames: [UIImage]) -> [CGFloat] {
        samples.removeAll()
        guard frames.count > 1 else { return [] }

        var grids: [GrayGrid] = []
        for frame in frames {
            if let cg = frame.cgImage,
               let grid = GrayGrid(cgImage: cg, targetWidth: gridTargetWidth) {
                grids.append(grid)
            }
        }

        // 网格转换整体失败时，全部回退保守重叠
        guard grids.count > 1 else {
            fixedTopInset = 0
            var overlaps: [CGFloat] = []
            for i in 0..<(frames.count - 1) {
                let h = frames[i].size.height
                overlaps.append(h * fallbackOverlapRatio)
                samples.append(OverlapSample(
                    index: i, frameHeight: h, ty: nil, confidence: nil,
                    overlap: h * fallbackOverlapRatio, usedFallback: true))
            }
            return overlaps
        }

        let fixed = Self.fixedInsets(grids: grids)
        let baseH = frames[0].size.height
        let baseGridH = CGFloat(grids[0].height)
        let topScale = baseGridH > 0 ? baseH / baseGridH : 1
        var topInset = CGFloat(fixed.top) * topScale
        if topInset > baseH * fixedTopMaxRatio { topInset = 0 }
        fixedTopInset = topInset

        var overlaps: [CGFloat] = []

        for i in 0..<(grids.count - 1) {
            let frameH = frames[i].size.height
            let gridH = CGFloat(grids[i].height)
            let heightScale = gridH > 0 ? frameH / gridH : 1

            let result: (overlap: CGFloat, confidence: CGFloat?, usedFallback: Bool)
            // 静止帧：两帧内容重合，位移 0，整帧重叠，不跑重叠搜索
            if Self.wholeFrameMae(grids[i], grids[i + 1]) < staticFrameMae {
                result = (gridH, 1.0, false)
            } else {
                result = match(
                    upper: grids[i],
                    lower: grids[i + 1],
                    topFixed: fixed.top,
                    bottomFixed: fixed.bottom
                )
            }

            // 网格域重叠换算回原始帧高像素
            let rawOverlap = min(frameH, max(0, result.overlap * heightScale))
            let ty = frameH - rawOverlap
            overlaps.append(rawOverlap)

            samples.append(OverlapSample(
                index: i,
                frameHeight: frameH,
                ty: ty,
                confidence: result.confidence,
                overlap: rawOverlap,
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

        return "帧 \(frameCount)｜配对 \(samples.count)｜采纳 \(adopted)｜回退 \(fallbackCount)｜重叠 \(ratio)%｜ty \(tyRange)｜固定栏 \(Int(fixedTopInset))｜置信 \(confText)"
    }

    // MARK: - 单对匹配

    private func match(upper: GrayGrid, lower: GrayGrid, topFixed: Int, bottomFixed: Int)
        -> (overlap: CGFloat, confidence: CGFloat?, usedFallback: Bool) {

        let gh = upper.height
        let minOverlap = max(24, Int(Double(gh) * minOverlapRatio))
        let maxOverlap = gh - topFixed - bottomFixed - 4

        guard maxOverlap > minOverlap else {
            return (CGFloat(gh) * fallbackOverlapRatio, nil, true)
        }

        var scores: [(overlap: Int, err: Double)] = []
        for ov in minOverlap...maxOverlap {
            let err = Self.detailError(upper, lower, overlap: ov,
                                       topFixed: topFixed, bottomFixed: bottomFixed)
            scores.append((ov, err))
        }
        guard var best = scores.min(by: { $0.err < $1.err }) else {
            return (CGFloat(gh) * fallbackOverlapRatio, nil, true)
        }

        // 多种子粗搜：在误差最低的一批位置里保留彼此相距足够远的种子，避免单一局部最优跑偏
        var seeds: [Int] = []
        for candidate in scores.sorted(by: { $0.err < $1.err }) {
            if seeds.allSatisfy({ abs($0 - candidate.overlap) > 3 }) {
                seeds.append(candidate.overlap)
            }
            if seeds.count == 12 { break }
        }
        // 种子邻域 ±2 精修
        for seed in seeds {
            for ov in max(minOverlap, seed - 2)...min(maxOverlap, seed + 2) {
                let err = Self.detailError(upper, lower, overlap: ov,
                                           topFixed: topFixed, bottomFixed: bottomFixed)
                if err < best.err { best = (ov, err) }
            }
        }
        // 最优位置 ±6 全行复核
        let lo = max(minOverlap, best.overlap - 6)
        let hi = min(maxOverlap, best.overlap + 6)
        for ov in lo...hi {
            let err = Self.detailError(upper, lower, overlap: ov,
                                       topFixed: topFixed, bottomFixed: bottomFixed)
            if err < best.err { best = (ov, err) }
        }

        let second = scores.filter { $0.overlap != best.overlap }.min(by: { $0.err < $1.err })
        let secondErr = second?.err ?? 1.0
        let separation = secondErr > 0 ? max(0, (secondErr - best.err) / secondErr) : 0

        let confidence = Double(1 - best.err) * (0.65 + 0.35 * separation)
        // 误差为主门槛；分离度只做置信度加权，避免在重复聊天结构里把位置已准的配对误杀
        let reliable = best.err <= maxAcceptableError

        if reliable {
            return (CGFloat(best.overlap), CGFloat(confidence), false)
        }
        return (CGFloat(gh) * fallbackOverlapRatio, CGFloat(confidence), true)
    }

    /// 相邻帧差分识别静止的顶部/底部固定栏（状态栏、导航栏、表头）。
    /// 跳过与首帧重合的静止帧；单行差异列截尾前 80% 小值，容忍时钟、电量、悬浮胶囊等局部跳动。
    private static func fixedInsets(grids: [GrayGrid]) -> (top: Int, bottom: Int) {
        guard grids.count > 1, let first = grids.first else { return (0, 0) }
        let others = grids.dropFirst().filter { Self.wholeFrameMae(first, $0) > 0.001 }
        guard !others.isEmpty else { return (0, 0) }

        let marginX = max(2, first.width / 8)
        // 截尾后列均值差阈值（归一化 0~1）
        let fixedTol = 0.012

        func rowFixed(_ row: Int) -> Bool {
            others.allSatisfy { g in
                var diffs: [Int] = []
                for x in marginX..<(first.width - marginX) {
                    let av = Int(first.gray[row * first.width + x])
                    let bv = Int(g.gray[row * g.width + x])
                    diffs.append(abs(av - bv))
                }
                diffs.sort()
                let kept = diffs.prefix(max(1, diffs.count * 4 / 5))
                let mean = Double(kept.reduce(0, +)) / Double(kept.count) / 255.0
                return mean < fixedTol
            }
        }

        var top = 0
        var bottom = 0
        let limit = first.height / 4
        while top < limit && rowFixed(top) { top += 1 }
        while bottom < limit && rowFixed(first.height - 1 - bottom) { bottom += 1 }

        // 整段都被判为静止时不可靠（可能是页面白底背景），回退不裁固定栏
        return (top == limit ? 0 : top, bottom == limit ? 0 : bottom)
    }

    /// 整帧平均灰度差（归一化 0~1），用于判定两帧是否为静止帧
    private static func wholeFrameMae(_ a: GrayGrid, _ b: GrayGrid) -> Double {
        var sum = 0
        let n = min(a.gray.count, b.gray.count)
        for i in 0..<n {
            sum += abs(Int(a.gray[i]) - Int(b.gray[i]))
        }
        guard n > 0 else { return 1 }
        return Double(sum) / Double(n) / 255.0
    }

    /// 重叠行内的细节归一化误差：灰度差除以边缘梯度强度。
    /// 白底稀疏笔画在错误偏移下绝对误差也小，除以边缘细节后准对与错配才拉得开；细节不足的行判为不可比。
    private static func detailError(_ a: GrayGrid, _ b: GrayGrid, overlap: Int,
                                    topFixed: Int, bottomFixed: Int) -> Double {
        guard overlap > 0 else { return 1 }
        let marginX = max(2, a.width / 10)
        let colStep = max(1, a.width / 64)
        let rowStep = max(1, overlap / 80)

        var errSum = 0.0
        var detail = 0.0
        var count = 0
        let startRow = topFixed
        let endRow = overlap - bottomFixed

        for row in stride(from: startRow, to: endRow, by: rowStep) {
            let aRow = a.height - overlap + row
            let bRow = row
            guard aRow >= 0, bRow < b.height else { continue }
            for col in stride(from: marginX, to: a.width - marginX, by: colStep) {
                let av = Int(a.gray[aRow * a.width + col])
                let bv = Int(b.gray[bRow * b.width + col])
                errSum += Double(abs(av - bv))

                let ah = col > 0 ? abs(av - Int(a.gray[aRow * a.width + col - 1])) : 0
                let bh = col > 0 ? abs(bv - Int(b.gray[bRow * b.width + col - 1])) : 0
                let va = row > 0 ? abs(av - Int(a.gray[(aRow - 1) * a.width + col])) : 0
                let vb = row > 0 ? abs(bv - Int(b.gray[(bRow - 1) * b.width + col])) : 0
                detail += Double(max(ah, bh) + max(va, vb))
                count += 1
            }
        }
        guard count > 0, detail / Double(count) > 0.5 else { return 1 }
        return errSum / detail
    }
}
