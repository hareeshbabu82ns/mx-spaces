import CoreGraphics
import Foundation

// Run by build.sh before anything is installed. Nothing here touches the real mouse, keyboard or settings.

var failures = 0, checks = 0
func expect<T: Equatable>(_ what: String, _ got: T, _ want: T, line: Int = #line) {
    checks += 1
    if got != want { failures += 1; print("FAIL line \(line): \(what)\n  got  \(got)\n  want \(want)") }
}

let suite = "local.hareesh.mxspaces.tests"
func freshSettings() -> Settings {
    UserDefaults().removePersistentDomain(forName: suite)
    return Settings(UserDefaults(suiteName: suite)!)
}

// MARK: Guests

for (name, os) in [("macOS", Guest.mac), ("Windows", .windows), ("LinuxDev", .linux), ("Win 11", .windows), ("Ubuntu 26.04", .linux),
                   ("Arch", .linux), ("macOS research", .mac), ("Darwin", .mac), ("", .mac)] {
    expect("guest of \(name)", guestOS(named: name), os)
}
expect("VM list", isUTMWindow("UTM – macOS"), true)
expect("VM window", isUTMWindow("macOS"), false)

// MARK: Saving combinations

for c in [Combo(.cmd, Keys.tab), Combo([.cmd, .ctrl], Keys.left), Combo(.cmd, nil), Combo([], 96), Combo([.opt, .shift], 0)] {
    expect("round trip \(c.text)", Combo(c.text), c)
}
for bad in ["", "cmd", ":", "cmd:x", "foo:1", "cmd:1:2", "cmd:99999"] { expect("rejects \(bad)", Combo(bad), nil) }
expect("plain letters can't trigger", Trigger("key :0"), nil)
expect("shifted letters can't trigger", Trigger("key shift:0"), nil)
expect("function keys can trigger", Trigger("key :96"), .key(Combo([], 96)))
expect("Mac label", Combo([.cmd, .ctrl], Keys.left).label(), "⌃⌘←")
expect("Windows label", Combo([.cmd, .ctrl], Keys.left).label(for: .windows), "Win+Ctrl+←")
expect("tap label", Combo(.cmd, nil).label(for: .linux), "Super")

// MARK: Which binding wins

do {
    let s = freshSettings(), back = Trigger.mouse(.back), a = Action.press(Combo(.cmd, 1)), b = Action.press(Combo(.cmd, 2))
    let builtIn = Action.press(Combo([.cmd, .ctrl], Keys.right))
    expect("default", s.inVM(back, "Windows", .windows), builtIn)
    s.set(a, for: back, .allVMs)
    expect("all VMs", s.inVM(back, "Windows", .windows), a)
    expect("Mac is separate", s.onMac(back), .press(Combo(.ctrl, Keys.right)))
    s.set(b, for: back, .vm("Windows"))
    expect("own VM wins", s.inVM(back, "Windows", .windows), b)
    expect("other VMs don't change", s.inVM(back, "LinuxDev", .linux), a)
    s.set(.off, for: back, .vm("Windows"))
    expect("off is kept", s.inVM(back, "Windows", .windows), .off)
    expect("saved", Settings(UserDefaults(suiteName: suite)!).inVM(back, "Windows", .windows), .off)
    s.set(nil, for: back, .vm("Windows"))
    expect("reset goes back to all VMs", s.inVM(back, "Windows", .windows), a)
    s.set(b, for: back, .system(.windows))
    expect("system beats all VMs", s.inVM(back, "Windows", .windows), b)
    expect("only that system", s.inVM(back, "LinuxDev", .linux), a)
    s.set(.paused(Combo(.cmd, 3)), for: back, .system(.windows))
    expect("paused is off but remembered", [s.inVM(back, "Windows", .windows).isOn, s.inVM(back, "Windows", .windows).combo == Combo(.cmd, 3)], [false, true])
    expect("paused is saved", Action(Action.paused(Combo(.cmd, 3)).text), .paused(Combo(.cmd, 3)))
    expect("nothing left over", s.isChanged(.vm("Windows")), false)
    expect("middle button is off by default", s.onMac(.mouse(.middle)), .off)

    let f5 = Trigger.key(Combo([], 96))
    expect("no Mac shortcuts by default", s.macHasShortcuts, false)
    s.set(a, for: f5, .mac)
    expect("Mac shortcut", s.macHasShortcuts, true)
    expect("indexed", s.keyTriggers.contains(Combo([], 96)), true)
    s.set(.off, for: f5, .mac)
    expect("turned off", s.macHasShortcuts, false)

    s.setChoice("Linux", for: "Work"); expect("chosen OS", s.guest(for: "Work"), .linux)
    s.setChoice("none", for: "Work"); expect("not a VM", s.guest(for: "Work"), nil)
    s.remember(vm: "Work"); s.set(a, for: back, .vm("Work")); s.forget(vm: "Work")
    expect("forgotten", [s.guest(for: "Work") == .mac, s.knownVMs.isEmpty, !s.isChanged(.vm("Work"))], [true, true, true])
}
do {   // damaged settings must not stop it from starting
    let d = UserDefaults(suiteName: suite)!
    d.set(["mac": ["back": "nonsense", "what": "off", "key :0": "cmd:1"]], forKey: "bindings")
    d.set(-5, forKey: "swipeStep"); d.set(99.0, forKey: "escapeHold")
    let s = Settings(d)
    expect("bad action ignored", s.onMac(.mouse(.back)), .press(Combo(.ctrl, Keys.right)))
    expect("plain letter ignored", s.keyTriggers.contains(Combo([], 0)), false)
    expect("limits", [Double(s.swipeStep), s.escapeHold], [100, 2])
}

