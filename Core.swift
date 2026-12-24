import CoreGraphics
import Foundation

// Turning input into key presses, kept free of devices, windows and permissions so that
// tests/main.swift can check it. main.swift connects it to the real world.

// MARK: - Pressing a combination

/// The key events for pressing and releasing a combination in a VM, in order. Modifiers are separate
/// keys: UTM ignores the flags on other keys.
func keySteps(_ combo: Combo) -> [(key: CGKeyCode, down: Bool, flags: CGEventFlags)] {
    var steps: [(key: CGKeyCode, down: Bool, flags: CGEventFlags)] = []
    var held: Mods = []
    let mods = Mods.table.filter { combo.mods.contains($0.mod) }
    for m in mods { held.insert(m.mod); steps.append((m.left.key, true, held.flags)) }
    if let k = combo.key {
        let f = Keys.guestFlags(k, held.flags)
        steps += [(k, true, f), (k, false, f)]
    }
    for m in mods.reversed() { held.remove(m.mod); steps.append((m.left.key, false, held.flags)) }
    return steps
}

// MARK: - Keyboard shortcuts

/// Replaces bound keyboard shortcuts, in the VM in front or on this Mac. Other keys pass through
/// untouched, and none are logged.
///
/// In a VM the guest already sees the modifiers that are really held, so a shortcut that needs
/// different ones swaps them: Cmd+Tab becoming Alt+Tab lets go of Win and holds Alt until Cmd is released.
final class KeyRouter {
    struct Route { let pid: pid_t?, guest: Guest, to: Combo }   // no pid = this Mac
    private struct Swap {
        let pid: pid_t, guest: Guest
        let from: Mods              // really held
        let to: Mods                // what the guest sees instead
        let sticky: Bool            // other keys get the swapped modifiers too (arrows and Esc in an app switcher)
        var flags: CGEventFlags     // the guest's modifiers right now
    }
    private struct Held { let pid: pid_t?, key: CGKeyCode?, flags: CGEventFlags }   // nil key = nothing to release

    private var held: [CGKeyCode: Held] = [:]
    private var swap: Swap?
    private let route: (Combo) -> Route?
    private let post: (CGEvent, pid_t?) -> Void

    init(route: @escaping (Combo) -> Route?, post: @escaping (CGEvent, pid_t?) -> Void) {
        self.route = route
        self.post = post
    }

    var isIdle: Bool { held.isEmpty && swap == nil }

    /// Lets go of everything still held, for when the real key releases won't be seen.
    func reset() {
        for h in held.values { if let k = h.key { key(k, false, h.flags, h.pid) } }
        held = [:]
        endSwap(to: [])
    }

