import SwiftUI

// MARK: - Foundations

/// Semantic color roles for den. Feature views should use these roles instead of
/// introducing raw RGB values so light and dark appearances stay coherent.
enum DenTheme {
    // The pull-down briefing is intentionally dark in both appearance modes.
    static let briefingBackground = Color(white: 0.065)
    static let briefingPrimary = Color(red: 0.92, green: 0.90, blue: 0.91)
    static let briefingSecondary = Color(white: 0.68)
    static let briefingAccent = Color(red: 0.97, green: 0.71, blue: 0.80)

    /// The visual brand color: quiet enough for large surfaces.
    static let babyPink = Color(
        light: UIColor(red: 0.97, green: 0.71, blue: 0.80, alpha: 1),
        dark: UIColor(red: 0.48, green: 0.26, blue: 0.34, alpha: 1)
    )
    static let babyPinkEdge = Color(
        light: UIColor(red: 1, green: 0.56, blue: 0.72, alpha: 1),
        dark: UIColor(red: 0.96, green: 0.55, blue: 0.68, alpha: 1)
    )
    /// A deeper companion used only where pale pink cannot meet contrast needs.
    static let accent = Color(
        light: UIColor(red: 0.43, green: 0.15, blue: 0.27, alpha: 1),
        dark: UIColor(red: 1, green: 0.69, blue: 0.79, alpha: 1)
    )
    static let accentSoft = Color(
        light: UIColor(red: 0.99, green: 0.91, blue: 0.94, alpha: 1),
        dark: UIColor(red: 0.27, green: 0.16, blue: 0.21, alpha: 1)
    )
    static let onAccent = Color(
        light: UIColor(red: 0.25, green: 0.08, blue: 0.15, alpha: 1),
        dark: UIColor(red: 0.12, green: 0.05, blue: 0.08, alpha: 1)
    )
    static let background = Color(
        light: UIColor(red: 0.985, green: 0.975, blue: 0.950, alpha: 1),
        dark: UIColor(red: 0.065, green: 0.078, blue: 0.068, alpha: 1)
    )
    static let surface = Color(
        light: UIColor(red: 1, green: 0.997, blue: 0.985, alpha: 1),
        dark: UIColor(red: 0.105, green: 0.125, blue: 0.11, alpha: 1)
    )
    static let surfaceRaised = Color(
        light: .white,
        dark: UIColor(red: 0.13, green: 0.15, blue: 0.135, alpha: 1)
    )
    static let border = Color(
        light: UIColor(white: 0.15, alpha: 0.08),
        dark: UIColor(white: 1, alpha: 0.11)
    )
    static let care = Color(
        light: UIColor(red: 0.91, green: 0.94, blue: 0.88, alpha: 1),
        dark: UIColor(red: 0.15, green: 0.21, blue: 0.16, alpha: 1)
    )
    static let peach = Color(
        light: UIColor(red: 0.98, green: 0.91, blue: 0.81, alpha: 1),
        dark: UIColor(red: 0.29, green: 0.22, blue: 0.15, alpha: 1)
    )
    static let lavender = Color(
        light: UIColor(red: 0.93, green: 0.91, blue: 0.97, alpha: 1),
        dark: UIColor(red: 0.23, green: 0.20, blue: 0.29, alpha: 1)
    )
    static let rose = Color(
        light: UIColor(red: 0.99, green: 0.90, blue: 0.87, alpha: 1),
        dark: UIColor(red: 0.31, green: 0.19, blue: 0.20, alpha: 1)
    )
    static let gold = Color(
        light: UIColor(red: 1, green: 0.94, blue: 0.78, alpha: 1),
        dark: UIColor(red: 0.29, green: 0.25, blue: 0.13, alpha: 1)
    )
    static let info = Color(
        light: UIColor(red: 0.84, green: 0.91, blue: 0.95, alpha: 1),
        dark: UIColor(red: 0.14, green: 0.22, blue: 0.27, alpha: 1)
    )