// MARK: Key events

let names: [CGKeyCode: String] = [55: "cmd", 54: "rcmd", 59: "ctrl", 56: "shift", 58: "alt"]
func describe(_ key: CGKeyCode, _ down: Bool, _ flags: CGEventFlags) -> String {
    (down ? "+" : "-") + (names[key] ?? Keys.name(key) + "[" + Mods.table.filter { Mods(flags).contains($0.mod) }.map(\.name).joined(separator: " ") + "]")
}
func steps(_ g: Guest, _ t: MouseTrigger) -> String {
    guard case .press(let c) = freshSettings().inVM(.mouse(t), "", g) else { return "off" }
    return keySteps(c).map { describe($0.key, $0.down, $0.flags) }.joined(separator: " ")
}
expect("macOS back", steps(.mac, .back), "+ctrl +→[ctrl] -→[ctrl] -ctrl")
expect("Windows forward", steps(.windows, .forward), "+cmd +ctrl +←[cmd ctrl] -←[cmd ctrl] -ctrl -cmd")
expect("Linux back", steps(.linux, .back), "+cmd +Page Down[cmd] -Page Down[cmd] -cmd")
expect("Linux click", steps(.linux, .thumbClick), "+cmd -cmd")

/// Plays real key events through the router. "(…)" is what passes through untouched.
func play(_ guest: Guest?, _ keys: String, _ change: (Settings) -> Void = { _ in }, right: Bool = false) -> String {
    let s = freshSettings(); change(s)
    var out: [String] = []
    let router = KeyRouter(route: { c in
        guard s.keyTriggers.contains(c) else { return nil }
        let action = guest.map { s.inVM(.key(c), "VM", $0) } ?? s.onMac(.key(c))
        guard case .press(let to) = action else { return nil }
        return .init(pid: guest == nil ? nil : 1, guest: guest ?? .mac, to: to)
    }, post: { e, pid in
        let k = CGKeyCode(e.getIntegerValueField(.keyboardEventKeycode))
        let m = Mods.table.first { $0.left.key == k || $0.right.key == k }
        out.append((pid == nil ? "mac:" : "") + describe(k, m.map { e.flags.contains($0.mask) } ?? (e.type == .keyDown), e.flags))
    })
    var held: Mods = []
    let codes: [String: CGKeyCode] = ["tab": 48, "space": 49, "c": 8, "l": 37, "f5": 96, "right": 124, "q": 12]
    for word in keys.split(separator: " ") {
        let down = word.first == "+", name = String(word.dropFirst())
        let mod = Mods.table.first { $0.name == name }
        if let m = mod { if down { held.insert(m.mod) } else { held.remove(m.mod) } }
        let e = CGEvent(keyboardEventSource: nil, virtualKey: mod.map { right ? $0.right.key : $0.left.key } ?? codes[name]!, keyDown: down)!
        e.flags = right && held == .cmd ? [.maskCommand, CGEventFlags(rawValue: 0x10)] : held.flags
        if !router.handle(e.type, e) { out.append("(\(word))") }
    }
    if !router.isIdle { out.append("STUCK") }
    return out.joined(separator: " ")
}

