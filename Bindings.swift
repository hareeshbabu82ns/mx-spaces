import CoreGraphics
import Foundation

// What each button and shortcut does: the built-in defaults, and the changes made in the Bindings window.

// MARK: - Key combinations

struct Mods: OptionSet, Hashable {
    let rawValue: UInt8
    static let cmd = Mods(rawValue: 1), ctrl = Mods(rawValue: 2), shift = Mods(rawValue: 4), opt = Mods(rawValue: 8)

    /// Each modifier with its key codes and event flags for the left and right key.
    static let table: [(mod: Mods, name: String, mask: CGEventFlags, left: (key: CGKeyCode, bit: UInt64), right: (key: CGKeyCode, bit: UInt64))] = [
        (.cmd, "cmd", .maskCommand, (55, 0x8), (54, 0x10)),
        (.ctrl, "ctrl", .maskControl, (59, 0x1), (62, 0x2000)),
        (.shift, "shift", .maskShift, (56, 0x2), (60, 0x4)),
        (.opt, "opt", .maskAlternate, (58, 0x20), (61, 0x40)),
    ]

    init(rawValue: UInt8) { self.rawValue = rawValue }
    init(_ flags: CGEventFlags) { self = Mods.table.reduce(into: []) { if flags.contains($1.mask) { $0.insert($1.mod) } } }

    /// Event flags for these modifiers, as if the left-hand keys were held.
    var flags: CGEventFlags {
        Mods.table.reduce(into: []) { if contains($1.mod) { $0.formUnion([$1.mask, CGEventFlags(rawValue: $1.left.bit)]) } }
    }
}

/// A key with modifiers. A nil key means just the modifiers, tapped.
struct Combo: Hashable {
    var key: CGKeyCode?
    var mods: Mods
    init(_ mods: Mods, _ key: CGKeyCode?) { self.mods = mods; self.key = key }

    /// Saved as "cmd+ctrl:123", or "cmd:" for a tap.
    init?(_ text: String) {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        mods = []
        for name in parts[0].split(separator: "+") {
            guard let m = Mods.table.first(where: { $0.name == name }) else { return nil }
            mods.insert(m.mod)
        }
        key = CGKeyCode(parts[1])
        if key == nil && (!parts[1].isEmpty || mods.isEmpty) { return nil }
    }
    var text: String {
        Mods.table.filter { mods.contains($0.mod) }.map(\.name).joined(separator: "+") + ":" + (key.map(String.init) ?? "")
    }

    /// Plain typing must never be taken over: a trigger needs Cmd, Ctrl or Option, or a function key.
    var canTrigger: Bool {
        guard let k = key else { return false }
        return !mods.isDisjoint(with: [.cmd, .ctrl, .opt]) || Keys.function.contains(k)
    }

    /// UTM takes these held together as "capture the mouse".
    var capturesMouse: Bool { mods.contains([.ctrl, .opt]) || mods.contains([.cmd, .opt]) }

    /// How it reads on a Mac (⌃⌘→), or on the guest's own keyboard (Win+Ctrl+→).
    func label(for guest: Guest = .mac) -> String {
        let k = key.map(Keys.name)
        if guest == .mac {
            let order: [(Mods, String)] = [(.ctrl, "⌃"), (.opt, "⌥"), (.shift, "⇧"), (.cmd, "⌘")]
            return order.filter { mods.contains($0.0) }.map(\.1).joined() + (k ?? "")
        }
        let order: [(Mods, String)] = [(.cmd, guest == .windows ? "Win" : "Super"), (.ctrl, "Ctrl"), (.opt, "Alt"), (.shift, "Shift")]
        return (order.filter { mods.contains($0.0) }.map(\.1) + (k.map { [$0] } ?? [])).joined(separator: "+")
    }
}

