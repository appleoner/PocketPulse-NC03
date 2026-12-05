import SwiftUI
import UIKit

public enum GlissePalette {
    public static let fill = Color(red: 0.0, green: 0.569, blue: 1.0)         // #0091FF
    public static let onGreen = Color(red: 0.188, green: 0.820, blue: 0.345)   // #30D158
    public static let destructive = Color(red: 1.0, green: 0.259, blue: 0.271) // #FF4245
    public static let cyan = Color(red: 0.16, green: 0.78, blue: 1.0)
    public static let indigo = Color(red: 0.42, green: 0.46, blue: 1.0)

    public static var rimGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.32),
                Color.white.opacity(0.08),
                Color.white.opacity(0.16)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

public enum IOSRenderMode {
    @MainActor public static var isSnapshotExport: Bool = false
}

public enum Haptics {
    @MainActor public static func tap() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
    }
}

public struct GlisseIOSBackdrop: View {
    public init() {}

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.039, green: 0.059, blue: 0.114),
                    Color(red: 0.055, green: 0.088, blue: 0.155),
                    Color(red: 0.031, green: 0.047, blue: 0.094)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            GeometryReader { geo in
                let maxDim = max(geo.size.width, geo.size.height, 420)
                ZStack {
                    RadialGradient(
                        colors: [GlissePalette.cyan.opacity(0.18), Color.clear],
                        center: UnitPoint(x: 0.15, y: 0.10),
                        startRadius: 0,
                        endRadius: maxDim * 0.55
                    )
                    RadialGradient(
                        colors: [GlissePalette.indigo.opacity(0.16), Color.clear],
                        center: UnitPoint(x: 0.88, y: 0.88),
                        startRadius: 0,
                        endRadius: maxDim * 0.58
                    )
                    RadialGradient(
                        colors: [Color.mint.opacity(0.07), Color.clear],
                        center: UnitPoint(x: 0.80, y: 0.44),
                        startRadius: 0,
                        endRadius: maxDim * 0.42
                    )
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }
}

public struct GlisseIOSContainer<Content: View>: View {
    private let spacing: CGFloat
    private let content: Content

    public init(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

public extension View {
    @ViewBuilder
    func glisseIOSCard(cornerRadius: CGFloat = 18, padding: CGFloat = 14, tint: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport {
            let glass: Glass = tint != nil ? .regular.tint(tint!.opacity(0.22)) : .regular
            self
                .padding(padding)
                .glassEffect(glass, in: shape)
                .overlay(
                    shape.strokeBorder(GlissePalette.rimGradient, lineWidth: 0.55)
                        .allowsHitTesting(false)
                )
        } else {
            self
                .padding(padding)
                .background(
                    ZStack {
                        if IOSRenderMode.isSnapshotExport {
                            shape.fill(Color.white.opacity(0.07))
                        } else {
                            shape.fill(.ultraThinMaterial)
                        }
                        if let tint {
                            shape.fill(tint.opacity(0.11))
                        }
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.08), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    }
                )
                .overlay(
                    shape.strokeBorder(GlissePalette.rimGradient, lineWidth: 0.7)
                        .allowsHitTesting(false)
                )
        }
    }

    @ViewBuilder
    func glisseInteractiveSurface<S: InsettableShape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport {
            let glass: Glass = tint != nil ? .regular.tint(tint!.opacity(0.26)).interactive() : .regular.interactive()
            self
                .glassEffect(glass, in: shape)
                .overlay(
                    shape.strokeBorder(GlissePalette.rimGradient, lineWidth: 0.55)
                        .allowsHitTesting(false)
                )
        } else {
            self
                .background(shape.fill(tint?.opacity(0.18) ?? Color.white.opacity(0.08)))
                .overlay(
                    shape.strokeBorder(GlissePalette.rimGradient, lineWidth: 0.65)
                        .allowsHitTesting(false)
                )
        }
    }
}

public struct GlisseIOSSegmentedControl<Item: Hashable & Identifiable>: View {
    public let items: [Item]
    @Binding public var selection: Item
    public let titleProvider: (Item) -> String

    @Namespace private var lensNamespace