    // Category inks pair with the quiet pastel surfaces above. Keeping these
    // distinct prevents a list of different care events from reading as one
    // undifferentiated brand treatment.
    static let foodInk = Color(
        light: UIColor(red: 0.42, green: 0.27, blue: 0.18, alpha: 1),
        dark: UIColor(red: 0.94, green: 0.76, blue: 0.58, alpha: 1)
    )
    static let everydayCareInk = Color(
        light: UIColor(red: 0.24, green: 0.38, blue: 0.31, alpha: 1),
        dark: UIColor(red: 0.67, green: 0.84, blue: 0.72, alpha: 1)
    )
    static let healthInk = Color(
        light: UIColor(red: 0.50, green: 0.22, blue: 0.31, alpha: 1),
        dark: UIColor(red: 0.96, green: 0.67, blue: 0.75, alpha: 1)
    )
    static let weightInk = Color(
        light: UIColor(red: 0.34, green: 0.29, blue: 0.48, alpha: 1),
        dark: UIColor(red: 0.79, green: 0.72, blue: 0.94, alpha: 1)
    )
}

struct DenCategoryColors {
    let surface: Color
    let ink: Color
}

extension CareKind {
    /// Matches every care category to the same color family used by its quick
    /// action, instead of applying the brand color to every event.
    var denColors: DenCategoryColors {
        switch self {
        case .food, .dietChange, .appointment:
            DenCategoryColors(surface: DenTheme.peach, ink: DenTheme.foodInk)
        case .litter, .grooming:
            DenCategoryColors(surface: DenTheme.care, ink: DenTheme.everydayCareInk)
        case .weight, .medication:
            DenCategoryColors(surface: DenTheme.lavender, ink: DenTheme.weightInk)
        case .observation:
            DenCategoryColors(surface: DenTheme.accentSoft, ink: DenTheme.healthInk)
        case .checkIn:
            DenCategoryColors(surface: DenTheme.rose, ink: DenTheme.healthInk)
        }
    }
}

enum DenSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// A deliberately small vertical rhythm. Use these four relationships instead
/// of inventing a new gap for each screen.
enum DenRhythm {
    /// Label to value, title to metadata.
    static let detail: CGFloat = 4
    /// Closely related controls or rows inside one component.
    static let related: CGFloat = 8
    /// Distinct groups within one section or card.
    static let group: CGFloat = 16
    /// Major sections in a scrolling screen.
    static let section: CGFloat = 24
}

enum DenRadius {
    static let sm: CGFloat = 12
    static let md: CGFloat = 18
    static let lg: CGFloat = 24
    static let xl: CGFloat = 30
    static let round: CGFloat = 999
}

enum DenMotion {
    static let quick = Animation.spring(duration: 0.24, bounce: 0.12)
    static let standard = Animation.spring(duration: 0.38, bounce: 0.16)
    static let reveal = Animation.spring(duration: 0.52, bounce: 0.18)
}

extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

extension Font {
    /// Expressive type is intentionally reserved for high-level narrative moments.
    static let denDisplay = Font.custom("Gabarito-Bold", size: 30, relativeTo: .largeTitle)
    static let denTitle = Font.custom("Gabarito-SemiBold", size: 21, relativeTo: .title2)

    /// Dense UI remains system-set for clarity and predictable Dynamic Type behavior.
    static let denSection = Font.system(size: 19, weight: .semibold, design: .default)
    static let denBodyStrong = Font.system(size: 16, weight: .semibold, design: .default)
    static let denLabel = Font.system(size: 15, weight: .semibold, design: .default)
    static let denBody = Font.system(size: 15, weight: .regular, design: .default)
    static let denCaption = Font.system(size: 12, weight: .medium, design: .default)

    /// Button labels use semantic system styles so they inherit the complete
    /// Dynamic Type curve instead of behaving like fixed-size metadata.
    static let denButtonCompact = Font.subheadline.weight(.semibold)
    static let denButton = Font.body.weight(.semibold)
}

// MARK: - Surface language

private struct DenCardModifier: ViewModifier {
    let color: Color
    let radius: CGFloat
    let isRaised: Bool

    func body(content: Content) -> some View {
        content
            .background(color, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DenTheme.border, lineWidth: 0.75)
            }
            .shadow(color: .black.opacity(isRaised ? 0.07 : 0), radius: 18, y: 8)
    }
}

extension View {
    func denCard(
        _ color: Color = DenTheme.surface,
        radius: CGFloat = DenRadius.lg,
        raised: Bool = false
    ) -> some View {
        modifier(DenCardModifier(color: color, radius: radius, isRaised: raised))
    }

