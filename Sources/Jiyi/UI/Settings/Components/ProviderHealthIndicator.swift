import SwiftUI

/// Small reachability dot used next to service names and Test buttons.
/// Green = reachable, red = unavailable, orange = probing, gray = not
/// checked yet.
struct ProviderHealthIndicator: View {
    let health: ProviderHealth
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .help(helpText)
            .accessibilityElement()
            .accessibilityLabel(Text(L.pick("Status", "状态")))
            .accessibilityValue(Text(helpText))
    }

    private var color: Color {
        switch health {
        case .unknown: return Color.secondary.opacity(0.35)
        case .checking: return .orange
        case .reachable: return .green
        case .unreachable: return .red
        }
    }

    private var helpText: String {
        switch health {
        case .unknown:
            return L.pick("Not checked yet", "尚未检测")
        case .checking:
            return L.pick("Checking…", "检测中…")
        case .reachable:
            return L.pick("Reachable", "可达")
        case .unreachable(let detail):
            return "\(L.pick("Unreachable", "不可达")): \(detail)"
        }
    }
}
