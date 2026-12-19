import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

enum IconLibrary {
    static let groups: [(name: String, terms: String, symbols: String)] = [
        ("Applications", "app launch software", "app app.badge app.dashed app.fill square.grid.2x2 square.grid.3x3 app.connected.to.app.below macwindow laptopcomputer desktopcomputer display macbook.gen2 macmini terminal hammer wrench.and.screwdriver"),
        ("System", "device computer power settings", "gear gearshape gearshape.2 sliders.horizontal.3 slider.horizontal.3 cpu memorychip lock lock.open lock.shield shield key battery.100percent power sleep wifi bluetooth externaldrive internaldrive eject restart fan"),
        ("Productivity", "organize note work edit", "calendar reminder checklist list.bullet list.number text.badge.checkmark note text.alignleft text.quote highlighter pencil pencil.and.outline square.and.pencil eraser scissors paperclip clipboard doc.on.clipboard clock timer stopwatch alarm checkmark.circle flag pin tag"),
        ("Windows", "tile resize fullscreen layout", "macwindow macwindow.on.rectangle rectangle rectangle.split.2x1 rectangle.split.2x2 rectangle.split.3x1 rectangle.inset.filled rectangle.on.rectangle rectangle.on.rectangle.angled rectangle.portrait sidebar.left sidebar.right sidebar.leading sidebar.trailing square.on.square plus.rectangle arrow.up.left.and.arrow.down.right arrow.down.right.and.arrow.up.left"),
        ("Screenshots", "capture camera snapshot crop", "camera camera.fill camera.viewfinder viewfinder viewfinder.circle rectangle.dashed rectangle.dashed.badge.record crop crop.rotate photo photo.on.rectangle photo.stack photo.artframe text.viewfinder barcode.viewfinder document.viewfinder"),
        ("Video", "record movie screen stream", "video video.fill video.slash video.badge.plus film film.stack play.rectangle play.circle pause.circle stop.circle record.circle dot.radiowaves.left.and.right tv pip pip.exit camera.aperture slowmo waveform"),
        ("Audio", "sound microphone music volume", "speaker speaker.slash speaker.wave.1 speaker.wave.2 speaker.wave.3 mic mic.fill mic.slash headphones earbuds airpodspro music.note music.note.list music.mic waveform waveform.circle waveform.path equalizer hifispeaker radio"),
        ("Development", "code dev programming build source git", "chevron.left.forwardslash.chevron.right terminal terminal.fill curlybraces curlybraces.square number number.square function command option control shift escape delete.left hammer wrench screwdriver apple.terminal ladybug testtube.2 point.3.connected.trianglepath branch cpu"),
        ("Files and folders", "document archive local file", "folder folder.fill folder.badge.plus folder.badge.gearshape doc doc.fill doc.text doc.richtext doc.plaintext doc.on.doc doc.on.doc.fill doc.zipper archivebox tray tray.full tray.and.arrow.down tray.and.arrow.up externaldrive.badge.plus trash"),
        ("Communication", "talk email chat calls", "message message.fill bubble.left bubble.left.and.bubble.right bubble.left.and.text.bubble.right quote.bubble envelope envelope.open envelope.badge paperplane phone phone.fill phone.connection person person.crop.circle person.2 person.3 bell bell.slash megaphone"),
        ("Internet", "web browser search connection", "globe network safari compass.drawing link link.circle antenna.radiowaves.left.and.right wifi wifi.slash bolt.horizontal.circle cloud cloud.bolt cloud.fill icloud icloud.and.arrow.down icloud.and.arrow.up arrow.down.to.line arrow.up.to.line magnifyingglass"),
        ("Navigation", "move direction map back forward", "arrow.left arrow.right arrow.up arrow.down chevron.left chevron.right chevron.up chevron.down arrow.uturn.left arrow.uturn.right arrow.left.arrow.right arrow.up.arrow.down arrow.turn.up.left arrow.turn.down.right location location.fill location.circle map map.fill signpost.right arrow.triangle.turn.up.right.diamond"),
        ("Shortcuts and automation", "keyboard hotkey hyper shortcut action", "keyboard keyboard.fill keyboard.chevron.compact.down command option control shift escape capslock globe.sparkle bolt bolt.circle sparkles magicwand cursorarrow cursorarrow.click cursorarrow.rays switch.2 togglepower repeat shuffle arrow.clockwise arrow.triangle.branch gearshape.arrow.trianglehead.2.clockwise.rotate.90"),
        ("Accessibility", "assistive access reading display", "accessibility accessibilty.badge.arrow.up.right figure.roll figure.walk figure.wave eye eye.slash ear ear.and.waveform hearingdevice.ear hand.raised hand.tap character textformat.size textformat.abc speaker.wave.3 quote.bubble captions.bubble rectangle.3.group loupe"),
        ("Focus and appearance", "display color design theme", "sun.max sun.min moon moon.fill moon.stars circle.lefthalf.filled paintbrush paintpalette eyedropper square.on.circle circle.hexagongrid.fill circle.grid.3x3 view.3d rotate.right star heart flame drop leaf bolt.heart")
    ]