    func denPage() -> some View {
        background(DenTheme.background)
    }

    func denScreenInsets() -> some View {
        padding(.horizontal, DenSpacing.lg)
            .padding(.vertical, DenRhythm.section)
    }

    func denPanelInsets() -> some View {
        padding(.horizontal, DenSpacing.md)
            .padding(.vertical, DenRhythm.group)
    }
}

struct DenCard<Content: View>: View {
    let color: Color
    let padding: CGFloat
    let radius: CGFloat
    let raised: Bool
    @ViewBuilder let content: Content

    init(
        color: Color = DenTheme.surface,
        padding: CGFloat = DenSpacing.lg,
        radius: CGFloat = DenRadius.lg,
        raised: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.color = color
        self.padding = padding
        self.radius = radius
        self.raised = raised
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .denCard(color, radius: radius, raised: raised)
    }
}

struct DenTray<Content: View>: View {
    @ViewBuilder let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, DenSpacing.lg)
            .padding(.vertical, DenRhythm.group)
            .frame(maxWidth: .infinity, alignment: .leading)
            .denCard(DenTheme.surfaceRaised, radius: DenRadius.lg, raised: true)
    }
}

// MARK: - Interaction primitives

enum DenButtonHierarchy {
    case primary
    case secondary
    case quiet
    case destructive
}

enum DenButtonSize {
    case compact
    case regular
    case large

    var minimumHeight: CGFloat {
        switch self {
        case .compact: 44
        case .regular: 48
        case .large: 52
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .compact: DenSpacing.md
        case .regular: DenSpacing.lg
        case .large: DenSpacing.xl
        }
    }

    var font: Font {
        switch self {
        case .compact: .denButtonCompact
        case .regular, .large: .denButton
        }
    }

    var minimumHitHeight: CGFloat {
        max(44, minimumHeight)
    }

    /// Gives icon-only glass buttons the same optical height as their labeled
    /// counterpart after the system adds its own glass padding.
    var iconLabelSize: CGFloat {
        minimumHeight - DenSpacing.xs
    }
}

enum DenButtonIconPlacement: Equatable {
    case leading
    case trailing
}

/// The app-level action hierarchy. Primary is reserved for the one decision
/// that advances the current task; secondary keeps a visible container; quiet
/// actions are text-only; destructive is explicit but never visually dominant.
struct DenButton: View {
    let title: String
    var icon: DenIcon? = nil
    var iconPlacement: DenButtonIconPlacement = .leading
    var hierarchy: DenButtonHierarchy = .primary
    var size: DenButtonSize = .regular
    var expands = false
    var disabled = false
    let action: () -> Void

    private func label(foreground: Color) -> some View {
        HStack(spacing: DenSpacing.xs) {
            if let icon, iconPlacement == .leading {
                DenGlyph(icon: icon, style: .utility, color: foreground)
            }
            Text(title)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let icon, iconPlacement == .trailing {
                DenGlyph(icon: icon, style: .navigation, color: foreground)
            }
        }
        .font(size.font)
        .foregroundStyle(foreground)
        .frame(maxWidth: expands ? .infinity : nil)
        .frame(minHeight: size.minimumHeight)
        .padding(.horizontal, size.horizontalPadding)
        .contentShape(Capsule())
    }

    @ViewBuilder
    var body: some View {
        switch hierarchy {
        case .primary:
            Button(action: action) { label(foreground: DenTheme.onAccent) }
                .buttonStyle(.glassProminent)
                .tint(DenTheme.babyPink)
                .disabled(disabled)
                .frame(minHeight: size.minimumHitHeight)
        case .secondary:
            Button(action: action) { label(foreground: DenTheme.accent) }
                .buttonStyle(.glass)
                .disabled(disabled)
                .frame(minHeight: size.minimumHitHeight)
        case .quiet:
            Button(action: action) { label(foreground: DenTheme.accent) }
                .buttonStyle(.plain)
                .disabled(disabled)
                .frame(minHeight: size.minimumHitHeight)
        case .destructive:
            Button(role: .destructive, action: action) { label(foreground: .red) }
                .buttonStyle(.glass)
                .tint(.red)
                .disabled(disabled)
                .frame(minHeight: size.minimumHitHeight)
        }
    }
}

