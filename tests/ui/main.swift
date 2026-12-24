import Cocoa
import SwiftUI
// Checks the menu and the Bindings window's logic. Run by build.sh.
// These stand in for main.swift: no mouse, no keyboard, and separate settings.
let suite = "local.hareesh.mxspaces.uitest"
UserDefaults().removePersistentDomain(forName: suite)
let settings = Settings(UserDefaults(suiteName: suite)!)
enum Log { static let url = URL(fileURLWithPath: "/dev/null"); static func flush() {} }
func log(_ s: String) {}
func updateKeyTap() {}
final class Mouse {
    enum State: String { case ready = "connected", silent = "not answering" }
    let name = "MX Master 3 Mac"; var state = State.ready, battery: String? = "80%"
    var hasProblem: Bool { state == .silent }
}
final class FakeHID { var mice = [1: Mouse()], blocked = false; func resetGestures() {} }
let hidpp = FakeHID()
let bindingsWindow = BindingsWindow()
var recorder: Recorder?

var bad = 0
func expect(_ what: String, _ ok: Bool) { if !ok { bad += 1; print("FAIL", what) } }
let m = BindingsModel()
func row(_ t: Trigger) -> BindingsModel.Row { m.bindings.first { $0.trigger == t }! }
let back = Trigger.mouse(.back), middle = Trigger.mouse(.middle), cmdC = Trigger.key(Combo(.cmd, 8)), cmdTab = Trigger.key(Combo(.cmd, 48))

m.scope = .mac
expect("mac has 8 buttons", m.bindings.count == 8)
m.turn(row(back), on: false); expect("default off", !settings.onMac(back).isOn && row(back).own)
m.turn(row(back), on: true); expect("back on", settings.onMac(back) == Defaults.mac[back])
m.turn(row(middle), on: true); expect("asks what middle does", m.recording == .press(for: middle)); m.cancel(); expect("cancelled", recorder == nil)
let paste = m.suggestions.first { $0.name == "Paste" }!
m.move(from: paste.trigger, to: middle, press: paste.combo!); expect("paste on middle", row(middle).name == "Paste" && row(middle).on)
m.turn(row(middle), on: false); expect("remembers", !row(middle).on && row(middle).combo == paste.combo)
m.turn(row(middle), on: true); expect("on again", settings.onMac(middle) == .press(paste.combo!))

m.addVM(" Windows "); expect("VM added", m.scope == .vm("Windows") && m.guest == .windows)
let copy = m.suggestions.first { $0.name == "Copy" }!
expect("copy is off", !copy.on); m.turn(copy, on: true)
expect("copy on", settings.inVM(cmdC, "Windows", .windows) == .press(Combo(.ctrl, 8)))
expect("no longer suggested", !m.suggestions.contains { $0.name == "Copy" })
expect("other VMs unchanged", !settings.inVM(cmdC, "LinuxDev", .linux).isOn)
m.move(from: cmdTab, to: .key(Combo(.opt, 48)), press: Combo(.opt, 48))
expect("moved an inherited one", !settings.inVM(cmdTab, "Windows", .windows).isOn && settings.inVM(.key(Combo(.opt, 48)), "Windows", .windows).isOn)
m.resetAll(); expect("reset", !settings.isChanged(.vm("Windows")) && row(cmdTab).on)
m.scope = .system(.windows); m.turn(m.suggestions.first { $0.name == "Copy" }!, on: true)
m.scope = .vm("Windows"); expect("inherited", row(cmdC).on && row(cmdC).note == "From Windows VMs" && !row(cmdC).own)
m.turn(row(cmdC), on: false); expect("off just here", !settings.inVM(cmdC, "Windows", .windows).isOn && settings.inVM(cmdC, "Win 11", .windows).isOn)
m.turn(row(cmdC), on: true); expect("on here", row(cmdC).on)
m.setSystem("none", for: "Windows"); expect("not a VM", m.guest == nil); m.setSystem(nil, for: "Windows")
m.forget("Windows"); expect("forgotten", settings.knownVMs.isEmpty && m.scope == .allVMs)

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let bar = MenuBar(), menu = NSMenu()
func item(_ title: String) -> NSMenuItem {
    bar.menuNeedsUpdate(menu)
    guard let i = menu.items.first(where: { $0.title == title }) else { expect("menu has \(title)", false); return NSMenuItem() }
    return i
}
func click(_ i: NSMenuItem) { _ = (i.target as? NSObject)?.perform(i.action) }
_ = item("MX Master 3 Mac: connected (80%)")
expect("enabled is ticked", item("Enabled").state == .on)
click(item("Enabled")); expect("turned off", !settings.enabled && item("Enabled").state == .off)
click(item("Enabled")); expect("turned on", settings.enabled)
click(item("Use VM Bindings in VMs")); expect("VMs off", !settings.routeToVM)
click(item("Swipe Distance per Desktop").submenu!.items[2]); expect("long swipe", settings.swipeStep == 400)
expect("long is ticked", item("Swipe Distance per Desktop").submenu!.items.map(\.state) == [.off, .off, .on])
click(item("Hold Thumb Button to Leave VM").submenu!.items[0]); expect("short hold", settings.escapeHold == 0.3)
for t in ["Bindings…", "Open at Login", "Show Log", "Quit MXSpaces"] { expect("\(t) can be used", item(t).isEnabled && item(t).action != nil) }
hidpp.mice = [:]; _ = item("No MX Master connected")
if CommandLine.arguments.contains("--print") { bar.menuNeedsUpdate(menu); for i in menu.items { print(i.isSeparatorItem ? "---" : (i.state == .on ? "✓ " : "  ") + i.title + (i.submenu == nil ? "" : " ▸")) } }

UserDefaults().removePersistentDomain(forName: suite)
print(bad == 0 ? "Menu and window checks passed" : "\(bad) menu and window checks failed")
exit(bad == 0 ? 0 : 1)
