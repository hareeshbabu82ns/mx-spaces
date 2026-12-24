import Cocoa
import IOKit.hid

// Connects the logic in Core.swift and Bindings.swift to the mouse, the keyboard and the apps on
// this Mac. Everything is set from the menu bar (Menu.swift) and the Bindings window (Window.swift).

let settings = Settings(.standard)

// MARK: - Log (~/Library/Logs/MXSpaces.log, with one older file kept)

enum Log {
    static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/MXSpaces.log")
    static let maxSize: UInt64 = 1_000_000
    private static let queue = DispatchQueue(label: "log", qos: .utility)
    private static let format: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return f
    }()

    static func write(_ s: String) {
        let now = Date()
        queue.async {
            let line = Data("\(format.string(from: now)) \(s)\n".utf8)
            guard let h = try? FileHandle(forWritingTo: url) else { try? line.write(to: url); return }
            let size = (try? h.seekToEnd()) ?? 0
            try? h.write(contentsOf: line)
            try? h.close()
            if size > maxSize {
                let old = url.appendingPathExtension("1")
                try? FileManager.default.removeItem(at: old)
                try? FileManager.default.moveItem(at: url, to: old)
            }
        }
    }
    static func flush() { queue.sync {} }
}
func log(_ s: String) { Log.write(s) }
func hex(_ rc: IOReturn) -> String { String(UInt32(bitPattern: rc), radix: 16) }

// MARK: - The VM in front

/// When one of these apps is in front, the buttons act inside the VM instead of on this Mac.
let VM_APPS: Set<String> = [
    "com.utmapp.UTM",
    "com.parallels.desktop.console",
    "com.vmware.fusion",
    "org.virtualbox.app.VirtualBoxVM",
]

func isVMApp(_ app: NSRunningApplication?) -> Bool { app?.bundleIdentifier.map(VM_APPS.contains) ?? false }

struct VM { let app: NSRunningApplication, title: String, guest: Guest }

var lastTitle: (pid: pid_t, title: String)?
var complainedAboutTitle = false

/// The VM whose window is in front, or nil if that is anything else (UTM's VM list included).
func vmInFront() -> VM? {
    guard settings.routeToVM, let app = NSWorkspace.shared.frontmostApplication, isVMApp(app) else { return nil }
    let pid = app.processIdentifier
    var title = windowTitle(pid: pid)
    // The app can briefly have no focused window, or be too busy to answer: go by the last one.
    if !title.isEmpty { lastTitle = (pid, title) } else if let last = lastTitle, last.pid == pid { title = last.title }
    if title.isEmpty {
        if !complainedAboutTitle { log("could not read the title of the window in \(app.localizedName ?? "the VM app")"); complainedAboutTitle = true }
        return nil
    }
    guard !isUTMWindow(title), let guest = settings.guest(for: title) else { return nil }
    settings.remember(vm: title)
    return VM(app: app, title: title, guest: guest)
}

func windowTitle(pid: pid_t) -> String {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)   // keyboard events wait for this, so keep it short
    for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
        var win: CFTypeRef?, title: CFTypeRef?
        let rc = AXUIElementCopyAttributeValue(app, attribute as CFString, &win)
        if rc == .cannotComplete { break }     // not answering: don't wait a second time
        guard rc == .success, let w = win, CFGetTypeID(w) == AXUIElementGetTypeID() else { continue }
        AXUIElementSetMessagingTimeout(w as! AXUIElement, 0.2)
        if AXUIElementCopyAttributeValue(w as! AXUIElement, kAXTitleAttribute as CFString, &title) == .success,
           let t = title as? String, !t.isEmpty { return t }
    }
    return ""
}

/// Way out of a VM: take focus from it (UTM then lets go of the pointer) and open Mission Control.
/// The buttons control this Mac until the VM is clicked again.
/// Reopens MXSpaces via NSWorkspace because macOS refuses NSApp.activate from the background, and
/// opens Mission Control as an app because UTM turns off its shortcut while it holds the pointer.
func escapeVM() {
    let cfg = NSWorkspace.OpenConfiguration()
    cfg.activates = true
    NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: cfg) { _, err in
        if let err = err { log("could not take focus from the VM: \(err.localizedDescription)") }
        DispatchQueue.main.async {
            let missionControl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.exposelauncher")
                ?? URL(fileURLWithPath: "/System/Applications/Mission Control.app")
            NSWorkspace.shared.openApplication(at: missionControl,
                                               configuration: NSWorkspace.OpenConfiguration()) { _, err in
                if let err = err { log("could not open Mission Control: \(err.localizedDescription)") }
            }
        }
    }
}

