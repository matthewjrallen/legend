import AppKit
import SwiftUI

struct KeyboardView: View {
    let config: LegendConfiguration
    var layer: ModifierLayer = .hyperkey
    var selected: String?
    var unit: CGFloat = 44
    var keyHeight: CGFloat? = nil
    var overlay = false
    var revealLabels = false
    var onlyExtended = false
    var select: ((LegendKey) -> Void)?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let gapRatio: CGFloat = 0.09
    private var gap: CGFloat { unit * Self.gapRatio }
    private var rowGap: CGFloat { min(gap, height * 0.16) }
    private var height: CGFloat { keyHeight ?? unit }
    private var mainRows: [[LegendKey]] { KeyboardGeometry.main(config.layout) }
    private var mainUnits: CGFloat { Self.mainUnits(config.layout) }

    static func unit(fitting width: CGFloat, config: LegendConfiguration, showsNavigation: Bool) -> CGFloat {
        let main = mainUnits(config.layout) * (1 + gapRatio) - gapRatio
        let navigation = showsNavigation ? 3 * (1 + gapRatio) + gapRatio : 0
        return width / (main + navigation)
    }

    private static func mainUnits(_ layout: KeyboardLayout) -> CGFloat {
        KeyboardGeometry.main(layout).map { $0.reduce(0) { $0 + $1.width } }.max() ?? 15
    }

    var body: some View {
        Group {
            if onlyExtended {
                extendedKeyboard
            } else {
                VStack(alignment: .leading, spacing: rowGap) {
                    HStack(alignment: .bottom, spacing: gap * 2) {
                        VStack(alignment: .leading, spacing: rowGap) {
                            if config.showFunctionRow || !overlay {
                                row(KeyboardGeometry.functions, height: height * 0.74, fill: mainUnits)
                                    .padding(.bottom, rowGap * 0.4)
                            } else {
                                row(Array(KeyboardGeometry.functions.prefix(1)), height: height * 0.74)
                            }
                            ForEach(Array(mainRows.enumerated()), id: \.offset) { index, keys in
                                if config.layout != .ukISO || index != 2 {
                                    if config.layout == .ukISO && index == 1 {
                                        isoReturnRows(top: keys, bottom: mainRows[2])
                                    } else {
                                        row(keys, height: height, fill: mainUnits)
                                    }
                                }
                            }
                        }
                        if config.showNavigation || !overlay {
                            VStack(spacing: rowGap) {
                                ForEach(Array(KeyboardGeometry.navigation.prefix(2).enumerated()), id: \.offset) { _, keys in
                                    row(keys, height: height * 0.8)
                                }
                                arrowKeys
                                    .padding(.top, rowGap)
                            }
                        }
                    }
                    if overlay {
                        ForEach(Array(KeyboardGeometry.overlayExtras(config, layer: layer).enumerated()), id: \.offset) { _, keys in
                            row(keys, height: height * 0.82)
                        }
                    }
                }
            }
        }
        .fixedSize()
    }

    private var arrowKeys: some View {
        let arrows = KeyboardGeometry.navigation[2]
        let arrowHeight = height * 0.64
        return HStack(alignment: .bottom, spacing: gap) {
            keyView(arrows[0], width: unit, height: arrowHeight)
            VStack(spacing: rowGap) {
                keyView(arrows[1], width: unit, height: arrowHeight)
                keyView(KeyboardGeometry.navigation[3][0], width: unit, height: arrowHeight)
            }
            keyView(arrows[2], width: unit, height: arrowHeight)
        }
    }

    private var extendedKeyboard: some View {
        HStack(alignment: .top, spacing: gap * 2) {
            VStack(alignment: .leading, spacing: rowGap) {
                Text("Extended function keys").font(.caption).foregroundStyle(.secondary)
                row(KeyboardGeometry.extendedFunctions, height: height * 0.74)
            }
            VStack(alignment: .leading, spacing: rowGap) {
                Text("Numeric keypad").font(.caption).foregroundStyle(.secondary)
                ForEach(Array(KeyboardGeometry.keypad.enumerated()), id: \.offset) { _, keys in
                    row(keys, height: height)
                }
            }
        }
    }

