# Not ready yet

These parts are written and pass the automated tests, but nobody has checked them on real
hardware. They are left out of `ranger help`, the setup menus and the README. They still run
when you type them, with a warning. Testing one? `docs/hardware-test.md` has the steps, and
the **Radio test report** form is the place to tell us, good or bad.

Hidden: `ranger radio`, `ranger test`, `ranger mode`, `ranger pat`, `ranger vara`, `ranger opentak`.

**Putting one back once it is tested:** delete the `# untested: yes` line in its command
file, move its section below back to the README and run `dev/gen-readme-easy --write`. Also:

- radio: the "Set up my radio" line in `_SETUP_MENU` and the offer in `_setup_easy`
  (`cmd/setup.sh`), and the uses of `_RADIO_BY_HAND` (`lib/radio.sh`)
- mode: the `_ardopcf_menu_entry` call in `ardopcf::install` (`apps.sh`)
- vara: the offer in `_setup_easy`
- opentak: `hidden=yes` in `addons/opentak/catalog.sh`

## Your radio: quick start

1. **Plug it in and tell `ranger` what you have:**
   ```bash
   ranger radio
   ```
   Pick your radio (for example Yaesu FT-891) and how it is connected (for
   example Digirig). This gives the radio fixed names, adds you to the groups
   that may use it, and writes every app's radio settings.
   You may be asked to log out and back in once, so the new groups apply.
2. **Check that it works:**
   ```bash
   ranger test
   ```
   It checks that the radio answers, offers a one-second test transmission
   (only after you say yes, so put a dummy load or a free frequency on it), and
   checks your sound level.
3. **Pick what you want to do with it:**
   ```bash
   ranger mode winlink-ardop
   ```
   A *mode* starts exactly the programs that job needs and stops the previous
   one. See them all with `ranger mode`. Winlink over ARDOP is the usual first
   choice: open Pat in your browser at <http://localhost:8080> to send mail.

Only one program may talk to the radio's control port at a time. `ranger`
handles this for you: a small background program (`rigctld`) owns the port, and
WSJT-X, JS8Call, fldigi, Pat and Dire Wolf all go through it.

**Radios.** `ranger radio` lists 23 radios, among them the Yaesu FT-817/818/857/897
and FT-990 (through a Digirig's CAT cable), FT-991A, FT-710, FTDX10, FTDX-3000, Icom
IC-7100, IC-7200, IC-7410, IC-718, IC-706MkIIG (through a Digirig) and Elecraft KX2/KX3
(KXUSB). **Other radio** finds any radio Hamlib knows by name and sets up computer
control on the port you choose. For scripts:
`ranger radio --profile other --iface digirig --rig-model <n> --cat-port <name in /dev/serial/by-id>`.

**More modes.**
- `ranger mode trimode` (**Tri-Mode**): ARDOP (for ARIM/gARIM), fldigi and JS8Call at
  the same time, all sharing the radio through rigctld. Everything listens at once;
  transmit with one program at a time. Tri-Mode switches fldigi to the shared desktop
  sound while it runs and back afterwards; run `ranger radio` with the radio plugged in
  first so its sound card is known.
- With a CAT or RTS radio, ARDOP keys the radio itself (through rigctld), so ARIM and
  gARIM transmit too.
- `ranger mode gui` turns on ARDOP's own screen (signal, levels) and opens it at
  <http://localhost:8514>. It is off by default and only allowed while the firewall is
  on (`ranger harden`), because ardopcf shares that screen with your whole network.
  `ranger mode gui off` turns it off. The menu entry **ARDOP screen** (Winlink and Packet)
  runs `ranger mode gui` in a terminal.

**Winlink helpers.**
- `ranger pat aliases` finds Winlink gateways near a grid square (by band, ARDOP or VARA)
  and adds them to Pat's Connect list. `--list` shows them, `--remove` takes some out,
  `--refresh` downloads fresh gateway lists. On the command line, put quotes around a
  gateway name: `pat connect "K0ABC ARDOP 40m 7.098.50"`.
- `ranger pat lan on` lets your phone or tablet open Pat's web page over your home
  network. It is off by default, needs the firewall on first (`ranger harden`), and Pat
  has no password, so use it only on a network you trust. `ranger pat lan off` closes it.
- **Gateway lists.** `findardop` / `getardoplist` (ARDOP) and `findvara` / `getvaralist`
  (VARA) list nearby Winlink gateways; the lists refresh every night at 23:30
  (`systemctl --user list-timers ranger-gatewaylist.timer`).

## VARA, VarAC and Winlink Express

VARA (a fast Winlink modem) is not included: its author does not allow anyone to
share it. Download it yourself from the author's site, then run `ranger vara` and
the installer sets it up for you. The same goes for **VarAC** and **Winlink Express**:
download the installer yourself (VarAC: <https://www.varac-hamradio.com/download>,
Winlink Express: <https://winlink.org/WinlinkExpress>), then run `ranger vara --varac`
or `ranger vara --winlink-express`. They go into the same Wine folder as VARA; .NET 4.8
comes from Microsoft through winetricks, which is slow. In VarAC tick Settings > Misc >
**Linux Compatible Mode**. To keep an older VARA beside the main one (with its own menu
entry), run for example
`ranger vara --hf --keep-version --zip "~/Downloads/VARA HF v4.9.0 setup.zip"`. Run one
VARA at a time. Use VARA HF 4.9.3 / FM 4.4.3 or newer: its author says to replace
HF 4.9.1 and FM 4.4.1, which stop connecting to older VARA from 2027-01-01, and
`ranger vara` warns if you give it one of those.

## OpenTAK Server

Optional: `ranger setup --only opentakserver` sets up your own TAK server for ATAK
(Android) and iTAK (iPhone/iPad). Phones on your network share positions, chat, photos
and video with no internet needed.
- **Log in.** The web page is https://<this computer's address> (accept the certificate
  warning). `ranger opentak password` shows the login (`administrator`) and the random
  password made at install, plus the random certificate password. Add a user per person.
- **Phones.** In ATAK add a server: this computer's address, port 8089, SSL, "Enroll for
  Client Certificate" with that person's user name and password.
- **Old TAK apps** that cannot use certificates: `ranger opentak plain on` opens plain
  ports 8088 and 8080, unencrypted and without login (it asks first, and only works while
  the firewall is on, which keeps them to your local network);
  `ranger opentak plain off` closes them. Pat also uses 8080 on this computer, so the two
  clash while plain is on.
- **Firewall.** Without the firewall the server is open to every network you join. Turn
  it on with `ranger harden`, then `ranger opentak firewall` (local network only, IPv4).
  `ranger doctor` checks this.
- Removing it keeps `~/ots` (settings, certificates) and its database; the closing note
  says how to delete them. Its logs: `journalctl -u opentakserver`.
- OpenTAK Server 1.8.4 briefly passes its certificate password to openssl on the command line while it makes certificates; on a computer other people log in to, they could see it.
