import Foundation

/// High-level semantic options selected by the HRL Manager once per player turn.
public enum ManagerGoal: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case pushFaith
    case pushCommerce
    case pushCulture
    case contestBoard

    public var id: String { rawValue }

    public var index: Int {
        switch self {
        case .pushFaith: return 0
        case .pushCommerce: return 1
        case .pushCulture: return 2
        case .contestBoard: return 3
        }
    }

    public static func fromIndex(_ index: Int) -> ManagerGoal {
        switch index {
        case 0: return .pushFaith
        case 1: return .pushCommerce
        case 2: return .pushCulture
        case 3: return .contestBoard
        default: return .contestBoard
        }
    }

    public func oneHot() -> [Float] {
        var v = [Float](repeating: 0.0, count: Self.allCases.count)
        v[index] = 1.0
        return v
    }
}