    /// Returns true if the event was replaced and must not reach other apps.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let code = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        switch type {
        case .flagsChanged: return modifiersChanged(event.flags)
        case .keyUp:
            guard let h = held.removeValue(forKey: code) else { return false }
            if let k = h.key { key(k, false, h.flags, h.pid) }
            if let s = swap, s.from.isEmpty { endSwap(to: event.flags) }   // no modifier whose release would end it
            return true
        case .keyDown:
            if let h = held[code] {   // auto-repeat
                if let k = h.key { key(k, true, h.flags, h.pid, isRepeat: true) }
                return true
            }
            return pressed(code, event.flags)
        default: return false
        }
    }

    private func modifiersChanged(_ flags: CGEventFlags) -> Bool {
        guard let s = swap else { return false }
        let now = Mods(flags)
        if now.isDisjoint(with: s.from) { endSwap(to: flags) }
        else { change(to: s.to.union(now.subtracting(s.from)).flags) }   // Shift added: Alt+Shift+Tab
        return true
    }

    private func pressed(_ code: CGKeyCode, _ flags: CGEventFlags) -> Bool {
        var combo = Combo(Mods(flags), code), extra: Mods = []
        var r = route(combo)
        if r == nil, code == Keys.tab, combo.mods.contains(.shift) {
            // Shift steps backwards through an app switcher, so it needs no binding of its own.
            combo.mods.remove(.shift)
            if let base = route(combo), base.to.key == Keys.tab { r = base; extra = .shift }
        }
        guard let r = r else {
            guard let s = swap else { return false }
            if !s.sticky { endSwap(to: flags) }
            press(code, swap?.flags ?? flags, for: code, s.pid)
            return true
        }

        let to = r.to.mods.union(extra)
        guard let pid = r.pid else {   // this Mac goes by the flags on the key itself
            endSwap(to: flags)
            if let k = r.to.key { press(k, to.flags, for: code, nil) }
            else {
                for s in keySteps(r.to) { key(s.key, s.down, s.flags, nil) }
                held[code] = Held(pid: nil, key: nil, flags: [])
            }
            return true
        }

        if let s = swap, s.pid != pid { endSwap(to: []) }
        if to != Mods(swap?.flags ?? flags) {
            if swap == nil {
                swap = Swap(pid: pid, guest: r.guest, from: combo.mods, to: r.to.mods, sticky: r.to.key == Keys.tab, flags: flags)
            } else if let s = swap {
                swap = Swap(pid: pid, guest: r.guest, from: combo.mods, to: r.to.mods, sticky: r.to.key == Keys.tab, flags: s.flags)
            }
            change(to: to.flags)
            if r.to.key == nil { change(to: [], isTap: true) }
            if let s = swap, Mods(s.flags) == Mods(flags) { swap = nil }   // back to what is really held
        }
        // A tap of the modifiers already held needs nothing: letting go of them is the tap.
        if let k = r.to.key { press(k, swap?.flags ?? flags, for: code, pid) }
        else { held[code] = Held(pid: pid, key: nil, flags: []) }
        return true
    }

    private func endSwap(to flags: CGEventFlags) {
        guard swap != nil else { return }
        change(to: flags)
        swap = nil
    }

    /// Releases and presses modifiers in the guest until it sees `flags`. Releases come first, because
    /// UTM takes Ctrl+Option or Cmd+Option as "capture the mouse".
    private func change(to flags: CGEventFlags, isTap: Bool = false) {
        guard var s = swap else { return }
        let now = Mods(s.flags), goal = Mods(flags)
        for m in Mods.table where now.contains(m.mod) && !goal.contains(m.mod) {
            if m.mod == .cmd && !isTap && s.guest != .mac && !now.contains(.ctrl) {
                // Win or Super released on its own opens the Start menu or overview. A tap of Ctrl prevents that.
                let ctrl = s.flags.union(Mods.ctrl.flags)
                key(59, true, ctrl, s.pid)
                key(59, false, s.flags, s.pid)
            }
            let right = s.flags.rawValue & m.right.bit != 0 && s.flags.rawValue & m.left.bit == 0
            s.flags.subtract([m.mask, CGEventFlags(rawValue: m.left.bit | m.right.bit)])
            key(right ? m.right.key : m.left.key, false, s.flags, s.pid)
        }
        for m in Mods.table where goal.contains(m.mod) && !now.contains(m.mod) {
            s.flags.formUnion([m.mask, CGEventFlags(rawValue: m.left.bit)])
            key(m.left.key, true, s.flags, s.pid)
        }
        swap = s
    }

    private func press(_ k: CGKeyCode, _ flags: CGEventFlags, for code: CGKeyCode, _ pid: pid_t?) {
        held[code] = Held(pid: pid, key: k, flags: flags)
        key(k, true, flags, pid)
    }

    private func key(_ code: CGKeyCode, _ down: Bool, _ flags: CGEventFlags, _ pid: pid_t?, isRepeat: Bool = false) {
        guard let e = CGEvent(keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: code, keyDown: down) else { return }
        e.flags = pid == nil ? flags.union(Keys.flags(code)) : Keys.guestFlags(code, flags)
        if isRepeat { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        post(e, pid)
    }
}

/// Listens for the next shortcut, for the Bindings window. Fed by the keyboard tap, because macOS
/// takes shortcuts like Cmd+Tab before any window sees them.
final class Recorder {
    enum Result: Equatable { case combo(Combo), cancelled }
    private let allowTap: Bool   // accept modifiers pressed and released on their own
    private let done: (Result) -> Void
    private var peak: Mods = []
    private var released: Bool   // modifiers still held from before don't count as a tap