struct DenIconButton: View {
    let title: String
    let icon: DenIcon
    var hierarchy: DenButtonHierarchy = .secondary
    var size: DenButtonSize = .regular
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    @ViewBuilder
    var body: some View {
        switch hierarchy {
        case .primary:
            button(foreground: DenTheme.onAccent)
                .buttonStyle(.glassProminent)
                .tint(DenTheme.babyPink)
                .frame(minWidth: size.minimumHitHeight, minHeight: size.minimumHitHeight)
        case .secondary:
            button(foreground: DenTheme.accent)
                .buttonStyle(.glass)
                .frame(minWidth: size.minimumHitHeight, minHeight: size.minimumHitHeight)
        case .quiet:
            button(foreground: DenTheme.accent)
                .buttonStyle(.plain)
                .frame(minWidth: size.minimumHitHeight, minHeight: size.minimumHitHeight)
        case .destructive:
            button(foreground: .red)
                .buttonStyle(.glass)
                .tint(.red)
                .frame(minWidth: size.minimumHitHeight, minHeight: size.minimumHitHeight)
        }
    }

    private func button(foreground: Color) -> some View {
        Button(action: action) {
            DenGlyph(icon: icon, style: .utility, color: foreground)
                .frame(
                    width: typeSize.isAccessibilitySize ? size.iconLabelSize : size.minimumHeight,
                    height: typeSize.isAccessibilitySize ? size.iconLabelSize : size.minimumHeight
                )
                .contentShape(Circle())
        }
        .accessibilityLabel(title)
    }
}

/// A full-width accordion trigger. The trigger remains in place while its
/// content opens beneath it, so the same target closes the section again.
struct DenDisclosureButton: View {
    let title: String
    @Binding var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : DenMotion.reveal) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: DenSpacing.xs) {
                Text(title)
                    .font(.denLabel)
                Spacer(minLength: DenSpacing.sm)
                DenGlyph(icon: .expand, style: .navigation, color: DenTheme.accent)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .foregroundStyle(DenTheme.accent)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint(isExpanded ? "Hides task details" : "Shows task details")
        .sensoryFeedback(.selection, trigger: isExpanded)
    }
}

struct DenStatusBadge: View {
    let title: String
    var color: Color = DenTheme.accentSoft
    var foreground: Color = DenTheme.accent

    var body: some View {
        Text(title)
            .font(.denCaption)
            .foregroundStyle(foreground)
            .padding(.horizontal, DenSpacing.xs)
            .frame(minHeight: 24)
            .background(color, in: Capsule())
    }
}

struct DenActionTile: View {
    let title: String
    let icon: DenIcon
    let color: Color
    let foreground: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: DenRhythm.related) {
                DenGlyph(icon: icon, style: .category, color: foreground)
                Text(title).font(.denButtonCompact)
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 78)
            .contentShape(RoundedRectangle(cornerRadius: DenRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .denCard(color, radius: DenRadius.md)
    }
}

