import SwiftUI

struct KeyboardView: View {
    let config: LegendConfiguration
    var selected: String?
    var unit: CGFloat = 44
    var overlay = false
    var onlyExtended = false
    var select: ((LegendKey) -> Void)?

    private var spacing: CGFloat { unit * 0.105 }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            if !onlyExtended {
                if config.showFunctionRow || !overlay {
                    row(KeyboardGeometry.functions)
                        .padding(.bottom, spacing * 0.5)
                } else {
                    row(Array(KeyboardGeometry.functions.prefix(1)))
                }
                HStack(alignment: .top, spacing: spacing * 2) {
                    VStack(alignment: .leading, spacing: spacing) {
                        ForEach(Array(KeyboardGeometry.main(config.layout).enumerated()), id: \.offset) { _, keys in
                            row(keys)
                        }
                    }
                    if config.showNavigation || !overlay {
                        VStack(spacing: spacing) {
                            ForEach(Array(KeyboardGeometry.navigation.enumerated()), id: \.offset) { _, keys in
                                row(keys)
                            }
                        }
                    }
                }
            }
            if onlyExtended {
                HStack(alignment: .top, spacing: spacing * 2) {
                    VStack(alignment: .leading, spacing: spacing) {
                        Text("Extended function keys").font(.caption).foregroundStyle(.secondary)
                        row(KeyboardGeometry.extendedFunctions)
                    }
                    VStack(alignment: .leading, spacing: spacing) {
                        Text("Numeric keypad").font(.caption).foregroundStyle(.secondary)
                        ForEach(Array(KeyboardGeometry.keypad.enumerated()), id: \.offset) { _, keys in
                            row(keys)
                        }
                    }
                }
            } else if overlay && config.showNavigation {
                let rows = KeyboardGeometry.keypad.filter { keys in
                    keys.contains { config.decorations[$0.id]?.isEmpty == false }
                }
                let functions = KeyboardGeometry.extendedFunctions.filter { config.decorations[$0.id]?.isEmpty == false }
                if !rows.isEmpty || (config.showFunctionRow && !functions.isEmpty) {
                    HStack(alignment: .top, spacing: spacing * 2) {
                        if config.showFunctionRow { row(functions) }
                        VStack(alignment: .leading, spacing: spacing) {
                            ForEach(Array(rows.enumerated()), id: \.offset) { _, keys in row(keys) }
                        }
                    }
                    .padding(.top, spacing)
                }
            }
        }
        .fixedSize()
    }

    private func row(_ keys: [LegendKey]) -> some View {
        HStack(spacing: spacing) {
            ForEach(keys) { key in
                if key.id == "-1" {
                    Color.clear.frame(width: width(key), height: unit * 1.06)
                } else if let select {
                    Button { select(key) } label: { cap(key) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(key.name)
                        .accessibilityValue(config.decorations[key.id]?.label ?? "")
                        .accessibilityAddTraits(selected == key.id ? .isSelected : [])
                        .help(key.name)
                } else {
                    cap(key)
                }
            }
        }
    }

    private func width(_ key: LegendKey) -> CGFloat {
        unit * key.width + spacing * (key.width - 1)
    }

    private func cap(_ key: LegendKey) -> some View {
        let item = config.decorations[key.id] ?? KeyDecoration()
        let assigned = !item.isEmpty
        let active = selected == key.id
        let shape = RoundedRectangle(cornerRadius: unit * 0.16, style: .continuous)
        return VStack(alignment: .leading, spacing: 1) {
            Text(key.label)
                .font(.system(size: max(8, unit * 0.22), weight: .semibold, design: .monospaced))
                .foregroundStyle(assigned || active ? .primary : .secondary)
                .opacity(!overlay || assigned || config.showEmptyLabels ? 1 : 0)
                .lineLimit(1)
            if assigned {
                Spacer(minLength: 0)
                if item.kind != .none {
                    DecorationIcon(item: item, size: unit * 0.39)
                        .frame(maxWidth: .infinity)
                }
                if !item.label.isEmpty {
                    Text(item.label)
                        .font(.system(size: max(8, unit * 0.21), weight: .medium))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, unit * 0.12)
        .padding(.vertical, unit * 0.085)
        .frame(width: width(key), height: unit * 1.06, alignment: .topLeading)
        .background(active ? Color.accentColor.opacity(0.23) : Color.primary.opacity(assigned ? 0.12 : 0.045), in: shape)
        .overlay { shape.strokeBorder(active ? Color.accentColor : Color.primary.opacity(assigned ? 0.20 : 0.075), lineWidth: active ? 1.5 : 1) }
        .contentShape(shape)
    }
}

struct OverlaySurface: View {
    let config: LegendConfiguration
    let unit: CGFloat
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 23, style: .continuous) }

    private var content: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 7) {
                Image(systemName: "command").font(.system(size: 12, weight: .semibold))
                Text("Legend").font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 10)
                Text(config.includeShift ? "⌃⌥⇧⌘" : "⌃⌥⌘")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(.secondary)
            }
            KeyboardView(config: config, unit: unit, overlay: true)
        }
        .fixedSize()
        .padding(unit * 0.38)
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
