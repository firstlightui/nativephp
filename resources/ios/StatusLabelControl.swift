import SwiftUI
import UIKit

enum StatusLabelTone: String, CaseIterable {
    case neutral
    case info
    case success
    case warning
    case danger
}

struct FirstlightWarningColors: Equatable {
    var light = "#B45309"
    var onLight = "#FFFFFF"
    var dark = "#FBBF24"
    var onDark = "#1C1917"

    init() {}

    init(node: NativeUINode) {
        light = node.props.getString("warning_color", default: light)
        onLight = node.props.getString("on_warning_color", default: onLight)
        dark = node.props.getString("dark_warning_color", default: dark)
        onDark = node.props.getString("dark_on_warning_color", default: onDark)
    }

    func resolve(isDark: Bool) -> (background: Color, foreground: Color) {
        func color(_ hex: String, fallback: UInt64) -> Color {
            let digits = String(hex.dropFirst())
            let parsed = hex.hasPrefix("#") && [6, 8].contains(digits.count)
                ? UInt64(digits, radix: 16) : nil
            let value = parsed ?? fallback
            return Color(.sRGB,
                red: Double((value >> 16) & 255) / 255,
                green: Double((value >> 8) & 255) / 255,
                blue: Double(value & 255) / 255,
                opacity: parsed != nil && digits.count == 8 ? Double((value >> 24) & 255) / 255 : 1)
        }
        return isDark
            ? (color(dark, fallback: 0xFBBF24), color(onDark, fallback: 0x1C1917))
            : (color(light, fallback: 0xB45309), color(onLight, fallback: 0xFFFFFF))
    }
}

struct FirstlightStatusLabelTokens {
    let background: UIColor
    let foreground: UIColor

    static func from(
        theme: NativeUITokens,
        tone: StatusLabelTone,
        traits: UITraitCollection,
        warningColors: FirstlightWarningColors = FirstlightWarningColors()
    ) -> Self {
        let pair: (background: Color, foreground: Color) = switch tone {
        case .neutral: (theme.surfaceVariant, theme.onSurfaceVariant)
        case .info: (theme.primary, theme.onPrimary)
        case .success: (theme.success, theme.onSuccess)
        case .warning: warningColors.resolve(isDark: traits.userInterfaceStyle == .dark)
        case .danger: (theme.destructive, theme.onDestructive)
        }

        let surface = statusLabelOpaqueComposite(
            foreground: UIColor(theme.surface),
            over: .systemBackground,
            traits: traits
        )
        let background = statusLabelOpaqueComposite(
            foreground: UIColor(pair.background),
            over: surface,
            traits: traits
        )
        let preferred = statusLabelOpaqueComposite(
            foreground: UIColor(pair.foreground),
            over: background,
            traits: traits
        )
        return statusLabelContrastSafe(background: background, foreground: preferred)
    }
}

/// Keeps the theme's on-colour as the text colour, so every tone reads the same way, and
/// deepens the pair until it reaches 4.5:1: the darker colour moves towards black, or, when
/// black can't reach it, the lighter towards white. Swapping the text to black or white
/// instead mixed black and white text across tones.
func statusLabelContrastSafe(background: UIColor, foreground: UIColor) -> FirstlightStatusLabelTokens {
    if statusLabelContrastRatio(foreground, background) >= 4.5 {
        return FirstlightStatusLabelTokens(background: background, foreground: foreground)
    }
    let backgroundIsDarker = statusLabelRelativeLuminance(background) <= statusLabelRelativeLuminance(foreground)
    for (target, movesBackground) in [(UIColor.black, backgroundIsDarker), (UIColor.white, !backgroundIsDarker)] {
        for step in 1...20 {
            let fraction = CGFloat(step) / 20
            let pair = movesBackground
                ? FirstlightStatusLabelTokens(background: statusLabelMix(background, target, fraction), foreground: foreground)
                : FirstlightStatusLabelTokens(background: background, foreground: statusLabelMix(foreground, target, fraction))
            if statusLabelContrastRatio(pair.foreground, pair.background) >= 4.5 { return pair }
        }
    }
    let fallback = [UIColor.black, .white].max {
        statusLabelContrastRatio($0, background) < statusLabelContrastRatio($1, background)
    }!
    return FirstlightStatusLabelTokens(background: background, foreground: fallback)
}

/// An sRGB mix, matching Android, of two opaque colours.
private func statusLabelMix(_ start: UIColor, _ stop: UIColor, _ fraction: CGFloat) -> UIColor {
    let a = statusLabelRGBA(start)
    let b = statusLabelRGBA(stop)
    return UIColor(
        red: a.red + (b.red - a.red) * fraction,
        green: a.green + (b.green - a.green) * fraction,
        blue: a.blue + (b.blue - a.blue) * fraction,
        alpha: 1
    )
}

struct FirstlightStatusLabelControl: View {
    @ScaledMetric(relativeTo: .footnote) private var lineHeight = UIFont.preferredFont(
        forTextStyle: .footnote,
        compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
    ).lineHeight

    let label: String
    let tokens: FirstlightStatusLabelTokens
    let accessibilityLabel: String
    let accessibilityHint: String
    var icon: String = ""

    let isInteractive = false

    var body: some View {
        HStack(spacing: 6) {
            if !icon.isEmpty {
                NativeIconView(icon, pointSize: 13, relativeTo: .footnote)
                    .accessibilityHidden(true)
            }
            Text(label)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(uiColor: tokens.foreground))
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: lineHeight / 2 + 5)
                    .fill(Color(uiColor: tokens.background))
            )
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(Text(accessibilityLabel))
            .accessibilityHint(Text(accessibilityHint))
    }
}

func statusLabelContrastRatio(_ foreground: UIColor, _ background: UIColor) -> CGFloat {
    let foregroundLuminance = statusLabelRelativeLuminance(foreground)
    let backgroundLuminance = statusLabelRelativeLuminance(background)

    return (max(foregroundLuminance, backgroundLuminance) + 0.05)
        / (min(foregroundLuminance, backgroundLuminance) + 0.05)
}

private func statusLabelOpaqueComposite(
    foreground: UIColor,
    over background: UIColor,
    traits: UITraitCollection
) -> UIColor {
    let foreground = statusLabelRGBA(foreground, traits: traits)
    let background = statusLabelRGBA(background, traits: traits)
    let alpha = foreground.alpha + background.alpha * (1 - foreground.alpha)

    guard alpha > 0 else { return .black }

    return UIColor(
        red: (foreground.red * foreground.alpha
            + background.red * background.alpha * (1 - foreground.alpha)) / alpha,
        green: (foreground.green * foreground.alpha
            + background.green * background.alpha * (1 - foreground.alpha)) / alpha,
        blue: (foreground.blue * foreground.alpha
            + background.blue * background.alpha * (1 - foreground.alpha)) / alpha,
        alpha: alpha
    )
}

private func statusLabelRGBA(
    _ color: UIColor,
    traits: UITraitCollection = .current
) -> (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
    let resolved = color.resolvedColor(with: traits)
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0

    guard resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
        return (0, 0, 0, 1)
    }

    return (red, green, blue, alpha)
}

private func statusLabelRelativeLuminance(_ color: UIColor) -> CGFloat {
    let components = statusLabelRGBA(color)

    func linearized(_ channel: CGFloat) -> CGFloat {
        channel <= 0.04045
            ? channel / 12.92
            : pow((channel + 0.055) / 1.055, 2.4)
    }

    return 0.2126 * linearized(components.red)
        + 0.7152 * linearized(components.green)
        + 0.0722 * linearized(components.blue)
}