struct DenChoiceCard: View {
    let title: String
    let symbol: String
    let color: Color
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: DenRhythm.group) {
                HStack {
                    Image(systemName: symbol)
                        .font(.system(size: 30, weight: .medium))
                        .frame(height: 38)
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                Text(title).font(.denBodyStrong)
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
            .padding(.horizontal, DenSpacing.lg)
            .padding(.vertical, DenRhythm.group)
            .contentShape(RoundedRectangle(cornerRadius: DenRadius.lg, style: .continuous))
        }
        .buttonStyle(.plain)
        .denCard(color, radius: DenRadius.lg)
        .overlay {
            RoundedRectangle(cornerRadius: DenRadius.lg, style: .continuous)
                .strokeBorder(selected ? DenTheme.accent : .clear, lineWidth: 2)
        }
        .animation(DenMotion.quick, value: selected)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

// MARK: - Identity, iconography, and repeated rows

struct CatAvatar: View {
    let cat: Cat
    var size: CGFloat = 42
    static let presetNames = ["Peach", "Lilac", "Sage", "Rose", "Honey", "Sky"]
    private var presetColor: Color {
        let colors = [DenTheme.peach, DenTheme.lavender, DenTheme.care, DenTheme.rose, DenTheme.gold, DenTheme.info]
        let index = cat.avatarPreset ?? (cat.colorIndex.isMultiple(of: 2) ? 0 : 1)
        return colors[colors.indices.contains(index) ? index : 0]
    }

    var body: some View {
        ZStack {
            if let data = cat.avatarPhoto, let photo = UIImage(data: data) {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(width: size, height: size)
            } else {
            Rectangle().fill(presetColor)
            Circle().fill(.white.opacity(0.28)).padding(size * 0.10)
            CatSilhouette().fill(DenTheme.accent.opacity(0.16)).padding(size * 0.16)
            HStack(spacing: size * 0.18) {
                Capsule().frame(width: size * 0.045, height: size * 0.09)
                Capsule().frame(width: size * 0.045, height: size * 0.09)
            }.offset(y: size * 0.015)
            Image(systemName: "triangle.fill")
                .font(.system(size: size * 0.075))
                .rotationEffect(.degrees(180))
                .offset(y: size * 0.12)
            }
        }
        .foregroundStyle(DenTheme.accent)
        .frame(width: size, height: size)
        .clipShape(CatAvatarMask(style: cat.avatarShape ?? .circle))
        .accessibilityLabel(cat.name)
    }
}

/// Shared mask keeps photos, illustrations, and picker previews consistent.
struct CatAvatarMask: Shape {
    var style: CatAvatarShape
    func path(in rect: CGRect) -> Path {
        switch style {
        case .circle:
            return Circle().path(in: rect)
        case .roundedSquare:
            return RoundedRectangle(cornerRadius: min(rect.width, rect.height) * 0.26).path(in: rect)
        case .catFace, .den:
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
            }
            var path = Path()
            if style == .catFace {
                path.move(to: point(0.06, 0.43))
                path.addLine(to: point(0.04, 0.07))
                path.addQuadCurve(to: point(0.13, 0.02), control: point(0.04, 0))
                path.addLine(to: point(0.34, 0.20))
                path.addQuadCurve(to: point(0.66, 0.20), control: point(0.5, 0.14))
                path.addLine(to: point(0.87, 0.02))
                path.addQuadCurve(to: point(0.96, 0.07), control: point(0.96, 0))
                path.addLine(to: point(0.94, 0.43))
                path.addCurve(to: point(0.5, 1), control1: point(1.12, 0.78), control2: point(0.85, 1))
                path.addCurve(to: point(0.06, 0.43), control1: point(0.15, 1), control2: point(-0.12, 0.78))
            } else {
                // A soft arch, like the entrance to a cozy den.
                path.move(to: point(0, 0.5))
                path.addCurve(to: point(1, 0.5), control1: point(0, -0.16), control2: point(1, -0.16))
                path.addLine(to: point(1, 0.86))
                path.addQuadCurve(to: point(0.86, 1), control: point(1, 1))
                path.addLine(to: point(0.14, 1))
                path.addQuadCurve(to: point(0, 0.86), control: point(0, 1))
            }
            path.closeSubpath()
            return path
        }
    }
}

struct CatSilhouette: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width * 0.12, y: rect.height * 0.44))
        path.addLine(to: CGPoint(x: rect.width * 0.10, y: rect.height * 0.10))
        path.addQuadCurve(to: CGPoint(x: rect.width * 0.37, y: rect.height * 0.28), control: CGPoint(x: rect.width * 0.20, y: rect.height * 0.04))
        path.addQuadCurve(to: CGPoint(x: rect.width * 0.63, y: rect.height * 0.28), control: CGPoint(x: rect.width * 0.50, y: rect.height * 0.23))
        path.addQuadCurve(to: CGPoint(x: rect.width * 0.90, y: rect.height * 0.10), control: CGPoint(x: rect.width * 0.80, y: rect.height * 0.04))
        path.addLine(to: CGPoint(x: rect.width * 0.88, y: rect.height * 0.44))
        path.addCurve(to: CGPoint(x: rect.width * 0.12, y: rect.height * 0.44), control1: CGPoint(x: rect.width * 1.15, y: rect.height * 1.13), control2: CGPoint(x: rect.width * -0.15, y: rect.height * 1.13))
        path.closeSubpath()
        return path
    }
}

