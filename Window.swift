import Cocoa
import SwiftUI

/// The window for changing what the buttons and shortcuts do, opened from the menu bar.
final class BindingsWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let model = BindingsModel()

    func show() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: BindingsView(model: model)))
            w.title = "MXSpaces Bindings"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.setContentSize(NSSize(width: 860, height: 620))
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            w.setFrameAutosaveName("Bindings")
            window = w
            addMainMenu()
        }
        model.refresh()
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func stopRecording() { model.cancel() }
    func windowWillClose(_ notification: Notification) { model.cancel() }

    /// Without a main menu, Cmd+W and copy and paste do nothing in this window.
    private func addMainMenu() {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let sub = NSMenu(title: title)
            for (name, action, key) in items { sub.addItem(withTitle: name, action: action, keyEquivalent: key) }
            let i = NSMenuItem(); i.submenu = sub
            main.addItem(i)
        }
        add("MXSpaces", [("Close Window", #selector(NSWindow.performClose(_:)), "w")])
        add("Edit", [("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
                     ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")])
        NSApp.mainMenu = main
    }
}

// MARK: - Model

final class BindingsModel: ObservableObject {
    /// What the next recorded shortcut is for.
    enum Recording: Equatable {
        case newBinding                       // first the trigger, then what it presses
        case trigger(from: Trigger?, press: Combo?)
        case press(for: Trigger)
    }
    struct Row: Identifiable {
        let id: String
        let trigger: Trigger?
        let combo: Combo?       // what it presses; nil = nothing chosen
        let on: Bool
        let note: String        // where it comes from
        let own: Bool           // changed in this scope, so it can be reset
        var name: String?
    }

    @Published var scope: Scope = .mac
    @Published private(set) var recording: Recording?
    @Published private(set) var hint = ""
    @Published private var version = 0

    func refresh() { version += 1 }

    /// The system whose names and defaults apply. Nil for all VMs, or a window marked as not a VM.
    var guest: Guest? {
        switch scope {
        case .mac: return .mac
        case .allVMs: return nil
        case .system(let g): return g
        case .vm(let title): return settings.guest(for: title)
        }
    }

    // MARK: Rows

    /// The scopes a binding here can come from, nearest first.
    private var chain: [(scope: Scope, note: String)] {
        switch scope {
        case .mac, .allVMs: return [(scope, "Changed")]
        case .system: return [(scope, "Changed"), (.allVMs, "From All VMs")]
        case .vm: return [(scope, "Changed")] + (guest.map { [(.system($0), "From \($0.rawValue) VMs")] } ?? []) + [(.allVMs, "From All VMs")]
        }
    }

    private var defaults: [Trigger: Action]? { scope == .mac ? Defaults.mac : guest.map(Defaults.vm) }

    var bindings: [Row] {
        var triggers = Set(MouseTrigger.allCases.map(Trigger.mouse))
        for c in chain { triggers.formUnion(settings.triggers(changedIn: c.scope)) }
        if let d = defaults { triggers.formUnion(d.keys) } else { for g in Guest.allCases { triggers.formUnion(Defaults.vm(g).keys) } }
        let mouse = MouseTrigger.allCases.map(Trigger.mouse)
        let keys = triggers.subtracting(mouse).sorted { $0.label < $1.label }
        return (mouse + keys).map(row)
    }

    private func row(_ t: Trigger) -> Row {
        for c in chain {
            guard let a = settings.own(t, c.scope) else { continue }
            return Row(id: t.text, trigger: t, combo: a.combo, on: a.isOn, note: c.note, own: c.scope == scope, name: name(a.combo))
        }
        if let d = defaults {
            let a = d[t] ?? .off
            return Row(id: t.text, trigger: t, combo: a.combo, on: a.isOn, note: a.isOn ? "Default" : "", own: false, name: name(a.combo))
        }
        let on = Guest.allCases.contains { Defaults.vm($0)[t]?.isOn == true }
        return Row(id: t.text, trigger: t, combo: nil, on: on, note: on ? "Default" : "", own: false, name: on ? "Depends on the system" : nil)
    }

    private func name(_ c: Combo?) -> String? { c.flatMap { Common.name(of: $0, guest: guest ?? .mac) } }

    /// Common shortcuts that aren't in use yet.
    var suggestions: [Row] {
        let used = Set(bindings.compactMap(\.trigger))
        return Common.list(scope, guest: guest).filter { c in c.trigger.map { !used.contains(.key($0)) } ?? true }.map {
            Row(id: "common " + $0.name, trigger: $0.trigger.map(Trigger.key), combo: $0.press, on: false, note: "", own: false, name: $0.name)
        }
    }

    var choices: [Common] {
        var seen = Set<Combo>()
        let list = scope == .allVMs ? [] : Defaults.vm(guest ?? .mac).values.compactMap(\.combo).compactMap { c in
            Common.name(of: c, guest: guest ?? .mac).map { Common(name: $0, trigger: nil, press: c) }
        } + Common.list(scope, guest: guest)
        return list.filter { seen.insert($0.press).inserted }.sorted { $0.name < $1.name }
    }

    // MARK: Changes

    private func set(_ a: Action?, _ t: Trigger) {
        settings.set(a, for: t, scope)
        log("binding (\(scope.text)): \(t.label) = \(a.map { $0.isOn ? $0.combo!.label(for: guest ?? .mac) : "off" } ?? "default")")
        applied()
    }

    private func applied() {
        hidpp.resetGestures()
        updateKeyTap()
        refresh()
    }

    func turn(_ row: Row, on: Bool) {
        guard let t = row.trigger else { record(.trigger(from: nil, press: row.combo)); return }
        if on {
            if row.own, row.combo == nil { set(nil, t); if self.row(t).on { return } }   // back to what it was
            if let c = row.combo ?? self.row(t).combo { set(.press(c), t) } else { record(.press(for: t)) }
        } else {
            set(row.combo.map(Action.paused) ?? .off, t)
        }
    }

    func press(_ c: Combo, _ t: Trigger) { set(.press(c), t) }
    func reset(_ t: Trigger) { set(nil, t) }
    func resetAll() { settings.reset(scope); log("bindings (\(scope.text)): all reset"); applied() }

    /// Gives a binding another key or button, and frees the old one.
    func move(from old: Trigger?, to new: Trigger, press c: Combo) {
        guard old != new else { return }
        set(.press(c), new)
        guard let old = old else { return }
        set(nil, old)
        if row(old).on { set(.off, old) }   // it was inherited
    }

    func setSystem(_ choice: String?, for title: String) {
        settings.setChoice(choice, for: title)
        log("system of \"\(title)\": \(choice ?? "automatic")")
        applied()
    }
    func addVM(_ title: String) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        settings.remember(vm: t)
        scope = .vm(t)
    }
    func forget(_ title: String) {
        if scope == .vm(title) { scope = .allVMs }
        settings.forget(vm: title)
        applied()
    }

    // MARK: Recording

    func record(_ r: Recording) {
        recording = r
        let isTrigger: Bool
        if case .press = r { isTrigger = false } else { isTrigger = true }
        hint = AXIsProcessTrusted() ? "" : "This needs the Accessibility permission. Allow it from the MXSpaces menu first."
        listen(isTrigger)
    }

    private func listen(_ isTrigger: Bool) {
        let held = !Mods(CGEventSource.flagsState(.hidSystemState)).isEmpty
        recorder = Recorder(allowTap: !isTrigger, alreadyHeld: held) { [weak self] result in
            // After this key event, not during it.
            DispatchQueue.main.async { self?.recorded(result, isTrigger) }
        }
    }

    private func recorded(_ result: Recorder.Result, _ isTrigger: Bool) {
        guard let r = recording, recorder != nil else { return }
        guard case .combo(let c) = result else { cancel(); return }
        if isTrigger && !c.canTrigger {
            hint = "\(c.label()) is needed for typing. Add ⌘, ⌃ or ⌥, or use a function key."
            return
        }
        cancel()
        switch r {
        case .newBinding: record(.press(for: .key(c)))
        case .press(let t): press(c, t)
        case .trigger(let old, let combo):
            if let combo = combo { move(from: old, to: .key(c), press: combo) } else { record(.press(for: .key(c))) }
        }
    }

    func cancel() {
        if recorder != nil { recorder = nil }
        if recording != nil { recording = nil }
    }
}

// MARK: - Views

struct BindingsView: View {
    @ObservedObject var model: BindingsModel
    @State private var addingVM = false
    @State private var newVM = ""

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { model.scope }, set: { if let s = $0 { model.scope = s } })) {
                Label("This Mac", systemImage: "desktopcomputer").tag(Scope.mac)
                Section("Virtual Machines") {
                    Label("All VMs", systemImage: "square.stack").tag(Scope.allVMs)
                    ForEach(Guest.allCases, id: \.self) { g in
                        Label("\(g.rawValue) VMs", systemImage: "square.on.square").tag(Scope.system(g))
                    }
                }
                Section("By Name") {
                    ForEach(settings.knownVMs.sorted(), id: \.self) { title in
                        Label(title, systemImage: "macwindow").tag(Scope.vm(title))
                            .contextMenu { Button("Remove \(title)") { model.forget(title) } }
                    }
                    Button("Add VM…", systemImage: "plus") { newVM = ""; addingVM = true }.buttonStyle(.plain)
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
        } detail: {
            ScopeView(model: model)
        }
        .frame(minWidth: 760, minHeight: 460)
        .alert("Add a VM", isPresented: $addingVM) {
            TextField("Name", text: $newVM)
            Button("Add") { model.addVM(newVM) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Use the VM's name exactly as its window title shows it.")
        }
        .sheet(isPresented: Binding(get: { model.recording != nil }, set: { if !$0 { model.cancel() } })) {
            RecordingView(model: model)
        }
    }
}

struct ScopeView: View {
    @ObservedObject var model: BindingsModel

    private var title: String {
        switch model.scope {
        case .mac: return "This Mac"
        case .allVMs: return "All VMs"
        case .system(let g): return "\(g.rawValue) VMs"
        case .vm(let t): return t
        }
    }
    private var explanation: String {
        switch model.scope {
        case .mac: return "Used whenever no VM is in front. Keyboard shortcuts added here make MXSpaces watch the keyboard all the time, not just in VMs."
        case .allVMs: return "Used in every VM, unless its system or the VM itself has its own binding."
        case .system: return "Used in these VMs, unless a VM has its own binding."
        case .vm: return "Used only in this VM."
        }
    }

    var body: some View {
        Form {
            Section {
                if case .vm(let t) = model.scope {
                    Picker("System", selection: Binding(get: { settings.choice(for: t) ?? "" }, set: { model.setSystem($0.isEmpty ? nil : $0, for: t) })) {
                        Text("Automatic (\(guestOS(named: t).rawValue))").tag("")
                        ForEach(Guest.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
                        Text("Not a VM").tag("none")
                    }
                }
            } footer: { Text(explanation).foregroundStyle(.secondary) }

            if model.scope != .allVMs && model.guest == nil {
                Text("This window is treated like any other window on this Mac.")
            } else {
                Section("Bindings") { ForEach(model.bindings) { RowView(model: model, row: $0) } }
                let more = model.suggestions
                if !more.isEmpty {
                    Section {
                        ForEach(more) { RowView(model: model, row: $0) }
                    } header: { Text("Common Shortcuts") } footer: {
                        Text("Off until you turn them on or pick a key or button for them.").foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(title)
        .toolbar {
            Button("Restore Defaults") { model.resetAll() }.disabled(!settings.isChanged(model.scope))
            Button("Add Shortcut", systemImage: "plus") { model.record(.newBinding) }
                .help("Add a keyboard shortcut")
        }
    }
}

struct RowView: View {
    @ObservedObject var model: BindingsModel
    let row: BindingsModel.Row

    private var guest: Guest { model.guest ?? .mac }

    var body: some View {
        HStack(spacing: 10) {
            Toggle("On", isOn: Binding(get: { row.on }, set: { model.turn(row, on: $0) }))
                .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            triggerMenu.frame(width: 210, alignment: .leading)
            Image(systemName: "arrow.right").foregroundStyle(.tertiary)
            pressMenu.frame(maxWidth: .infinity, alignment: .leading)
            if let c = row.combo, model.scope != .mac, c.capturesMouse {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                    .help("UTM uses Control+Option, and can use Command+Option, to capture the mouse. This may set that off.")
            }
            Text(row.note).font(.caption).foregroundStyle(.secondary)
            Button("Reset", systemImage: "arrow.uturn.backward") { if let t = row.trigger { model.reset(t) } }
                .labelStyle(.iconOnly).buttonStyle(.borderless).help("Remove this change")
                .opacity(row.own ? 1 : 0).disabled(!row.own)
        }
        .opacity(row.on ? 1 : 0.75)
    }

    private var triggerMenu: some View {
        Menu(row.trigger?.label ?? "Choose…") {
            Button("Record Shortcut…") { model.record(.trigger(from: row.trigger, press: row.combo)) }
            Divider()
            ForEach(MouseTrigger.allCases, id: \.self) { m in
                Button(m.label) {
                    if let c = row.combo { model.move(from: row.trigger, to: .mouse(m), press: c) } else { model.record(.press(for: .mouse(m))) }
                }
            }
        }
        .menuStyle(.borderlessButton)
        .disabled(row.combo == nil)
    }

    private var pressMenu: some View {
        Menu(row.combo.map { $0.label(for: guest) + (row.name.map { "  \($0)" } ?? "") } ?? row.name ?? "Nothing") {
            if let t = row.trigger {
                Button("Record Shortcut…") { model.record(.press(for: t)) }
                Divider()
                ForEach(model.choices, id: \.self) { c in
                    Button("\(c.name)  (\(c.press.label(for: guest)))") { model.press(c.press, t) }
                }
            }
        }
        .menuStyle(.borderlessButton)
        .disabled(row.trigger == nil)
    }
}

struct RecordingView: View {
    @ObservedObject var model: BindingsModel

    private var prompt: String {
        switch model.recording {
        case .press(let t)?: return "Press the shortcut that “\(t.label)” should send"
        default: return "Press the shortcut you want to use"
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "keyboard").font(.largeTitle).foregroundStyle(.secondary)
            Text(prompt).font(.headline).multilineTextAlignment(.center)
            if case .press? = model.recording, model.scope != .mac {
                Text("⌘ is the Win or Super key in Windows and Linux, and ⌥ is Alt. You can also tap a modifier on its own.")
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            if !model.hint.isEmpty { Text(model.hint).font(.callout).foregroundStyle(.orange).multilineTextAlignment(.center) }
            Button("Cancel") { model.cancel() }
        }
        .padding(24)
        .frame(width: 380)
    }
}
