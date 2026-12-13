import SwiftUI

/// Semantic icons for den. Product code asks for meaning; this file owns the
/// underlying glyph, weight, and rendering treatment.
enum DenIcon: Equatable {
    case meal
    case scan
    case litter
    case weight
    case note
    case healthConcern
    case medication
    case grooming
    case appointment
    case checkIn
    case calm
    case edit
    case skip
    case forward
    case complete
    case incomplete
    case remove
    case expand
    case collapse
    case careDue

    fileprivate var systemName: String? {
        switch self {
        case .scan: "viewfinder"
        case .meal: "fork.knife"
        case .litter: nil
        case .weight: "scalemass.fill"
        case .note: "text.bubble.fill"
        case .healthConcern: "cross.case.fill"
        case .medication: "pill.fill"
        case .grooming: "scissors"
        case .appointment: "calendar.badge.clock"
        case .checkIn: "heart.fill"
        case .calm: "leaf.fill"
        case .edit: "pencil"
        case .skip: "xmark"
        case .forward: "chevron.forward"
        case .complete: "checkmark.circle.fill"
        case .incomplete: "circle"
        case .remove: "minus.circle.fill"
        case .expand: "chevron.down"
        case .collapse: "chevron.up"
        case .careDue: "exclamationmark"
        }
    }
}

enum DenIconStyle: Equatable {
    case utility
    case category
    case navigation

    fileprivate var pointSize: CGFloat {
        switch self {
        case .utility: 16
        case .category: 22
        case .navigation: 14
        }
    }

    fileprivate var frame: CGFloat {
        switch self {
        case .utility: 20
        case .category: 26
        case .navigation: 16
        }
    }

    fileprivate var weight: Font.Weight {
        switch self {
        case .utility, .navigation: .medium
        case .category: .semibold
        }
    }
}

/// Rounded, mostly filled pictograms with hierarchical depth. Category icons
/// carry personality; navigation icons stay quieter and familiar.
struct DenGlyph: View {
    let icon: DenIcon
    var style: DenIconStyle = .utility
    var color: Color = .primary

    @ViewBuilder
    var body: some View {
        if icon == .litter {
            DenLitterTrayGlyph(color: color)
                .frame(width: style.frame, height: style.frame)
        } else if let systemName = icon.systemName {
            Image(systemName: systemName)
                .font(.system(size: style.pointSize, weight: icon == .edit ? .bold : style.weight, design: .rounded))
                .symbolRenderingMode(style == .category ? .hierarchical : .monochrome)
                .foregroundStyle(color)
                .frame(width: style.frame, height: style.frame)
        }
    }
}

/// SF Symbols has no convincing litter-box pictogram. This small custom glyph
/// follows the same rounded stroke proportions and scales with the library.
private struct DenLitterTrayGlyph: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let line = max(1.6, size.width * 0.085)
            var tray = Path()
            tray.move(to: CGPoint(x: size.width * 0.12, y: size.height * 0.40))
            tray.addLine(to: CGPoint(x: size.width * 0.88, y: size.height * 0.40))
            tray.addLine(to: CGPoint(x: size.width * 0.78, y: size.height * 0.78))
            tray.addQuadCurve(
                to: CGPoint(x: size.width * 0.22, y: size.height * 0.78),
                control: CGPoint(x: size.width * 0.50, y: size.height * 0.86)
            )
            tray.closeSubpath()
            context.stroke(
                tray,
                with: .color(color),
                style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round)
            )

            let pebble = size.width * 0.11
            for point in [CGPoint(x: 0.34, y: 0.55), CGPoint(x: 0.51, y: 0.58), CGPoint(x: 0.67, y: 0.53)] {
                let rect = CGRect(
                    x: size.width * point.x - pebble / 2,
                    y: size.height * point.y - pebble / 2,
                    width: pebble,
                    height: pebble * 0.72
                )
                context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.72)))
            }
        }
        .accessibilityHidden(true)
    }
}

extension CareKind {
    var denIcon: DenIcon {
        switch self {
        case .food, .dietChange: .meal
        case .litter: .litter
        case .medication: .medication
        case .grooming: .grooming
        case .appointment: .appointment
        case .weight: .weight
        case .observation: .note
        case .checkIn: .checkIn
        }
    }
}
