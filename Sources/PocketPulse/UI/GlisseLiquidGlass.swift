import SwiftUI
import AppKit

/// Snapshot export override so `ImageRenderer` paints crisp dark frosted cards without invisible Metal glass layers
public enum GlisseRenderMode {
    @MainActor public static var isSnapshotExport: Bool = false
}

/// Authentic Glisse (`0kzh/glisse`) + Apple Liquid Glass color & rim tokens
public enum GlissePalette {
    public static let fill = Color(red: 0.0, green: 0.569, blue: 1.0)         // #0091FF
    public static let onGreen = Color(red: 0.188, green: 0.820, blue: 0.345)   // #30D158
    public static let destructive = Color(red: 1.0, green: 0.259, blue: 0.271) // #FF4245
    public static let cyan = Color(red: 0.16, green: 0.78, blue: 1.0)
    public static let indigo = Color(red: 0.42, green: 0.46, blue: 1.0)

    public static var rimGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.38),
                Color.white.opacity(0.08),
                Color.white.opacity(0.18)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Atmospheric refractive backdrop so Liquid Glass surfaces bend & frost real color depth
public struct GlisseBackdrop: View {
    public init() {}

    public var body: some View {
        ZStack {
            if GlisseRenderMode.isSnapshotExport {
                LinearGradient(
                    colors: [
                        Color(red: 0.11, green: 0.14, blue: 0.20),
                        Color(red: 0.08, green: 0.10, blue: 0.15)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                FrostedVisualEffectView(material: .popover, blendingMode: .behindWindow)
            }

            GeometryReader { geo in
                let maxDim = max(geo.size.width, geo.size.height, 360)
                ZStack {
                    RadialGradient(
                        colors: [GlissePalette.cyan.opacity(0.17), Color.clear],
                        center: UnitPoint(x: 0.15, y: 0.10),
                        startRadius: 0,
                        endRadius: maxDim * 0.60
                    )

                    RadialGradient(
                        colors: [GlissePalette.indigo.opacity(0.16), Color.clear],
                        center: UnitPoint(x: 0.86, y: 0.88),
                        startRadius: 0,
                        endRadius: maxDim * 0.62
                    )

                    RadialGradient(
                        colors: [Color.mint.opacity(0.07), Color.clear],
                        center: UnitPoint(x: 0.78, y: 0.45),
                        startRadius: 0,
                        endRadius: maxDim * 0.45
                    )
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .allowsHitTesting(false)
            }
        }
    }
}

/// Groups sibling Liquid Glass elements into a shared native refraction container on macOS 26+
public struct GlisseContainer<Content: View>: View {
    private let spacing: CGFloat
    private let content: Content

    public init(spacing: CGFloat = 10, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        if #available(macOS 26.0, *), !GlisseRenderMode.isSnapshotExport {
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
    func glisseCard(cornerRadius: CGFloat = 16, padding: CGFloat = 12, tint: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *), !GlisseRenderMode.isSnapshotExport {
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
                        if GlisseRenderMode.isSnapshotExport {
                            shape.fill(Color.white.opacity(0.065))
                        } else {
                            shape.fill(.ultraThinMaterial)
                        }
                        if let tint {
                            shape.fill(tint.opacity(0.10))
                        }
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.09), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    }
                )
                .overlay(
                    shape.strokeBorder(GlissePalette.rimGradient, lineWidth: 0.75)
                        .allowsHitTesting(false)
                )
        }
    }

    @ViewBuilder
    func glisseInteractiveSurface<S: InsettableShape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *), !GlisseRenderMode.isSnapshotExport {
            let glass: Glass = tint != nil ? .regular.tint(tint!.opacity(0.28)).interactive() : .regular.interactive()
            self
                .glassEffect(glass, in: shape)
                .overlay(
                    shape.strokeBorder(GlissePalette.rimGradient, lineWidth: 0.55)
                        .allowsHitTesting(false)
                )
        } else {
            self
                .background(
                    shape.fill(tint?.opacity(0.18) ?? Color.white.opacity(0.08))
                )
                .overlay(
                    shape.strokeBorder(GlissePalette.rimGradient, lineWidth: 0.65)
                        .allowsHitTesting(false)
                )
        }
    }
}