// MARK: - Carrying out bindings

let OURS: Int64 = 0x4D585350        // marks our own key events, so that one binding can't set off another

/// Sends key events to a VM app directly, so macOS doesn't take the shortcuts as its own.
final class Outbox {
    private let gap: useconds_t = 20_000   // between events; guests can miss keys that arrive all at once
    private let queue = DispatchQueue(label: "vm-keys", qos: .userInteractive)
    private let lock = NSLock()
    private var waiting: [pid_t: Int] = [:]

    func send(_ e: CGEvent, to pid: pid_t) {
        lock.withLock { waiting[pid, default: 0] += 1 }
        queue.async { [self] in
            e.postToPid(pid)
            usleep(gap)
            lock.withLock { waiting[pid] = waiting[pid] == 1 ? nil : waiting[pid]! - 1 }
        }
    }
    func isBusy(_ pid: pid_t) -> Bool { lock.withLock { waiting[pid] != nil } }
}
let outbox = Outbox()

/// Sends to a VM app, or to this Mac (no pid).
func post(_ e: CGEvent, _ pid: pid_t?) {
    e.setIntegerValueField(.eventSourceUserData, value: OURS)
    if let pid = pid { outbox.send(e, to: pid) } else { e.post(tap: .cghidEventTap) }
}

/// What a mouse button does right now: in the VM in front, or on this Mac.
func binding(_ t: MouseTrigger) -> (action: Action, vm: VM?) {
    if let vm = vmInFront() { return (settings.inVM(.mouse(t), vm.title, vm.guest), vm) }
    return (settings.onMac(.mouse(t)), nil)
}

func perform(_ t: MouseTrigger, _ action: Action, _ vm: VM?) {
    guard case .press(let combo) = action else { return }
    log("\(t.label) -> \(combo.label(for: vm?.guest ?? .mac))" + (vm.map { " in \"\($0.title)\" (\($0.guest.rawValue))" } ?? ""))
    let src = CGEventSource(stateID: .hidSystemState)
    func send(_ key: CGKeyCode, _ down: Bool, _ flags: CGEventFlags) {
        guard let e = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: down) else { return }
        e.flags = flags
        post(e, vm?.app.processIdentifier)
    }
    if vm == nil, let key = combo.key {   // this Mac goes by the flags on the key itself
        for down in [true, false] { send(key, down, combo.mods.flags.union(Keys.flags(key))) }
    } else {
        for step in keySteps(combo) { send(step.key, step.down, step.flags) }
    }
}

// MARK: - Event taps

/// Watches some kinds of input and can keep them from reaching other apps. Needs Accessibility.
final class EventTap {
    private let name: String, mask: CGEventMask
    private let handle: (CGEventType, CGEvent) -> Bool   // true = keep the event from other apps
    private let interrupted: () -> Void                  // events may have been missed
    private var port: CFMachPort?, source: CFRunLoopSource?, complained = false
    var wanted: Bool { didSet { if wanted != oldValue { apply() } } }

    init(_ name: String, _ types: [CGEventType], wanted: Bool,
         interrupted: @escaping () -> Void = {}, handle: @escaping (CGEventType, CGEvent) -> Bool) {
        self.name = name
        mask = types.reduce(0) { $0 | (1 << CGEventMask($1.rawValue)) }
        self.wanted = wanted
        self.interrupted = interrupted
        self.handle = handle
    }

    /// Creates the tap once permission is there, removes it if permission goes, and turns it back on
    /// if macOS turned it off. Called regularly.
    func ensure(trusted: Bool) {
        if let p = port, !trusted || !CFMachPortIsValid(p) { remove() }
        guard trusted else { return }
        if port == nil { create() } else { apply() }
    }