    public init(items: [Item], selection: Binding<Item>, titleProvider: @escaping (Item) -> String) {
        self.items = items
        self._selection = selection
        self.titleProvider = titleProvider
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                let isSelected = item == selection
                Button {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        selection = item
                    }
                } label: {
                    Text(titleProvider(item))
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.white : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8.5)
                        .padding(.horizontal, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.white.opacity(0.18))
                                    .overlay(
                                        Capsule().strokeBorder(GlissePalette.rimGradient, lineWidth: 0.65)
                                    )
                                    .matchedGeometryEffect(id: "glisseIOSSegLens", in: lensNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glisseInteractiveSurface(in: Capsule())
    }
}

public struct GlisseIOSOptionStrip<Value: Hashable>: View {
    public let options: [(value: Value, label: String)]
    @Binding public var selection: Value

    @Namespace private var optionNamespace

    public init(options: [(value: Value, label: String)], selection: Binding<Value>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, opt in
                let isSelected = opt.value == selection
                Button {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                        selection = opt.value
                    }
                } label: {
                    Text(opt.label)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.white : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(GlissePalette.fill.opacity(0.32))
                                    .overlay(
                                        Capsule().strokeBorder(GlissePalette.cyan.opacity(0.6), lineWidth: 0.7)
                                    )
                                    .matchedGeometryEffect(id: "glisseIOSOptThumb", in: optionNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .glisseInteractiveSurface(in: Capsule())
    }
}

public struct GlisseIOSToggleRow: View {
    public let title: String
    public var subtitle: String? = nil
    @Binding public var isOn: Bool

    public init(_ title: String, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
    }

    public var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2.5) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(GlissePalette.onGreen)
        }
    }
}

public struct GlisseIOSPillButton: View {
    public enum Variant {
        case glass
        case filled
        case destructive
    }

    public let title: String
    public var icon: String? = nil
    public var variant: Variant = .glass
    public var isLoading: Bool = false
    public var disabled: Bool = false
    public let action: () -> Void

    public init(
        _ title: String,
        icon: String? = nil,
        variant: Variant = .glass,
        isLoading: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.variant = variant
        self.isLoading = isLoading
        self.disabled = disabled
        self.action = action
    }

    public var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(foregroundColor)
            .background(backgroundView)
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(borderColor, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .disabled(disabled || isLoading)
        .opacity(disabled ? 0.5 : 1.0)
    }

    private var foregroundColor: Color {
        switch variant {
        case .filled:      return .white
        case .destructive: return GlissePalette.destructive
        case .glass:       return .white
        }
    }

    @ViewBuilder
    private var backgroundView: some View {
        switch variant {
        case .filled:
            Capsule().fill(
                LinearGradient(
                    colors: [GlissePalette.fill, Color(red: 0.0, green: 0.45, blue: 0.92)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        case .destructive:
            Capsule().fill(GlissePalette.destructive.opacity(0.18))
        case .glass:
            Capsule().fill(Color.white.opacity(0.09))
        }
    }

    private var borderColor: Color {
        switch variant {
        case .filled:      return Color.white.opacity(0.28)
        case .destructive: return GlissePalette.destructive.opacity(0.45)
        case .glass:       return Color.white.opacity(0.20)
        }
    }
}

public struct GlisseIOSProgressBar: View {
    public let value: Double
    public var startColor: Color = GlissePalette.cyan
    public var endColor: Color = GlissePalette.fill

    public init(value: Double, startColor: Color = GlissePalette.cyan, endColor: Color = GlissePalette.fill) {
        self.value = min(1.0, max(0.0, value))
        self.startColor = startColor
        self.endColor = endColor
    }

    public var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let fillW = value > 0 ? max(8, w * CGFloat(value)) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.12))
                if fillW > 0 {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [startColor, endColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: min(w, fillW))
                }
            }
        }
        .frame(height: 8)
    }
}

public struct GlisseIOSChoiceChip: View {
    public let label: String
    public let isSelected: Bool
    public var tint: Color = GlissePalette.cyan
    public let action: () -> Void

    public init(label: String, isSelected: Bool, tint: Color = GlissePalette.cyan, action: @escaping () -> Void) {
        self.label = label
        self.isSelected = isSelected
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8.5)
                .foregroundStyle(isSelected ? tint : Color.white)
                .glisseInteractiveSurface(
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous),
                    tint: isSelected ? tint : nil
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(isSelected ? tint.opacity(0.88) : Color.clear, lineWidth: 1.1)
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(.plain)
    }
}
