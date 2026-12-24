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
- You can build it yourself. The steps are below, and the source code is [on GitHub](https://github.com/hareeshbabu82ns/mx-spaces).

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

You don't have to take my word for any of that. It's all in [the source](https://github.com/hareeshbabu82ns/mx-spaces), and you can ask an agent to check it for you.

## How it works

The app is five Swift files, all [on GitHub](https://github.com/hareeshbabu82ns/mx-spaces):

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
3. **Get the code:**

   ```sh
   git clone https://github.com/hareeshbabu82ns/mx-spaces.git
   cd mx-spaces
   ```

4. **Create a local signing certificate**, so macOS remembers your permissions across rebuilds. It goes in a separate keychain inside the folder, not your login keychain:

   ```sh
   mkdir -p signing && cd signing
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

   Keep the `signing` folder private. Git already ignores it. Anyone who has it can sign an app that macOS gives the same permissions to.

5. **Build it:** `./build.sh`. This runs the tests, builds and signs the app, installs it in `~/Applications` and starts it. A mouse icon appears in the menu bar.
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

It's shared as-is under the MIT license, for learning and inspiration, with no warranty or support. It was tested on one Mac with one MX Master 3 for Mac over Bluetooth and one macOS virtual machine in UTM, and it may behave differently on other setups or after macOS updates. Read the code before you run it, and use it at your own risk.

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