    @ViewBuilder private func isoReturnRows(top: [LegendKey], bottom: [LegendKey]) -> some View {
        if let key = top.last, let lowerSlot = bottom.last {
            let upperWidth = (unit + gap) * key.width - gap
            let lowerWidth = (unit + gap) * lowerSlot.width - gap
            VStack(spacing: rowGap) {
                row(top, height: height, fill: mainUnits, returnSpacer: true)
                row(bottom, height: height, fill: mainUnits)
            }
            .overlay(alignment: .topTrailing) {
                keyView(key, width: upperWidth, height: 2 * height + rowGap, lowerWidth: lowerWidth)
            }
        }
    }

    private func row(_ keys: [LegendKey], height: CGFloat, fill: CGFloat? = nil,
                     returnSpacer: Bool = false) -> some View {
        let units = keys.reduce(0) { $0 + $1.width }
        let factor = fill.map { $0 / units } ?? 1
        return HStack(spacing: gap) {
            ForEach(keys) { key in
                let width = (unit + gap) * key.width * factor - gap
                if returnSpacer && key.id == "36" {
                    Color.clear.frame(width: width, height: height).accessibilityHidden(true)
                } else {
                    keyView(key, width: width, height: height)
                }
            }
        }
    }

    @ViewBuilder private func keyView(_ key: LegendKey, width: CGFloat, height: CGFloat,
                                      lowerWidth: CGFloat? = nil) -> some View {
        if key.id == "-1" {
            Color.clear.frame(width: width, height: height).accessibilityHidden(true)
        } else if let select {
            Button { select(key) } label: { cap(key, width: width, height: height, lowerWidth: lowerWidth) }
                .buttonStyle(.plain)
                .accessibilityLabel(key.name)
                .accessibilityValue(config[layer].decorations[key.id]?.label ?? "")
                .accessibilityAddTraits(selected == key.id ? .isSelected : [])
                .help(key.name)
        } else {
            cap(key, width: width, height: height, lowerWidth: lowerWidth)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(key.name)
                .accessibilityValue(config[layer].decorations[key.id]?.label ?? "")
        }
    }

    private func cap(_ key: LegendKey, width: CGFloat, height: CGFloat, lowerWidth: CGFloat?) -> some View {
        let item = config[layer].decorations[key.id] ?? KeyDecoration()
        let assigned = !item.isEmpty
        let active = selected == key.id
        let dark = colorScheme == .dark
        let size = min(unit, height)
        let small = key.label.count > 1
        let top = active ? Color.accentColor.opacity(0.82) :
            (assigned ? Color(red: 0.29, green: 0.35, blue: 0.44) : Color(white: dark ? 0.225 : 0.26))
        let bottom = active ? Color.accentColor.opacity(0.54) :
            (assigned ? Color(red: 0.17, green: 0.21, blue: 0.29) : Color(white: dark ? 0.13 : 0.16))
        let shape = KeycapShape(radius: max(3, min(9, size * 0.13)),
                                lowerWidth: lowerWidth, shoulder: self.height + rowGap / 2)
        let legends = Color.white.opacity(assigned || active || contrast == .increased ? 1 : 0.82)
        let bevel = min(2.5, size * 0.065)

        return ZStack(alignment: .topLeading) {
            if overlay && config.overlayIconsOnly && layer == .hyperkey {
                iconFirstContent(key, item: item, size: size, width: width)
            } else {
                if assigned {
                    VStack(spacing: max(1, size * 0.035)) {
                        if item.kind != .none { DecorationIcon(item: item, size: size * 0.39) }
                        if !item.label.isEmpty {
                            Text(item.label)
                                .font(.system(size: max(9, min(18, size * 0.225)), weight: .semibold))
                                .lineLimit(size > 42 ? 2 : 1)
                                .minimumScaleFactor(0.72)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.horizontal, 3)
                    .padding(.top, max(5, size * 0.14))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .foregroundStyle(.white)
                }
                Text(key.label)
                    .font(.system(size: max(9, min(24, size * (assigned ? 0.19 : (small ? 0.28 : 0.38)))),
                                  weight: assigned ? .medium : .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .foregroundStyle(legends)
                    .opacity(!overlay || assigned || config.showEmptyLabels ? 1 : 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: assigned ? .topLeading : .center)
                    .padding(assigned ? max(3, size * 0.105) : 3)
                    .accessibilityHidden(true)
            }
        }
        .environment(\.colorScheme, .dark)
        .frame(width: width, height: max(1, height - bevel))
        .background {
            shape.fill(.linearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
        }
        .overlay {
            shape.stroke(active ? .white.opacity(0.8) : .white.opacity(assigned ? 0.36 : 0.16),
                         lineWidth: active ? 1.6 : 1)
        }
        .background {
            shape.fill(Color(white: dark ? 0.045 : 0.10)).offset(y: bevel)
        }
        .contentShape(shape)
        .padding(.bottom, bevel)
    }

    private func iconFirstContent(_ key: LegendKey, item: KeyDecoration, size: CGFloat, width: CGFloat) -> some View {
        let hasAction = !item.label.isEmpty
        let showAction = revealLabels && hasAction
        let hasIcon = item.kind != .none
        let cornerLegend = hasAction || hasIcon
        return ZStack(alignment: .topLeading) {
            if hasIcon {
                DecorationIcon(item: item, size: size * 0.74)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(showAction ? (contrast == .increased ? 0.16 : 0.30) : 1)
            }
            if hasAction {
                let titleSize = fittedLabelSize(item.label, preferred: max(9, min(18, size * 0.26)), width: width - 10)
                Text(item.label)
                    .font(.system(size: titleSize, weight: .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.68)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 4)
                    .padding(.top, size * 0.13)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .shadow(color: .black.opacity(0.75), radius: 2, y: 1)
                    .opacity(showAction ? 1 : 0)
            }
            Text(key.label)
                .font(.system(size: max(8, min(24, size * (cornerLegend ? 0.18 : 0.35))),
                              weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: cornerLegend ? .topLeading : .center)
                .padding(cornerLegend ? max(3, size * 0.09) : 3)
        }
        .foregroundStyle(.white)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.14), value: showAction)
        .accessibilityHidden(true)
    }

    private func fittedLabelSize(_ label: String, preferred: CGFloat, width: CGFloat) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: preferred, weight: .bold)]
        let longestWord = label.split(whereSeparator: \.isWhitespace)
            .map { (String($0) as NSString).size(withAttributes: attributes).width }
            .max() ?? 0
        return max(8, preferred * min(1, width / max(longestWord, 1)))
    }
}