struct CareSymbol: View {
    let icon: DenIcon
    let color: Color
    let foreground: Color
    let size: CGFloat

    init(kind: CareKind, size: CGFloat = 50) {
        self.icon = kind.denIcon
        self.color = kind.denColors.surface
        self.foreground = kind.denColors.ink
        self.size = size
    }

    var body: some View {
        DenGlyph(icon: icon, style: .category, color: foreground)
            .frame(width: size * 0.50, height: size * 0.50)
            .frame(width: size, height: size)
            .background(color, in: RoundedRectangle(cornerRadius: size * 0.34, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct EmptyCareView: View {
    let title: String
    let detail: String
    var symbol = "leaf"

    var body: some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text(detail))
            .padding(.vertical, DenRhythm.section)
    }
}

struct RecordRow: View {
    let record: CareRecord

    var body: some View {
        HStack(spacing: DenSpacing.sm) {
            CareSymbol(kind: record.kind)
            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                Text(record.title).font(.denLabel).foregroundStyle(.primary)
                Text("\(record.occurredAt.formatted(date: .abbreviated, time: .shortened)) · \(record.author)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            DenGlyph(icon: .forward, style: .navigation, color: .secondary.opacity(0.7))
        }
        .padding(.vertical, DenRhythm.detail)
        .contentShape(Rectangle())
    }
}

struct SectionHeading: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: DenRhythm.detail) {
            Text(title).font(.denSection)
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

struct SheetActionBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: DenRhythm.related) { content }
            .padding(.horizontal, DenSpacing.xl)
            .padding(.top, DenRhythm.related)
            .padding(.bottom, DenRhythm.related)
            .background(.ultraThinMaterial)
            .overlay(alignment: .top) { Divider().opacity(0.35) }
    }
}

struct SelectionRow: View {
    let title: String
    var detail: String? = nil
    var selected: Bool
    var disabled = false
    var selectedIcon = "checkmark.circle.fill"
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DenSpacing.sm) {
                Image(systemName: selected ? selectedIcon : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? DenTheme.accent : Color.secondary)
                VStack(alignment: .leading, spacing: DenRhythm.detail) {
                    Text(title).font(.denLabel).foregroundStyle(.primary)
                    if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
            }
            .padding(DenSpacing.md)
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: DenRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .denCard(selected ? DenTheme.accentSoft : DenTheme.surface, radius: DenRadius.md)
        .overlay {
            RoundedRectangle(cornerRadius: DenRadius.md, style: .continuous)
                .strokeBorder(selected ? DenTheme.accent.opacity(0.38) : .clear, lineWidth: 1)
        }
        .disabled(disabled)
        .opacity(disabled ? 0.68 : 1)
        .animation(DenMotion.quick, value: selected)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// A named, explicit cat choice shared by everyday care forms.
struct DenCatChoice: View {
    let cat: Cat
    let selected: Bool
    var recorded = false
    var recordedIsSelectable = false
    var disabled = false
    var context: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DenSpacing.xs) {
                CatAvatar(cat: cat, size: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DenRhythm.detail) {
                    Text(cat.name).font(.denLabel)
                    if recorded {
                        Text(selected && recordedIsSelectable ? "Will unmark" : "Recorded")
                            .font(.denCaption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                DenGlyph(icon: selected && recordedIsSelectable ? .remove : selected || recorded ? .complete : .incomplete,
                         style: .utility, color: selected || recorded ? DenTheme.accent : .secondary)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, DenSpacing.sm)
            .padding(.vertical, DenRhythm.related)
            .frame(minHeight: 44)
            .denCard(selected ? DenTheme.accentSoft : DenTheme.surface, radius: DenRadius.md)
            .contentShape(RoundedRectangle(cornerRadius: DenRadius.md))
        }
        .buttonStyle(.plain)
        .disabled(disabled || (recorded && !recordedIsSelectable))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(context.map { "\(cat.name), \($0)" } ?? cat.name)
        .accessibilityValue(recordedIsSelectable && selected ? "Selected to unmark" : recorded ? "Already recorded" : selected ? "Selected" : "Not selected")
        .accessibilityAddTraits(selected || recorded ? [.isSelected] : [])
    }
}