enum Keys {
    static let left: CGKeyCode = 123, right: CGKeyCode = 124, down: CGKeyCode = 125, up: CGKeyCode = 126
    static let tab: CGKeyCode = 48, space: CGKeyCode = 49, escape: CGKeyCode = 53, s: CGKeyCode = 1
    static let pageUp: CGKeyCode = 116, pageDown: CGKeyCode = 121
    static let function: Set<CGKeyCode> = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90]

    /// Flags a real keyboard sets on some keys.
    static func flags(_ k: CGKeyCode) -> CGEventFlags {
        if (left...up).contains(k) { return [.maskSecondaryFn, .maskNumericPad] }
        return function.contains(k) || [pageUp, pageDown, 115, 119, 117].contains(k) ? .maskSecondaryFn : []
    }

    /// Keys whose Cmd shortcut belongs to a menu in the VM app: Quit, Close, Hide, Minimize, New, Open, Settings, next window.
    private static let menuKeys: Set<CGKeyCode> = [12, 13, 4, 46, 45, 31, 43, 50]
    /// Flags for a key sent to a VM app. Leaves Cmd off those keys, or UTM would quit or close the VM's
    /// window itself. The guest still sees Cmd, because it is pressed as a key of its own.
    static func guestFlags(_ k: CGKeyCode, _ held: CGEventFlags) -> CGEventFlags {
        let f = held.union(flags(k))
        return menuKeys.contains(k) ? f.subtracting([.maskCommand, CGEventFlags(rawValue: 0x18)]) : f
    }

    static func name(_ k: CGKeyCode) -> String { names[k] ?? "Key \(k)" }
    private static let names: [CGKeyCode: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E",
        15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-",
        28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 36: "Return", 37: "L", 38: "J", 39: "'",
        40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "Tab", 49: "Space", 50: "`",
        51: "Delete", 53: "Esc", 76: "Enter", 115: "Home", 116: "Page Up", 117: "Forward Delete", 119: "End", 121: "Page Down",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11",
        111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]
}

// MARK: - Triggers, actions and scopes

enum MouseTrigger: String, CaseIterable {
    case thumbClick, thumbUp, thumbDown, thumbLeft, thumbRight, back, forward, middle
    var label: String {
        switch self {
        case .thumbClick: return "Thumb button click"
        case .thumbUp: return "Thumb button + move up"
        case .thumbDown: return "Thumb button + move down"
        case .thumbLeft: return "Thumb button + move left"
        case .thumbRight: return "Thumb button + move right"
        case .back: return "Back side button"
        case .forward: return "Forward side button"
        case .middle: return "Middle button"
        }
    }
    /// macOS mouse button numbers. The thumb button has none.
    init?(button: Int64) {
        switch button { case 2: self = .middle; case 3: self = .back; case 4: self = .forward; default: return nil }
    }
}

enum Trigger: Hashable {
    case mouse(MouseTrigger), key(Combo)
    init?(_ text: String) {
        if let m = MouseTrigger(rawValue: text) { self = .mouse(m) }
        else if text.hasPrefix("key "), let c = Combo(String(text.dropFirst(4))), c.canTrigger { self = .key(c) }
        else { return nil }
    }
    var text: String {
        switch self { case .mouse(let m): return m.rawValue; case .key(let c): return "key " + c.text }
    }
    var label: String {
        switch self { case .mouse(let m): return m.label; case .key(let c): return c.label() }
    }
}

enum Action: Hashable {
    case press(Combo)
    case off             // left alone: side buttons go back and forward, shortcuts do what they normally do
    case paused(Combo)   // the same, but remembers what it did
    init?(_ text: String) {
        if text == "off" { self = .off }
        else if text.hasPrefix("off "), let c = Combo(String(text.dropFirst(4))) { self = .paused(c) }
        else if let c = Combo(text) { self = .press(c) }
        else { return nil }
    }
    var text: String {
        switch self { case .off: return "off"; case .paused(let c): return "off " + c.text; case .press(let c): return c.text }
    }
    var isOn: Bool { if case .press = self { return true } else { return false } }
    var combo: Combo? { switch self { case .off: return nil; case .paused(let c), .press(let c): return c } }
}

/// Where a binding applies. In a VM its own bindings win, then those for its system, then those for
/// all VMs, then the defaults for its system.
enum Scope: Hashable {
    case mac, allVMs, system(Guest), vm(String)
    var text: String {
        switch self {
        case .mac: return "mac"
        case .allVMs: return "vms"
        case .system(let g): return "system:" + g.rawValue
        case .vm(let n): return "vm:" + n
        }
    }
}

// MARK: - Guests

enum Guest: String, CaseIterable { case mac = "macOS", windows = "Windows", linux = "Linux" }

/// The guest OS, judged by the VM's name (its window title). Anything unrecognised counts as macOS.
func guestOS(named title: String) -> Guest {
    let t = title.lowercased()
    // Short names must be whole words: "arch" is also in "research", "win" in "darwin".
    let words = Set(t.split { !$0.isLetter && !$0.isNumber }.map(String.init))
    if ["linux", "ubuntu", "debian", "fedora", "suse"].contains(where: t.contains)
        || !words.isDisjoint(with: ["arch", "mint", "kali", "nixos", "centos", "rhel"]) { return .linux }
    if t.contains("windows") || !words.isDisjoint(with: ["win", "win7", "win8", "win10", "win11"]) { return .windows }
    return .mac
}