private struct KeycapShape: Shape {
    let radius: CGFloat
    let lowerWidth: CGFloat?
    let shoulder: CGFloat

    func path(in rect: CGRect) -> Path {
        guard let lowerWidth else {
            return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)
        }
        let step = rect.maxX - lowerWidth
        let y = rect.minY + shoulder
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: step, y: rect.maxY),
            CGPoint(x: step, y: y),
            CGPoint(x: rect.minX, y: y)
        ]
        let radius = min(radius, (step - rect.minX) / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        for index in [1, 2, 3, 4, 5, 0] {
            path.addArc(tangent1End: corners[index], tangent2End: corners[(index + 1) % corners.count], radius: radius)
        }
        path.closeSubpath()
        return path
    }
}

struct KeyboardDeck: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        let dark = scheme == .dark
        content.background {
            shape.fill(.linearGradient(
                colors: [Color(white: dark ? 0.20 : 0.82), Color(white: dark ? 0.15 : 0.72)],
                startPoint: .top, endPoint: .bottom
            ))
        }
        .overlay {
            shape.strokeBorder(.white.opacity(dark ? 0.13 : 0.42), lineWidth: 1)
        }
    }
}

struct OverlaySurface: View {
    let config: LegendConfiguration
    let width: CGFloat
    let unit: CGFloat
    let keyHeight: CGFloat
    var layer: ModifierLayer = .hyperkey
    @ObservedObject var labels: OverlayLabelState
    static let horizontalInset: CGFloat = 27
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 24, style: .continuous) }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "command").font(.system(size: 12, weight: .semibold))
                Text("Legend").font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 10)
                Text(layer == .hyperkey ? "Hyperkey  " + (config.includeShift ? "⌃⌥⇧⌘" : "⌃⌥⌘") : layer.title)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 2)
            KeyboardView(config: config, layer: layer, unit: unit, keyHeight: keyHeight, overlay: true,
                         revealLabels: config.overlayIconsOnly && labels.shiftHeld)
                .padding(13)
                .modifier(KeyboardDeck())
        }
        .padding(14)
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
                .overlay { shape.strokeBorder(.primary.opacity(0.14), lineWidth: 1) }
        }
    }
}
