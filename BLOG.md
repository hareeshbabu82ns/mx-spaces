# MXSpaces: Taking Back Control of My Mac with a Coding Agent

*How I replaced an over-privileged mouse app with a small tool I own: 250 lines in the first half hour, and a proper menu bar app since.*

**15-minute read** · *Updated December 2026 for MXSpaces 2.0* · *Written with help from AI: see [How this post was made](#how-this-post-was-made).*

*Disclaimer: MXSpaces is a small personal project, not a production-ready app, and it doesn't replace everything the vendor app does. Use it at your own risk. Details in the [Disclaimer](#disclaimer) section.*

> The headlines are full of AI being used to hack systems, but the same tools can help ordinary people lock theirs down.
> In about half an hour, a coding agent helped me replace an over-privileged vendor app with a small tool I own and understand.

## TL;DR

- macOS warned me that Logi Options+, the app for my Logitech mouse, had a lot of access to my system.
- All I wanted was for three mouse buttons to switch desktops and open Mission Control.
- With Claude Code, I built **MXSpaces**: a small Swift app that needs only two permissions, no Full Disk Access, no network access and no updater.
- The first version took about half an hour and 250 lines. Version 2.0 took a few more hours, and adds a menu bar icon, bindings you can edit, and support for virtual machines.
- I steered in plain English and never wrote a line of code myself. No hype and no fleet of agents: one simple coding agent solved one simple, everyday problem.
- You can build it yourself. The full steps and source code are below.

## It started with a warning

It started with a warning from macOS itself. My Mac flagged that Logi Options+ had a lot of access to my system. When I opened Privacy & Security to check, I found it in list after list. That warning made me ask a simple question: does a mouse really need all this?

My MX Master 3 for Mac has two side buttons and a thumb "gesture" button. I wanted them to do what a trackpad does: switch desktops, open Mission Control and show an app's windows. That job sounds small. The permissions behind it weren't.

I'm sure Logitech has good reasons for building it this way. Still, to me it leaves a big gap in my system's security.

Before AI coding tools, my only real option would have been to ask the vendor for a leaner version and wait, maybe for months, maybe forever. With a coding agent at hand, I wanted to see whether I could fix it myself, today.

## Why broad permissions are a real risk

Each macOS permission is a key to part of your system:

- **Accessibility** lets an app read and control what's on screen and send keystrokes in your name.
- **Input Monitoring** lets an app see everything you type and click.
- **Full Disk Access** lets an app read your documents, mail, messages and browser data.

This isn't about Logitech being a bad actor. It's about the fact that any company can be breached. We read every week about a vendor whose build system, update server or signing keys were compromised.

If an attacker ever slipped code into an app holding all of these keys, they'd inherit all of them. That code could read your files, log your keystrokes and act on your screen, and it would arrive as a trusted update. A company can recover from a breach. An individual who loses their data, passwords or bank access often can't.

Here's what each setup asks for:

| | Logi Options+ (on my machine) | MXSpaces |
| --- | --- | --- |
| Accessibility | Yes | Yes, to catch buttons and shortcuts, and to send them |
| Input Monitoring | Yes | Yes, to talk to the mouse |
| Bluetooth | Yes | No |
| Full Disk Access | Yes | No |
| Background helpers and auto-updates | Yes | No |
| Network access (updates, sign-in) | Yes | No |
| Code you can read | No | Yes: 250 lines at first, about 1,800 in version 2.0 |

## Building it with a coding agent

I'm comfortable reading code, but I'm not an expert in USB HID devices. So I worked with Claude Code, a coding agent that runs in the terminal, reads and writes files, builds the project and checks the results. I described the goal in plain words and set four rules:

1. One small app I build myself, with no installer and no updater.
2. Only the permissions the job needs, and only for this one app.
3. No Logitech software running at all.
4. It has to survive the mouse going to sleep and reconnecting.

The work on the first version went in three steps.

**Step 1: the easy buttons.** The side buttons already reach macOS as mouse buttons 3 and 4. A small "event tap" catches them and sends Ctrl+Left or Ctrl+Right, the built-in shortcuts for switching desktops.

**Step 2: the hard button.** The thumb button sends nothing to macOS by default. Logitech mice speak a vendor protocol called **HID++ 2.0** over a separate, hidden interface. Through it, an app can ask the mouse to "divert" a button to itself. The agent found the right pieces: the button's control ID (`0x00C3`), the remapping feature (`0x1B04`), and a flag that sends raw movement while the button is held. So the mouse tells our app "the thumb button is down, and here's how far you've moved", and the cursor stays still.

**Step 3: testing with a human in the loop.** The agent can't press buttons, so I pressed them and it read the app's log. Two real issues came out of that:

- macOS resets an app's permissions whenever its code signature changes, so every rebuild meant granting access again. The fix was a local self-signed certificate, so rebuilds keep their permissions.
- Desktop switching silently failed once, because the app had started before I granted Accessibility. A restart fixed it. The agent proved the cause by triggering the same keypress from inside the app and checking which windows were on screen. (Version 2.0 notices the permission by itself.)

### How little time and effort it took

From an empty folder to a working thumb button with continuous desktop switching took about half an hour. I didn't write a line of Swift. My part was pressing buttons, granting permissions and sending short notes like these:

- "thumb button now works, but switching desktops does not"
- "it only switches once; it should keep switching while I hold the button and move"

Each note turned into a diagnosis and a fix within minutes. Steering was just saying what I saw and what I wanted, in plain words. That's the part anyone can do, technical or not.

## From a small tool to version 2.0

I used that first version for four days. Then I opened a virtual machine in UTM, and the side buttons kept switching desktops on my Mac instead of inside the VM. So I went back to the agent, again in plain words:

| What I asked for | What I got |
| --- | --- |
| "the buttons should route to virtual machines if the focus is on virtual machine windows like UTM" | The buttons act inside the VM while its window is in front |
| "there should be a way to escape this as the mouse is trapped within the vm window" | Hold the thumb button still for half a second to get back to the Mac |
| "also map mac specific keyboard shortcuts like CMD+TAB, CMD+Space to within vms" | Those shortcuts reach the VM, translated for Windows and Linux |
| "add additional features and ui to control and configure at the top menu bar of mac" | A menu bar icon with status, battery level and settings |
| "should be possible to add, remove or modify keyboard or mouse bindings for each vm guest or for global guests and for current mac from the ui" | A Bindings window |

It didn't always get it right the first time. At first it passed my side buttons to the VM as plain back and forward buttons. I tried them, wrote that the "desktop switching buttons are not working within vms", and it fixed that. The loop was the same as before: I press, it reads the log, we fix.

### Making it dependable

Then I asked it to handle the edge cases and make the app ready for daily use. It started with the log, and found a problem I had never noticed: about 5,500 failed messages to the mouse in four days. The app kept checking on the mouse every 30 seconds, even when the mouse was asleep, and every failed check set off five retries. Version 2.0 leaves a resting mouse alone. In its first hour and a half, it logged no failures at all.

It also fixed things that hadn't gone wrong yet:

- Accessibility is picked up when you grant it, without a restart. If a permission goes missing, the menu bar icon turns into a warning.
- A malformed message from the mouse, or a badly timed disconnect, can no longer crash the app.
- Slow Bluetooth messages can't hold up your typing.
- More than 400 automated checks run on every build. If one fails, nothing gets installed.

### The catch: it can now see the keyboard

To send Cmd+Tab to a VM, the app has to notice Cmd+Tab. That means watching the keyboard, which is exactly the kind of access that made me uneasy in the first place. No new permission was needed, because Accessibility already allows it. So the limits have to be in the code:

- It watches the keyboard only while a VM app is in front, or while you're recording a new shortcut.
- If you add a keyboard shortcut for the Mac itself, it has to watch all the time. The Bindings window says so.
- It never logs what you type. It only logs the shortcuts you've set up.
- It has no network code, so nothing it sees can leave the Mac.

You don't have to take my word for any of that. It's all in the source below, and you can ask an agent to check it for you.

## How it works

The app is five Swift files:

| File | What it does |
| --- | --- |
| `Bindings.swift` | What each button and shortcut does: the defaults and your changes |
| `Core.swift` | Turns gestures and shortcuts into key presses, and reads the mouse's messages |
| `main.swift` | Talks to the mouse, the keyboard and the apps on the Mac |
| `Menu.swift` | The menu bar icon |
| `Window.swift` | The Bindings window |

The first two don't touch any hardware, so they can be tested automatically. The snippets below are shortened.

**1. Find the mouse's HID++ interface.** On Bluetooth, the MX Master shows a vendor collection with usage page `0xFF43` and usage `0x0202`:

```swift
IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: 0x046D,
                                    kIOHIDDeviceUsagePageKey: 0xFF43,
                                    kIOHIDDeviceUsageKey: 0x0202] as CFDictionary)
```

**2. Divert the thumb button.** First we ask the mouse where feature `0x1B04` lives. Then we tell it to divert control `0x00C3` and send raw movement while it's held. A HID++ "long" message is 20 bytes: report ID `0x11`, device `0xFF` (Bluetooth), feature index, function number plus our software ID, then parameters.

```swift
// "Where is feature 0x1B04?" (root feature, function 0)
send(0x00, 0, [0x1B, 0x04]) { answer in ... }

// Function 3: control 0x00C3, flags 0x33 = divert + raw movement
send(reprogIndex, 3, CID_BYTES + [0x33, 0x00, 0x00]) { answer in ... }
```

The mouse then sends two kinds of events. One says which diverted buttons are down. The other carries raw movement as two signed 16-bit numbers:

```swift
case 0: return .buttons([4, 6, 8, 10].map(word).filter { $0 != 0 })
case 1: return .move(dx: Int(Int16(bitPattern: word(4))), dy: Int(Int16(bitPattern: word(6))))
```

**3. Decide what it should do.** On the Mac, your own binding wins over the default. In a VM, the most specific binding wins: this VM, then its system, then all VMs, then the default.

```swift
own(t, .vm(title)) ?? own(t, .system(guest)) ?? own(t, .allVMs) ?? Defaults.vm(guest)[t] ?? .off
```

The app reads the VM's name from its window title and guesses the system from that, so "LinuxDev" counts as Linux. You can correct it in the Bindings window.

**4. Press the keys.** On the Mac, a shortcut is one key press marked with its modifiers. In a VM it takes more care, for three reasons:

- The keys go straight to the VM app. Otherwise macOS would take Ctrl+Right for itself.
- UTM ignores the modifiers marked on a key, so Ctrl has to be pressed and released as a key of its own.
- The keys go out 20 milliseconds apart, because swipes sent all at once didn't seem to register in the VM.

```swift
if let pid = pid { outbox.send(e, to: pid) } else { e.post(tap: .cghidEventTap) }
```

These are the defaults:

| Input | This Mac and macOS VMs | Windows VMs | Linux VMs (GNOME) |
| --- | --- | --- | --- |
| Click the thumb button, or hold and move up | Mission Control (Ctrl+Up) | Task View (Win+Tab) | Overview (Super) |
| Hold and move down | App windows (Ctrl+Down) | Task View (Win+Tab) | Overview (Super) |
| Hold and move left or right, again every ~6 mm | Switch desktop (Ctrl+Right / Left) | Switch desktop (Win+Ctrl+Right / Left) | Switch workspace (Super+Page Down / Up) |
| Back / forward side buttons | Switch desktop (Ctrl+Right / Left) | Switch desktop (Win+Ctrl+Right / Left) | Switch workspace (Super+Page Down / Up) |
| Cmd+Tab, in a VM | App switcher | App switcher (Alt+Tab) | App switcher (Super+Tab) |
| Cmd+Space, in a VM | Spotlight | Search (Win+S) | Overview (Super) |
| Hold the thumb button still, in a VM | Leave the VM | Leave the VM | Leave the VM |

Mice forget their settings when they sleep or reconnect, so the app checks that it still has the thumb button when the mouse reconnects, 3 seconds after the Mac wakes, and every 30 seconds while you're using the pointer.

## Build it yourself

**You'll need:** a Mac with macOS 27, an MX Master 3 connected over Bluetooth (other recent Logitech mice may work with small changes), and about 15 minutes, plus the time Xcode takes to download.

The code also compiles for macOS 14 and later if you change `MIN_MACOS` in `build.sh`, but I've only run it on macOS 27.

1. **Quit Logi Options+.** Quit it from the menu bar, then remove it from System Settings → General → Login Items. Or uninstall it entirely.
2. **Install Xcode**, free from the App Store, and open it once. Apple's smaller command line tools were enough for the first version, but not for the Bindings window. Then, in Terminal: `sudo xcode-select -s /Applications/Xcode.app`.
3. **Make a folder** called `mx-spaces` and save the files from the appendix in it, like this:

   ```
   mx-spaces/
   ├── Bindings.swift
   ├── Core.swift
   ├── Menu.swift
   ├── Window.swift
   ├── main.swift
   ├── build.sh
   └── tests/
       ├── main.swift
       └── ui/
           └── main.swift
   ```
4. **Create a local signing certificate**, so macOS remembers your permissions across rebuilds. It goes in a separate keychain inside the folder, not your login keychain:

   ```sh
   cd mx-spaces && mkdir -p signing && cd signing
   printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=MXSpaces Local Signing\n[ext]\nbasicConstraints=critical,CA:false\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' > cert.cnf
   openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem -days 3650 -config cert.cnf
   openssl pkcs12 -export -legacy -inkey key.pem -in cert.pem -out id.p12 -passout pass:mxspaces
   security create-keychain -p mxspaces "$PWD/mxspaces.keychain-db"
   security unlock-keychain -p mxspaces "$PWD/mxspaces.keychain-db"
   security import id.p12 -k "$PWD/mxspaces.keychain-db" -P mxspaces -T /usr/bin/codesign
   security set-key-partition-list -S apple-tool:,apple: -s -k mxspaces "$PWD/mxspaces.keychain-db"
   rm key.pem id.p12 && cd ..
   ```

   If `openssl` complains about `-legacy`, run that line again without it.

   Keep the `signing` folder private, and leave it out if you put the code in Git. Anyone who has it can sign an app that macOS gives the same permissions to.

5. **Build it:** `chmod +x build.sh && ./build.sh`. This runs the tests, builds and signs the app, installs it in `~/Applications` and starts it. A mouse icon appears in the menu bar.
6. **Grant exactly two permissions** in System Settings → Privacy & Security. The MXSpaces menu links to both while they're missing.
   - **Input Monitoring:** turn on MXSpaces. If macOS offers to quit and reopen it, accept.
   - **Accessibility:** turn on MXSpaces, or add `~/Applications/MXSpaces.app` if it isn't listed. The app notices within a few seconds.
7. **Check the shortcuts.** In System Settings → Keyboard → Keyboard Shortcuts → Mission Control, make sure "Mission Control", "Application windows" and "Move left/right a space" are on. Add a second desktop in Mission Control if you only have one.
8. **Start it at login.** Turn on **Open at Login** in the MXSpaces menu, or add the app in System Settings → General → Login Items.
9. **Make it yours.** Choose **Bindings…** in the menu to change what the buttons and shortcuts do. Common shortcuts such as copy, paste and lock screen are listed but turned off, so you can switch on the ones you want or put them on a mouse button. The menu also sets how far you move per desktop. **Show Log** shows every button press and what it did.

### Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| The menu bar icon is a warning triangle | A permission is missing, or the mouse isn't answering | Open the menu: it says which |
| Log says "open failed" | Input Monitoring is off | Turn on MXSpaces in Input Monitoring |
| Build says the `SwiftUIMacros` plugin wasn't found | Only the command line tools are in use | Redo step 2 |
| Permissions reset after every rebuild | The app isn't signed with your local certificate | Redo step 4 and build with `build.sh` |
| Thumb button stops after sleep | The mouse forgot the setting | Move the mouse, and give it up to 30 seconds |
| Button press is logged but the desktop doesn't change | Shortcuts are off, or there's only one desktop | Check step 7. In a VM, check that the VM itself has a second desktop |
| A VM gets the wrong shortcuts | Its name doesn't say which system it runs | Pick the system for that VM in the Bindings window |
| The mouse is stuck in a VM | UTM has captured it | Hold the thumb button still for half a second, or press Ctrl+Option |

## Make it your own: add the features you need

The best part of owning the code is that it grows with you. When something feels missing, you describe it to the coding agent in one sentence, test it, and keep going.

Continuous desktop switching is a good example. The first version switched only once per press. I wanted it to feel like a trackpad, so I wrote one line to the agent:

> "it only switches once; it should keep switching while I hold the button and move"

A few minutes later, the app had a new rule: after the first switch, every further ~6 mm of sideways movement switches one more desktop, in either direction, until you let go. The whole change came down to a handful of lines:

```swift
case .horizontal:
    if abs(dx) >= step { sideways() }   // again every `step` while held, in either direction
```

Everything in version 2.0 grew the same way. A few more ideas, each with the kind of request you'd give the agent:

| Feature idea | What to ask the agent |
| --- | --- |
| Use the thumb wheel | "Make the thumb wheel switch browser tabs instead of scrolling sideways." |
| Per-app actions | "Let me set bindings for one app, so the side buttons go back and forward in my browser." |
| Battery alerts | "Show a notification when the mouse battery drops below 15%." |
| More gestures | "Hold the thumb button and move diagonally down-left to show the desktop." |

Keep the same rule each time: ask the agent which permissions the new feature needs, and say no to anything that needs more than the job requires. Ask what it can do with the permissions it already has, too. The keyboard shortcuts needed no new permission, but they did need new limits.

## Limits and trade-offs

- **You're the maintainer now.** A macOS update could break it, and you'd need to fix it, ideally with the same agent.
- **It only does what it was built for.** There are no per-app bindings, scroll wheel settings or firmware updates. You add what you need, one request at a time.
- **It's bigger than it was.** Version 1 was 250 lines you could read over a coffee. Version 2.0 is about 1,800, half of it for the bindings and the menu and window to change them. If you only want the buttons on your Mac, ask an agent for just that part.
- **Virtual machines are only partly tested.** I use it with a macOS VM in UTM. The Windows and Linux shortcuts pass the automated checks, but I haven't tried them in real VMs yet. The same goes for Parallels, VMware Fusion and VirtualBox.
- **It's not new.** Others have written mouse tools and HID++ libraries long before this. This is a simple, readable take, not the best possible one.
- **Review what AI writes.** Read the code, or ask an agent to explain any part of it.

## Take back control

The headlines about AI tend to be about attacks. This was the opposite: AI helped me shrink my own attack surface.

This isn't about hype, either. You don't need to use AI just because everyone is talking about it, and you don't need a fleet of agents or an elaborate setup. This post shows the simple version: one coding agent, one small everyday problem, and plain-language instructions. Simple tools can solve simple problems, and that's often exactly what people need.

A few years ago, replacing a vendor's driver meant days of reading protocol docs. Now you can describe the problem in plain language, set the security rules yourself, and let a coding agent do the research and the typing. Ask it to explain every permission it needs, and why.

If this nudges one developer, or one curious non-technical user, to build their own small tool and take back control of their machine, it was worth writing.

## Disclaimer

MXSpaces is a personal project I built for my own Mac and mouse. It isn't a full-fledged, production-ready app, and it doesn't replace all the features of Logi Options+, such as per-app settings, scrolling and pointer settings or firmware updates.

It's shared as-is, for learning and inspiration, with no warranty or support. It was tested on one Mac with one MX Master 3 for Mac over Bluetooth and one macOS virtual machine in UTM, and it may behave differently on other setups or after macOS updates. Read the code before you run it, and use it at your own risk.

This post isn't affiliated with or endorsed by Logitech or Apple. MXSpaces isn't connected to UTM or any other virtual machine app either. Product names are trademarks of their owners.

## How this post was made

This post was drafted with help from AI. Claude Code helped build MXSpaces, and Claude helped structure and write this post from our working session. I reviewed the content, the code and the steps, and tested the app on my own Mac, apart from the parts listed as untested under [Limits and trade-offs](#limits-and-trade-offs). The experience, opinions and decisions are mine.

---

## For sharing (not part of the post)

**Social media post:**

> I swapped my mouse's vendor app, and its long list of system permissions, for a small Swift app that a coding agent wrote with me. The first version took half an hour. Version 2.0 has its own menu bar icon, editable bindings and virtual machine support, and still needs only two permissions.
> Here's how MXSpaces works, why it matters for your security, and how to build it yourself: [link]

**Title image prompt (for Gemini):**

> A clean, modern editorial illustration in a flat vector style for a tech blog header, 16:9. In the centre, a sleek dark graphite ergonomic wireless mouse with a visible thumb button, seen at a three-quarter angle. Behind it, a softly glowing laptop screen shows a few lines of code in a terminal-style window. On the left, a broken chain of large padlocks and keys in muted grey drifts away, symbolising excessive permissions being let go. On the right, a single small, solid gold padlock sits next to the mouse, symbolising minimal, owned access. Subtle arrows above the mouse point up, down, left and right to suggest gestures. Palette: deep navy background, teal and warm amber accents, plenty of negative space. No text, no logos, no brand names, no people.

---

## Appendix: full source of version 2.0

Save each file under the name in its heading. If you change the app's ID, `local.example.mxspaces`, change it in `build.sh`.

### `Bindings.swift`

```swift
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

// MARK: - Settings (saved with `defaults`, in local.example.mxspaces)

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
```

### `Core.swift`

```swift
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
```

### `main.swift`

```swift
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
```

### `Menu.swift`

```swift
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
```

### `Window.swift`

```swift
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
```

### `build.sh`

```sh
#!/bin/zsh
# Build, test, sign and install MXSpaces, then restart it.
#
# Nothing installed is touched until the new build has passed its tests and is signed with the stable
# local identity (that signature is what lets macOS keep the permissions across rebuilds). If the new
# version doesn't start, the previous one is put back.
#
#   ./build.sh          build, test, install and restart
#   ./build.sh --check  build and test only
set -euo pipefail
cd "${0:A:h}"

APP=~/Applications/MXSpaces.app
ID=local.example.mxspaces
KC="$PWD/signing/mxspaces.keychain-db"
LOG=~/Library/Logs/MXSpaces.log
MIN_MACOS=27.0
TARGET="$(uname -m)-apple-macos$MIN_MACOS"
BUILD=$(date +%Y%m%d.%H%M%S)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

fail() { print -u2 "build.sh: $1"; exit 1 }

echo "Building for $TARGET, and testing…"
NEW="$WORK/MXSpaces.app"
mkdir -p "$NEW/Contents/MacOS"
# At the same time, because they don't depend on each other. Both must succeed.
{ swiftc -target "$TARGET" Bindings.swift Core.swift tests/main.swift -o "$WORK/tests" && "$WORK/tests" } &
TESTS=$!
{ swiftc -target "$TARGET" Bindings.swift Core.swift Menu.swift Window.swift tests/ui/main.swift -o "$WORK/ui-tests" && "$WORK/ui-tests" } &
UI_TESTS=$!
swiftc -O -target "$TARGET" Bindings.swift Core.swift Menu.swift Window.swift main.swift -o "$NEW/Contents/MacOS/MXSpaces" &
APP_BUILD=$!
OK=1
wait $TESTS || { print -u2 "tests failed"; OK=0 }
wait $UI_TESTS || { print -u2 "menu and window tests failed"; OK=0 }
wait $APP_BUILD || { print -u2 "the app did not build"; OK=0 }
(( OK )) || fail "nothing was installed"
cat > "$NEW/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$ID</string>
<key>CFBundleExecutable</key><string>MXSpaces</string>
<key>CFBundleName</key><string>MXSpaces</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>CFBundleVersion</key><string>$BUILD</string>
<key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
<key>LSUIElement</key><true/>
<key>NSInputMonitoringUsageDescription</key><string>MXSpaces talks to your Logitech mouse to use the thumb gesture button.</string>
</dict></plist>
PLIST
plutil -lint -s "$NEW/Contents/Info.plist"

echo "Signing…"
security unlock-keychain -p mxspaces "$KC"
# The hardened runtime keeps other programs from loading code into an app with these permissions.
codesign --force --options runtime --keychain "$KC" -s "MXSpaces Local Signing" -i "$ID" "$NEW"
codesign --verify --strict "$NEW" || fail "the signature is not valid, nothing was installed"
requirement() { codesign -d -r- "$1" 2>/dev/null | sed -n 's/^designated => //p' }
if [[ -d "$APP" && "$(requirement "$APP")" != "$(requirement "$NEW")" ]]; then
    fail "signed differently from the installed app, so macOS would drop its permissions. Nothing was installed"
fi
[[ "${1:-}" == "--check" ]] && { echo "Everything passed. Nothing was installed."; exit 0 }

# The app is replaced inside its folder, so the login item keeps pointing at it.
stop() { pkill -x MXSpaces || return 0; for _ in {1..30}; do pgrep -qx MXSpaces || return 0; sleep 0.1; done; pkill -9 -x MXSpaces || true; sleep 0.3 }
put() { mkdir -p "$APP"; rm -rf "$APP/Contents"; ditto "$1/Contents" "$APP/Contents" }

echo "Installing…"
[[ -d "$APP/Contents" ]] && { mkdir -p "$WORK/old"; ditto "$APP/Contents" "$WORK/old/Contents" }
stop
put "$NEW"
open "$APP"

started() {   # it logged this build, and is still running a few seconds later
    for _ in {1..50}; do
        if grep -q "starting (build $BUILD" "$LOG" 2>/dev/null; then sleep 3; pgrep -qx MXSpaces; return; fi
        sleep 0.2
    done
    return 1
}
if ! started; then
    [[ -d "$WORK/old" ]] || fail "the new version did not start. See $LOG"
    stop; put "$WORK/old"; open "$APP"
    fail "the new version did not start, so the previous one was put back. See $LOG"
fi
echo "Installed build $BUILD:"
grep -A 20 "starting (build $BUILD" "$LOG" | sed 's/^/  /'
```

### `tests/main.swift`

```swift
import CoreGraphics
import Foundation

// Run by build.sh before anything is installed. Nothing here touches the real mouse, keyboard or settings.

var failures = 0, checks = 0
func expect<T: Equatable>(_ what: String, _ got: T, _ want: T, line: Int = #line) {
    checks += 1
    if got != want { failures += 1; print("FAIL line \(line): \(what)\n  got  \(got)\n  want \(want)") }
}

let suite = "local.example.mxspaces.tests"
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
```

### `tests/ui/main.swift`

```swift
import Cocoa
import SwiftUI
// Checks the menu and the Bindings window's logic. Run by build.sh.
// These stand in for main.swift: no mouse, no keyboard, and separate settings.
let suite = "local.example.mxspaces.uitest"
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
```