    private func create() {
        let me = Unmanaged.passUnretained(self).toOpaque()   // taps live as long as the app
        port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                 eventsOfInterest: mask, callback: { _, type, event, ctx in
            Unmanaged<EventTap>.fromOpaque(ctx!).takeUnretainedValue().received(type, event)
                ? nil : Unmanaged.passUnretained(event)
        }, userInfo: me)
        guard let p = port else {
            if !complained { log("could not watch the \(name)"); complained = true }
            return
        }
        complained = false
        source = CFMachPortCreateRunLoopSource(nil, p, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: p, enable: wanted)
        log("ready to watch the \(name)")
    }

    private func remove() {
        if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        if let p = port { CFMachPortInvalidate(p) }
        port = nil; source = nil
        interrupted()
        log("stopped watching the \(name)")
    }

    private func apply() {
        guard let p = port, CGEvent.tapIsEnabled(tap: p) != wanted else { return }
        CGEvent.tapEnable(tap: p, enable: wanted)
    }

    private func received(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            guard wanted else { return false }   // we turned it off ourselves
            log("macOS paused watching the \(name)")
            interrupted()
            if AXIsProcessTrusted() { apply() }  // without permission, turning it back on can freeze input
            return false
        }
        return handle(type, event)
    }
}

var takenButtons: Set<Int64> = []   // pressed and replaced, so the release must be kept back too

let buttonTap = EventTap("mouse buttons", [.otherMouseDown, .otherMouseUp], wanted: true,
                         interrupted: { takenButtons = [] }) { type, event in
    let button = event.getIntegerValueField(.mouseEventButtonNumber)
    if type == .otherMouseUp { return takenButtons.remove(button) != nil }
    hidpp.wokeUp()
    guard settings.enabled, let trigger = MouseTrigger(button: button) else { return false }
    let (action, vm) = binding(trigger)
    guard action.isOn else { return false }
    takenButtons.insert(button)
    DispatchQueue.main.async { perform(trigger, action, vm) }   // don't hold up the event
    return true
}

let router = KeyRouter(route: { combo in
    guard settings.keyTriggers.contains(combo) else { return nil }
    let vm = vmInFront()
    let action = vm.map { settings.inVM(.key(combo), $0.title, $0.guest) } ?? settings.onMac(.key(combo))
    guard case .press(let to) = action else { return nil }
    log("\(combo.label()) -> \(to.label(for: vm?.guest ?? .mac))" + (vm.map { " in \"\($0.title)\" (\($0.guest.rawValue))" } ?? ""))
    return .init(pid: vm?.app.processIdentifier, guest: vm?.guest ?? .mac, to: to)
}, post: post)

var recorder: Recorder? { didSet { updateKeyTap() } }   // set while the Bindings window waits for a shortcut
var sessionActive = true                                // false while another user is using this Mac

/// Sees every key pressed, so it only runs while it is needed: see updateKeyTap.
let keyTap = EventTap("keyboard", [.keyDown, .keyUp, .flagsChanged], wanted: false,
                      interrupted: { router.reset() }) { type, event in
    if event.getIntegerValueField(.eventSourceUserData) == OURS { return false }
    if let r = recorder { return r.handle(type, event) }
    if router.handle(type, event) { return true }
    // Keys typed while a shortcut is still on its way must not overtake it.
    guard let front = NSWorkspace.shared.frontmostApplication?.processIdentifier, outbox.isBusy(front),
          let e = event.copy() else { return false }
    outbox.send(e, to: front)
    return true
}

/// Watches the keyboard only while a VM app is in front, a shortcut is being recorded, or there are
/// shortcuts bound on this Mac. Lets go of any keys held in a VM, unless told not to.
func updateKeyTap(front: NSRunningApplication? = NSWorkspace.shared.frontmostApplication, keepHeld: Bool = false) {
    let wanted = sessionActive && (recorder != nil
        || settings.enabled && (settings.macHasShortcuts || settings.routeToVM && isVMApp(front)))
    if !router.isIdle && !(keepHeld && wanted) { router.reset() }
    keyTap.wanted = wanted
}

// MARK: - Thumb gesture button via HID++ 2.0 (feature 0x1B04 REPROG_CONTROLS_V4)