expect("macOS Cmd+Tab", play(.mac, "+cmd +tab -tab +tab -tab -cmd"), "(+cmd) +Tab[cmd] -Tab[cmd] +Tab[cmd] -Tab[cmd] (-cmd)")
expect("macOS Cmd+Space", play(.mac, "+cmd +space -space -cmd"), "(+cmd) +Space[cmd] -Space[cmd] (-cmd)")
let altTab = "(+cmd) +ctrl -ctrl -cmd +alt +Tab[opt] -Tab[opt]"
expect("Windows Alt+Tab", play(.windows, "+cmd +tab -tab +tab -tab -cmd"), altTab + " +Tab[opt] -Tab[opt] -alt")
expect("Windows, right Cmd", play(.windows, "+cmd +tab -tab -cmd", right: true), altTab.replacingOccurrences(of: "-cmd", with: "-rcmd") + " -alt")
expect("Windows backwards", play(.windows, "+cmd +tab -tab +shift +tab -tab -shift -cmd"), altTab + " +shift +Tab[shift opt] -Tab[shift opt] -shift -alt")
expect("Windows arrows in the switcher", play(.windows, "+cmd +tab -tab +right -right -cmd"), altTab + " +→[opt] -→[opt] -alt")
expect("Windows, Cmd let go first", play(.windows, "+cmd +tab -cmd -tab"), "(+cmd) +ctrl -ctrl -cmd +alt +Tab[opt] -alt -Tab[opt]")
expect("Windows search", play(.windows, "+cmd +space -space -cmd"), "(+cmd) +S[cmd] -S[cmd] (-cmd)")
expect("Linux Super+Tab", play(.linux, "+cmd +tab -tab -cmd"), "(+cmd) +Tab[cmd] -Tab[cmd] (-cmd)")
expect("Linux overview", play(.linux, "+cmd +space -space -cmd"), "(+cmd) (-cmd)")
expect("other shortcuts pass", play(.windows, "+cmd +c -c -cmd"), "(+cmd) (+c) (-c) (-cmd)")
expect("typing passes", play(.windows, "+c -c"), "(+c) (-c)")
expect("this Mac is untouched", play(nil, "+cmd +tab -tab -cmd"), "(+cmd) (+tab) (-tab) (-cmd)")

let copy: (Settings) -> Void = { $0.set(.press(Combo(.ctrl, 8)), for: .key(Combo(.cmd, 8)), .allVMs) }
expect("Cmd+C as Ctrl+C", play(.windows, "+cmd +c -c -cmd", copy), "(+cmd) +ctrl -ctrl -cmd +ctrl +C[ctrl] -C[ctrl] -ctrl")
expect("then another key gets Cmd back", play(.windows, "+cmd +c -c +l -l -cmd", copy),
       "(+cmd) +ctrl -ctrl -cmd +ctrl +C[ctrl] -C[ctrl] -ctrl +cmd +L[cmd] -L[cmd] (-cmd)")
expect("function key in a VM", play(.linux, "+f5 -f5") { $0.set(.press(Combo(.ctrl, 15)), for: .key(Combo([], 96)), .allVMs) },
       "+ctrl +R[ctrl] -R[ctrl] -ctrl")
