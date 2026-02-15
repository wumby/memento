import Foundation
import CoreGraphics

struct SnapGuide: Hashable {
    enum Orientation: Hashable {
        case vertical
        case horizontal
    }

    let orientation: Orientation
    let position: CGFloat
}

struct SnapResult {
    let rect: CGRect
    let guides: [SnapGuide]
    let didSnap: Bool
}

struct SnapEngine {
    let threshold: CGFloat

    func snap(moving rect: CGRect, within pageSize: CGSize, to others: [CGRect]) -> SnapResult {
        var snappedRect = rect
        var guides: [SnapGuide] = []
        var didSnap = false

        let centerX = pageSize.width * 0.5
        let centerY = pageSize.height * 0.5

        let candidateXs: [CGFloat] = [0, centerX, pageSize.width]
        let candidateYs: [CGFloat] = [0, centerY, pageSize.height]

        let rectEdgesX = [rect.minX, rect.midX, rect.maxX]
        let rectEdgesY = [rect.minY, rect.midY, rect.maxY]

        func snapAxis(_ value: CGFloat, targets: [CGFloat]) -> (CGFloat?, CGFloat?) {
            var best: (CGFloat, CGFloat)?
            for target in targets {
                let delta = target - value
                if abs(delta) <= threshold {
                    if best == nil || abs(delta) < abs(best!.1) {
                        best = (target, delta)
                    }
                }
            }
            if let best { return (best.0, best.1) }
            return (nil, nil)
        }

        let otherRectEdgesX = others.flatMap { [$0.minX, $0.midX, $0.maxX] }
        let otherRectEdgesY = others.flatMap { [$0.minY, $0.midY, $0.maxY] }

        let targetsX = candidateXs + otherRectEdgesX
        let targetsY = candidateYs + otherRectEdgesY

        var snapDeltaX: CGFloat = 0
        var snapDeltaY: CGFloat = 0

        for edge in rectEdgesX {
            let (target, delta) = snapAxis(edge, targets: targetsX)
            if let target, let delta {
                snapDeltaX = delta
                guides.append(SnapGuide(orientation: .vertical, position: target))
                didSnap = true
                break
            }
        }

        for edge in rectEdgesY {
            let (target, delta) = snapAxis(edge, targets: targetsY)
            if let target, let delta {
                snapDeltaY = delta
                guides.append(SnapGuide(orientation: .horizontal, position: target))
                didSnap = true
                break
            }
        }

        if didSnap {
            snappedRect = rect.offsetBy(dx: snapDeltaX, dy: snapDeltaY)
        }

        return SnapResult(rect: snappedRect, guides: guides, didSnap: didSnap)
    }
}