let GESTURE_CID: UInt16 = 0x00C3
let CID_BYTES = [UInt8(GESTURE_CID >> 8), UInt8(GESTURE_CID & 0xFF)]
let THRESHOLD = 60   // raw mouse counts (~1.5 mm at 1000 dpi) before a move counts as a swipe

final class Mouse {
    enum State: String {
        case connecting = "connecting", ready = "connected", asleep = "asleep"
        case silent = "not answering", unsupported = "no thumb button support"
    }
    enum Answer { case reply([UInt8]), refused(UInt8), silent, notSent(IOReturn) }

    let dev: IOHIDDevice
    let name: String
    // Never freed: IOKit may still write to it while a disconnect is under way (64 bytes per connection).
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    // Bluetooth writes can block, and the main thread also handles the keyboard.
    let writes = DispatchQueue(label: "mouse-writes")

    private(set) var state = State.connecting
    var hasProblem: Bool { state == .silent || state == .unsupported }
    private(set) var battery: String?
    private var batteryRead = Date.distantPast
    private var batteryFeature: (index: UInt8, function: UInt8)?
    private var reprogIndex: UInt8 = 0
    private var pending: [UInt16: (id: Int, done: (Answer) -> Void)] = [:]
    private var lastID = 0, settingUp = false, gone = false, misses = 0

    lazy var gesture = Gesture(threshold: THRESHOLD, step: settings.swipeStep) { [unowned self] in self.act(on: $0) }

    init(_ d: IOHIDDevice, name: String) {
        dev = d
        self.name = name
    }

    // MARK: Requests

    private func send(_ feature: UInt8, _ function: UInt8, _ params: [UInt8] = [], _ done: @escaping (Answer) -> Void) {
        var r: [UInt8] = [0x11, 0xFF, feature, (function << 4) | SW_ID] + params
        r += [UInt8](repeating: 0, count: max(0, 20 - r.count))
        let key = requestKey(feature, function)
        lastID += 1
        let id = lastID   // so that a late timeout can't end a newer request
        pending[key] = (id, done)
        writes.async { [dev, weak self] in
            let rc = IOHIDDeviceSetReport(dev, kIOHIDReportTypeOutput, 0x11, r, r.count)
            guard rc != kIOReturnSuccess else { return }
            DispatchQueue.main.async { self?.finish(key, id, .notSent(rc)) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.finish(key, id, .silent) }
    }

    /// Reports carry no id; timeouts and failed writes do.
    private func finish(_ key: UInt16, _ id: Int?, _ answer: Answer) {
        guard !gone, let p = pending[key], id == nil || id == p.id else { return }
        pending[key] = nil
        p.done(answer)
    }

    private func become(_ s: State) {
        guard s != state else { return }
        state = s
        log("\(name): \(s.rawValue)")
    }

    // MARK: Taking over the thumb button

    func setup(attempt: Int = 1) {
        if attempt == 1 {
            guard !settingUp else { return }
            settingUp = true
        }
        guard !gone else { return }
        send(0x00, 0, [0x1B, 0x04]) { [weak self] answer in
            guard let self = self else { return }
            if case .reply(let r) = answer {
                guard r[4] != 0 else { self.settingUp = false; self.become(.unsupported); return }
                self.reprogIndex = r[4]
                self.divert()
            } else if attempt < 5 {   // a mouse that just connected often needs a moment
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.setup(attempt: attempt + 1) }
            } else {
                self.settingUp = false
                if case .notSent = answer { self.become(.asleep) } else { self.become(.silent) }
            }
        }
    }

    private func divert() {
        // flags: divert(0x01)+valid(0x02), rawXY(0x10)+valid(0x20); remap 0 = unchanged
        send(reprogIndex, 3, CID_BYTES + [0x33, 0x00, 0x00]) { [weak self] answer in
            guard let self = self else { return }
            self.settingUp = false
            self.misses = 0
            switch answer {
            case .reply: self.become(.ready); self.readBattery()
            case .refused(let code): log("\(self.name): refused the thumb button (error \(code))"); self.become(.unsupported)
            case .notSent: self.become(.asleep)
            case .silent: self.become(.silent)
            }
        }
    }

