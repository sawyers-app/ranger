# Ranger: a ham-radio station installer for Linux Mint

Ranger (the command is `ranger`) turns a fresh **Linux Mint 22** computer into a working ham-radio and
emergency-communications station. It installs the programs hams actually use
(FT8, JS8Call, fldigi, Winlink, packet radio, mesh networking, secure messaging
and more) and sets them up with your callsign and grid square. It can also set up an
Android phone. Every change it makes to your system is written down so it can be undone.

It is made for everyone: if you have never typed a command, the menus walk you
through it. If you already know your way around, every step also has a plain
command-line form.

> **Status:** early release. Linux Mint 22.x on a 64-bit Intel/AMD computer only
> (not Raspberry Pi / ARM yet). The app installer is the main part; the Android phone setup
> is in beta. Guided radio setup is not ready yet (see [Your radio](#your-radio)).

## Install

What the one line below does: it makes sure `git` is installed, downloads this
project into `~/.local/share/ranger-radio/src`, adds one command, `ranger`, to
`~/.local/bin`, and starts `ranger setup`. Run it again any time to update. It never
needs to be run as root; it asks for your password only when a step needs it.
The first time, `ranger setup` offers to bring Linux Mint up to date before it
installs anything (recommended; it uses Mint's own updater, or run it any time with
`ranger setup --upgrade`). While it works, one live progress line shows what is
happening. Right after an update, setup offers to restart the computer; run the same
command again afterwards to install your apps. If you say no, it carries on and asks
once more at the end.

Want to read the script first? Good idea: open the address in the command in your
browser before you run it.

Open a terminal (press `Ctrl+Alt+T`) and paste this one line:

```bash
curl -fsSL https://raw.githubusercontent.com/sawyers-app/ranger/main/install.sh | bash
```

## Easy Install

The setup menu's first choice, **Easy Install**, installs the recommended apps for
every kind of station in one go. You can also start it directly:

```bash
ranger setup --easy
```

It first asks for your callsign, your grid square (your spot on the ham-radio map,
like `CN87`) and your name once, and puts them into every app's settings (and, if you
want, your Winlink password and AmRRONNet details; Enter skips each). No callsign
yet, or don't know your grid square? Leave them blank: the apps are set up to listen
only, and you add them later with `ranger user --edit` (or `ranger grid`). Then it
installs the apps below, one at a time, with a progress line for each. If one
app fails, the rest still install, and the summary at the end tells you exactly how
to retry it.

Easy Install **never** changes your firewall, fail2ban or OpenSnitch settings.
Those are optional: in `ranger setup`, Pick categories > Security is one choice that asks
once, then turns on the firewall, Wi-Fi address privacy, SSH login protection and a
Lynis security check (`ranger harden --undo` puts it all back). `ranger harden` stays
for fine-tuning (key-only SSH, OpenSnitch, random Wi-Fi addresses). The status
overlay (Conky) is always installed and started with your desktop.

<!-- easy-install:start -->
<!-- Generated from apps.sh by dev/gen-readme-easy. Do not edit between these markers. -->

**Digital modes**

- fldigi: Multimode soundcard modem: PSK31, RTTY, Olivia, MFSK and more. Also installs flarq for file transfer.
- flrig: Controls your radio's frequency, mode and power from the computer, and works with fldigi.
- flwrap: Wraps a file with a checksum so it can be sent over fldigi and checked on arrival.
- flmsg: Fill in standard message forms (ICS-213, radiograms and more) and send them with fldigi.
- flamp: Send one file to many stations at once, with automatic repeats for the pieces they miss.
- AmRRON Forms: AmRRON's STATREP, SITREP and SPOTREP report forms for flmsg.
- AmRRON reference library: Firefox toolbar bookmarks (in the "Ranger" folder) to AmRRON's forms, white papers, net schedule, AmCON level and a grid-square map.
- FLMsg Viewer: Browse, tag and search the flmsg messages and forms you have received.
- JS8Call: Keyboard-to-keyboard messaging over HF that works in weak signals.
- CommStat: Map and log of STATREP and message traffic heard through JS8Call.
- WSJT-X: FT8, FT4 and WSPR: weak-signal contacts that work when almost nothing else does.
- Data2G: HF data modem for sending files and messages between stations.
- Ragtime: Chat and file-transfer program that runs over Data2G.

**Winlink (email over radio)**

- Pat: Winlink email client you use from a web page or the terminal.
- ardopcf: ARDOP modem (TNC): the sound-card modem Pat uses for Winlink over HF.
- findardop: Finds nearby ARDOP Winlink gateways for your grid square.
- ARIM: Text-mode messaging and file transfer over an ARDOP modem.
- gARIM: The windowed version of ARIM: messaging and file transfer over ARDOP.
- vARIM: ARIM-style messaging that uses the VARA modem.

**Packet radio and APRS**

- Dire Wolf: Sound-card packet modem: APRS, AX.25 packet and digipeater / iGate duty.
- YAAC: APRS client with maps (written in Java).

**Software-defined radio**

- SDR++: Software-defined radio receiver with a waterfall display.

**Mesh networking**

- Reticulum: Encrypted mesh networking that runs over radio, LoRa, Wi-Fi and the internet.
- NomadNet: Text-mode messaging and pages over a Reticulum network.
- MeshChatX: Desktop chat app for Reticulum and LXMF mesh networks.

**Radio programming**

- CHIRP: Program channels and settings into hundreds of handheld and mobile radios.
- qdmr: Program DMR digital radios (Anytone, TYT, Radioddity and others).

**Propagation**

- PythonProp: Point-and-click window for VOACAP propagation predictions.

**Chat, voice and video**

- Signal: Private, end-to-end encrypted text, voice and video messaging.
- Session: Private messenger that needs no phone number and routes messages through an anonymous network.
- SimpleX Chat: Private messenger with no user IDs at all, not even a random number.
- ADAMANT Messenger: Blockchain-based anonymous messenger with no phone number or email needed.
- LocalSend: Send files to phones and computers on the same Wi-Fi or network, with no internet and no account.

**Email**

- Thunderbird: Email, calendar and contacts in one program.
- Proton Mail: Desktop app for Proton Mail, encrypted email.
- Tuta Mail: Desktop app for Tuta, encrypted email and calendar.
- nmail: Email in a terminal window: light, fast and works over slow links.
- Black Mail (black.com): Adds a Firefox toolbar bookmark for the black.com private email service.

**Security and privacy**

- KeePassXC: Password manager that keeps everything in one encrypted file on your computer.
- Brave: Web browser that blocks ads and trackers.
- VeraCrypt: Encrypts a whole drive, a USB stick or a single container file.
- Kleopatra: Manage OpenPGP keys, and encrypt, sign and check files and email.
- GPA: A simple window for managing your encryption keys (GnuPG).
- GtkHash: Check a downloaded file's checksum to see that it was not changed or damaged.
- PGPony: Simple OpenPGP program for encrypting, signing and checking messages and files.
- PFTE (Paranoia File and Text Encryption): Encrypt files and text with a password, for sending secure messages over radio.
- Wireshark: Look at the network traffic on your computer, for troubleshooting and learning.

**Helpers**

- GPS tools: GPS daemon, viewers, u-blox tools and accurate time-keeping from a GPS receiver.
- Audio tools: Volume control window and sound-card tools for choosing which radio interface your programs hear and speak through.
- balenaEtcher: Write a Linux or Raspberry Pi image to a USB stick or SD card.
- LibreOffice: Word processor, spreadsheet and presentations, for logs, forms and nets.

**Desktop**

- Conky status panel: Always-on desktop panel: callsign, grid, UTC and local time, active mode, radio, IP and battery.
- Vicinae: Fast launcher: press Alt+Space, type, and open apps, files, clipboard history and more.
<!-- easy-install:end -->

Everything else in the catalog (more apps, other modems, security tools) is one
`ranger setup --only <name>` away, or in the "Pick categories" menu.

## Commands

You only need `ranger setup` to start. Run `ranger help` any time for this list.

<!-- commands:start -->
<!-- Generated from the "# summary:" lines in cmd/*.sh and addons/*/cmd/*.sh by dev/gen-readme-easy. Do not edit between these markers. -->

| Command | What it does |
|---|---|
| `ranger android` | Guided Android phone setup over USB (beta): reset, Test DPC, Obtainium, debloat, ATAK |
| `ranger backup` | Save your station settings to one file you can restore later |
| `ranger doctor` | Check that everything is installed and working (changes nothing) |
| `ranger grid` | Show or set your Maidenhead grid square, or read it from a GPS |
| `ranger harden` | Turn on optional security settings (firewall, Wi-Fi address privacy, SSH login protection, Lynis, OpenSnitch) |
| `ranger keygen` | Make a one-time pad or random encryption keys (no sudo needed) |
| `ranger keys` | Optional keyboard setting: Caps Lock as a Hyper key (off unless you turn it on) |
| `ranger log` | Show the log of your last install or update |
| `ranger meshcore` | Put MeshCore firmware on a LoRa board (Companion or Repeater), online or offline |
| `ranger restore` | Put settings back from a file made by backup |
| `ranger setup` | Install radio apps: a guided menu, Easy Install, or apps by name |
| `ranger update` | Update the installer and your apps (--check, --rollback, --notify) |
| `ranger user` | Show or change your callsign, grid and name |
<!-- commands:end -->

Run `ranger <command> --help` for the options of any command.

## Your radio

Ranger installs the radio programs and fills in your callsign and grid square. Connecting
the radio is up to you for now: in each program's own settings, pick your radio, its
control port and the sound card. If a program cannot open the radio's USB port, run
`sudo usermod -aG dialout,audio $USER`, then log out and back in. Let only one program use
the radio's control port at a time.

Guided radio setup, mode switching, VARA setup and OpenTAK Server are written but not
tested on real hardware yet, so they are left out of the menus and this page. See
[docs/not-ready.md](docs/not-ready.md) if you want to help test them.

**AmRRONNet (Reticulum).** Installing Reticulum creates `~/.reticulum/config` (local
network only) and starts `rnsd` for you (user service `ranger-rnsd`). To join AmRRON's
hub, get the network name and passphrase from AmRRON, then run
`ranger user --set-amrronnet` (setup also offers this on the first run). They are stored
only on this computer, never shown.

**Clock from a GPS.** FT8 and JS8 need the clock right within a second. Without
internet, `ranger setup --only gps`, then `ranger grid --gps-time [<port>]` keeps it right
from a USB GPS (opt-in; `ranger grid --gps-time-off` turns it off). Installing the GPS
tools stops gpsd from grabbing every USB serial port, so it leaves your radio alone.
`ranger doctor` checks the clock, also offline.

## Your desktop

- **Conky panel.** Besides callsign, grid and time it can show AmRRON's current
  **AmCON level** (row `amcon`, fetched from amrron.com every 15 minutes while the row is
  shown), your **next net** (`nextnet`, `netwhen`; edit the schedule in
  `~/.config/ranger-radio/nets.conf`) and **CPU, memory, temperature and Wi-Fi** (`cpu`, `mem`,
  `temp`, `wifi`). If you installed before these rows existed, add the ones you want to
  `~/.config/ranger-radio/conky-sections` (see the comments at its top), then run
  `ranger setup --only conky`.
- **Menu.** After each install or removal, `ranger` sorts your programs into five groups in
  the menu's left column: **Radio**, **Winlink and Packet**, **Messaging**, **Security** and
  **Utilities**. Only groups with programs in them appear, and searching the menu still finds every program.
- **Desktop shortcuts.** `ranger setup --desktop-shortcuts` puts shortcuts to your
  installed radio apps on the desktop (setup also offers this once after installing).
- **Vicinae launcher.** Press **Alt+Space**, type, and start apps or find files. On Mint,
  Alt+Space used to open a window's menu (Move, Resize, Close); that menu is still there
  when you right-click a window's title bar. `ranger` adds a shortcut called **Vicinae
  (Ranger)** in Keyboard settings; if you already open Vicinae with your own shortcut, it
  leaves yours alone. Set it up or remove it from a terminal on your desktop (not over SSH).
- **Caps Lock as a Hyper key** (optional): `ranger keys --hyper on`. Holding Caps Lock
  then counts as Ctrl+Alt+Shift+Super, so shortcuts you make with it never clash with a
  program's own; Caps Lock no longer types capitals (use Shift). It builds the small keyd
  program the first time (a minute or two). `ranger keys --hyper off` puts everything back
  exactly as it was; `--status` shows which is on. If the keyboard ever stops responding
  while it is on, press Backspace+Escape+Enter together.
- **Your callsign everywhere.** `ranger user` also writes your callsign into flmsg and
  flamp (`~/.nbems`) and your callsign and grid into ARIM, gARIM and vARIM (`~/arim`,
  `~/garim`, `~/varim`, where these programs keep their settings, messages and files).

## Backups, keys and security

- **Back up and restore.** `ranger backup` saves your settings and the radio apps'
  settings into one private file in your home folder; `--output` can be a file or a
  folder (for example a USB stick). Saved passwords (Winlink), the VARA licence key,
  Reticulum's identity and network passphrase, QtTermTCP's settings (they can hold
  host passwords) and OpenTAK Server's `~/ots` (its passwords and certificate authority;
  not its logs or video recordings) are only included with `--with-secrets`; PGP private
  keys only with `--with-gpg`; SSH private keys never. OpenTAK Server's database is never
  included: save it with `sudo -u postgres pg_dump ots > ots-database.sql`. The records of
  `ranger android` (what it switched off) are included, so `--restore --all` still works
  after a rebuild. A FAT32/exFAT stick cannot keep the file private:
  keep the stick safe. `ranger restore <file>` lists what it will replace, asks, and saves
  a safety copy of those files first. It lists any SSH login keys in the backup with their
  fingerprints and asks before adding them (never with `--yes`); it never removes a key.
  Only restore backups you made yourself.
- **One-time pads and keys.** `ranger keygen otp` makes a printable one-time pad book;
  `ranger keygen aes` makes AES-256 keys; `ranger keygen arc4` makes the short ARC4 keys
  some AmRRON plans use. Nothing needs sudo. Use each pad page once and keep pads secret.
  US amateur rules do not allow encoded messages on the air.
- **Key-only SSH.** If an SSH server is installed, `ranger harden` offers "key-only SSH
  login". It refuses until your key is set up, checks the new setting before using it,
  and `ranger harden --undo` turns passwords back on.
- **AmRRON PGP keys.** AmRRON's three public keys ship with this installer, are checked
  against their full fingerprints, and go into your keyring (Kleopatra, GPA) and into
  PGPony when it is installed. The Western Actual key expires on 2027-06-18;
  `ranger doctor` warns 90 days before.

## Android phone (beta)

`ranger android` walks you, over USB, through turning an Android phone into a dedicated
radio phone: the reset, carrier-activation bypass with Google's Test DPC (its QR code is
drawn in the terminal), Obtainium with your app list, turning off bloat and Google apps
(they are disabled, never uninstalled: undo with `ranger android --restore --all`), ATAK
with plugins, maps, KML and forms, and a copy of your station details. The Moto G Power
2026, Moto G Play 2024, Moto G 2025 and Samsung A16 5G (Straight Talk) are the models the
steps were written for. **Tested so far:** a Samsung A16 5G (SM-S166V, Android 16); the Motorolas
have not been tried on a real phone yet. Other phones get a general plan, a "not a known model" notice and
one extra question. The phone app,
texting and emergency calling are never touched. Ranger offers to download ATAK-CIV
from the address AmRRON's ATAK installer uses, and gets the plugins from their GitHub
releases; each file must match its pinned checksum and signature. ATAK (365 MB) downloads in the background
from the start, carries on where it stopped if interrupted, and is kept for the next phone. Put your own KML, map
sources and forms (and an ATAK-CIV APK, if you prefer yours) in the `Android/`
folder, or pass `--files`. A zip
of KML or KMZ layers is unpacked for you; if they are named by state, you pick the states. Ranger comes with maps of Flock license plate
cameras for every state, and asks which states you want. It adds the background maps from
[ATAK-Maps](https://github.com/joshuafuller/ATAK-Maps) (they stream, so they need internet), and can
load Kittelson's roundabout maps, which your own browser downloads. With no `KML` folder there, Ranger looks for one
on a USB stick and in Downloads. ATAK is set to load the plugins by itself.
Ranger finds out which phone it is over USB, so keep it plugged in.
Once HeliBoard is installed, `ranger android` switches it on and makes it the keyboard itself. The debloat step also switches off the phone's own browser and file manager, so install the ones you want first (such as Fennec and Material Files); a keyboard you type with always stays. The AmRRON public PGP keys are always copied to the phone, and opened in OpenKeychain when it is installed. MeshCore and NXP TagWriter are only on Google Play: if Aurora Store is on the phone, the Obtainium step opens each one there for you to tap Install.

## MeshCore boards

[MeshCore](https://meshcore.io) is off-grid text messaging over small LoRa radios that relay
for each other. `ranger meshcore` puts MeshCore's own firmware on any board it publishes
firmware for (about 110 boards), as one of:

- **Companion, Bluetooth** (`companion-ble`): your phone's MeshCore app connects to it
  (PIN 123456, or the one on its screen).
- **Companion, USB** (`companion-usb`): a computer or phone talks to it over a USB cable.
- **Repeater** (`repeater`): sits up high and relays messages for everyone; no app connects
  to it. Set it up afterwards over USB (frequency, name, admin password).

Run `ranger meshcore` and answer the questions (board, role, wipe first or not), or say it
all at once: `ranger meshcore flash --board "Heltec v3" --role repeater`. `ranger meshcore
list` shows every board. Install the tools with Easy Install (Mesh), or
`ranger setup --only meshcore-tools`.

How each kind of board is flashed (the command tells you when):

| Chip | Boards (examples) | How |
|---|---|---|
| ESP32 | Heltec V3/V4, T-Beam, T-Deck, Xiao S3/C3, Station G2 | over its USB port with esptool. If it cannot connect: hold BOOT, press and let go of RESET, let go of BOOT, run it again. If the board does not start after flashing, press RESET once. |
| nRF52 | RAK4631, T-Echo, T1000-E, Heltec T114, ProMicro | double-tap RESET when told: a new drive appears and the firmware is copied onto it (a drive that was already there is used only if you say yes, or name it with `--drive`) |
| RP2040 | Pico W, Pico 2 W, RAK11310, Xiao RP2040 | hold BOOTSEL while plugging it in: the RPI-RP2 drive appears |
| STM32 | Wio-E5, RAK3172, Nucleo-WL55 | through an ST-Link programmer wired to SWDIO, SWCLK, GND and 3.3V (a Nucleo has one built in) |

`--erase` wipes the board first: recommended when it ran Meshtastic or other firmware
before (its settings and contacts are lost). On nRF52 boards it uses MeshCore's own eraser
for that board (from MeshCore's GitHub or its web flasher, flasher.meshcore.io, pinned by
checksum); about 20 nRF52 boards have none listed, and the command says so. RP2040 boards
have no eraser (none is needed).

**Offline:** `ranger meshcore download --all` (a few hundred MB) saves every file under
`~/.local/state/ranger-radio/meshcore/<version>/`; later flashes use those copies, with no
internet. Backups (`ranger backup`) do not include these saved files: after restoring onto a
rebuilt machine, run `ranger meshcore download --all` again (while online) before flashing
offline. Every file comes from MeshCore (its GitHub releases, or its web flasher for some
erasers) and is checked against a pinned checksum before the board is erased and again
right before it is written. Use a USB data cable (some only charge). Your station's own
serial ports are never offered: the radio's control and keying ports (every port of the
radio's USB cable), the Digirig, the GPS, and any board with the same USB chip as the
radio's cable when nothing tells them apart (unplug the radio's cable to flash such a board).
If your radio's port cannot be traced, the command asks which port is the board (or needs
`--port`). No room server firmware is offered.
Removing the tools keeps the saved firmware; delete that folder yourself to free the space.

## Updating

- **You are told when there is a new version.** Once a week a background check
  downloads only the list of versions (nothing is installed or changed). When a newer
  one is out you get a desktop notice (once per version), an **Update** line on the
  Conky panel, and one line before other `ranger` commands. `ranger doctor` shows it too.
- **Versions are release dates**, year first: `v26.12.18` is 18 December 2026; a second
  release on the same day is `v26.12.18.2`.
- **To update:** `ranger update`. It switches to the new version, upgrades the apps
  whose versions changed, and can be undone with `ranger update --rollback`.
- **Your settings are kept.** Your callsign and grid come from `ranger user --edit` and are
  written into the apps again after an update. Every other app setting you changed is kept, and so are your Conky rows,
  nets and saved passwords.
- `ranger update --check` checks right now. `ranger update --notify off` turns the
  weekly check off (`--notify on` turns it back on).

## Getting help

- **Something looks wrong?** Run `ranger doctor`. It checks your system, apps,
  radio and background programs, changes nothing, and prints a *Fix:* line under
  every problem.
- **An install failed?** Run `ranger log --failures` to see which apps failed and
  why. The end-of-run summary also prints a `Retry:` line for each one.
- **Want the whole log?** `ranger log` (or `ranger log --path` for its location).
- **Undo:** `ranger doctor --journal` lists every system change; `ranger grid --gps-time-off` the GPS clock,
  `ranger keys --hyper off` the Hyper key, and `ranger harden --undo` the hardening (firewall, fail2ban, Wi-Fi address,
  key-only SSH, Pat on your network). `ranger setup --remove <name>` removes an app.
- **Still stuck, or found a bug?** Open an issue on the project page and choose the
  **Something is broken** form: it asks for the output of `ranger doctor` and `ranger log`
  and your Linux Mint version. Never paste passwords; the installer never puts them in logs.
- **Want a program added?** Use the **Add a program** form.
- **Tried it on a real radio?** Tell us with the **Radio test report** form, good or bad:
  that is how a radio profile gets marked as tested.
- **A security problem?** Do not open a public issue. Read `SECURITY.md` and use the
  repository's **Report a vulnerability** button.
- What changed in each version is in `CHANGELOG.md`.

## Safety, in short

- Programs are downloaded only over `https`. Most come from their authors' own sites at
  a specific version and are checked against a SHA-256 checksum before anything is
  installed; a file that doesn't match is thrown away. Programs from an apt repository
  or Flathub are trusted to that repository's own signing (an apt repository's key is
  pinned by fingerprint), and a few special cases (the SDR++ nightly, Proton Mail,
  Mercury's Go modules, pipx packages pinned by version) are listed in the trust table
  in `CONTRIBUTING.md`.
- Nothing the installer downloads is ever piped straight into a shell, and nothing is run as root except
  single commands that need it (installing packages, rules for your radio's USB).
- Passwords are kept in a private file only you can read.
- Hardening (firewall, brute-force protection, network privacy) is opt-in and undoable: pick **Security** in Pick categories (one question, then it is on), or fine-tune with `ranger harden` (or `ranger setup` then "Harden this system"). `ranger harden --undo` puts it all back. Easy Install may install the UFW package but never turns it on.
- Pat's web page listens only on this computer (`localhost:8080`). The ARDOP modem
  (ardopcf, ports 8515-8516) accepts connections from your local network while it
  runs; turn on the firewall with `ranger harden` to keep other computers away from it.

See `CONTRIBUTING.md` for the full list of rules.

## Credits

- **AmRRON** (American Redoubt Radio Operators Network): this project grew out of
  the AmRRON `setup-scripts`, and keeps their attribution (GPL-3.0). Used with
  AmRRON's blessing. Their forms and CommStat are downloaded from their own
  site, never re-hosted here.
  The menu icons in `assets/icons` (CommStat, Mercury, Ragtime, QtTermTCP, YAAC, ARDOP screen) are
  AmRRON's images from that repository (GPL-3.0); see `assets/icons/SOURCE.md`, which also
  lists the icons that come from the apps' own projects.
- **Ranger and the `ranger` file manager.** Ranger is an independent project, inspired by
  AmRRON's setup scripts, that installs AmRRON's forms, keys and reference links. It is not
  the unrelated `ranger` terminal file manager. Both use the command `ranger`: with both
  installed, `ranger` starts this one, and `/usr/bin/ranger` starts the file manager. Our
  settings are in `~/.config/ranger-radio`, so the two never mix files.
- **EmComm Tools Community** (ETC): the inspiration for a one-stop emcomm station
  on Linux. Their logos and images are not used here.
- The authors of every program installed: Hamlib, fldigi and the Fl* suite, WSJT-X, JS8Call,
  Pat, ardopcf, Dire Wolf, Reticulum, and many more. Each is installed from its own
  official source.

The license plate camera layers in `config/android/layers` are by Joshua Michael, under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), unchanged; see `CREDITS.md` there.

The background maps come from [ATAK-Maps](https://github.com/joshuafuller/ATAK-Maps) by Joshua
Fuller (MIT); each map belongs to its provider.

## License

GPL-3.0. See `LICENSE`. The camera layers keep their own license (see Credits).