/// True for UTM's own windows, which aren't VMs. The VM list is titled "UTM", or "UTM – name"
/// with a VM selected; a VM's own window is titled with just its name.
func isUTMWindow(_ title: String) -> Bool {
    ["UTM", "UTM Library", "UTM Server"].contains(title) || title.hasPrefix("UTM \u{2013} ")
}

// MARK: - Defaults

enum Defaults {
    private static func mouse(up: Combo, down: Combo, left: Combo, right: Combo) -> [Trigger: Action] {
        // Trackpad-style: moving the mouse left shows the desktop to the right.
        [.mouse(.thumbClick): .press(up), .mouse(.thumbUp): .press(up), .mouse(.thumbDown): .press(down),
         .mouse(.thumbLeft): .press(right), .mouse(.thumbRight): .press(left),
         .mouse(.back): .press(right), .mouse(.forward): .press(left)]
    }
    private static let cmdTab = Combo(.cmd, Keys.tab), cmdSpace = Combo(.cmd, Keys.space)

    /// Mission Control, App windows, and switching desktops.
    static let mac = mouse(up: Combo(.ctrl, Keys.up), down: Combo(.ctrl, Keys.down),
                           left: Combo(.ctrl, Keys.left), right: Combo(.ctrl, Keys.right))

    static func vm(_ guest: Guest) -> [Trigger: Action] {
        switch guest {
        case .mac:
            return mac.merging([.key(cmdTab): .press(cmdTab), .key(cmdSpace): .press(cmdSpace)]) { $1 }
        case .windows:   // Task View, switching desktops, Alt+Tab, Search
            let taskView = Combo(.cmd, Keys.tab)
            return mouse(up: taskView, down: taskView, left: Combo([.cmd, .ctrl], Keys.left), right: Combo([.cmd, .ctrl], Keys.right))
                .merging([.key(cmdTab): .press(Combo(.opt, Keys.tab)), .key(cmdSpace): .press(Combo(.cmd, Keys.s))]) { $1 }
        case .linux:     // GNOME: overview, switching workspaces, app switcher
            // Not Ctrl+Alt+arrow: UTM takes Ctrl+Option as "capture the mouse".
            let overview = Combo(.cmd, nil)
            return mouse(up: overview, down: overview, left: Combo(.cmd, Keys.pageUp), right: Combo(.cmd, Keys.pageDown))
                .merging([.key(cmdTab): .press(cmdTab), .key(cmdSpace): .press(overview)]) { $1 }
        }
    }
}

// MARK: - Common shortcuts, off until turned on in the Bindings window

struct Common: Hashable {
    let name: String, trigger: Combo?, press: Combo   // no trigger: pick a key or mouse button for it

    static func list(_ scope: Scope, guest: Guest?) -> [Common] {
        switch (scope, guest) {
        case (.mac, _): return thisMac
        case (.allVMs, _), (_, nil): return []   // they differ per system
        case (_, .mac?): return macVM
        case (_, .windows?): return windowsVM
        case (_, .linux?): return linuxVM
        }
    }

    /// What a combination is called, for showing next to it.
    static func name(of c: Combo, guest: Guest) -> String? {
        let own: [(String, Combo)]
        switch guest {
        case .mac: own = [("Mission Control", Combo(.ctrl, Keys.up)), ("App windows", Combo(.ctrl, Keys.down)),
                          ("Desktop left", Combo(.ctrl, Keys.left)), ("Desktop right", Combo(.ctrl, Keys.right)),
                          ("App switcher", Combo(.cmd, Keys.tab)), ("Spotlight", Combo(.cmd, Keys.space))]
        case .windows: own = [("Task View", Combo(.cmd, Keys.tab)), ("App switcher", Combo(.opt, Keys.tab)), ("Search", Combo(.cmd, Keys.s)),
                              ("Desktop left", Combo([.cmd, .ctrl], Keys.left)), ("Desktop right", Combo([.cmd, .ctrl], Keys.right))]
        case .linux: own = [("Overview", Combo(.cmd, nil)), ("App switcher", Combo(.cmd, Keys.tab)),
                            ("Workspace left", Combo(.cmd, Keys.pageUp)), ("Workspace right", Combo(.cmd, Keys.pageDown))]
        }
        return own.first { $0.1 == c }?.0 ?? (guest == .mac ? thisMac + macVM : guest == .windows ? windowsVM : linuxVM).first { $0.press == c }?.name
    }