    /// Makes sure we still have the thumb button: the mouse can forget after sleep without disconnecting.
    func check() {
        guard !settingUp, !gone, state != .unsupported else { return }
        guard reprogIndex != 0 else { setup(); return }
        send(reprogIndex, 2, CID_BYTES) { [weak self] answer in
            guard let self = self else { return }
            switch answer {
            case .reply(let r):
                self.misses = 0
                if r[6] & 0x11 == 0x11 { self.become(.ready); self.readBattery() }
                else { log("\(self.name): forgot the thumb button, taking it again"); self.settingUp = true; self.divert() }
            case .notSent: self.become(.asleep)   // nothing to fix: it answers again once it is moved
            case .refused: self.setup()
            case .silent:
                self.misses += 1
                if self.misses >= 2 { self.misses = 0; self.setup() }
            }
        }
    }

    // MARK: Battery (feature 0x1004, or 0x1000 on older firmware)

    private func readBattery() {
        guard Date().timeIntervalSince(batteryRead) > 600 else { return }
        batteryRead = Date()
        if batteryFeature != nil { queryBattery(); return }
        findBattery([(0x04, 1), (0x00, 0)])
    }

    private func findBattery(_ options: [(low: UInt8, function: UInt8)]) {
        guard let o = options.first else { return }
        send(0x00, 0, [0x10, o.low]) { [weak self] answer in
            guard case .reply(let r) = answer else { return }
            if r[4] == 0 { self?.findBattery(Array(options.dropFirst())); return }
            self?.batteryFeature = (r[4], o.function)
            self?.queryBattery()
        }
    }

    private func queryBattery() {
        guard let b = batteryFeature else { return }
        send(b.index, b.function) { [weak self] answer in
            guard case .reply(let r) = answer, (1...100).contains(r[4]) else { return }
            if self?.battery == nil { log("\(self?.name ?? "mouse"): battery \(r[4])%") }
            self?.battery = "\(r[4])%" + ((1...2).contains(r[6]) ? ", charging" : r[6] == 3 ? ", charged" : "")
        }
    }

    // MARK: Input

    func input(_ r: [UInt8]) {
        guard !gone else { return }
        switch parseReport(r, reprogIndex: reprogIndex) {
        case .reply(let key, let bytes): finish(key, nil, .reply(bytes))
        case .error(let key, let code): finish(key, nil, .refused(code))
        case .buttons(let cids):
            guard sessionActive, settings.enabled else { gesture.reset(); return }
            if !cids.contains(GESTURE_CID) { gesture.up() } else if gesture.down() { pressed() }
        case .move(let dx, let dy): gesture.move(dx, dy)
        case nil: break
        }
    }

    // Thumb button held still over a VM: leave it.
    private func pressed() {
        gesture.step = settings.swipeStep
        // Works for any window of a VM app: UTM can be holding the pointer whatever the settings say.
        guard isVMApp(NSWorkspace.shared.frontmostApplication) else { return }
        let press = gesture.press
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.escapeHold) { [weak self] in
            self?.gesture.heldLong(press: press)
        }
    }

    private func act(on move: Gesture.Move) {
        let trigger: MouseTrigger
        switch move {
        case .click: trigger = .thumbClick
        case .up: trigger = .thumbUp
        case .down: trigger = .thumbDown
        case .left: trigger = .thumbLeft
        case .right: trigger = .thumbRight
        case .heldStill: log("Thumb button held -> leaving the VM"); escapeVM(); return
        }
        let (action, vm) = binding(trigger)
        perform(trigger, action, vm)
    }

    func disconnected() {
        gone = true
        pending = [:]
        gesture.reset()
        IOHIDDeviceRegisterInputReportCallback(dev, buf, 64, nil, nil)
        writes.async { [dev] in IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone)) }
    }
}

final class HIDPP {
    private let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    private(set) var mice: [IOHIDDevice: Mouse] = [:]
    private(set) var blocked = false   // a mouse is there, but macOS won't let us open it

