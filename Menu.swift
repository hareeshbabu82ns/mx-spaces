import Cocoa
import IOKit.hid
import ServiceManagement

/// The menu bar icon: whether everything works, the general settings, and the way to the Bindings window.
final class MenuBar: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    override init() {
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        update()
    }

    private var needsAccessibility: Bool { !AXIsProcessTrusted() }
    private var needsInputMonitoring: Bool {
        hidpp.blocked || IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) != kIOHIDAccessTypeGranted
    }

    /// Updates the icon: a warning if a permission is missing or the mouse stopped answering, dimmed while turned off.
    func update() {
        let problem = needsAccessibility || needsInputMonitoring || hidpp.mice.values.contains(where: \.hasProblem)
        let image = NSImage(systemSymbolName: problem ? "exclamationmark.triangle" : "computermouse",
                            accessibilityDescription: problem ? "MXSpaces needs attention" : "MXSpaces")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.appearsDisabled = !settings.enabled
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if hidpp.mice.isEmpty { menu.addItem(info("No MX Master connected")) }
        for m in hidpp.mice.values {
            menu.addItem(info("\(m.name): \(m.state.rawValue)" + (m.battery.map { " (\($0))" } ?? "")))
        }
        if needsAccessibility {
            menu.addItem(action("Allow Accessibility…") { Self.openPrivacy("Privacy_Accessibility") })
        }
        if needsInputMonitoring {
            menu.addItem(action("Allow Input Monitoring…") { Self.openPrivacy("Privacy_ListenEvent") })
        }

        menu.addItem(.separator())
        menu.addItem(toggle("Enabled", settings.enabled) { settings.enabled = $0 })
        menu.addItem(toggle("Use VM Bindings in VMs", settings.routeToVM) { settings.routeToVM = $0 })
        menu.addItem(action("Bindings…") { bindingsWindow.show() })

        menu.addItem(.separator())
        menu.addItem(choices("Swipe Distance per Desktop", [("Short", 150), ("Normal", 250), ("Long", 400)],
                             settings.swipeStep) { settings.swipeStep = $0 })
        menu.addItem(choices("Hold Thumb Button to Leave VM", [("0.3 Seconds", 0.3), ("0.5 Seconds", 0.5), ("0.8 Seconds", 0.8)],
                             settings.escapeHold) { settings.escapeHold = $0 })

        menu.addItem(.separator())
        menu.addItem(toggle("Open at Login", SMAppService.mainApp.status == .enabled) { Self.openAtLogin($0) })
        menu.addItem(action("Show Log") { NSWorkspace.shared.open(Log.url) })
        menu.addItem(action("Quit MXSpaces") { log("quit from the menu"); Log.flush(); NSApp.terminate(nil) })
    }

    private static func openPrivacy(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }

    private static func openAtLogin(_ on: Bool) {
        do { try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
        catch {
            log("could not change Open at Login: \(error.localizedDescription)")
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    // MARK: Building items

    private func info(_ title: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        i.isEnabled = false
        return i
    }

    private func action(_ title: String, _ run: @escaping () -> Void) -> NSMenuItem { ActionItem(title, run) }

    private func toggle(_ title: String, _ on: Bool, _ set: @escaping (Bool) -> Void) -> NSMenuItem {
        let i = ActionItem(title) { [weak self] in set(!on); self?.changed(title, on ? "off" : "on") }
        i.state = on ? .on : .off
        return i
    }

    private func choices<T: Equatable>(_ title: String, _ options: [(String, T)], _ current: T,
                                       _ set: @escaping (T) -> Void) -> NSMenuItem {
        let sub = NSMenu()
        sub.autoenablesItems = false
        for (name, value) in options {
            let i = ActionItem(name) { [weak self] in set(value); self?.changed(title, name) }
            i.state = value == current ? .on : .off
            sub.addItem(i)
        }
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        i.submenu = sub
        return i
    }

    private func changed(_ setting: String, _ value: String) {
        log("setting: \(setting) = \(value)")
        hidpp.resetGestures()
        updateKeyTap()
        update()
    }
}

private final class ActionItem: NSMenuItem {
    private let run: () -> Void
    init(_ title: String, _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }
    required init(coder: NSCoder) { fatalError("not used") }
    @objc private func fire() { run() }
}
