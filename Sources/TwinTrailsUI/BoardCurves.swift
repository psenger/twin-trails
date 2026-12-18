import CoreGraphics
import Foundation
import TwinTrailsEngine

/// Exact quadratic Bezier curve control points matching `board-island.svg` (1200×760)
/// so preview trails and lifted meeple carry animations follow the curved trails seamlessly.
public enum BoardCurves {
    private static func pt(_ x: Double, _ y: Double) -> BoardPoint {
        BoardPoint.fromBoardPixels(x: x, y: y)
    }

    /// Control point for clockwise coastal Pilgrim arc `from -> (from + 1) % 24`.
    public static func coastalControlPoint(from nodeID: Int) -> BoardPoint {
        switch nodeID {
        case 0:  return pt(130, 404)
        case 1:  return pt(162, 280)
        case 2:  return pt(252, 176)
        case 3:  return pt(344, 138)
        case 4:  return pt(428, 126)
        case 5:  return pt(524, 114)
        case 6:  return pt(608, 112)
        case 7:  return pt(702, 126)
        case 8:  return pt(782, 132)
        case 9:  return pt(876, 138)
        case 10: return pt(962, 190)
        case 11: return pt(1024, 270)
        case 12: return pt(1072, 384)
        case 13: return pt(1034, 504)
        case 14: return pt(944, 596)
        case 15: return pt(852, 628)
        case 16: return pt(772, 642)
        case 17: return pt(680, 648)
        case 18: return pt(594, 646)
        case 19: return pt(504, 632)
        case 20: return pt(424, 628)
        case 21: return pt(328, 624)
        case 22: return pt(246, 578)
        default: return pt(186, 514) // 23 -> 0
        }
    }

    /// Control point for undirected orange Merchant trade road between `a` and `b`.
    public static func orangeRoadControlPoint(from a: MerchantNodeID, to b: MerchantNodeID, topology: BoardTopology) -> BoardPoint {
        let pair = Set([a, b])
        switch pair {
        case [.mountainTown(0), .mountainTown(1)]: return pt(422, 356)
        case [.mountainTown(1), .mountainTown(2)]: return pt(598, 402)
        case [.mountainTown(2), .mountainTown(3)]: return pt(772, 384)
        case [.coastalTown(0), .mountainTown(0)]:  return pt(294, 316)
        case [.coastalTown(7), .mountainTown(0)]:  return pt(272, 486)
        case [.coastalTown(1), .mountainTown(1)]:  return pt(498, 220)
        case [.coastalTown(6), .mountainTown(1)]:  return pt(488, 464)
        case [.coastalTown(2), .mountainTown(2)]:  return pt(714, 298)
        case [.coastalTown(5), .mountainTown(2)]:  return pt(706, 548)
        case [.coastalTown(3), .mountainTown(3)]:  return pt(930, 292)
        case [.coastalTown(4), .mountainTown(3)]:  return pt(906, 454)
        case [.coastalTown(0), .coastalTown(1)]:   return pt(374, 234)
        case [.coastalTown(2), .coastalTown(3)]:   return pt(870, 232)
        case [.coastalTown(4), .coastalTown(5)]:   return pt(828, 548)
        case [.coastalTown(6), .coastalTown(7)]:   return pt(338, 532)
        default:
            let p1 = topology.position(of: a)
            let p2 = topology.position(of: b)
            return BoardPoint(x: (p1.x + p2.x) / 2.0, y: (p1.y + p2.y) / 2.0)
        }
    }

    /// Subtle organic curved arc control point for Artist region-to-region movement.
    public static func artistArcControlPoint(from a: BoardPoint, to b: BoardPoint) -> BoardPoint {
        let midX = (a.x + b.x) / 2.0
        let midY = (a.y + b.y) / 2.0
        let dx = b.x - a.x
        let dy = b.y - a.y
        // Perpendicular gentle bow so Artist trails feel painterly and curved
        return BoardPoint(x: midX - dy * 0.14, y: midY + dx * 0.14)
    }

    /// Evaluates quadratic Bezier curve B(t) for t in [0, 1].
    public static func evalQuad(p0: CGPoint, ctrl: CGPoint, p1: CGPoint, t: CGFloat) -> CGPoint {
        let u = 1.0 - t
        let x = u * u * p0.x + 2.0 * u * t * ctrl.x + t * t * p1.x
        let y = u * u * p0.y + 2.0 * u * t * ctrl.y + t * t * p1.y
        return CGPoint(x: x, y: y)
    }

    /// Evaluates tangent vector B'(t) of a quadratic Bezier curve for orienting directional arrows.
    public static func evalQuadTangent(p0: CGPoint, ctrl: CGPoint, p1: CGPoint, t: CGFloat) -> CGVector {
        let u = 1.0 - t
        let dx = 2.0 * u * (ctrl.x - p0.x) + 2.0 * t * (p1.x - ctrl.x)
        let dy = 2.0 * u * (ctrl.y - p0.y) + 2.0 * t * (p1.y - ctrl.y)
        return CGVector(dx: dx, dy: dy)
    }
}