    private static func same(_ name: String, _ c: Combo) -> Common { Common(name: name, trigger: c, press: c) }
    private static func unset(_ name: String, _ c: Combo) -> Common { Common(name: name, trigger: nil, press: c) }

    private static let thisMac = [
        unset("Copy", Combo(.cmd, 8)), unset("Paste", Combo(.cmd, 9)), unset("Undo", Combo(.cmd, 6)),
        unset("Back", Combo(.cmd, 33)), unset("Forward", Combo(.cmd, 30)),
        unset("New tab", Combo(.cmd, 17)), unset("Close window or tab", Combo(.cmd, 13)),
        unset("App switcher", Combo(.cmd, Keys.tab)), unset("Spotlight", Combo(.cmd, Keys.space)),
        unset("Screenshot of an area", Combo([.cmd, .shift], 21)), unset("Lock screen", Combo([.cmd, .ctrl], 12)),
    ]
    /// Taken by this Mac or by UTM's own menus otherwise. The rest already reaches a macOS VM.
    private static let macVM = [
        same("Quit app", Combo(.cmd, 12)), same("Close window or tab", Combo(.cmd, 13)), same("Hide app", Combo(.cmd, 4)),
        same("Minimize", Combo(.cmd, 46)), same("Next window", Combo(.cmd, 50)), same("New window", Combo(.cmd, 45)),
        same("Open", Combo(.cmd, 31)), same("Settings", Combo(.cmd, 43)),
        same("Mission Control", Combo(.ctrl, Keys.up)), same("App windows", Combo(.ctrl, Keys.down)),
        same("Desktop left", Combo(.ctrl, Keys.left)), same("Desktop right", Combo(.ctrl, Keys.right)),
        same("Screenshot", Combo([.cmd, .shift], 20)), same("Screenshot of an area", Combo([.cmd, .shift], 21)),
        same("Screenshot tools", Combo([.cmd, .shift], 23)), same("Lock screen", Combo([.cmd, .ctrl], 12)),
    ]
    /// Mac habits turned into Ctrl shortcuts.
    private static let editing: [Common] = [
        ("Copy", 8), ("Paste", 9), ("Cut", 7), ("Undo", 6), ("Select all", 0), ("Save", 1), ("Find", 3), ("New", 45), ("Open", 31),
        ("Print", 35), ("New tab", 17), ("Close tab", 13), ("Reload", 15),
    ].map { Common(name: $0.0, trigger: Combo(.cmd, $0.1), press: Combo(.ctrl, $0.1)) } + [
        Common(name: "Start of line", trigger: Combo(.cmd, Keys.left), press: Combo([], 115)),
        Common(name: "End of line", trigger: Combo(.cmd, Keys.right), press: Combo([], 119)),
        Common(name: "Quit app", trigger: Combo(.cmd, 12), press: Combo(.opt, 118)),
    ]
    private static let windowsVM = editing + [
        Common(name: "Redo", trigger: Combo([.cmd, .shift], 6), press: Combo(.ctrl, 16)),
        Common(name: "Minimize", trigger: Combo(.cmd, 46), press: Combo(.cmd, Keys.down)),
        Common(name: "Show desktop", trigger: Combo([], 103), press: Combo(.cmd, 2)),
        Common(name: "File Explorer", trigger: Combo([.cmd, .shift], 14), press: Combo(.cmd, 14)),
        Common(name: "Settings", trigger: Combo(.cmd, 43), press: Combo(.cmd, 34)),
        Common(name: "Screenshot of an area", trigger: Combo([.cmd, .shift], 21), press: Combo([.cmd, .shift], 1)),
        Common(name: "Lock screen", trigger: Combo([.cmd, .ctrl], 12), press: Combo(.cmd, 37)),
    ]
    private static let linuxVM = editing + [
        Common(name: "Redo", trigger: Combo([.cmd, .shift], 6), press: Combo([.ctrl, .shift], 6)),
        Common(name: "Copy in Terminal", trigger: Combo([.cmd, .shift], 8), press: Combo([.ctrl, .shift], 8)),
        Common(name: "Paste in Terminal", trigger: Combo([.cmd, .shift], 9), press: Combo([.ctrl, .shift], 9)),
        Common(name: "Minimize", trigger: Combo(.cmd, 46), press: Combo(.cmd, 4)),
        Common(name: "Lock screen", trigger: Combo([.cmd, .ctrl], 12), press: Combo(.cmd, 37)),
    ]
}