    static let availableGroups: [(name: String, terms: String, symbols: [String])] = groups.map {
        ($0.name, $0.terms, $0.symbols.split(separator: " ").map(String.init).filter(isSymbol))
    }

    static func isSymbol(_ name: String) -> Bool {
        !name.isEmpty && NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
    }

    static func app(at url: URL) -> AppReference? {
        guard url.isFileURL, url.pathExtension.lowercased() == "app", let bundle = Bundle(url: url) else { return nil }
        let names = ["CFBundleDisplayName", "CFBundleName"]
            .compactMap { bundle.object(forInfoDictionaryKey: $0) as? String }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let name = names.first { !$0.isEmpty } ?? url.deletingPathExtension().lastPathComponent
        return AppReference(bundleID: bundle.bundleIdentifier, name: name, path: url.path)
    }

    private static let applicationIcons = NSCache<NSString, NSImage>()

    static func appIcon(_ reference: AppReference) -> NSImage? {
        let url = reference.bundleID.flatMap(NSWorkspace.shared.urlForApplication(withBundleIdentifier:)) ??
            URL(fileURLWithPath: reference.path)
        let cacheKey = url.path as NSString
        if let icon = applicationIcons.object(forKey: cacheKey) { return icon }
        guard let resolved = app(at: url), reference.bundleID == nil || reference.bundleID == resolved.bundleID else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        applicationIcons.countLimit = 120
        applicationIcons.setObject(icon, forKey: cacheKey)
        return icon
    }

    static func makeManagedImage(_ url: URL) throws -> Data {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 160
              ] as CFDictionary),
              let data = NSBitmapImageRep(cgImage: thumbnail).representation(using: .png, properties: [:]),
              data.count <= LegendConfiguration.maxImageSize else { throw ConfigurationError.image }
        return data
    }

    static func isManagedImage(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == UTType.png.identifier,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return false }
        return (1...160).contains(width) && (1...160).contains(height)
    }

    static func color(_ hex: String) -> Color {
        let value = UInt32(hex, radix: 16) ?? 0x587AF6
        return Color(red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
    }

    static func hex(_ color: Color) -> String {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return "587AF6" }
        return String(format: "%02X%02X%02X", Int((rgb.redComponent * 255).rounded()),
                      Int((rgb.greenComponent * 255).rounded()), Int((rgb.blueComponent * 255).rounded()))
    }
}

struct DecorationIcon: View {
    let item: KeyDecoration
    var size: CGFloat = 24
    private var tint: Color { item.style == .tint ? IconLibrary.color(item.tint) : .primary }

    var body: some View {
        Group {
            switch item.kind {
            case .none: EmptyView()
            case .symbol: symbol(item.symbol)
            case .application, .badged:
                Group {
                    if let app = item.app, let icon = IconLibrary.appIcon(app) {
                        styled(Image(nsImage: icon))
                    } else { symbol("app.dashed") }
                }
                .overlay(alignment: .bottomTrailing) {
                    if item.kind == .badged, IconLibrary.isSymbol(item.badge) {
                        Image(systemName: item.badge)
                            .font(.system(size: size * 0.38, weight: .semibold))
                            .foregroundStyle(item.style == .tint ? tint : Color.white)
                            .frame(width: size * 0.73, height: size * 0.73)
                            .background(Color.black.opacity(0.85), in: Circle())
                            .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 0.8))
                            .offset(x: size * 0.22, y: size * 0.14)
                    }
                }
            case .image:
                if let data = item.image, let image = NSImage(data: data) {
                    styled(Image(nsImage: image))
                } else { symbol("photo") }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: IconLibrary.isSymbol(name) ? name : "questionmark.square.dashed")
            .font(.system(size: size * 0.76, weight: .medium))
            .symbolRenderingMode(item.style == .original ? .multicolor : .monochrome)
            .foregroundStyle(tint)
    }

    private func styled(_ image: Image) -> some View {
        image.renderingMode(item.style == .original ? .original : .template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(tint)
    }
}
