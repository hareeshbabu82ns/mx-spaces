# MXSpaces: Taking Back Control of My Mac with a Coding Agent

*How I replaced an over-privileged mouse app with about 250 lines of code I own, in about half an hour.*

**5-minute read** · *Written with help from AI: see [How this post was made](#how-this-post-was-made).*

*Disclaimer: MXSpaces is a small personal project, not a production-ready app, and it doesn't replace everything the vendor app does. Use it at your own risk. Details in the [Disclaimer](#disclaimer) section.*

> The headlines are full of AI being used to hack systems, but the same tools can help ordinary people lock theirs down.
> In about half an hour, a coding agent helped me replace an over-privileged vendor app with a small tool I own and understand.

## TL;DR

- macOS warned me that Logi Options+, the app for my Logitech mouse, had a lot of access to my system.
- All I wanted was for three mouse buttons to switch desktops and open Mission Control.
- With Claude Code, I built **MXSpaces**: one small Swift app that needs only two permissions, no Full Disk Access, no network access and no updater.
- It took about half an hour. I steered in plain English and never wrote a line of code myself. No hype and no fleet of agents: one simple coding agent solved one simple, everyday problem.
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
| Accessibility | Yes | Yes, to catch side buttons and send shortcuts |
| Input Monitoring | Yes | Yes, to talk to the mouse |
| Bluetooth | Yes | No |
| Full Disk Access | Yes | No |
| Background helpers and auto-updates | Yes | No |
| Network access (updates, sign-in) | Yes | No |
| Code you can read in one sitting | No | Yes, about 250 lines |

## Building it with a coding agent

I'm comfortable reading code, but I'm not an expert in USB HID devices. So I worked with Claude Code, a coding agent that runs in the terminal, reads and writes files, builds the project and checks the results. I described the goal in plain words and set four rules:

1. One small app I build myself, with no installer and no updater.
2. Only the permissions the job needs, and only for this one app.
3. No Logitech software running at all.
4. It has to survive the mouse going to sleep and reconnecting.

The work went in three steps.

**Step 1: the easy buttons.** The side buttons already reach macOS as mouse buttons 3 and 4. A small "event tap" catches them and sends Ctrl+Left or Ctrl+Right, the built-in shortcuts for switching desktops.

**Step 2: the hard button.** The thumb button sends nothing to macOS by default. Logitech mice speak a vendor protocol called **HID++ 2.0** over a separate, hidden interface. Through it, an app can ask the mouse to "divert" a button to itself. The agent found the right pieces: the button's control ID (`0x00C3`), the remapping feature (`0x1B04`), and a flag that sends raw movement while the button is held. So the mouse tells our app "the thumb button is down, and here's how far you've moved", and the cursor stays still.

**Step 3: testing with a human in the loop.** The agent can't press buttons, so I pressed them and it read the app's log. Two real issues came out of that:

- macOS resets an app's permissions whenever its code signature changes, so every rebuild meant granting access again. The fix was a local self-signed certificate, so rebuilds keep their permissions.
- Desktop switching silently failed once, because the app had started before I granted Accessibility. A restart fixed it. The agent proved the cause by triggering the same keypress from inside the app and checking which windows were on screen.

### How little time and effort it took

From an empty folder to a working thumb button with continuous desktop switching took about half an hour. I didn't write a line of Swift. My part was pressing buttons, granting permissions and sending short notes like these:

- "thumb button now works, but switching desktops does not"
- "it only switches once; it should keep switching while I hold the button and move"

Each note turned into a diagnosis and a fix within minutes. Steering was just saying what I saw and what I wanted, in plain words. That's the part anyone can do, technical or not.

## How it works

The app is one Swift file with three parts.

**1. Send a shortcut.** Every action ends up as a Control+arrow keypress:

```swift
func sendCtrl(_ key: CGKeyCode) {
    let src = CGEventSource(stateID: .hidSystemState)
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: down)
        e?.flags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
        e?.post(tap: .cghidEventTap)
    }
}
```

**2. Find the mouse's HID++ interface.** On Bluetooth, the MX Master shows a vendor collection with usage page `0xFF43` and usage `0x0202`:

```swift
IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: 0x046D,
                                    kIOHIDDeviceUsagePageKey: 0xFF43,
                                    kIOHIDDeviceUsageKey: 0x0202] as CFDictionary)
```

**3. Divert the thumb button.** First we ask the mouse where feature `0x1B04` lives. Then we tell it to divert control `0x00C3` and send raw movement while it's held. A HID++ "long" message is 20 bytes: report ID `0x11`, device `0xFF` (Bluetooth), feature index, function number plus our software ID, then parameters.

```swift
// "Where is feature 0x1B04?" (root feature, function 0)
send(0x00, 0, [0x1B, 0x04]) { reply in reprogIdx = reply[4]; divert() }

// setCidReporting (function 3): CID 0x00C3, flags 0x33 = divert + raw XY
send(reprogIdx, 3, [0x00, 0xC3, 0x33, 0x00, 0x00]) { _ in }
```

The mouse then sends two kinds of events. One says which diverted buttons are down. The other carries raw movement as two signed 16-bit numbers:

```swift
case 1: // raw XY while the thumb button is held
    dx += Int(Int16(bitPattern: UInt16(r[4]) << 8 | UInt16(r[5])))
    dy += Int(Int16(bitPattern: UInt16(r[6]) << 8 | UInt16(r[7])))
```

The result:

| Gesture | Action | Shortcut |
| --- | --- | --- |
| Click the thumb button | Mission Control | Ctrl+Up |
| Hold and move up | Mission Control | Ctrl+Up |
| Hold and move down | App windows | Ctrl+Down |
| Hold and move left or right | Switch desktop, again every ~6 mm while held | Ctrl+Right / Ctrl+Left |
| Back / forward side buttons | Switch desktop | Ctrl+Right / Ctrl+Left |

Mice forget their settings when they sleep or reconnect, so the app diverts the button again in three cases: when the mouse reconnects, 3 seconds after the Mac wakes, and whenever a 30-second check finds the setting gone.

## Build it yourself

**You'll need:** a Mac, an MX Master 3 connected over Bluetooth (other recent Logitech mice may work with small changes), and about 15 minutes.

1. **Quit Logi Options+.** Quit it from the menu bar, then remove it from System Settings → General → Login Items. Or uninstall it entirely.
2. **Install Apple's command line tools.** In Terminal: `xcode-select --install`.
3. **Make a folder** called `mx-spaces` and save the full source from the appendix as `main.swift`.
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

5. **Save this as `build.sh`**, then run `chmod +x build.sh && ./build.sh`:

   ```sh
   #!/bin/zsh
   set -e
   cd "${0:A:h}"
   APP=~/Applications/MXSpaces.app
   KC="$PWD/signing/mxspaces.keychain-db"
   swiftc -O main.swift -o MXSpaces.bin
   mkdir -p "$APP/Contents/MacOS"
   mv MXSpaces.bin "$APP/Contents/MacOS/MXSpaces"
   cat > "$APP/Contents/Info.plist" <<PLIST
   <?xml version="1.0" encoding="UTF-8"?>
   <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
   <plist version="1.0"><dict>
   <key>CFBundleIdentifier</key><string>local.example.mxspaces</string>
   <key>CFBundleExecutable</key><string>MXSpaces</string>
   <key>CFBundleName</key><string>MXSpaces</string>
   <key>LSUIElement</key><true/>
   </dict></plist>
   PLIST
   security unlock-keychain -p mxspaces "$KC"
   codesign --force --keychain "$KC" -s "MXSpaces Local Signing" -i local.example.mxspaces "$APP"
   pkill -x MXSpaces || true; sleep 0.5
   open "$APP"
   ```

6. **Grant exactly two permissions** in System Settings → Privacy & Security:
   - **Input Monitoring:** turn on MXSpaces.
   - **Accessibility:** add `~/Applications/MXSpaces.app` and turn it on.

   Then run `./build.sh` once more, so the app starts with both permissions in place.
7. **Check the shortcuts.** In System Settings → Keyboard → Keyboard Shortcuts → Mission Control, make sure "Mission Control", "Application windows" and "Move left/right a space" are on. Add a second desktop in Mission Control if you only have one.
8. **Start it at login.** System Settings → General → Login Items → add MXSpaces.app.
9. **Test and tune.** Press the buttons, then read `~/Library/Logs/MXSpaces.log`. To change how far you move per desktop switch, edit `STEP` in `main.swift` and run `./build.sh` again.

### Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Nothing happens at all | Permissions were granted after the app started | Run `./build.sh` again to restart it |
| Log says "open failed" | Input Monitoring is off | Turn on MXSpaces in Input Monitoring |
| Permissions reset after every rebuild | The app isn't signed with your local certificate | Redo step 4 and build with `build.sh` |
| Thumb button stops after sleep | The mouse forgot the setting | Wait up to 30 seconds, or move the mouse to wake it |
| Gesture is logged but the desktop doesn't change | Shortcuts are off, or there's only one desktop | Check step 7 |

## Make it your own: add the features you need

The best part of owning the code is that it grows with you. When something feels missing, you describe it to the coding agent in one sentence, test it, and keep going.

Continuous desktop switching is a good example. The first version switched only once per press. I wanted it to feel like a trackpad, so I wrote one line to the agent:

> "it only switches once; it should keep switching while I hold the button and move"

A few minutes later, the app had a new rule: after the first switch, every further ~6 mm of sideways movement switches one more desktop, in either direction, until you let go. The whole change came down to a handful of lines:

```swift
let STEP = 250   // further horizontal counts (~6 mm) per extra desktop switch while held

case .horizontal:
    // Keep switching every STEP counts while held, in either direction.
    if abs(dx) >= STEP { stepDesktop() }   // sends Ctrl+Left/Right, then resets dx
```

You can grow it the same way. A few ideas, each with the kind of request you'd give the agent:

| Feature idea | What to ask the agent |
| --- | --- |
| Tune the feel | "Make each desktop switch need a bit less movement." |
| Use the thumb wheel | "Make the thumb wheel switch browser tabs instead of scrolling sideways." |
| Per-app actions | "When the browser is in front, make the side buttons go back and forward instead." |
| Battery alerts | "Show a notification when the mouse battery drops below 15%." |
| More gestures | "Hold the thumb button and move diagonally down-left to show the desktop." |

Keep the same rule each time: ask the agent which permissions the new feature needs, and say no to anything that needs more than the job requires.

## Limits and trade-offs

- **You're the maintainer now.** A macOS update could break it, and you'd need to fix it, ideally with the same agent.
- **It only does what it was built for.** Out of the box there are no custom button layouts, battery display or settings window. You add what you need, one request at a time.
- **It's not new.** Others have written mouse tools and HID++ libraries long before this. This is a simple, readable take, not the best possible one.
- **Review what AI writes.** The code is short so that you can read it, or ask the agent to explain any part.

## Take back control

The headlines about AI tend to be about attacks. This was the opposite: AI helped me shrink my own attack surface.

This isn't about hype, either. You don't need to use AI just because everyone is talking about it, and you don't need a fleet of agents or an elaborate setup. This post shows the simple version: one coding agent, one small everyday problem, and plain-language instructions. Simple tools can solve simple problems, and that's often exactly what people need.

A few years ago, replacing a vendor's driver meant days of reading protocol docs. Now you can describe the problem in plain language, set the security rules yourself, and let a coding agent do the research and the typing. Ask it to explain every permission it needs, and why.

If this nudges one developer, or one curious non-technical user, to build their own small tool and take back control of their machine, it was worth writing.

## Disclaimer

MXSpaces is a personal project I built for my own Mac and mouse. It isn't a full-fledged, production-ready app, and it doesn't replace all the features of Logi Options+, such as custom button layouts, scrolling and pointer settings, battery status or firmware updates.

It's shared as-is, for learning and inspiration, with no warranty or support. It was tested on one Mac with one MX Master 3 for Mac over Bluetooth, and it may behave differently on other setups or after macOS updates. Read the code before you run it, and use it at your own risk.

This post isn't affiliated with or endorsed by Logitech or Apple. Product names are trademarks of their owners.

## How this post was made

This post was drafted with help from AI. Claude Code helped build MXSpaces, and Claude helped structure and write this post from our working session. I reviewed the content, the code and the steps, and tested everything on my own Mac. The experience, opinions and decisions are mine.

---

## For sharing (not part of the post)

**Social media post:**

> I swapped my mouse's vendor app, and its long list of system permissions, for about 250 lines of Swift that a coding agent helped me write in about half an hour.
> Here's how MXSpaces works, why it matters for your security, and how to build it yourself: [link]

**Title image prompt (for Gemini):**

> A clean, modern editorial illustration in a flat vector style for a tech blog header, 16:9. In the centre, a sleek dark graphite ergonomic wireless mouse with a visible thumb button, seen at a three-quarter angle. Behind it, a softly glowing laptop screen shows a few lines of code in a terminal-style window. On the left, a broken chain of large padlocks and keys in muted grey drifts away, symbolising excessive permissions being let go. On the right, a single small, solid gold padlock sits next to the mouse, symbolising minimal, owned access. Subtle arrows above the mouse point up, down, left and right to suggest gestures. Palette: deep navy background, teal and warm amber accents, plenty of negative space. No text, no logos, no brand names, no people.

---

## Appendix: full `main.swift`

```swift
import Cocoa
import IOKit.hid

// MARK: - Keys

let LEFT: CGKeyCode = 123, RIGHT: CGKeyCode = 124, DOWN: CGKeyCode = 125, UP: CGKeyCode = 126

func sendCtrl(_ key: CGKeyCode) {
    let src = CGEventSource(stateID: .hidSystemState)
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: down)
        e?.flags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
        e?.post(tap: .cghidEventTap)
    }
}

// MARK: - Log (~/Library/Logs/MXSpaces.log)

let logURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/MXSpaces.log")
let logFmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"; return f }()
func log(_ s: String) {
    NSLog("MXSpaces %@", s)
    let line = "\(logFmt.string(from: Date())) \(s)\n"
    if let h = try? FileHandle(forWritingTo: logURL) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
    else { try? line.write(to: logURL, atomically: false, encoding: .utf8) }
}
func hex(_ b: [UInt8]) -> String { b.map { String(format: "%02x", $0) }.joined(separator: " ") }

// MARK: - Side buttons (event tap)

var tap: CFMachPort?
func startEventTap() -> Bool {
    let mask = (1 << CGEventType.otherMouseDown.rawValue) | (1 << CGEventType.otherMouseUp.rawValue)
    tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
        options: .defaultTap, eventsOfInterest: CGEventMask(mask),
        callback: { _, type, event, _ in
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            let btn = event.getIntegerValueField(.mouseEventButtonNumber)
            switch btn {
            case 3, 4: // Back = desktop right, Forward = desktop left
                if type == .otherMouseDown { sendCtrl(btn == 4 ? LEFT : RIGHT) }
                return nil
            default:
                return Unmanaged.passUnretained(event)
            }
        }, userInfo: nil)
    guard let t = tap else { return false }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
    CGEvent.tapEnable(tap: t, enable: true)
    return true
}

// MARK: - Thumb gesture button via HID++ 2.0 (feature 0x1B04 REPROG_CONTROLS_V4)

let GESTURE_CID: UInt16 = 0x00C3
let SW_ID: UInt8 = 0x0A
let THRESHOLD = 60   // raw mouse counts (~1.5 mm at 1000 dpi) before a move counts as a swipe
let STEP = 250       // further horizontal counts (~6 mm) per extra desktop switch while held

final class Mouse {
    let dev: IOHIDDevice
    let name: String
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    var reprogIdx: UInt8 = 0
    var pending: [UInt16: ([UInt8]?) -> Void] = [:]   // key: featIdx<<8 | fn<<4
    enum Mode { case none, horizontal, vertical }
    var held = false, dx = 0, dy = 0, fired = false, mode = Mode.none
    var ready = false

    init(_ d: IOHIDDevice) {
        dev = d
        name = (IOHIDDeviceGetProperty(d, kIOHIDProductKey as CFString) as? String) ?? "?"
    }

    func send(_ fi: UInt8, _ fn: UInt8, _ p: [UInt8], timeout: Double = 2, _ done: @escaping ([UInt8]?) -> Void) {
        var r: [UInt8] = [0x11, 0xFF, fi, (fn << 4) | SW_ID] + p
        r += [UInt8](repeating: 0, count: max(0, 20 - r.count))
        let key = UInt16(fi) << 8 | UInt16(fn << 4)
        pending[key] = done
        let rc = IOHIDDeviceSetReport(dev, kIOHIDReportTypeOutput, 0x11, r, r.count)
        if rc != kIOReturnSuccess {
            log("write failed \(String(UInt32(bitPattern: rc), radix: 16)) for \(hex(Array(r[0..<6])))")
            pending[key] = nil; done(nil); return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
            if let cb = self?.pending.removeValue(forKey: key) { cb(nil) }
        }
    }

    func setup(attempt: Int = 1) {
        ready = false
        send(0x00, 0, [0x1B, 0x04]) { [weak self] r in
            guard let self = self else { return }
            guard let r = r, r[4] != 0 else {
                log("\(self.name): no reply for feature 0x1B04 (attempt \(attempt))")
                if attempt < 5 { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.setup(attempt: attempt + 1) } }
                return
            }
            self.reprogIdx = r[4]
            self.divert()
        }
    }

    func divert() {
        // flags: divert(0x01)+valid(0x02), rawXY(0x10)+valid(0x20); remap 0 = unchanged
        send(reprogIdx, 3, [UInt8(GESTURE_CID >> 8), UInt8(GESTURE_CID & 0xFF), 0x33, 0x00, 0x00]) { [weak self] r in
            guard let self = self else { return }
            if let r = r { log("\(self.name): gesture button diverted (feature idx \(self.reprogIdx)) reply \(hex(Array(r[4..<9])))"); self.ready = true }
            else { log("\(self.name): divert failed") }
        }
    }

    // Verify the divert is still active (device can forget it after sleep without a disconnect).
    func check() {
        guard reprogIdx != 0 else { setup(); return }
        send(reprogIdx, 2, [UInt8(GESTURE_CID >> 8), UInt8(GESTURE_CID & 0xFF)]) { [weak self] r in
            guard let self = self else { return }
            guard let r = r else { log("\(self.name): check got no reply, re-running setup"); self.setup(); return }
            let flags = r[6]
            if flags & 0x11 != 0x11 { log("\(self.name): divert lost (flags \(String(format: "%02x", flags))), re-diverting"); self.divert() }
        }
    }

    // trackpad-style: move left = show the desktop to the right
    func stepDesktop() {
        log("gesture \(dx < 0 ? "left" : "right") -> desktop \(dx < 0 ? "right" : "left")")
        sendCtrl(dx < 0 ? RIGHT : LEFT)
        dx = 0; dy = 0
    }

    func input(_ r: [UInt8]) {
        guard r.count >= 7, r[0] == 0x11 else { return }
        // Error reply: 11 ff ff <fi> <fn|sw> <err>
        if r[2] == 0xFF, r[4] & 0x0F == SW_ID {
            let key = UInt16(r[3]) << 8 | UInt16(r[4] & 0xF0)
            log("\(name): HID++ error \(r[5]) for \(hex(Array(r[0..<6])))")
            pending.removeValue(forKey: key)?(nil); return
        }
        if r[3] & 0x0F == SW_ID {   // reply to us
            let key = UInt16(r[2]) << 8 | UInt16(r[3] & 0xF0)
            pending.removeValue(forKey: key)?(r); return
        }
        guard reprogIdx != 0, r[2] == reprogIdx else { return }
        switch r[3] >> 4 {
        case 0: // divertedButtonsEvent: up to 4 CIDs currently pressed
            var down = false
            for i in stride(from: 4, to: 12, by: 2) where UInt16(r[i]) << 8 | UInt16(r[i + 1]) == GESTURE_CID { down = true }
            if down && !held { held = true; dx = 0; dy = 0; fired = false; mode = .none }
            else if !down && held {
                held = false
                if !fired { log("gesture click -> Mission Control"); sendCtrl(UP) }
            }
        case 1: // divertedRawMouseXYEvent: int16 BE dx, dy
            guard held else { return }
            dx += Int(Int16(bitPattern: UInt16(r[4]) << 8 | UInt16(r[5])))
            dy += Int(Int16(bitPattern: UInt16(r[6]) << 8 | UInt16(r[7])))
            switch mode {
            case .none:
                guard max(abs(dx), abs(dy)) >= THRESHOLD else { return }
                fired = true
                if abs(dx) > abs(dy) { mode = .horizontal; stepDesktop() }
                else {
                    mode = .vertical   // Mission Control / App windows: once per press
                    log("gesture \(dy < 0 ? "up -> Mission Control" : "down -> App windows")")
                    sendCtrl(dy < 0 ? UP : DOWN)
                }
            case .horizontal:
                // Keep switching every STEP counts while held, in either direction.
                if abs(dx) >= STEP { stepDesktop() }
            case .vertical: break
            }
        default: break
        }
    }
}

final class HIDPP {
    let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    var mice: [IOHIDDevice: Mouse] = [:]
    var opened: Set<IOHIDDevice> = []

    func start() {
        let access = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        log("Input Monitoring access: \(access)")
        IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: 0x046D,
                                            kIOHIDDeviceUsagePageKey: 0xFF43,
                                            kIOHIDDeviceUsageKey: 0x0202] as CFDictionary)
        let me = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(mgr, { ctx, _, _, d in
            Unmanaged<HIDPP>.fromOpaque(ctx!).takeUnretainedValue().attach(d)
        }, me)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, { ctx, _, _, d in
            let s = Unmanaged<HIDPP>.fromOpaque(ctx!).takeUnretainedValue()
            if let m = s.mice.removeValue(forKey: d) { log("\(m.name) disconnected") }
            s.opened.remove(d)
        }, me)
        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))

        // Re-divert after wake, and verify periodically (also retries if access was granted later).
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            log("system woke")
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self?.refresh() }
        }
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func attach(_ d: IOHIDDevice) {
        guard mice[d] == nil else { return }
        let name = (IOHIDDeviceGetProperty(d, kIOHIDProductKey as CFString) as? String) ?? "?"
        guard name.contains("MX Master") else { return }   // only the mouse, not the MX Keys
        let rc = IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone))
        guard rc == kIOReturnSuccess else {
            log("\(name): open failed \(String(UInt32(bitPattern: rc), radix: 16)) (grant Input Monitoring to MXSpaces)")
            return
        }
        let m = Mouse(d)
        mice[d] = m
        IOHIDDeviceRegisterInputReportCallback(d, m.buf, 64, { ctx, _, _, _, _, rep, len in
            let m = Unmanaged<Mouse>.fromOpaque(ctx!).takeUnretainedValue()
            m.input(Array(UnsafeBufferPointer(start: rep, count: len)))
        }, Unmanaged.passUnretained(m).toOpaque())
        log("\(name) connected")
        // Give a freshly (re)connected BLE device a moment before talking to it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak m] in m?.setup() }
    }

    func refresh() {
        if let devs = IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice> {
            for d in devs where mice[d] == nil { attach(d) }
        }
        for m in mice.values { m.check() }
    }
}

// MARK: - Main

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
log("MXSpaces starting")
if !startEventTap() { log("No Accessibility permission yet: side buttons disabled") }
let hidpp = HIDPP()
hidpp.start()
app.run()

```
