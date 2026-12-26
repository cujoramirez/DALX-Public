import Foundation

enum ViewerTool: Equatable {
    case pointer
    case pan
    case measurement
    case windowLevel
    case roi
    case zoomIn
    case zoomOut
    case fitReset
    case layers
    case splitHorizontal
    case splitVertical
    case download

    var icon: String {
        switch self {
        case .pointer:
            return "pointer.arrow.ipad"

        case .pan:
            return "hand.raised"

        case .measurement:
            return "ruler"

        case .zoomIn:
            return "plus.magnifyingglass"

        case .zoomOut:
            return "minus.magnifyingglass"

        case .windowLevel:
            return "circle.lefthalf.filled"

        case .roi:
            return "rectangle.dashed"

        case .fitReset:
            return "arrow.counterclockwise"

        case .layers:
            return "square.3.layers.3d"

        case .splitHorizontal:
            return "rectangle.split.2x1"

        case .splitVertical:
            return "rectangle.split.1x2"

        case .download:
            return "square.and.arrow.up"
        }
    }
}