expect("tap from another modifier", play(.linux, "+ctrl +space -space -ctrl") { $0.set(.press(Combo(.cmd, nil)), for: .key(Combo(.ctrl, 49)), .allVMs) },
       "(+ctrl) -ctrl +cmd -cmd")
expect("shortcut on this Mac", play(nil, "+opt +tab -tab -opt") { $0.set(.press(Combo(.cmd, 8)), for: .key(Combo(.opt, 48)), .mac) },
       "(+opt) mac:+C[cmd] mac:-C[cmd] (-opt)")
expect("turned off in a VM", play(.mac, "+cmd +tab -tab -cmd") { $0.set(.off, for: .key(Combo(.cmd, 48)), .allVMs) },
       "(+cmd) (+tab) (-tab) (-cmd)")

expect("Quit goes to the guest, not to UTM", play(.mac, "+cmd +q -q -cmd") { $0.set(.press(Combo(.cmd, 12)), for: .key(Combo(.cmd, 12)), .system(.mac)) },
       "(+cmd) +Q[] -Q[] (-cmd)")
expect("the same from a button", keySteps(Combo(.cmd, 13)).map { describe($0.key, $0.down, $0.flags) }, ["+cmd", "+W[]", "-W[]", "-cmd"])

// MARK: Common shortcuts

for g in Guest.allCases {
    let s = freshSettings(), list = Common.list(.system(g), guest: g)
    expect("\(g.rawValue) has common shortcuts", list.count >= 15, true)
    for c in list {
        guard let t = c.trigger else { failures += 1; continue }
        expect("\(g.rawValue) \(c.name) is off", s.inVM(.key(t), "", g), .off)
        expect("\(g.rawValue) \(c.name) can trigger", t.canTrigger, true)
        expect("\(g.rawValue) \(c.name) doesn't capture the mouse", c.press.capturesMouse, false)
        s.set(.press(c.press), for: .key(t), .system(g))
        expect("\(g.rawValue) \(c.name) turns on", s.inVM(.key(t), "", g), .press(c.press))
    }
    expect("\(g.rawValue) triggers are unique", Set(list.map(\.trigger)).count, list.count)
    // Every one of them, really played: nothing may be left held in the guest.
    for c in list {
        let r = KeyRouter(route: { $0 == c.trigger ? .init(pid: 1, guest: g, to: c.press) : nil }, post: { _, _ in })
        let e = { (k: CGKeyCode, d: Bool, f: CGEventFlags) in let e = CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: d)!; e.flags = f; _ = r.handle(e.type, e) }
        e(c.trigger!.key!, true, c.trigger!.mods.flags); e(c.trigger!.key!, false, c.trigger!.mods.flags); e(55, false, [])
        expect("\(g.rawValue) \(c.name) lets go", r.isIdle, true)
    }
}
expect("This Mac's are unassigned", Common.list(.mac, guest: nil).allSatisfy { $0.trigger == nil }, true)

do {   // focus leaves the VM in the middle of Alt+Tab
    var out: [String] = []
    let r = KeyRouter(route: { _ in .init(pid: 1, guest: .windows, to: Combo(.opt, 48)) }, post: { e, _ in
        out.append(describe(CGKeyCode(e.getIntegerValueField(.keyboardEventKeycode)), e.type == .keyDown || e.flags.contains(.maskAlternate) && e.type == .flagsChanged, e.flags)) })
    let tab = CGEvent(keyboardEventSource: nil, virtualKey: 48, keyDown: true)!; tab.flags = Mods.cmd.flags
    _ = r.handle(.keyDown, tab); out = []; r.reset()
    expect("everything is let go", out, ["-Tab[opt]", "-alt"]); expect("idle", r.isIdle, true)
}

// MARK: Recording

