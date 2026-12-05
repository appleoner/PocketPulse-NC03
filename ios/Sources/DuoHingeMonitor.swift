import SwiftUI
import UIKit

@MainActor
public final class DuoHingeMonitor: ObservableObject {
    public enum Posture: String, Sendable {
        case standard
        case folded
        case flex
        case unfolded
    }

    @Published public var posture: Posture = .standard
    @Published public var angleDegrees: Double? = nil
    @Published public var isHingeHardwareDetected: Bool = false

    public init() {}

    public func update(isAvailable: Bool, statusRaw: Int, angleRadians: CGFloat) {
        isHingeHardwareDetected = isAvailable
        guard isAvailable else {
            posture = .standard
            angleDegrees = nil
            return
        }
        let deg = Double(angleRadians) * 180.0 / .pi
        angleDegrees = deg.isFinite ? deg : nil
        switch statusRaw {
        case 1:
            posture = .folded
        case 2:
            posture = .flex
        case 3:
            posture = .unfolded
        default:
            posture = .standard
        }
    }

    public func localizedPostureLabel(_ t: (String, String) -> String) -> String {
        switch posture {
        case .standard:
            return t("标准直板 / 单屏", "Single Screen")
        case .folded:
            return t("Duo 外屏合盖", "Duo Cover")
        case .flex:
            if let deg = angleDegrees {
                return String(format: t("Duo 悬停桌面 %.0f°", "Duo Flex %.0f°"), deg)
            }
            return t("Duo 悬停桌面", "Duo Flex")
        case .unfolded:
            return t("Duo 双屏全展", "Duo Unfolded")
        }
    }
}

public struct DuoHingeObserverView: UIViewRepresentable {
    @ObservedObject var monitor: DuoHingeMonitor

    public init(monitor: DuoHingeMonitor) {
        self.monitor = monitor
    }

    public func makeUIView(context: Context) -> HingeTrackingUIView {
        let view = HingeTrackingUIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.onHingeChange = { available, statusRaw, angle in
            Task { @MainActor in
                monitor.update(isAvailable: available, statusRaw: statusRaw, angleRadians: angle)
            }
        }
        return view
    }

    public func updateUIView(_ uiView: HingeTrackingUIView, context: Context) {
        uiView.onHingeChange = { available, statusRaw, angle in
            Task { @MainActor in
                monitor.update(isAvailable: available, statusRaw: statusRaw, angleRadians: angle)
            }
        }
    }
}

public final class HingeTrackingUIView: UIView {
    var onHingeChange: ((Bool, Int, CGFloat) -> Void)?
    private var attachedHingeInteraction = false

    public override init(frame: CGRect) {
        super.init(frame: frame)
        attachHingeIfSupported()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        attachHingeIfSupported()
    }

    private func attachHingeIfSupported() {
        guard !attachedHingeInteraction else { return }
        if #available(iOS 27.1, *) {
            attachedHingeInteraction = true
            let interaction = UIHingeInteraction { [weak self] _, update in
                guard let self else { return }
                guard let hinge = update.hinge else {
                    self.onHingeChange?(false, 0, 0)
                    return
                }
                self.onHingeChange?(true, hinge.status.rawValue, hinge.angle)
            }
            addInteraction(interaction)
        }
    }
}