// MARK: - Settings (saved with `defaults`, in local.hareesh.mxspaces)

final class Settings {
    private let store: UserDefaults
    private var bindings: [String: [String: String]]   // scope: trigger: action
    private(set) var keyTriggers: Set<Combo> = []      // every shortcut bound anywhere, for a quick first check

    init(_ store: UserDefaults) {
        self.store = store
        bindings = store.dictionary(forKey: "bindings") as? [String: [String: String]] ?? [:]
        index()
    }

    var enabled: Bool { get { flag("enabled") } set { store.set(newValue, forKey: "enabled") } }
    /// Off: VM windows are treated like any other window on this Mac.
    var routeToVM: Bool { get { flag("routeToVM") } set { store.set(newValue, forKey: "routeToVM") } }
    /// Raw mouse counts per extra desktop switch while the thumb button is held (250 is ~6 mm).
    var swipeStep: Int {
        get { min(max(store.object(forKey: "swipeStep") as? Int ?? 250, 100), 1000) }
        set { store.set(newValue, forKey: "swipeStep") }
    }
    /// Seconds to hold the thumb button still to get out of a VM.
    var escapeHold: Double {
        get { min(max(store.object(forKey: "escapeHold") as? Double ?? 0.5, 0.2), 2) }
        set { store.set(newValue, forKey: "escapeHold") }
    }
    private func flag(_ key: String) -> Bool { store.object(forKey: key) as? Bool ?? true }

    // MARK: VMs

    /// VMs seen so far or added by hand, so they can be given their own bindings.
    var knownVMs: [String] { store.stringArray(forKey: "knownVMs") ?? [] }
    func remember(vm title: String) {
        guard !title.isEmpty, !knownVMs.contains(title) else { return }
        store.set(knownVMs + [title], forKey: "knownVMs")
    }
    func forget(vm title: String) {
        store.set(knownVMs.filter { $0 != title }, forKey: "knownVMs")
        setChoice(nil, for: title)
        reset(.vm(title))
    }

    /// What was picked for a VM: a guest OS, "none" (not a VM), or nil (go by its name).
    func choice(for title: String) -> String? { (store.dictionary(forKey: "guests") as? [String: String])?[title] }
    func setChoice(_ choice: String?, for title: String) {
        var all = store.dictionary(forKey: "guests") as? [String: String] ?? [:]
        all[title] = choice
        store.set(all, forKey: "guests")
    }
    /// Nil if this window was marked as not being a VM.
    func guest(for title: String) -> Guest? {
        let c = choice(for: title)
        return c == "none" ? nil : c.flatMap(Guest.init) ?? guestOS(named: title)
    }

    // MARK: Bindings

    /// The change made in this scope itself, if any.
    func own(_ trigger: Trigger, _ scope: Scope) -> Action? { bindings[scope.text]?[trigger.text].flatMap(Action.init) }

    func set(_ action: Action?, for trigger: Trigger, _ scope: Scope) {
        bindings[scope.text, default: [:]][trigger.text] = action?.text
        save(scope)
    }
    func reset(_ scope: Scope) { bindings[scope.text] = nil; save(scope) }
    func isChanged(_ scope: Scope) -> Bool { !(bindings[scope.text] ?? [:]).isEmpty }

    private func save(_ scope: Scope) {
        if bindings[scope.text]?.isEmpty == true { bindings[scope.text] = nil }
        store.set(bindings, forKey: "bindings")
        index()
    }

    /// What a trigger does on this Mac, or in a VM.
    func onMac(_ t: Trigger) -> Action { own(t, .mac) ?? Defaults.mac[t] ?? .off }
    func inVM(_ t: Trigger, _ title: String, _ guest: Guest) -> Action {
        own(t, .vm(title)) ?? own(t, .system(guest)) ?? own(t, .allVMs) ?? Defaults.vm(guest)[t] ?? .off
    }

    /// Shortcuts on this Mac need the keyboard watched all the time, so know whether there are any.
    var macHasShortcuts: Bool {
        triggers(changedIn: .mac).contains { if case .key = $0 { return own($0, .mac)?.isOn == true } else { return false } }
    }

    func triggers(changedIn scope: Scope) -> [Trigger] { (bindings[scope.text] ?? [:]).keys.compactMap(Trigger.init) }

    private func index() {
        let all = bindings.values.flatMap { $0.keys.compactMap(Trigger.init) } + Guest.allCases.flatMap { Defaults.vm($0).keys }
        keyTriggers = Set(all.compactMap { if case .key(let c) = $0 { return c } else { return nil } })
    }
}