func record(allowTap: Bool, alreadyHeld: Bool = false, _ events: [(CGKeyCode, Bool, Mods)]) -> [Recorder.Result] {
    var got: [Recorder.Result] = []
    let r = Recorder(allowTap: allowTap, alreadyHeld: alreadyHeld) { got.append($0) }
    for (k, down, m) in events {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: down)!; e.flags = m.flags
        _ = r.handle(e.type, e)
        if !got.isEmpty { break }
    }
    return got
}
expect("records Cmd+Tab", record(allowTap: true, [(55, true, .cmd), (48, true, .cmd)]), [.combo(Combo(.cmd, 48))])
expect("records a tap", record(allowTap: true, [(55, true, .cmd), (55, false, [])]), [.combo(Combo(.cmd, nil))])
expect("no tap as a trigger", record(allowTap: false, [(55, true, .cmd), (55, false, [])]), [])
expect("keys left over from the last shortcut", record(allowTap: true, alreadyHeld: true, [(56, false, .cmd), (55, false, [])]), [])
expect("then a tap counts", record(allowTap: true, alreadyHeld: true, [(55, false, []), (55, true, .cmd), (55, false, [])]), [.combo(Combo(.cmd, nil))])
expect("Esc cancels", record(allowTap: true, [(53, true, [])]), [.cancelled])

// MARK: Gestures

func gesture(_ run: (Gesture) -> Void) -> [Gesture.Move] {
    var got: [Gesture.Move] = []
    run(Gesture(threshold: 60, step: 250) { got.append($0) })
    return got
}
expect("click", gesture { _ = $0.down(); $0.move(5, 5); $0.up() }, [.click])
expect("swipes", gesture { _ = $0.down(); $0.move(-70, 0); $0.move(-250, 0); $0.move(300, 0); $0.up() }, [.left, .left, .right])
expect("up once", gesture { _ = $0.down(); $0.move(0, -70); $0.move(0, -900); $0.up() }, [.up])
expect("hold, then swipe", gesture { _ = $0.down(); $0.heldLong(press: 1); $0.move(100, 0); $0.move(200, 0); $0.up() }, [.heldStill, .right])
expect("old hold timer", gesture { _ = $0.down(); $0.up(); _ = $0.down(); $0.heldLong(press: 1); $0.up() }, [.click, .click])
expect("lost release", gesture { _ = $0.down(); $0.reset(); $0.move(500, 0); $0.up() }, [])
expect("repeated reports", gesture { _ = $0.down(); $0.move(70, 0); _ = $0.down(); $0.up() }, [.right])

// MARK: Mouse reports

func report(_ b: [UInt8]) -> [UInt8] { b + [UInt8](repeating: 0, count: 20 - b.count) }
expect("press", parseReport(report([0x11, 0xFF, 9, 0x00, 0x00, 0xC3]), reprogIndex: 9), .buttons([0xC3]))
expect("release", parseReport(report([0x11, 0xFF, 9, 0x00]), reprogIndex: 9), .buttons([]))
expect("movement", parseReport(report([0x11, 0xFF, 9, 0x10, 0xFF, 0xFE, 0x00, 0x03]), reprogIndex: 9), .move(dx: -2, dy: 3))
expect("our reply", parseReport(report([0x11, 0xFF, 9, 0x2A, 0, 0xC3]), reprogIndex: 9), .reply(key: 0x0920, bytes: report([0x11, 0xFF, 9, 0x2A, 0, 0xC3])))
expect("error", parseReport(report([0x11, 0xFF, 0xFF, 9, 0x3A, 5]), reprogIndex: 9), .error(key: 0x0930, code: 5))
expect("other software's reply", parseReport(report([0x11, 0xFF, 9, 0x01]), reprogIndex: 9), nil)
for n in 0..<20 { expect("short report \(n)", parseReport([UInt8]([0x11, 0xFF, 9, 0] + [UInt8](repeating: 0, count: 20)).prefix(n).map { $0 }, reprogIndex: 9), nil) }

UserDefaults().removePersistentDomain(forName: suite)
print(failures == 0 ? "All \(checks) checks passed" : "\(failures) of \(checks) checks failed")
exit(failures == 0 ? 0 : 1)
