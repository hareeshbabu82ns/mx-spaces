# MXSpaces

A small Mac menu bar app that makes the buttons on a Logitech MX Master 3 switch desktops and open Mission Control, without Logi Options+. When a virtual machine is in front, the buttons and shortcuts like Cmd+Tab work inside the VM instead.

It needs two permissions, and has no network access, no background helpers and no updater. The story behind it, and how it works, is in [the blog post](BLOG.md).

This is a personal tool, tested on one Mac. See [Limits](#limits) before you rely on it.

## What it does

| Input | This Mac and macOS VMs | Windows VMs | Linux VMs (GNOME) |
| --- | --- | --- | --- |
| Click the thumb button, or hold and move up | Mission Control | Task View | Overview |
| Hold and move down | App windows | Task View | Overview |
| Hold and move left or right | Switch desktop | Switch desktop | Switch workspace |
| Back / forward side buttons | Switch desktop | Switch desktop | Switch workspace |
| Cmd+Tab, in a VM | App switcher | Alt+Tab | Super+Tab |
| Cmd+Space, in a VM | Spotlight | Search | Overview |
| Hold the thumb button still, in a VM | Leave the VM | Leave the VM | Leave the VM |

You can change all of these except the last one from the menu bar icon, under **Bindings…**: for this Mac, for all VMs, for one system, or for a single VM. Common shortcuts such as copy, paste and lock screen are included but turned off.

## Install

You need a Mac with macOS 27, [Xcode](https://apps.apple.com/app/xcode/id497799835) (the command line tools alone aren't enough), and an MX Master 3 connected over Bluetooth.

If you've just installed Xcode, open it once, then run `sudo xcode-select -s /Applications/Xcode.app`.

1. Quit Logi Options+ and remove it from your login items.
2. Get the code:

   ```sh
   git clone https://github.com/hareeshbabu82ns/mx-spaces.git
   cd mx-spaces
   ```

3. Create a local signing certificate, once. It lets macOS remember the app's permissions when you rebuild it:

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

   If `openssl` complains about `-legacy`, run that line again without it. Keep the `signing` folder private: anyone who has it can sign an app that macOS gives the same permissions to. Git already ignores it.

4. Build, test, install in `~/Applications` and start it:

   ```sh
   ./build.sh
   ```

5. In System Settings → Privacy & Security, turn on MXSpaces under **Input Monitoring** and **Accessibility**. Both are linked from the MXSpaces menu while they're missing.
6. In System Settings → Keyboard → Keyboard Shortcuts → Mission Control, check that the shortcuts are on.

To start it at login, turn on **Open at Login** in the MXSpaces menu.

## Privacy

Accessibility lets the app see the keyboard, so here is when it looks:

- While a VM app is in front, or while you record a shortcut in the Bindings window.
- All the time, if you add a keyboard shortcut for the Mac itself.

It never logs what you type, only the shortcuts and buttons you've set up. The log is in `~/Library/Logs/MXSpaces.log`.

## Limits

- I use it with an MX Master 3 for Mac over Bluetooth, on macOS 27, with a macOS VM in UTM. Other setups are untested.
- The Windows and Linux shortcuts pass the automated checks, but haven't been tried in real VMs. The same goes for Parallels, VMware Fusion and VirtualBox.
- The code compiles for macOS 14 and later if you change `MIN_MACOS` in `build.sh`, but it has only been run on macOS 27.
- Systems are guessed from the VM's name. If it guesses wrong, pick the right one in the Bindings window.

## Working on it

`./build.sh --check` builds and runs the tests without installing anything.

| File | What it does |
| --- | --- |
| `Bindings.swift` | What each button and shortcut does: the defaults and your changes |
| `Core.swift` | Turns gestures and shortcuts into key presses, and reads the mouse's messages |
| `main.swift` | Talks to the mouse, the keyboard and the apps on the Mac |
| `Menu.swift` | The menu bar icon |
| `Window.swift` | The Bindings window |
| `tests/` | Automated checks, run on every build |

## License

[MIT](LICENSE). Not affiliated with or endorsed by Logitech, Apple, UTM or any other company named here.
