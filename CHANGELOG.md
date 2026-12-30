# Changelog

All notable changes to Ranger are written here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Releases are named by date,
year first (`v26.12.18`); see `CONTRIBUTING.md`.

## Unreleased

First public release.

### Added

- **One-line install and update.** A single command downloads Ranger, adds the `ranger`
  command and starts setup. Run it again, or `ranger update`, to update; `ranger update
  --rollback` undoes an update. A weekly check tells you when a new version is out.
- **`ranger setup`**: a guided menu, **Easy Install** (the recommended apps for every kind
  of station in one go), or apps by name. It asks for your callsign, grid square and
  name once and writes them into every app. It offers to bring Linux Mint up to date
  first, with one live progress line. If one app fails, the rest still install and the
  summary says how to retry it.
- **A catalog of ham-radio and emergency-communications programs**: digital modes
  (fldigi and the Fl* suite, JS8Call, WSJT-X), Winlink (Pat, ardopcf, ARIM), packet and
  APRS (Dire Wolf, YAAC), software-defined radio (SDR++), mesh networking (Reticulum,
  NomadNet, MeshChatX), radio programming (CHIRP, qdmr), propagation (VOACAP),
  private messengers, email, password and encryption tools, and a Conky status panel
  and Vicinae launcher for the desktop.
- **`ranger radio`, `ranger test`, `ranger mode`**: pick your radio and interface from 23
  profiles (or any radio Hamlib knows), check that it answers, and switch the whole
  station between modes. One program, `rigctld`, owns the radio's control port.
- **`ranger vara`**: guided VARA HF/FM, VarAC and Winlink Express setup under Wine from
  files you download yourself (they are never re-hosted).
- **`ranger android`**: a guided, reversible Android phone setup over USB: reset, Google's
  Test DPC, Obtainium and your app list, turning off bloat and Google apps (nothing is
  uninstalled), ATAK with plugins and maps, the keyboard and browser, and the AmRRON
  public PGP keys. Apps that are only on Google Play open in Aurora Store.
- **`ranger meshcore`**: put MeshCore firmware on LoRa boards (Companion or Repeater),
  online or offline.
- **`ranger harden`** and a Security choice in setup: firewall, Wi-Fi address privacy, SSH
  login protection, a Lynis check and OpenSnitch. All optional and undoable with
  `ranger harden --undo`.
- **`ranger backup` / `ranger restore`**: save and restore your station settings; secrets
  only when you ask.
- **`ranger doctor`, `ranger log`, `ranger grid`, `ranger user`, `ranger keygen`, `ranger keys`,
  `ranger pat`, `ranger opentak`**: check the station, read the install log, set your grid
  square (also from a GPS), make one-time pads and keys, and more.
- **AmRRON material**: AmRRON's forms, reference bookmarks and public PGP keys (checked
  against their fingerprints), and AmRRONNet settings for Reticulum.
- **Undo for every system change**: changes outside your home folder are written to a
  journal (`ranger doctor --journal`).

### Security

- Downloads use `https` only, from the author's own site at a pinned version. Most
  are checked against a SHA-256 checksum before anything is installed, and a file that
  does not match is thrown away. Programs from an apt repository or Flathub follow that
  repository's own signing; the exceptions are listed in `CONTRIBUTING.md`.
- Nothing downloaded is piped into a shell. Passwords are kept in a private file only
  you can read.

### Known limits

- `ranger radio`, `ranger test`, `ranger mode`, `ranger pat`, `ranger vara` and `ranger opentak` are
  not tested on real hardware yet, so they are left out of the menus and lists (see
  `docs/not-ready.md`). `ranger android` is in beta.
- Linux Mint 22.x on 64-bit Intel/AMD computers only (not Raspberry Pi / ARM).
- The radio profiles were written from the radios' manuals and Hamlib data and have not
  yet been checked on real hardware. Reports are welcome.