    func start() {
        log("Input Monitoring access: \(IOHIDRequestAccess(kIOHIDRequestTypeListenEvent))")
        IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: 0x046D,
                                            kIOHIDDeviceUsagePageKey: 0xFF43,
                                            kIOHIDDeviceUsageKey: 0x0202] as CFDictionary)
        let me = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(mgr, { ctx, _, _, d in
            Unmanaged<HIDPP>.fromOpaque(ctx!).takeUnretainedValue().attach(d)
        }, me)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, { ctx, _, _, d in
            let s = Unmanaged<HIDPP>.fromOpaque(ctx!).takeUnretainedValue()
            guard let m = s.mice.removeValue(forKey: d) else { return }
            log("\(m.name): disconnected")
            m.disconnected()
        }, me)
        // Common modes, so the mouse keeps working while our menu is open.
        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    private func attach(_ d: IOHIDDevice) {
        guard mice[d] == nil else { return }
        let name = (IOHIDDeviceGetProperty(d, kIOHIDProductKey as CFString) as? String) ?? "?"
        guard name.contains("MX Master") else { return }   // only the mouse, not the MX Keys
        let rc = IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone))
        guard rc == kIOReturnSuccess else {
            if !blocked { log("\(name): open failed \(hex(rc)) (grant Input Monitoring to MXSpaces)"); blocked = true }
            return
        }
        blocked = false
        let m = Mouse(d, name: name)
        mice[d] = m
        IOHIDDeviceRegisterInputReportCallback(d, m.buf, 64, { ctx, _, _, _, _, rep, len in
            let m = Unmanaged<Mouse>.fromOpaque(ctx!).takeUnretainedValue()
            m.input(Array(UnsafeBufferPointer(start: rep, count: len)))
        }, Unmanaged.passUnretained(m).toOpaque())
        log("\(name): found")
        // Give a freshly (re)connected BLE device a moment before talking to it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak m] in m?.setup() }
    }

    func refresh() {
        for d in (IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>) ?? [] where mice[d] == nil { attach(d) }
        for m in mice.values { m.check() }
    }

    /// A button was pressed, so a mouse we took for asleep isn't: make sure we have its thumb button now.
    func wokeUp() { for m in mice.values where m.state == .asleep || m.state == .silent { m.check() } }

    func resetGestures() { for m in mice.values { m.gesture.reset() } }
}

// MARK: - Main

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

// Two copies would do everything twice.
let mine = ProcessInfo.processInfo.processIdentifier
if let id = Bundle.main.bundleIdentifier,
   let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { $0.processIdentifier != mine }) {
    log("already running as \(other.processIdentifier), so this copy is quitting")
    Log.flush()
    exit(0)
}

log("MXSpaces starting (build \(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"), macOS \(ProcessInfo.processInfo.operatingSystemVersionString))")
let hidpp = HIDPP()
let menuBar = MenuBar()
let bindingsWindow = BindingsWindow()

/// Keeps everything working: picks up permissions when they are granted, revives taps and checks
/// the mouse. Leaves the mouse alone while the pointer is idle, so that it can sleep.
func checkHealth() {
    let trusted = AXIsProcessTrusted()
    buttonTap.ensure(trusted: trusted)
    keyTap.ensure(trusted: trusted)
    updateKeyTap(keepHeld: true)
    let idle = [CGEventType.mouseMoved, .scrollWheel, .leftMouseDragged]
        .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min() ?? 0
    if idle < 45 { hidpp.refresh() }
    menuBar.update()
}
func scheduleHealthCheck() {
    DispatchQueue.main.asyncAfter(deadline: .now() + (AXIsProcessTrusted() ? 30 : 3)) {
        checkHealth()
        scheduleHealthCheck()
    }
}

if !AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) {
    log("No Accessibility permission yet: waiting for it")
}
hidpp.start()
checkHealth()
scheduleHealthCheck()

let center = NSWorkspace.shared.notificationCenter
_ = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
    bindingsWindow.stopRecording()   // never keep the keyboard from other apps
}
_ = center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { n in
    updateKeyTap(front: n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
}
_ = center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
    log("system woke")
    hidpp.resetGestures()   // the button may have been let go during sleep
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { hidpp.refresh() }
}
_ = center.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { _ in
    sessionActive = false
    hidpp.resetGestures()
    updateKeyTap()
}
_ = center.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { _ in
    sessionActive = true
    checkHealth()
}
app.run()
