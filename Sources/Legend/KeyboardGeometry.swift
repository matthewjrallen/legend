import Foundation

struct LegendKey: Identifiable {
    let id: String
    let label: String
    let name: String
    let width: Double

    init(_ code: Int, _ label: String, _ width: Double = 1, name: String? = nil) {
        id = String(code)
        self.label = label
        self.width = width
        self.name = name ?? label
    }
}

enum KeyboardGeometry {
    static let functions = [LegendKey(53, "esc", 1.35, name: "Escape")] + zip([122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111], 1...12)
        .map { LegendKey($0.0, "F\($0.1)") }
    static let navigation = [
        [LegendKey(114, "help", name: "Help or Insert"), LegendKey(115, "↖", name: "Home"), LegendKey(116, "⇞", name: "Page Up")],
        [LegendKey(117, "⌦", name: "Forward Delete"), LegendKey(119, "↘", name: "End"), LegendKey(121, "⇟", name: "Page Down")],
        [LegendKey(123, "←", name: "Left Arrow"), LegendKey(126, "↑", name: "Up Arrow"), LegendKey(124, "→", name: "Right Arrow")],
        [LegendKey(125, "↓", name: "Down Arrow")]
    ]
    static let keypad = [
        [LegendKey(71, "clear"), LegendKey(81, "="), LegendKey(75, "/"), LegendKey(67, "*")],
        [LegendKey(89, "7"), LegendKey(91, "8"), LegendKey(92, "9"), LegendKey(78, "−")],
        [LegendKey(86, "4"), LegendKey(87, "5"), LegendKey(88, "6"), LegendKey(69, "+")],
        [LegendKey(83, "1"), LegendKey(84, "2"), LegendKey(85, "3"), LegendKey(76, "⌅", name: "Keypad Enter")],
        [LegendKey(82, "0", 2), LegendKey(65, ".")]
    ]
    static let extendedFunctions = zip([105, 107, 113, 106, 64, 79, 80, 90], 13...20)
        .map { LegendKey($0.0, "F\($0.1)") }

    static func main(_ layout: KeyboardLayout) -> [[LegendKey]] {
        let iso = layout == .ukISO
        return [
            [.init(50, iso ? "§" : "`"), .init(18,"1"), .init(19,"2"), .init(20,"3"), .init(21,"4"), .init(23,"5"), .init(22,"6"), .init(26,"7"), .init(28,"8"), .init(25,"9"), .init(29,"0"), .init(27,"−"), .init(24,"="), .init(51,"⌫",1.7,name:"Delete")],
            [.init(48,"tab",1.5,name:"Tab"), .init(12,"Q"), .init(13,"W"), .init(14,"E"), .init(15,"R"), .init(17,"T"), .init(16,"Y"), .init(32,"U"), .init(34,"I"), .init(31,"O"), .init(35,"P"), .init(33,"["), .init(30,"]"), .init(iso ? 36 : 42,iso ? "↩" : "\\",1.2,name:iso ? "Return" : "Backslash")],
            [.init(57,"caps",1.75,name:"Caps Lock"), .init(0,"A"), .init(1,"S"), .init(2,"D"), .init(3,"F"), .init(5,"G"), .init(4,"H"), .init(38,"J"), .init(40,"K"), .init(37,"L"), .init(41,";"), .init(39,"'")] +
                (iso ? [.init(42,"#"), .init(-1,"",0.95,name:"Return spacer")] : [.init(36,"return",1.95,name:"Return")]),
            [.init(56,"⇧",iso ? 1.3 : 2.3,name:"Left Shift")] + (iso ? [.init(10,"\\",name:"ISO Backslash")] : []) +
                [.init(6,"Z"), .init(7,"X"), .init(8,"C"), .init(9,"V"), .init(11,"B"), .init(45,"N"), .init(46,"M"), .init(43,","), .init(47,"."), .init(44,"/"), .init(60,"⇧",2.4,name:"Right Shift")],
            [.init(63,"fn",name:"Function"), .init(59,"⌃",name:"Left Control"), .init(58,"⌥",name:"Left Option"), .init(55,"⌘",1.3,name:"Left Command"), .init(49,"space",6.1,name:"Space"), .init(54,"⌘",1.3,name:"Right Command"), .init(61,"⌥",name:"Right Option"), .init(62,"⌃",name:"Right Control")]
        ]
    }

    static func overlayExtras(_ config: LegendConfiguration, layer: ModifierLayer = .hyperkey) -> [[LegendKey]] {
        let candidates = (config.showFunctionRow ? extendedFunctions : []) +
            (config.showNavigation ? keypad.flatMap { $0 } : [])
        let decorated = candidates.filter { config[layer].decorations[$0.id]?.isEmpty == false }
        return stride(from: 0, to: decorated.count, by: 12).map { start in
            Array(decorated[start..<min(start + 12, decorated.count)])
        }
    }

    static var allKeys: [LegendKey] {
        functions + main(.usANSI).flatMap { $0 } + main(.ukISO).flatMap { $0 } +
            navigation.flatMap { $0 } + keypad.flatMap { $0 } + extendedFunctions
    }
    static var allIDs: Set<String> { Set(allKeys.filter { $0.id != "-1" }.map(\.id)) }
    static func key(forLegacyName name: String) -> String? {
        let aliases = ["control":"⌃", "option":"⌥", "command":"⌘", "shift":"⇧", "delete":"⌫", "-":"−"]
        return allKeys.first { $0.label == (aliases[name] ?? name) || $0.name.lowercased() == name }?.id
    }
}