    init(allowTap: Bool, alreadyHeld: Bool = false, done: @escaping (Result) -> Void) {
        self.allowTap = allowTap
        self.done = done
        released = !alreadyHeld
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let mods = Mods(event.flags)
        switch type {
        case .flagsChanged:
            let tapped = peak
            peak = mods.isEmpty || !released ? [] : peak.union(mods)
            if mods.isEmpty { released = true }
            if mods.isEmpty, allowTap, !tapped.isEmpty { done(.combo(Combo(tapped, nil))) }
            return false
        case .keyDown:
            let c = Combo(mods, CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)))
            done(c.key == Keys.escape && mods.isEmpty ? .cancelled : .combo(c))
            return true
        default: return true
        }
    }
}

// MARK: - Thumb button gestures

/// Turns the thumb button and the movement while it is held into actions.
final class Gesture {
    enum Move: Equatable { case click, up, down, left, right, heldStill }
    private enum Mode { case none, horizontal, vertical }

    let threshold: Int   // counts before a move counts as a swipe
    var step: Int        // further horizontal counts per extra swipe
    let emit: (Move) -> Void
    private(set) var held = false
    private(set) var press = 0   // which press this is, so a hold timer can't fire for a later one
    private var dx = 0, dy = 0, fired = false, mode = Mode.none

    init(threshold: Int, step: Int, emit: @escaping (Move) -> Void) {
        self.threshold = threshold
        self.step = step
        self.emit = emit
    }

    /// Returns true if this starts a new press (reports can repeat while the button is down).
    func down() -> Bool {
        guard !held else { return false }
        reset()
        held = true
        press += 1
        return true
    }

    func up() {
        guard held else { return }
        let click = !fired
        reset()
        if click { emit(.click) }
    }

    /// Forgets the press without acting on it: the mouse went away, or this Mac slept.
    func reset() { held = false; dx = 0; dy = 0; fired = false; mode = .none }

    /// Called once the button has been down for a while. Sideways moves still count after this.
    func heldLong(press p: Int) {
        guard held, !fired, p == press else { return }
        fired = true; mode = .horizontal; dx = 0; dy = 0
        emit(.heldStill)
    }

    func move(_ x: Int, _ y: Int) {
        guard held else { return }
        dx += x; dy += y
        switch mode {
        case .none:
            guard max(abs(dx), abs(dy)) >= threshold else { return }
            fired = true
            if abs(dx) > abs(dy) { mode = .horizontal; sideways() }
            else { mode = .vertical; emit(dy < 0 ? .up : .down) }   // once per press
        case .horizontal:
            if abs(dx) >= step { sideways() }   // again every `step` while held, in either direction
        case .vertical: break
        }
    }

    private func sideways() {
        let move: Move = dx < 0 ? .left : .right
        dx = 0; dy = 0
        emit(move)
    }
}

// MARK: - HID++ 2.0 reports

let SW_ID: UInt8 = 0x0A   // marks our requests, so replies to other software are ignored

enum Report: Equatable {
    case reply(key: UInt16, bytes: [UInt8])
    case error(key: UInt16, code: UInt8)
    case buttons([UInt16])          // diverted buttons now down
    case move(dx: Int, dy: Int)     // raw movement while a diverted button is down
}

/// Requests and replies are matched by feature index and function.
func requestKey(_ feature: UInt8, _ function: UInt8) -> UInt16 { UInt16(feature) << 8 | UInt16(function << 4) }

/// Reads one long (20-byte) HID++ report. Returns nil for anything else, including short ones.
func parseReport(_ r: [UInt8], reprogIndex: UInt8) -> Report? {
    guard r.count >= 20, r[0] == 0x11 else { return nil }
    let word = { (i: Int) in UInt16(r[i]) << 8 | UInt16(r[i + 1]) }
    if r[2] == 0xFF {   // 11 ff ff <feature> <function|sw> <code>
        return r[4] & 0x0F == SW_ID ? .error(key: requestKey(r[3], r[4] >> 4), code: r[5]) : nil
    }
    if r[3] & 0x0F == SW_ID { return .reply(key: requestKey(r[2], r[3] >> 4), bytes: r) }
    guard reprogIndex != 0, r[2] == reprogIndex, r[3] & 0x0F == 0 else { return nil }
    switch r[3] >> 4 {
    case 0: return .buttons([4, 6, 8, 10].map(word).filter { $0 != 0 })
    case 1: return .move(dx: Int(Int16(bitPattern: word(4))), dy: Int(Int16(bitPattern: word(6))))
    default: return nil
    }
}