/// Glisse Segmented Control with spring-animated floating Liquid Glass lens thumb
public struct GlisseSegmentedControl<Item: Hashable & Identifiable>: View {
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
        HStack(spacing: 3) {
            ForEach(items) { item in
                let isSelected = item == selection
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                        selection = item
                    }
                } label: {
                    Text(titleProvider(item))
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6.5)
                        .padding(.horizontal, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.white.opacity(0.18))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(GlissePalette.rimGradient, lineWidth: 0.6)
                                    )
                                    .shadow(color: Color.black.opacity(0.18), radius: 4, y: 1)
                                    .matchedGeometryEffect(id: "glisseSegLens", in: lensNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3.5)
        .glisseInteractiveSurface(in: Capsule())
    }
}

/// Glisse Liquid Pill Switch (replaces square macOS checkboxes)
public struct GlisseSwitch: View {
    @Binding public var isOn: Bool

    public init(isOn: Binding<Bool>) {
        self._isOn = isOn
    }

    public var body: some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.74)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? GlissePalette.onGreen : Color.primary.opacity(0.16))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isOn ? Color.white.opacity(0.32) : Color.white.opacity(0.18),
                                lineWidth: 0.6
                            )
                    )
                    .shadow(color: isOn ? GlissePalette.onGreen.opacity(0.35) : .clear, radius: 6, y: 1)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white, Color(white: 0.94)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 17, height: 17)
                    .shadow(color: Color.black.opacity(0.25), radius: 2.5, y: 1)
                    .padding(2.5)
            }
            .frame(width: 40, height: 22)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Full-width setting row with GlisseSwitch on trailing edge
public struct GlisseToggleRow: View {
    public let title: String
    public var subtitle: String? = nil
    @Binding public var isOn: Bool

    public init(_ title: String, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
    }

    public var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 9.8))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            GlisseSwitch(isOn: $isOn)
        }
    }
}

/// Compact capsule option strip replacing clunky macOS dropdown menus for 2-5 choices
public struct GlisseOptionStrip<Value: Hashable>: View {
    public let options: [(value: Value, label: String)]
    @Binding public var selection: Value

    @Namespace private var optionNamespace

    public init(options: [(value: Value, label: String)], selection: Binding<Value>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, opt in
                let isSelected = opt.value == selection
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        selection = opt.value
                    }
                } label: {
                    Text(opt.label)
                        .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(GlissePalette.fill.opacity(0.28))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(GlissePalette.cyan.opacity(0.55), lineWidth: 0.65)
                                    )
                                    .matchedGeometryEffect(id: "glisseOptThumb", in: optionNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .glisseInteractiveSurface(in: Capsule())
    }
}

/// Glisse Pill Button with filled, glass, and destructive variants
public struct GlissePillButton: View {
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

    @State private var isHovering: Bool = false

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
        Button(action: action) {
            HStack(spacing: 5) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(foregroundColor)
            .background(backgroundView)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(borderColor, lineWidth: 0.65)
            )
            .brightness(isHovering ? 0.06 : 0)
        }
        .buttonStyle(GlissePressButtonStyle())
        .disabled(disabled || isLoading)
        .opacity(disabled ? 0.5 : 1.0)
        .onHover { isHovering = $0 }
    }

    private var foregroundColor: Color {
        switch variant {
        case .filled:      return .white
        case .destructive: return GlissePalette.destructive
        case .glass:       return .primary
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
            Capsule().fill(GlissePalette.destructive.opacity(0.16))
        case .glass:
            Capsule().fill(Color.primary.opacity(0.08))
        }
    }

    private var borderColor: Color {
        switch variant {
        case .filled:      return Color.white.opacity(0.28)
        case .destructive: return GlissePalette.destructive.opacity(0.42)
        case .glass:       return Color.white.opacity(0.20)
        }
    }
}

/// Tactile spring scale button style for Liquid Glass controls
public struct GlissePressButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

/// Glisse Capsule Glass Progress Bar with luminous gradient fill
public struct GlisseProgressBar: View {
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
            let fillW = value > 0 ? max(7, w * CGFloat(value)) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                    .overlay(
                        Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
                    )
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
                        .shadow(color: startColor.opacity(0.35), radius: 4)
                }
            }
        }
        .frame(height: 7)
    }
}

/// Selectable Liquid Glass chip for 5G NR / 4G LTE band locking
public struct GlisseChoiceChip: View {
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
        Button(action: action) {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .foregroundStyle(isSelected ? tint : Color.primary)
                .glisseInteractiveSurface(
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous),
                    tint: isSelected ? tint : nil
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(isSelected ? tint.opacity(0.85) : Color.clear, lineWidth: 1.0)
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(GlissePressButtonStyle())
    }
}
