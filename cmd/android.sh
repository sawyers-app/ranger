# shellcheck shell=bash
# summary: Guided Android phone setup over USB (beta): reset, Test DPC, Obtainium, debloat, ATAK
#
# rngr android: walks a beginner through turning a cheap Android phone into a
# dedicated radio phone, step by step, from this Linux computer over ADB. Sourced by
# bin/dispatch. Each step can be run again on its own (--step <name>); a plain run
# picks up where the connected phone left off. Phone-side state is per serial number
# under $XX_STATE_DIR/android/<sha256 of serial>/ (see lib/android.sh).
#
# Based on the AmRRON BTech UV-Pro Basic User's Guide v1.3, Appendix A (Tango-Bravo 14,
# https://gitlab.com/amrron/btech-uv-pro-guide) and the maintainer's Moto G Power 2026
# setup companion. Removal uses UAD-NG's own package list, fetched pinned at run time.

# shellcheck source=lib/android.sh
source "$XX_REPO_DIR/lib/android.sh"

AND_STEPS="prep reset qr usb dpc snapshot obtainium debloat atak copy finish"
AND_PHONE_STEPS="dpc snapshot obtainium debloat atak copy finish"

_android_usage() {
  cat <<U
Usage: ${XX_PREFIX} android [options]
  (no options)             guided setup; continues where this phone left off
  --step <name>            run one step again: ${AND_STEPS// /, }
  --serial <serial>        which phone, when more than one is plugged in
  --model <key>            which walkthrough to show (reset and USB debugging steps) for a
                           phone the steps were written for: $(and_model_rows | cut -f1 | tr '\n' ' ')
                           (a phone plugged in by USB is found by itself;
                           debloat detects the phone itself; any Android phone works)
  --files <folder>         folder with the ATAK-CIV APK, "ATAK Plugins", KML, "Map Sources",
                           "ATAK Forms" and obtainium-presets.json (default: $(_android_default_files))
  --presets <file>         the Obtainium preset list to import (an Obtainium export)
  --dry-run                debloat: show exactly what would be disabled, change nothing
  --include-secrets        also put your Winlink password on the phone's station card
  --restore --all          turn back on every app this command switched off
  --restore <package>...   bring back only those apps
  --status                 show which steps are done, for each phone
The debloat never uninstalls: apps are disabled (switched off) and --restore or a factory reset turns them back on.
U
}

_android_default_files() {
  if [ -d "$XX_REPO_DIR/Android" ]; then printf '%s\n' "$XX_REPO_DIR/Android"; else printf '%s\n' "$HOME/Android"; fi
}

# _android_pause <message>: wait for Enter. End of input (no keyboard) just carries on.
_android_pause() {
  printf '%s ' "${1:-Press Enter to continue.}" >&2
  local _ans
  IFS= read -r _ans || printf '\n' >&2
}

_android_brand() {
  if [ -n "${AND_MODEL:-}" ]; then and_model_field "$AND_MODEL" brand; else printf '%s\n' "${AND_BRAND:-unknown}"; fi
}

# _android_phone_brand: the brand from --model or found over USB, else from the connected phone's
# maker (ro.product.manufacturer), else unknown.
_android_phone_brand() {
  local b m
  b="$(_android_brand)" || b=unknown
  if [ "$b" = unknown ] && [ -n "${AND_SERIAL:-}" ]; then
    m="$(and_getprop ro.product.manufacturer)" || m=""
    b="$(_android_brand_from_maker "$m")"; b="${b:-unknown}"
  fi
  printf '%s\n' "$b"
}

# _android_brand_from_maker <ro.product.manufacturer value>: samsung | moto | pixel, or nothing.
_android_brand_from_maker() {
  case "${1,,}" in samsung) echo samsung ;; motorola) echo moto ;; google) echo pixel ;; esac
}

# _android_brand_name <brand>: the brand as shown to the user.
_android_brand_name() {
  case "$1" in samsung) echo Samsung ;; moto) echo Motorola ;; pixel) echo "Google Pixel" ;; *) echo phone ;; esac
}

# _android_detect_adb_phone: when exactly one phone is connected and authorized, find out
# what it is. Sets AND_MODEL or AND_BRAND and says so; rc 1 (quietly) when it cannot.
_android_detect_adb_phone() {
  local devs line serial="" state n=0 key m model b
  devs="$(and_devices 2>/dev/null)" || return 1
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    n=$((n + 1))
    state="${line#*$'\t'}"
    [ "$state" != device ] || serial="${line%%$'\t'*}"
  done <<< "$devs"
  [ "$n" -eq 1 ] && [ -n "$serial" ] || return 1
  # --serial names the phone to set up: never identify a different one.
  [ -z "${AND_WANT_SERIAL:-}" ] || [ "$serial" = "$AND_WANT_SERIAL" ] || return 1
  # Only look: the phone is selected for real later (and_connect), so put the selection back.
  local old_serial="${AND_SERIAL:-}" old_dir="${AND_DIR:-}"
  if ! and_use_serial "$serial" >/dev/null 2>&1; then
    AND_SERIAL="$old_serial"; AND_DIR="$old_dir"
    return 1
  fi
  key="$(and_model_detect 2>/dev/null)" || key=""
  m=""; model=""
  if [ -z "$key" ]; then
    m="$(and_getprop ro.product.manufacturer 2>/dev/null)" || m=""
    model="$(and_getprop ro.product.model 2>/dev/null)" || model=""
  fi
  AND_SERIAL="$old_serial"; AND_DIR="$old_dir"
  if [ -n "$key" ]; then
    AND_MODEL="$key"
    ui_ok "Found your phone: $(and_model_field "$key" name)"
    return 0
  fi
  b="$(_android_brand_from_maker "$m")"
  [ -n "$b" ] || return 1
  AND_BRAND="$b"
  ui_ok "Found your phone: ${model:-$(_android_brand_name "$b")} ($(_android_brand_name "$b"))"
}

# _android_find_phone: find out which phone this is (for the walkthrough text) from the
# connected phone or its USB maker ID; no questions. When nothing is found it asks once for
# the cable, looks again, then leaves the brand unknown. Sets AND_MODEL or AND_BRAND.
_android_find_phone() {
  local try b
  [ -z "${AND_MODEL:-}" ] || return 0
  case "${AND_BRAND:-unknown}" in unknown) ;; *) return 0 ;; esac
  for try in 1 2; do
    _android_detect_adb_phone && return 0
    if b="$(and_usb_brand)"; then
      AND_BRAND="$b"
      ui_ok "Found your phone: $(_android_brand_name "$b")"
      return 0
    fi
    if [ "$try" -eq 2 ] || [ -n "${_AND_CABLE_ASKED:-}" ]; then break; fi
    _AND_CABLE_ASKED=1
    _android_pause "Turn the phone on, plug it into this computer with a USB data cable, then press Enter."
  done
  AND_BRAND=unknown
  ui_note "The phone was not recognised, so the steps for every brand are shown. If it is plugged in, try another cable: some only charge."
}

# --- Steps before the phone is connected -------------------------------------------------

_step_prep() {
  ui_header "Get ready" ""
  local missing=""
  command -v adb >/dev/null 2>&1 || missing+="adb "
  pkg_installed android-sdk-platform-tools-common || missing+="android-sdk-platform-tools-common "
  command -v qrencode >/dev/null 2>&1 || missing+="qrencode "
  # jq reads the app lists (Obtainium presets, UAD-NG); stock Linux Mint does not have it.
  command -v jq >/dev/null 2>&1 || missing+="jq "
  # UAD-NG (the app-removal tool the debloat step points to) is a download, not an apt package.
  [ -e "$HOME/.local/bin/uad-ng" ] || command -v uad-ng >/dev/null 2>&1 || missing+="uad-ng "
  if [ -n "$missing" ]; then
    ui_note "Missing on this computer: $missing"
    _android_offer_install "Install ADB (Android tools), its USB rules, the QR code tool, jq and UAD-NG now?" "The Android tools" \
      "These are needed and missing: $missing" prep "adb android-sdk-platform-tools-common qrencode jq" adb qrencode jq uad-ng || return 1
  fi
  ui_ok "ADB, the USB rules for phones, and the QR code tool are installed."
  ui_note "You need: the phone charged above half, a USB data cable (some only charge), and your Wi-Fi name and password."
  ui_note "Take the SIM card out of the phone. No phone service is needed."
}

_step_reset() {
  ui_header "Factory reset" ""
  _android_find_phone
  ui_note "A brand-new phone at its Welcome screen needs no reset. Go on to the next part."
  ui_note "A reset ERASES EVERYTHING on the phone. Back up photos and files first."
  ui_note "If a Google account is on the phone, remove it first (Settings > Passwords & accounts), or the phone will ask for its password after the reset."
  ui_note "The SIM card must be out."
  case "$(_android_brand)" in
    samsung) _android_reset_samsung ;;
    moto) _android_reset_moto ;;
    pixel) _android_reset_pixel ;;
    *) _android_reset_samsung; _android_reset_moto; _android_reset_pixel
       printf '%s\n' "Other phones:" \
         "  Easiest: Settings > System > Reset options > Erase all data (factory reset)." \
         "  Or search for your phone maker's recovery steps (its model name plus 'factory reset recovery mode')." ;;
  esac
  ui_note "The phone restarts at the Welcome screen. Stop there: the QR code comes next."
}

_android_reset_moto() {
  printf '%s\n' "Motorola:" \
    "  1. Power the phone off." \
    "  2. Hold Volume Down, then also hold Power, until a menu with arrows appears (the bootloader)." \
    "  3. Press Volume Down until it says Recovery Mode, then press Power." \
    "  4. When you see a robot and 'No command': hold Power and tap Volume Up once." \
    "  5. Use the volume buttons to pick 'Wipe data/factory reset', press Power, and confirm." \
    "  6. When it says 'Data wipe complete', pick 'Reboot system now'."
}

_android_reset_pixel() {
  printf '%s\n' "Google Pixel:" \
    "  1. Power the phone off." \
    "  2. Hold Volume Down and Power together until Fastboot Mode shows." \
    "  3. Press Volume Down until it says Recovery mode, then press Power." \
    "  4. When you see 'No command': hold Power and tap Volume Up once." \
    "  5. Pick 'Wipe data/factory reset', press Power, and confirm." \
    "  6. Pick 'Reboot system now'."
}

_android_reset_samsung() {
  printf '%s\n' "Samsung:" \
    "  1. Power the phone off." \
    "  2. Plug the phone into this computer with the USB cable (Samsung only opens recovery while plugged in)." \
    "  3. Hold Volume Up and Power together until the Samsung logo shows, then let go." \
    "  4. In 'Android Recovery', press Volume Down to 'Wipe data/factory reset', press Power," \
    "     then pick 'Factory data reset' to confirm." \
    "  5. Pick 'Reboot system now'."
}

_step_qr() {
  ui_header "Scan the setup code" ""
  ui_note "This skips carrier activation with Google's Test DPC app. On the phone's Welcome screen:"
  printf '%s\n' \
    "  1. Tap the same blank spot on the Welcome screen 6 times. A QR code scanner opens." \
    "  2. Scan the QR code this computer shows next." \
    "  3. Connect to Wi-Fi when asked: the phone downloads Test DPC from Google." \
    "  4. Choose 'Use for work only', then tap Finish at 'Finish setup'." \
    "  5. Say no to the optional extras (Motorola/Samsung features, smart updates, app offers," \
    "     diagnostics). Skip the Google sign-in."
  ui_note "Only ever scan this QR code. A code from anywhere else can put your phone under a stranger's control."
  # The code is 67 columns wide and 33 lines tall (checked with Ubuntu 24.04's qrencode: Test DPC's 355-byte payload is a version-12 code).
  ui_note "First maximise this window (double-click its title bar). Code still cut off? Zoom out with Ctrl and minus."
  local tall=""
  if [ -t 1 ]; then tall="$(tput lines 2>/dev/null)" || tall=""; fi
  if [[ "$tall" =~ ^[0-9]+$ ]] && [ "$tall" -lt 38 ]; then
    ui_note "This window is only $tall lines tall, so the code will not fit yet: maximise it before you press Enter."
  fi
  _android_pause "Press Enter to show the QR code."
  if ! qrencode -t ANSIUTF8 -m 1 "$AND_TESTDPC_QR"; then
    and_fail "The QR code could not be drawn." "Run: sudo apt install qrencode   then: ${XX_PREFIX} android --step qr"
    return 1
  fi
  printf '%s\n' "Google's official Test DPC setup code (github.com/googlesamples/android-testdpc)." \
    "Next on the phone: 3. connect to Wi-Fi (it downloads Test DPC)  4. 'Use for work only', then Finish" \
    "  5. say no to the extras and skip the Google sign-in"
  _android_pause "Scan it with the phone. Press Enter when the phone shows its home screen."
}

_step_usb() {
  ui_header "Turn on USB debugging" ""
  _android_find_phone
  if [ "$(_android_brand)" = samsung ]; then
    printf '%s\n' \
      "  1. Open Settings > About phone > Software information." \
      "  2. Tap 'Build number' 7 times, until it says Developer mode has been turned on." \
      "  3. Go back to Settings. Open 'Developer options' (at the very bottom) and turn on 'USB debugging'."
  else
    printf '%s\n' \
      "  1. Open Settings > About phone (newer Motorolas: About phone > Device identifiers)." \
      "  2. Tap 'Build number' 7 times, until it says 'You are now a developer'." \
      "  3. Go back to Settings > System > Developer options and turn on 'USB debugging'." \
      "     (OEM unlocking is NOT needed. Leave it off.)"
    [ "$(_android_brand)" != unknown ] || printf '%s\n' \
      "  Samsung: Build number is in About phone > Software information, and Developer options is at the" \
      "  very bottom of Settings."
  fi
  printf '%s\n' \
    "  4. Plug the phone into this computer with the USB data cable and unlock it." \
    "  5. Tap Allow on 'Allow USB debugging?' and tick 'Always allow from this computer'."
  ui_note "Only this phone should be plugged in."
  and_connect "${AND_WANT_SERIAL:-}" || return 1
  ui_ok "Phone $AND_SERIAL is connected and has allowed this computer."
}

# --- Steps on the connected phone -------------------------------------------------------

# _android_owner_left <policy text>: 0 when a device/profile owner or an enabled Test DPC
# admin is still listed. A Test DPC mention elsewhere (such as "Packages subject to
# suspension") is not ownership.
_android_owner_left() {
  printf '%s\n' "$1" | awk -v pkg="$AND_TESTDPC_PKG" '
    /^[[:space:]]*(Device Owner|Profile Owner)[[:space:]]*[:(]/ { left = 1 }
    /^[[:space:]]*Enabled Device Admins/ { inadm = 1; next }
    inadm && /^[[:space:]]*$/ { inadm = 0 }
    inadm && index($0, pkg) { left = 1 }
    END { exit !left }'
}

# _android_owner_state: 0 the phone positively reports no device or profile owner (and no
# enabled Test DPC admin), 1 an owner or Test DPC admin is still there, 2 it could not be
# read. Clean needs a positive answer: "no owners", or (Samsung, seen on Android 16) an empty
# list-owners reply without an error, together with a full status report that lists the
# enabled admins and no owner. Both replies go to the log.
_android_owner_state() {
  local owners policy
  owners="$(and_sh "cmd device_policy list-owners")" || { _log_write INFO "list-owners failed: ${owners:-(empty)}"; return 2; }
  _log_write INFO "list-owners said: ${owners:-(empty)}"
  policy="$(and_sh "dumpsys device_policy")" || { _log_write INFO "dumpsys device_policy failed: $(tail -n 3 <<< "$policy")"; return 2; }
  _log_write INFO "dumpsys device_policy, $(wc -l <<< "$policy") lines, about owners and admins:"$'\n'"$(awk '/[Oo]wner|Enabled Device Admins|DUMP TIMEOUT/ { n = 3 } n > 0 { print; n-- }' <<< "$policy" | sed -n 1,60p)"
  _android_owner_left "$policy" && return 1
  if grep -qix 'no owners' <<< "$owners"; then return 0; fi
  if grep -Eqi 'DeviceOwner|ProfileOwner|owner:' <<< "$owners"; then return 1; fi
  if [ -z "${owners//[[:space:]]/}" ] && [[ "$policy" != *"DUMP TIMEOUT"* ]] \
    && grep -Eq '^[[:space:]]*Enabled Device Admins \(User 0' <<< "$policy"; then return 0; fi
  return 2
}

# _android_owner_wait: _android_owner_state, asked again for up to 20 seconds while the
# answer is not "none": the phone needs a moment after Test DPC gives up control.
_android_owner_wait() {
  local st end=$((SECONDS + ${XX_AND_OWNER_WAIT:-20}))
  while :; do
    st=0; _android_owner_state || st=$?
    if [ "$st" -eq 0 ] || [ "$SECONDS" -ge "$end" ]; then return "$st"; fi
    sleep "${XX_AND_OWNER_POLL:-2}"
  done
}

_step_dpc() {
  ui_header "Remove Test DPC" ""
  local out st=0
  and_has_pkg "$AND_TESTDPC_PKG" || st=$?
  if [ "$st" -eq 2 ]; then
    and_fail "Could not read the phone's app list, so it is not known whether Test DPC is still there." "Unlock the phone, keep it plugged in, then run: ${XX_PREFIX} android --step dpc"
    return 1
  fi
  if [ "$st" -eq 1 ]; then
    st=0; _android_owner_state || st=$?
    if [ "$st" -ne 0 ]; then
      and_fail "Test DPC is not installed, but the phone did not confirm it has no device owner." \
        "Unlock the phone and run '${XX_PREFIX} android --step dpc' again. If it repeats, factory reset the phone (${XX_PREFIX} android --step reset) and start over."
      return 1
    fi
    ui_ok "Test DPC is not on the phone and nothing manages it. Nothing to remove."
    and_mark_done dpc
    return 0
  fi
  and_sh "dumpsys activity service $AND_TESTDPC_PKG/.DeviceAdminService clear-device-owner" >/dev/null \
    || log_info "clear-device-owner returned an error; checking the result."
  ui_note "Waiting for the phone to confirm that Test DPC let go (up to 20 seconds)."
  st=0; _android_owner_wait || st=$?
  if [ "$st" -eq 2 ]; then
    and_fail "Could not read the phone's device management status, so Test DPC was NOT uninstalled." "Unlock the phone, then run: ${XX_PREFIX} android --step dpc   If it repeats, report it with the newest file in $XX_STATE_DIR/logs/ (it holds the phone's replies)."
    return 1
  fi
  if [ "$st" -eq 1 ]; then
    and_fail "Test DPC still manages this phone, so it was NOT uninstalled." "Release it on the phone, then run this step again:"
    printf '%s\n' "  1. Unlock the phone and open the Test DPC app." \
      "  2. Tap 'Remove this device owner', then OK." \
      "  3. Wait for 'This app is no longer a device owner.'" \
      "  4. Run: ${XX_PREFIX} android --step dpc" \
      "Only if that does not work either: factory reset the phone (${XX_PREFIX} android --step reset) and start over." >&2
    return 1
  fi
  ui_ok "Test DPC no longer manages the phone."
  out="$(and_sh "pm uninstall $AND_TESTDPC_PKG")" || true  # allow-fail: judged by the output and the check below
  st=0; and_has_pkg "$AND_TESTDPC_PKG" || st=$?
  if [[ "$out" != *Success* ]] || [ "$st" -ne 1 ]; then
    and_fail "Test DPC could not be uninstalled (or the phone did not confirm it is gone): ${out:-no answer}" "Unlock the phone and run: ${XX_PREFIX} android --step dpc"
    return 1
  fi
  ui_ok "Test DPC was uninstalled."
  and_mark_done dpc
}

_step_snapshot() {
  ui_header "Save the starting state" ""
  local tmp id old
  id="$(and_setting secure android_id)" || id=""
  [[ "$id" =~ ^[0-9a-fA-F]+$ ]] || id=""
  if [ -s "$AND_DIR/packages-before.txt" ] && [ -n "$id" ] && [ -s "$AND_DIR/android-id.txt" ] \
      && [ "$id" != "$(cat "$AND_DIR/android-id.txt")" ]; then
    # A factory reset gives the phone a new android_id: the saved state is for the old phone.
    old="$AND_DIR.old-$(date +%Y%m%d-%H%M%S)"
    if ! mv "$AND_DIR" "$old" || ! and_use_serial "$AND_SERIAL"; then
      log_error "Could not move the old record aside. Check permissions on $(dirname "$AND_DIR")."
      return 1
    fi
    ui_note "This phone was factory reset since its starting state was saved. The old record (and its undo list) is kept in $old; saving a fresh one."
  fi
  if [ -s "$AND_DIR/packages-before.txt" ]; then
    ui_ok "The starting state was already saved on $(date -r "$AND_DIR/packages-before.txt" '+%Y-%m-%d %H:%M'); kept (the undo compares against it)."
    and_mark_done snapshot
    return 0
  fi
  tmp="$(mktemp -d "$AND_DIR/.snap.XXXXXX")" || { log_error "Could not write to $AND_DIR. Check free disk space."; return 1; }
  if ! { printf '%s\n' "$id" > "$tmp/android-id.txt" \
      && and_getprop ro.build.fingerprint > "$tmp/build.txt" \
      && and_getprop ro.product.model > "$tmp/model.txt" \
      && and_pkgs > "$tmp/packages-before.txt" \
      && and_pkgs -s > "$tmp/system-before.txt" \
      && and_pkgs -d > "$tmp/disabled-before.txt" \
      && [ -s "$tmp/packages-before.txt" ]; }; then
    rm -rf "$tmp"
    and_fail "Could not read the phone's app lists." "Keep the phone unlocked and plugged in, then run: ${XX_PREFIX} android --step snapshot"
    return 1
  fi
  if ! mv -f "$tmp"/* "$AND_DIR/" || ! rmdir "$tmp"; then
    log_error "Could not save the lists in $AND_DIR. Check free disk space."
    return 1
  fi
  ui_ok "Saved the firmware version and the app lists in $AND_DIR"
  ui_note "These lists are not a backup of photos or app data. Back those up separately."
  and_mark_done snapshot
}

# _android_recommended: apps that are only on Google Play (config/android/recommended.tsv),
# installed through Aurora Store. Never fails the step: anything left out is only a note.
_android_recommended() {
  local tsv="${AND_RECOMMENDED_TSV:-$(and_conf_dir)/recommended.tsv}" row pkg name why rc pick out
  local aurora=com.aurora.store
  local -a rows=() missing=()
  [ -f "$tsv" ] || return 0
  mapfile -t rows < "$tsv"
  for row in "${rows[@]}"; do
    case "$row" in ''|\#*) continue ;; esac
    IFS=$'\t' read -r pkg name why <<< "$row"
    if [[ ! "$pkg" =~ ^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$ ]]; then
      ui_note "Left out a recommended app with an invalid package name: $pkg"
      continue
    fi
    rc=0; and_has_pkg "$pkg" || rc=$?
    case "$rc" in
      0) ui_ok "${name:-$pkg} is already installed." ;;
      1) missing+=("$row") ;;
      *) ui_note "Could not read the phone's app list, so the recommended Google Play apps were not checked."; return 0 ;;
    esac
  done
  [ "${#missing[@]}" -gt 0 ] || return 0
  ui_header "Apps that are only on Google Play" ""
  rc=0; and_has_pkg "$aurora" || rc=$?
  if [ "$rc" -ne 0 ]; then
    ui_note "Some recommended apps are only on Google Play. To get them, add Aurora Store in Obtainium (https://gitlab.com/AuroraOSS/AuroraStore), install it, then run: ${XX_PREFIX} android --step obtainium"
    return 0
  fi
  local first=1
  for row in "${missing[@]}"; do
    IFS=$'\t' read -r pkg name why <<< "$row"
    if [ "$first" = 1 ]; then
      ui_note "The first time, Aurora Store asks for some permissions and a sign-in. Allow them and choose Anonymous."
      first=0
    fi
    _android_open_aurora "$pkg" "$aurora"
    ui_note "$name: $why In Aurora Store, tap Install. Or search Aurora Store for $name."
    while :; do
      pick="$(ui_choose "Installed $name?" "Check again" "Open the page again" "Skip this app")" || pick=""
      case "$pick" in
        Check\ again*)
          rc=0; and_has_pkg "$pkg" || rc=$?
          if [ "$rc" -eq 0 ]; then ui_ok "$name is installed."; break; fi
          ui_fail "$name is not installed yet." ;;
        Open\ the\ page*) _android_open_aurora "$pkg" "$aurora" ;;
        *) ui_skip "Skipped $name."; break ;;
      esac
    done
  done
}

# _android_open_aurora <package> <aurora package>: open the app's page in Aurora Store.
# A fresh Aurora shows its own setup screens first and can drop the request, so this is
# also what "Open the page again" runs.
_android_open_aurora() {
  local out
  out="$(and_sh "am start -a android.intent.action.VIEW -d market://details?id=$1 -p $2")" || out="Error"
  if [[ "$out" == *Error* ]]; then
    ui_note "Could not open Aurora Store on its own."
  fi
}

_step_obtainium() {
  ui_header "Install your apps" ""
  local abi apk rc=0 presets="${AND_PRESETS:-$AND_FILES/obtainium-presets.json}"
  abi="$(and_getprop ro.product.cpu.abi)" || abi=""
  if [ -n "$abi" ] && [ "$abi" != arm64-v8a ]; then
    and_fail "This phone's processor ($abi) is not the 64-bit ARM type this Obtainium download is for." \
      "Download Obtainium's universal APK (app-release.apk) from github.com/ImranR98/Obtainium/releases and install it with: adb install <file>"
    return 1
  fi
  apk="$(dl_fetch "$AND_OBTAINIUM_URL" "$AND_OBTAINIUM_SHA256" "obtainium-$AND_OBTAINIUM_VER-arm64-v8a.apk")" || rc=$?
  if [ "$rc" -ne 0 ]; then
    and_fail "Obtainium could not be downloaded and checked (see the message above). Nothing was installed." \
      "Check this computer's internet connection, then run: ${XX_PREFIX} android --step obtainium"
    return 1
  fi
  _AND_APK_OUT=""
  if ! _android_install_apk "$apk" || ! and_has_pkg "$AND_OBTAINIUM_PKG"; then
    log_info "adb install said: $_AND_APK_OUT"
    and_fail "Obtainium did not install on the phone." "Unlock the phone, keep it plugged in, then run: ${XX_PREFIX} android --step obtainium   Details: ${XX_PREFIX} log"
    return 1
  fi
  ui_ok "Obtainium $AND_OBTAINIUM_VER is installed (checked against its official release)."
  if [ -f "$presets" ]; then
    if ! jq -e '.apps | type == "array"' "$presets" >/dev/null 2>&1; then
      and_fail "$presets is not an Obtainium export (it has no app list inside)." \
        "In Obtainium on a phone that has your apps: Import/Export > Obtainium export. Save that file as $presets and run: ${XX_PREFIX} android --step obtainium"
      return 1
    fi
    adb -s "$AND_SERIAL" push "$presets" /sdcard/Download/obtainium-presets.json < /dev/null >> "$XX_LOG_FILE" 2>&1 || {
      and_fail "Could not copy the preset list to the phone." "Unlock the phone and run: ${XX_PREFIX} android --step obtainium"
      return 1
    }
    ui_ok "Copied your app list to the phone: Download/obtainium-presets.json"
    if ! jq -e '[.apps[]?.id] | any(. == "helium314.keyboard" or . == "org.fossify.keyboard" or . == "org.futo.inputmethod.latin" or . == "rkr.simplekeyboard.inputmethod")' "$presets" >/dev/null 2>&1; then
      ui_note "Your app list has no keyboard app. In Obtainium, Add app: https://github.com/Helium314/HeliBoard (HeliBoard), if you want it. The phone's own keyboard stays on."
    fi
    printf '%s\n' \
      "On the phone:" \
      "  1. Open Obtainium, allow notifications, and read the welcome note." \
      "  2. Import/Export > Obtainium import > pick Download/obtainium-presets.json." \
      "  3. Apps > tap the select-all square > the download button > install and update." \
      "  4. When asked, allow 'Install unknown apps' for Obtainium, then go back." \
      "  If it asks which file to use, pick the one with arm64-v8a in its name."
  else
    ui_note "No Obtainium app list found at $presets. Export yours from Obtainium (Import/Export > Obtainium export) and save it there, or pass --presets <file>, then run this step again."
    ui_note "Without a list, add HeliBoard, Material Files and Fennec in Obtainium by hand (Add app)."
  fi
  _android_recommended
  ui_note "Next, the phone's own browser and file manager are switched off. Install yours first, such as Fennec and Material Files."
  and_mark_done obtainium
}

# _android_set_heliboard: when HeliBoard is installed and is not the keyboard yet, switch it
# on and make it the default. The input-method id is read from the phone, never hard-coded.
# rc 0: nothing to do, or done. rc 1: HeliBoard is there but could not be switched on.
_android_set_heliboard() {
  local pkg=helium314.keyboard cur out id="" line
  and_has_pkg "$pkg" || return 0   # not installed (1) or unreadable (2): nothing to switch
  cur="$(and_ime_pkg)" || cur=""
  [ "$cur" != "$pkg" ] || return 0
  out="$(and_sh "ime list -a -s")" || return 1
  while IFS= read -r line; do
    case "$line" in "$pkg"/*) id="$line"; break ;; esac
  done <<< "$out"
  [[ "$id" =~ ^helium314\.keyboard/[A-Za-z0-9_.]+$ ]] || return 1
  and_sh "ime enable $id" >/dev/null || return 1
  and_sh "ime set $id" >/dev/null || return 1
  [ "$(and_ime_pkg)" = "$pkg" ] || return 1
  ui_ok "Keyboard: HeliBoard switched on and set as the keyboard."
}

_step_debloat() {
  ui_header "Switch off unwanted apps" ""
  local model="" name prov setup users n reason pkg last="" st=0 untested=0
  [ -s "$AND_DIR/packages-before.txt" ] || {
    and_fail "The starting state has not been saved yet, so there would be no record to undo from." "Run: ${XX_PREFIX} android --step snapshot"
    return 1
  }
  # Tested models add their own lists; any other phone gets the generic profile (UAD-NG
  # Recommended + Advanced and everything Google), with the same protections.
  local mrc=0 sdk
  sdk="$(and_getprop ro.build.version.sdk)" || sdk=""
  if [[ "$sdk" =~ ^[0-9]+$ ]] && [ "$sdk" -lt 29 ]; then
    and_fail "This phone runs Android 9 or older (API $sdk). Switching apps off needs Android 10 or newer, where the phone can say which apps handle calls and texts." \
      "Every other step still works. Switch apps off by hand with UAD-NG (${XX_PREFIX} setup --only uad-ng) if you need to."
    return 1
  fi
  model="$(and_model_detect)" || mrc=$?
  if [ "$mrc" -eq 2 ]; then
    and_fail "Could not read the phone's model, so nothing was switched off." "Keep the phone unlocked and plugged in, then run: ${XX_PREFIX} android --step debloat"
    return 1
  fi
  if [ "$mrc" -eq 0 ]; then
    ui_ok "Phone: $(and_model_field "$model" name) (a model the steps were written for)"
  else
    model=""; untested=1
    name="$(and_getprop ro.product.model)" || name="unknown"
    ui_note "Phone: ${name:-unknown} (not one of the models the steps were written for: generic profile)"
  fi
  prov="$(and_setting global device_provisioned)" || prov=""
  setup="$(and_setting secure user_setup_complete)" || setup=""
  if [ "$prov" != 1 ] || [ "$setup" != 1 ]; then
    and_fail "Android setup is not finished on this phone, so switching apps off now could leave it with no home screen." \
      "Finish the phone's setup (steps 2 and 3), then run: ${XX_PREFIX} android --step debloat"
    return 1
  fi
  users="$(and_sh "pm list users")" || users=""
  if [ "$(printf '%s\n' "$users" | grep -c 'UserInfo{' || [ $? -eq 1 ])" -ne 1 ]; then
    and_fail "The phone has a second user or a work profile; this only cleans a phone with one user." \
      "Remove the extra user or work profile (Settings > System > Multiple users, or Settings > Accounts > Work), or factory reset and choose 'Use for work only' at the QR step."
    return 1
  fi
  and_has_pkg "$AND_TESTDPC_PKG" || st=$?
  if [ "$st" -eq 0 ]; then
    and_fail "Test DPC is still on the phone." "Run: ${XX_PREFIX} android --step dpc"
    return 1
  fi
  [ "$st" -eq 1 ] || { and_fail "Could not read the phone's app list." "Keep the phone unlocked and plugged in, then run: ${XX_PREFIX} android --step debloat"; return 1; }
  st=0; _android_owner_state || st=$?
  case "$st" in
    0) ;;
    1) and_fail "Test DPC (or another app) still manages this phone." "Run: ${XX_PREFIX} android --step dpc"; return 1 ;;
    *) and_fail "Could not confirm that nothing manages this phone, so nothing was switched off." "Unlock the phone, keep it plugged in, then run: ${XX_PREFIX} android --step dpc"; return 1 ;;
  esac
  # HeliBoard first (a dry run changes nothing). If it cannot be switched on, the keyboard in
  # use stays: the plan never touches the default keyboard or any enabled one but Gboard.
  if [ "${AND_DRY_RUN:-0}" != 1 ] && ! _android_set_heliboard; then
    local kbd="Settings > System > Keyboard > On-screen keyboard: turn HeliBoard on, make it the default"
    [ "$(_android_phone_brand)" != samsung ] || kbd="Settings > General management > Keyboard list and default: turn HeliBoard on and pick it as the default keyboard"
    ui_note "HeliBoard could not be switched on from this computer. On the phone: $kbd. The keyboard in use now stays on."
  fi
  ui_note "Getting UAD-NG's package list (pinned to commit ${AND_UAD_COMMIT:0:12})…"
  and_build_plan "$model" || return 1
  n="$(grep -c . "$AND_DIR/plan.tsv" || [ $? -eq 1 ])"
  if [ "$n" -eq 0 ]; then
    ui_ok "Nothing left to switch off: the phone is already clean."
    and_mark_done debloat
    return 0
  fi
  ui_note "The phone's own browser and file manager go too. If you have no others yet, install them with Obtainium (such as Fennec and Material Files)."
  printf '\nThese %s apps will be DISABLED (switched off, not uninstalled: they stay on the phone and --restore turns them back on):\n' "$n"
  while IFS=$'\t' read -r pkg reason _; do
    if [ "$reason" != "$last" ]; then printf '  %s:\n' "$reason"; last="$reason"; fi
    printf '    %s\n' "$pkg"
  done < "$AND_DIR/plan.tsv"
  printf 'Kept on purpose (needed to keep the phone working, emergency calling, your keyboards, home screen, phone and text apps, wallpaper pickers, and apps you added): %s\n' "${AND_PLAN_KEPT:-0}"
  [ "${AND_PLAN_OFF:-0}" -eq 0 ] || printf 'Already switched off on the phone (left as they are): %s\n' "$AND_PLAN_OFF"
  if awk -F'\t' '$1 == "com.google.android.gms" { f = 1 } END { exit !f }' "$AND_DIR/plan.tsv"; then
    ui_note "Disabling Google Play services: no Google account, no Play Store, no push notifications for apps that rely on Google; 911 still connects but won't send your GPS location (Emergency Location Service). Aurora Store, F-Droid and ATAK keep working."
    ui_note "Google Messages and Google Phone (kept as your text and phone apps) may stop working without Play services. If texting matters, install a non-Google text app such as Fossify Messages (Obtainium or F-Droid) and make it the default."
  elif awk -F'\t' '$1 == "com.android.vending" { f = 1 } END { exit !f }' "$AND_DIR/plan.tsv"; then
    ui_note "Disabling the Google Play Store: Aurora Store, F-Droid and Obtainium replace it."
  fi
  if [ "$untested" = 1 ]; then
    ui_note "This phone model is not one the steps were written for. The same safety checks apply and everything can be restored with '${XX_PREFIX} android --restore --all'."
  fi
  ui_note "The list is saved in $AND_DIR/plan.tsv"
  if [ "${AND_DRY_RUN:-0}" = 1 ]; then
    ui_skip "Dry run: nothing was switched off. Run without --dry-run to disable these."
    return 0
  fi
  if ! ui_confirm "Disable these $n apps now?"; then
    ui_skip "Nothing was switched off. Run '${XX_PREFIX} android --step debloat' when you are ready."
    return 0
  fi
  if [ "$untested" = 1 ] && ! ui_confirm "This model is not one the steps were written for. Disable them anyway (undo: ${XX_PREFIX} android --restore --all)?"; then
    ui_skip "Nothing was switched off. Run '${XX_PREFIX} android --step debloat' when you are ready."
    return 0
  fi
  log_mark_latest
  and_apply_plan || {
    and_fail "Disabling stopped part way (the phone stopped answering). What was switched off so far is recorded." \
      "Plug the phone back in and unlock it, then run '${XX_PREFIX} android --step debloat' to carry on, or '${XX_PREFIX} android --restore --all' to undo."
    return 1
  }
  ui_ok "Disabled ${AND_APPLY_OK:-0} apps."
  if [ "${AND_APPLY_FAILED:-0}" -gt 0 ]; then
    ui_note "Kept by the phone (it refused to switch them off; normal for some system parts, they stay as they are): ${AND_FAILED_PKGS% }"
  fi
  printf '%s\n' \
    "Now restart the phone and test: home screen, Settings, keyboard, Wi-Fi, Bluetooth pairing," \
    "browser, opening a file, installing an app with Obtainium, GPS outdoors, and your radio apps."
  ui_note "Something broke? Bring one app back: ${XX_PREFIX} android --restore <package>   or all of them: ${XX_PREFIX} android --restore --all"
  ui_note "A phone firmware update can turn apps back on. Run this step again afterwards."
  and_mark_done debloat
}

# _android_install_apk <file> [label]: adb install -r; rc 0 on Success. With a label it
# says so itself (installed, or not and why); without one the caller does the talking.
# adb's answer is left in _AND_APK_OUT for the caller's log.
_android_install_apk() {
  local out rc=0
  out="$(adb -s "$AND_SERIAL" install -r "$1" < /dev/null 2>&1)" || rc=$?
  _AND_APK_OUT="$out"
  _log_write CMD "adb -s $AND_SERIAL install -r $1 (exit $rc): ${out//$'\n'/ }"
  if [ "$rc" -eq 0 ] && [[ "$out" == *Success* ]]; then
    [ -z "${2:-}" ] || ui_ok "Installed $2"
    return 0
  fi
  [ -z "${2:-}" ] || ui_fail "$2 did not install: $(printf '%s\n' "$out" | tail -n 1)"
  return 1
}

# _android_push <file> <phone folder>: copy one file; rc 0 on success.
_android_push() {
  local dest="$2/${1##*/}"
  if adb -s "$AND_SERIAL" push "$1" "$dest" < /dev/null >> "$XX_LOG_FILE" 2>&1; then
    ui_ok "Copied ${1##*/} to ${dest#/sdcard/}"
    return 0
  fi
  ui_fail "Could not copy ${1##*/} to the phone."
  return 1
}

# _android_offer_install <question> <name> <refusal> <step> <apt packages> <catalog id>...:
# offer to install what is missing on this computer. rc 0 once it is installed; else rc 1
# with "<name> did not install" (or the refusal, when the offer is declined) and an apt fix.
_android_offer_install() {
  local fix="Run: sudo apt install $5   then: ${XX_PREFIX} android --step $4"
  if ui_confirm "$1" --default-yes; then
    run_install "${@:6}" && return 0
    and_fail "$2 did not install (see above)." "$fix"
  else
    and_fail "$3" "$fix"
  fi
}

# _android_need_apksigner <what>: make sure apksigner is here (offer to install it).
_android_need_apksigner() {
  command -v apksigner >/dev/null 2>&1 && return 0
  _android_offer_install "Install apksigner (Android's signature checker) to check $1 before it goes on the phone?" \
    apksigner "$1 cannot be checked without apksigner, so it was not installed." atak apksigner apksigner
}

# _android_apk_cert <apk> <record file>: verify the APK's signature with apksigner, append
# "file<TAB>cert sha256<TAB>epoch" to the record and set AND_CERT. rc 1 when it fails.
_android_apk_cert() {
  local apk="$1" out rc=0
  AND_CERT=""
  out="$(apksigner verify --print-certs "$apk" 2>&1)" || rc=$?
  _log_write CMD "apksigner verify --print-certs $apk (exit $rc)"
  AND_CERT="$(printf '%s\n' "$out" | sed -n 's/^Signer #1 certificate SHA-256 digest: *//p' | sed -n 1p)"
  if [ "$rc" -ne 0 ] || [[ ! "$AND_CERT" =~ ^[0-9a-fA-F]{64}$ ]]; then
    log_info "apksigner said: ${out//$'\n'/ }"
    AND_CERT=""
    return 1
  fi
  printf '%s\t%s\t%s\n' "${apk##*/}" "$AND_CERT" "$(date +%s)" >> "$2" \
    || { log_error "Could not write $2. Check free disk space."; return 1; }
}

# _android_atak_signature <apk>: check the ATAK APK's signature and record its signing
# certificate in $AND_DIR/atak-cert.txt. AND_ATAK_CERT is the pinned certificate (see lib):
# a different certificate is refused. Google Play (and Aurora Store) can only update the
# app later if Play's ATAK-CIV is signed with the same certificate.
_android_atak_signature() {
  local apk="$1" want="${AND_ATAK_CERT,,}"
  _android_need_apksigner "the ATAK APK" || return 1
  if ! _android_apk_cert "$apk" "$AND_DIR/atak-cert.txt"; then
    and_fail "${apk##*/} failed its signature check, so it was not installed. It may be damaged or altered." \
      "Get ATAK-CIV again from AmRRON's download (the same APK AmRRON distributes) or from Google Play through Aurora Store, put it in $AND_FILES, then run: ${XX_PREFIX} android --step atak"
    return 1
  fi
  if [ -n "$want" ] && [ "${AND_CERT,,}" != "$want" ]; then
    and_fail "${apk##*/} is signed with certificate $AND_CERT, which does not match the pinned ATAK-CIV certificate ($want, ATAK Development Group, the Google Play key). It was not installed." \
      "Get ATAK-CIV from AmRRON's download (the same APK AmRRON distributes) or from Google Play through Aurora Store: those carry this certificate (other builds may be signed with another key). Put it in $AND_FILES, then run: ${XX_PREFIX} android --step atak"
    return 1
  fi
  ui_ok "Signature checked. Signing certificate SHA-256: $AND_CERT"
  if [ -z "$want" ]; then
    ui_note "No ATAK certificate is pinned, so it cannot be matched automatically. It is recorded in $AND_DIR/atak-cert.txt: compare it with the one from a copy you trust."
  fi
  ui_note "Google Play or Aurora Store can update this ATAK only if their ATAK-CIV carries the same certificate."
}

# _android_plugins: install the pinned ATAK plugins (config/android/atak-plugins.tsv). Each
# comes from "ATAK Plugins" in the files folder, or else from its GitHub release, and must
# match its sha256, TAK's plugin signing certificate and package. Plugins built for another
# ATAK version than the phone's are skipped with a note. rc 1 when one was refused or failed.
# _AND_PLUGINS_ON: the pinned ones now on the phone, for _android_autoload_plugins.
_android_plugins() {
  local tsv="${AND_PLUGINS_TSV:-$(and_conf_dir)/atak-plugins.tsv}" dir="$AND_FILES/ATAK Plugins"
  local ver name file url sha pkg atak apk got rc=0 st f known=" "
  _AND_PLUGINS_ON=()
  ver="$(and_sh "dumpsys package $AND_ATAK_PKG" | sed -n 's/^[[:space:]]*versionName=//p' | sed -n 1p)" || ver=""
  [ -f "$tsv" ] || { log_error "The plugin list $tsv is missing."; return 1; }
  # Ask about apksigner here, once: inside the loop below its question would read the list.
  if awk '!/^#/ && NF { f = 1 } END { exit !f }' "$tsv"; then
    _android_need_apksigner "the ATAK plugins" || return 1
  fi
  while IFS=$'\t' read -r name file url sha pkg atak; do
    known+="$file "
    if ! and_valid_pkg "$pkg" || [[ ! "$sha" =~ ^[0-9a-f]{64}$ ]] || [[ "$url" != https://github.com/* ]] || [[ "$file" == */* ]]; then
      ui_fail "The plugin list has a bad row for $name; it was skipped."
      rc=1; continue
    fi
    case "$ver" in
      "$atak"|"$atak".*) ;;
      *) ui_note "$name is built for ATAK-CIV $atak; this phone has ATAK ${ver:-of an unknown version}, so it was skipped. Install a $name build made for that ATAK."
         continue ;;
    esac
    st=0; and_has_pkg "$pkg" || st=$?
    if [ "$st" -eq 0 ]; then ui_ok "$name is already on the phone."; _AND_PLUGINS_ON+=("$pkg"); continue; fi
    if [ "$st" -ne 1 ]; then ui_fail "Could not read the phone's app list; $name was not installed."; rc=1; continue; fi
    if [ -f "$dir/$file" ]; then
      apk="$dir/$file"
      got="$(sha256sum "$apk" | cut -d' ' -f1)" || got=""
      if [ "$got" != "$sha" ]; then
        ui_fail "$file does not match its pinned checksum (it may be damaged or a different build), so $name was not installed."
        rc=1; continue
      fi
    else
      apk="$(dl_fetch "$url" "$sha" "$file")" || {
        ui_fail "$name could not be downloaded and checked (see above), so it was not installed."
        rc=1; continue
      }
    fi
    if ! _android_apk_cert "$apk" "$AND_DIR/plugin-certs.txt"; then
      ui_fail "$name failed its signature check (damaged or altered), so it was not installed."
      rc=1; continue
    fi
    if [ "${AND_CERT,,}" != "${AND_PLUGIN_CERT,,}" ]; then
      ui_fail "$name is signed with certificate $AND_CERT, which does not match TAK's plugin certificate ($AND_PLUGIN_CERT). It was not installed."
      rc=1; continue
    fi
    if ! _android_install_apk "$apk" "$name"; then rc=1; continue; fi
    st=0; and_has_pkg "$pkg" || st=$?
    if [ "$st" -ne 0 ]; then ui_fail "$name did not show up on the phone as $pkg."; rc=1; continue; fi
    _AND_PLUGINS_ON+=("$pkg")
  done < <(awk '!/^#/ && NF' "$tsv")
  for f in "$dir"/*.apk; do
    [ -f "$f" ] || continue
    [[ "$known" == *" ${f##*/} "* ]] && continue
    ui_note "${f##*/} is not on the pinned plugin list ($tsv), so it was not installed. Install it by hand in ATAK if you trust it."
  done
  return "$rc"
}

# _android_get_atak: put ATAK-CIV on the phone: the APK in the files folder, else (after a
# yes) the pinned download. rc 0 installed; 1 an APK was refused or did not install; 3 there
# is no APK (declined, or the download failed or was not the pinned file).
_android_get_atak() {
  local apk
  # Prefer a name with "civ" in it (the ATAK-CIV build); else any APK named ATAK.
  apk="$(find "$AND_FILES" -maxdepth 1 -type f -iname '*atak*civ*.apk' 2>/dev/null | sort -V | tail -n 1)" || apk=""
  [ -n "$apk" ] || apk="$(find "$AND_FILES" -maxdepth 1 -type f -iname '*atak*.apk' 2>/dev/null | sort -V | tail -n 1)" || apk=""
  if [ -z "$apk" ]; then
    # No question when it is saved from before, or the guided setup is already getting it.
    if [ -f "$XX_CACHE_DIR/downloads/ATAK-CIV-$AND_ATAK_VER.apk" ] || [ -n "${_DL_BG_PID:-}" ] \
      || { ui_note "There is no ATAK APK in $AND_FILES. It can be downloaded: ATAK-CIV $AND_ATAK_VER from the address AmRRON's ATAK installer uses ($AND_ATAK_URL). It is checked before it goes on the phone."
           ui_confirm "Download ATAK-CIV now (about 365 MB)?" --default-yes; }; then
      apk="$(dl_resume "$AND_ATAK_URL" "$AND_ATAK_SHA256" "ATAK-CIV-$AND_ATAK_VER.apk")" || {
        apk=""
        log_error "ATAK-CIV could not be downloaded, or the file there is no longer the one we checked, so it was not installed."
      }
    fi
    if [ -z "$apk" ]; then
      printf '%s\n' "Fix: run: ${XX_PREFIX} android --step atak   to try the download again, or supply ATAK-CIV yourself (free):" \
        "     the APK AmRRON distributes, or the one from Google Play through Aurora Store on the phone. Save the APK" \
        "     (its name contains 'ATAK') in $AND_FILES   then run: ${XX_PREFIX} android --step atak --files \"$AND_FILES\"" >&2
      return 3
    fi
  fi
  _android_atak_signature "$apk" || return 1
  if ! _android_install_apk "$apk" "ATAK-CIV (${apk##*/})" || ! and_has_pkg "$AND_ATAK_PKG"; then
    and_fail "ATAK-CIV did not install on the phone." "Check that ${apk##*/} is the ATAK-CIV APK, then run: ${XX_PREFIX} android --step atak"
    return 1
  fi
}

# _android_prefetch_atak: get ATAK in the background while the user does the first steps.
# Not when an APK is in the files folder, it is saved already, or it is on the phone. The
# download stops when this program ends; the next run carries on from there.
_android_prefetch_atak() {
  local st=0
  [ "${XX_ANDROID_PREFETCH:-1}" != 0 ] && [ -z "${_DL_BG_PID:-}" ] || return 0
  [ ! -f "$XX_CACHE_DIR/downloads/ATAK-CIV-$AND_ATAK_VER.apk" ] || return 0
  [ -z "$(find "$AND_FILES" -maxdepth 1 -type f -iname '*atak*.apk' 2>/dev/null)" ] || return 0
  if [ -n "$AND_SERIAL" ]; then
    and_has_pkg "$AND_ATAK_PKG" || st=$?
    [ "$st" -eq 1 ] || return 0
  fi
  trap dl_resume_stop EXIT
  dl_resume_start "$AND_ATAK_URL" "$AND_ATAK_SHA256" "ATAK-CIV-$AND_ATAK_VER.apk" || return 0
  ui_note "Downloading ATAK (365 MB) in the background, so it is ready when the phone is."
}

# _android_ask_states <question> <" ID MT ... ">: ask for two-letter state codes out of that
# list. Sets _AND_STATES to "ID MT", "all", or nothing (Enter or end of input).
_android_ask_states() {
  local ans w bad
  local -a words=()
  while :; do
    _AND_STATES=""
    ans="$(ui_input "$1 (such as ID MT WA, or all; Enter for none)")" || ans=""
    ans="${ans^^}"; ans="${ans//,/ }"
    read -ra words <<< "$ans"
    [ "${#words[@]}" -gt 0 ] || return 0
    if [ "${words[*]}" = ALL ]; then _AND_STATES=all; return 0; fi
    bad=""
    for w in "${words[@]}"; do
      if [[ ! "$w" =~ ^[A-Z][A-Z]$ ]] || [[ "$2" != *" $w "* ]]; then bad+="$w "; fi
    done
    if [ -z "$bad" ]; then _AND_STATES="${words[*]}"; return 0; fi
    ui_note "Not in the list: ${bad% }. Use two-letter state codes."
  done
}

# _android_pick_layers <name> <layer file>...: set _AND_PICK to the layers the user wants.
# When every one is named after a US state (ID_x.kmz) it asks which states; else all or none.
_android_pick_layers() {
  local name="$1" f c st=" "
  shift
  _AND_PICK=()
  for f in "$@"; do
    c="${f##*/}"
    if [[ ! "$c" =~ ^[A-Z][A-Z]_ ]]; then st=""; break; fi
    [[ "$st" == *" ${c:0:2} "* ]] || st+="${c:0:2} "
  done
  if [ -z "$st" ]; then
    if ui_confirm "Load the $# map layers from $name into ATAK?" --default-yes; then _AND_PICK=("$@"); fi
    return 0
  fi
  ui_note "$name has $# map layers, by state:$st"
  _android_ask_states "Which states do you want in ATAK?" "$st"
  if [ "$_AND_STATES" = all ]; then _AND_PICK=("$@"); return 0; fi
  for f in "$@"; do
    c="${f##*/}"
    [[ " $_AND_STATES " != *" ${c:0:2} "* ]] || _AND_PICK+=("$f")
  done
}

# _android_camera_layers <folder on the phone>: offer the license plate camera layers that
# come with Ranger (config/android/layers, credit in its CREDITS.md). rc 1 when one did not copy.
_android_camera_layers() {
  local dir="${XX_ANDROID_LAYERS_DIR:-$(and_conf_dir)/layers}" f rc=0
  local -a layers=()
  for f in "$dir"/*.kmz; do [ ! -f "$f" ] || layers+=("$f"); done
  [ "${#layers[@]}" -gt 0 ] || return 0
  ui_note "Ranger comes with maps of Flock license plate cameras. Credit: Joshua Michael, CC BY 4.0. They are a snapshot and can be out of date."
  _android_pick_layers "The license plate camera set" "${layers[@]}"
  for f in "${_AND_PICK[@]}"; do _android_push "$f" "$1" || rc=1; done
  return "$rc"
}

# _android_kml_zip <zip> <folder on the phone>: unpack a zip of KML/KMZ layers and copy them
# to where ATAK loads them by itself. When every layer is named after a US state (ID_x.kmz)
# it asks which states; else whether to load them all.
# rc 0 done; 1 a layer did not copy; 2 left alone (no layers in it, unreadable, or declined).
_android_kml_zip() {
  local zip="$1" dest="$2" name="${1##*/}" tmp f rc=0
  local -a layers=()
  command -v unzip >/dev/null 2>&1 || return 2
  tmp="$(mktemp -d "$XX_CACHE_DIR/kml.XXXXXX")" || { log_error "Could not make a temporary folder. Free some disk space."; return 2; }
  # -j drops the folders inside the zip, so nothing can land outside the temporary folder.
  run_logged unzip -q -o -j "$zip" -d "$tmp" -x '__MACOSX/*' '*/._*' || log_info "unzip had a problem with $name; using what it unpacked."
  for f in "$tmp"/*; do
    if [ ! -f "$f" ] || [ -L "$f" ]; then continue; fi
    case "${f,,}" in *.kml|*.kmz) layers+=("$f") ;; esac
  done
  if [ "${#layers[@]}" -eq 0 ]; then rm -rf "$tmp"; return 2; fi
  _android_pick_layers "$name" "${layers[@]}"
  if [ "${#_AND_PICK[@]}" -eq 0 ]; then rm -rf "$tmp"; return 2; fi
  for f in "${_AND_PICK[@]}"; do _android_push "$f" "$dest" || rc=1; done
  rm -rf "$tmp"
  return "$rc"
}

# _android_base_maps <base map folder> <overlay folder>: put joshuafuller/ATAK-Maps (MIT;
# pinned release zip) on the phone: small files that tell ATAK where to stream maps from.
# Overlays go in atak/grg: in the base map folder they would replace the map. The UK
# Ordnance Survey maps need the user's own key, so they are left out. rc 1 when one did not
# copy; a failed download is only a note.
_android_base_maps() {
  local zip tmp f dest ok=0 bad=0
  [ -n "$AND_MAPS_URL" ] || return 0
  if ! command -v unzip >/dev/null 2>&1; then ui_note "The background maps need the program unzip: sudo apt install unzip"; return 0; fi
  zip="$(dl_fetch "$AND_MAPS_URL" "$AND_MAPS_SHA256" "atak-maps-$AND_MAPS_VER.zip")" || {
    ui_note "The background maps (ATAK-Maps) could not be downloaded and checked, so they were skipped. To try again: ${XX_PREFIX} android --step atak"
    return 0
  }
  tmp="$(mktemp -d "$XX_CACHE_DIR/maps.XXXXXX")" || { log_error "Could not make a temporary folder. Free some disk space."; return 1; }
  run_logged unzip -q -o "$zip" -d "$tmp" || log_info "unzip had a problem with $zip; using what it unpacked."
  while IFS= read -r f; do
    case "$f" in
      */base/uk-os/*) continue ;;
      */overlays/*) dest="$2" ;;
      *) dest="$1" ;;
    esac
    if adb -s "$AND_SERIAL" push "$f" "$dest/${f##*/}" < /dev/null >> "$XX_LOG_FILE" 2>&1; then ok=$((ok + 1)); else bad=$((bad + 1)); fi
  done < <(find "$tmp" -type f -name '*.xml' | LC_ALL=C sort)
  rm -rf "$tmp"
  if [ "$bad" -ne 0 ] || [ "$ok" -eq 0 ]; then ui_fail "$bad background map(s) did not copy to the phone."; return 1; fi
  ui_ok "Copied $ok background maps and overlays (ATAK-Maps by Joshua Fuller). They stream, so they need internet unless you save an area in ATAK first."
}

# _android_find_roundabouts <Downloads> <marker file> <state, or nothing for all>: print a
# finished Kittelson KML newer than the marker; rc 1 when there is none.
_android_find_roundabouts() {
  local f
  while IFS= read -r f; do
    grep -q 'roundabouts\.kittelson\.com' "$f" || continue
    grep -q '</kml>' "$f" || continue
    [ -z "$3" ] || grep -q ", $3 (United States)" "$f" || continue
    printf '%s\n' "$f"; return 0
  done < <(find "$1" -maxdepth 1 -type f -name '*.kml' -newer "$2" 2>/dev/null)
  return 1
}

# _android_roundabouts <folder on the phone>: roundabout layers from Kittelson's website. The
# files carry no license to share them and the site asks automated tools to keep out, so
# Ranger neither ships nor fetches them: it opens the download in the user's own browser and
# copies the file from Downloads. rc 1 when one did not copy.
_android_roundabouts() {
  local us=" AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY "
  local dl="" tmp st label url f left rc=0
  local -a states=()
  ui_note "Kittelson has maps of roundabouts. Your web browser downloads them from their website, then Ranger copies them to the phone."
  _android_ask_states "Which states' roundabouts do you want?" "$us"
  [ -n "$_AND_STATES" ] || return 0
  if [ "$_AND_STATES" = all ]; then states=(""); else read -ra states <<< "$_AND_STATES"; fi
  if command -v xdg-user-dir >/dev/null 2>&1; then dl="$(xdg-user-dir DOWNLOAD 2>/dev/null)" || dl=""; fi
  if [ -z "$dl" ] || [ "$dl" = "$HOME" ]; then dl="$HOME/Downloads"; fi
  tmp="$(mktemp -d "$XX_CACHE_DIR/roundabouts.XXXXXX")" || { log_error "Could not make a temporary folder. Free some disk space."; return 1; }
  for st in "${states[@]}"; do
    label="${st:-USA}"
    url="https://roundabouts.kittelson.com/Roundabouts/Search?SearchString=&Approaches=&Driveways=&YearCompleted=&State=$st&Country=United+States&ICDMin=&ICDMax=&format=kml"
    # A second early: file times are coarse, and a quick download could share the marker's.
    touch -d '1 second ago' "$tmp/mark"
    # In the background: xdg-open can stay until the browser is closed.
    if command -v xdg-open >/dev/null 2>&1; then ( xdg-open "$url" < /dev/null >/dev/null 2>&1 & ); fi
    ui_note "Downloading $label in your web browser. If it asks, save the file in $dl. If nothing opens, use this link: $url"
    f=""; left="${XX_ANDROID_KML_WAIT:-60}"
    while :; do
      f="$(_android_find_roundabouts "$dl" "$tmp/mark" "$st")" && break
      [ "$left" -gt 0 ] || break
      left=$((left - 1)); sleep 1
    done
    if [ -z "$f" ]; then
      _android_pause "The $label file is not in $dl yet. Press Enter once it is there, or to skip it."
      f="$(_android_find_roundabouts "$dl" "$tmp/mark" "$st")" || f=""
    fi
    if [ -z "$f" ]; then ui_note "No $label roundabouts file was found in $dl, so it was skipped."; continue; fi
    if cp -- "$f" "$tmp/Roundabouts ($label).kml"; then
      _android_push "$tmp/Roundabouts ($label).kml" "$1" || rc=1
    else
      ui_fail "Could not read $f."; rc=1
    fi
  done
  rm -rf "$tmp"
  return "$rc"
}

# _android_autoload_plugins: have ATAK load the pinned plugins on the phone at its next
# start, so nobody has to switch them on in its plugin menu. ATAK reads
# atak/config/prefs/defaults once when it starts, then deletes it: its own way to prepare
# many phones (PreferenceControl.ingestDefaults); "shouldLoad-<package>" is what its plugin
# menu sets (AtakPluginRegistry). com.atakmap.civ_preferences is the name ATAK maps to its
# own settings. Read in the public 5.5.1.8 source. Never fatal: the menu still works.
_android_autoload_plugins() {
  local dir=/sdcard/atak/config/prefs tmp p old pid
  [ "${#_AND_PLUGINS_ON[@]}" -gt 0 ] || return 0
  old="$(and_sh "cat $dir/defaults 2>/dev/null")" || old=""
  if [ -n "$old" ] && [[ "$old" != *"written by ${XX_NAME}"* ]]; then
    ui_note "The phone already has an ATAK setup file waiting ($dir/defaults), so it was left alone and the plugins were not switched on."
    return 0
  fi
  tmp="$(mktemp "$XX_CACHE_DIR/atak-defaults.XXXXXX")" || { log_error "Could not make a temporary file. Free some disk space."; return 0; }
  {
    printf "<?xml version='1.0' standalone='yes'?>\n<preferences>\n<!-- written by %s -->\n" "$XX_NAME"
    printf '<preference version="1" name="com.atakmap.civ_preferences">\n'
    for p in "${_AND_PLUGINS_ON[@]}"; do
      printf '<entry key="shouldLoad-%s" class="class java.lang.Boolean">true</entry>\n' "$p"
    done
    printf '</preference>\n</preferences>\n'
  } > "$tmp"
  # A running ATAK reads the file only at its next start.
  pid="$(and_sh "pidof $AND_ATAK_PKG")" || pid=""
  if [[ "$pid" =~ ^[0-9\ ]+$ ]]; then
    and_sh "am force-stop $AND_ATAK_PKG" >/dev/null || log_info "ATAK could not be closed; it reads the file at its next start."
    ui_note "ATAK was open and has been closed. If it asks 'Load Plugins?', tap 'Load Plugins'."
  fi
  if and_sh "mkdir -p $dir" >/dev/null \
    && adb -s "$AND_SERIAL" push "$tmp" "$dir/defaults" < /dev/null >> "$XX_LOG_FILE" 2>&1; then
    ui_ok "ATAK will load its ${#_AND_PLUGINS_ON[@]} plugin(s) by itself when it opens."
  else
    ui_note "The plugins could not be switched on from this computer; do it in ATAK (see below)."
  fi
  rm -f "$tmp"
}

# _android_find_kml: set _AND_KML_DIR to the folder with the user's map layers: KML in the
# files folder, else (after a yes) one named KML on a USB stick or in Downloads.
_android_find_kml() {
  local roots root d n u="${USER:-$(id -un)}"
  local -a roots_a=() dirs=()
  _AND_KML_DIR="$AND_FILES/KML"
  _android_kml_count "$_AND_KML_DIR" >/dev/null && return 0
  roots="${XX_ANDROID_KML_ROOTS:-/media/$u:/run/media/$u:$HOME/Downloads}"
  # The list is read first: a question inside the loop would read the list as its answer.
  mapfile -t roots_a < <(tr ':' '\n' <<< "$roots")
  for root in "${roots_a[@]}"; do
    [ -d "$root" ] || continue
    mapfile -t dirs < <(find "$root" -maxdepth 3 -type d -iname kml 2>/dev/null | sort)
    for d in "${dirs[@]}"; do
      n="$(_android_kml_count "$d")" || continue
      if ui_confirm "Use the $n map layer file(s) in $d?" --default-yes; then _AND_KML_DIR="$d"; return 0; fi
    done
  done
  ui_note "No KML files of your own were found. Ranger looks in $AND_FILES/KML, on USB sticks and in Downloads. To add some, put them in a folder named KML on a USB stick, plug it in, and run: ${XX_PREFIX} android --step atak"
}

# _android_kml_count <folder>: print how many files are in it; rc 1 when there are none.
_android_kml_count() {
  local f n=0
  for f in "$1"/*; do if [ -f "$f" ] && [ ! -L "$f" ]; then n=$((n + 1)); fi; done
  printf '%s\n' "$n"
  [ "$n" -gt 0 ]
}

# _android_open_atak: start ATAK on the phone and list the taps only a person can do.
_android_open_atak() {
  local out comp
  out="$(and_sh "cmd package resolve-activity --brief --user 0 -a android.intent.action.MAIN -c android.intent.category.LAUNCHER $AND_ATAK_PKG")" || out=""
  comp="$(printf '%s\n' "$out" | tail -n 1)"
  if [[ "$comp" =~ ^com\.atakmap\.app\.civ/[A-Za-z0-9_.]+$ ]] \
    && out="$(and_sh "am start -n $comp")" && [[ "$out" != *Error* ]]; then
    ui_ok "ATAK is opening on the phone."
  else
    ui_note "Open ATAK on the phone."
  fi
  printf '%s\n' "On the phone:" \
    "  1. Allow what ATAK asks for: location, files, notifications." \
    "  2. For a UV-PRO radio: Tools > UV-PRO, and pair it." \
    "If a plugin is missing: Settings > Tool Preferences > Plugins, and load it there." \
    "KML layers show under Overlay Manager; map sources under Maps."
  _android_pause "Press Enter when you are done in ATAK."
}

# KML, maps and forms are copied even when ATAK is not there yet, ready for later.
# rc 3: there is no ATAK APK (the guided run carries on; --step atak fails).
_step_atak() {
  ui_header "ATAK and maps" ""
  local f rc=0 dest n no_atak=0
  local overlays=/sdcard/atak/overlays maps=/sdcard/atak/imagery/mobile/mapsources other=/sdcard/Download/rngr-atak
  local forms=/sdcard/atak/tools/reports/templates grg=/sdcard/atak/grg
  local st=0
  and_has_pkg "$AND_ATAK_PKG" || st=$?
  if [ "$st" -eq 2 ]; then
    and_fail "Could not read the phone's app list." "Unlock the phone, keep it plugged in, then run: ${XX_PREFIX} android --step atak"
    return 1
  fi
  if [ "$st" -eq 0 ]; then
    ui_ok "ATAK-CIV is already on the phone."
  else
    _android_get_atak || no_atak=$?
  fi
  if [ "$no_atak" -eq 0 ]; then
    # ATAK keeps its files in /sdcard/atak and needs "All files access" on Android 11 and newer.
    and_sh "appops set --uid $AND_ATAK_PKG MANAGE_EXTERNAL_STORAGE allow" >/dev/null \
      || ui_note "Open ATAK once and allow 'All files access' when it asks; it needs it to read its maps and layers."
    _android_plugins || rc=1
  else
    ui_note "ATAK is not on the phone yet, so its plugins wait too. Any KML layers, maps and forms you have are copied now, ready for it."
  fi
  and_sh "mkdir -p $overlays $maps $other $forms $grg" >/dev/null || {
    and_fail "Could not create ATAK's folders on the phone." "Unlock the phone and run: ${XX_PREFIX} android --step atak"
    return 1
  }
  n=0
  _android_camera_layers "$overlays" || rc=1
  _android_find_kml
  for f in "$_AND_KML_DIR"/*; do
    [ -f "$f" ] || continue
    # The folder can come from anyone's USB stick: a link in it could point at a private file.
    if [ -L "$f" ]; then ui_note "Skipped ${f##*/}: it is a link to another file, not a map layer."; continue; fi
    case "$(printf '%s' "${f##*/}" | tr '[:upper:]' '[:lower:]')" in
      *.kml|*.kmz) dest="$overlays" ;;
      *.zip)
        st=0; _android_kml_zip "$f" "$overlays" || st=$?
        case "$st" in 0) continue ;; 1) rc=1; continue ;; esac
        dest="$other" ;;
      *) dest="$other" ;;
    esac
    _android_push "$f" "$dest" || rc=1
    [ "$dest" != "$other" ] || n=$((n + 1))
  done
  _android_roundabouts "$overlays" || rc=1
  _android_base_maps "$maps" "$grg" || rc=1
  for f in "$AND_FILES/Map Sources"/*.xml; do
    [ -f "$f" ] || continue
    _android_push "$f" "$maps" || rc=1
  done
  # Report forms (AmRRON's ATAK forms live here too).
  for f in "$AND_FILES/ATAK Forms"/*; do
    [ -f "$f" ] || continue
    _android_push "$f" "$forms" || rc=1
  done
  [ "$n" -eq 0 ] || ui_note "Files ATAK does not load by itself (like .zip shapefiles) are in Download/rngr-atak: in ATAK, Import > Local SD, then pick them."
  [ "$no_atak" -eq 0 ] || return "$no_atak"
  if [ "$rc" -ne 0 ]; then
    and_fail "Some ATAK files did not install or copy (see above)." "Unlock the phone and run: ${XX_PREFIX} android --step atak"
    return 1
  fi
  _android_autoload_plugins
  _android_open_atak
  and_mark_done atak
}

# _android_public_keys: armored PUBLIC key files in the keys folder (never private ones).
_android_public_keys() {
  local d="${XX_ANDROID_KEYS_DIR:-$XX_REPO_DIR/config/pgp-keys}" f
  [ -d "$d" ] || return 0
  for f in "$d"/*.asc; do
    [ -f "$f" ] || continue
    grep -q 'PRIVATE KEY BLOCK' "$f" && continue
    grep -q 'BEGIN PGP PUBLIC KEY BLOCK' "$f" || continue
    printf '%s\n' "$f"
  done
}

# _android_import_keys <key file>...: when OpenKeychain is installed, open its import screen
# for each key already copied to Download/rngr/pgp-keys. OpenKeychain's manifest
# (ImportKeysActivity) accepts ACTION_VIEW on file: and content: URIs ending in .asc.
# rc 0 when every key was opened for import; rc 1 when OpenKeychain is missing or one
# could not be opened (the caller then shows the manual steps).
_android_import_keys() {
  local okc=org.sufficientlysecure.keychain f n out pick rc=0
  and_has_pkg "$okc" || return 1
  ui_note "Opening OpenKeychain for each key. Tap Import, then come back here."
  for f in "$@"; do
    n="${f##*/}"
    if [[ ! "$n" =~ ^[A-Za-z0-9._-]+\.asc$ ]]; then rc=1; continue; fi
    out="$(and_sh "am start -a android.intent.action.VIEW -d file:///sdcard/Download/rngr/pgp-keys/$n -p $okc")" || out="Error"
    if [[ "$out" == *Error* ]]; then rc=1; continue; fi
    # am start succeeds even when OpenKeychain then cannot read the file (newer Android
    # limits file access), so the user says how it went; anything but Done shows the manual steps.
    pick="$(ui_choose "Did OpenKeychain import $n?" "Done" "It showed an error" "Skip the rest")" || pick=""
    case "$pick" in Done) ;; *) rc=1; break ;; esac
  done
  return "$rc"
}

_step_copy() {
  ui_header "Copy your station info" ""
  local -a opts=() keys=()
  local picks card pw="" rc=0 k cancelled=0
  local o_card="Station card (callsign / grid / Winlink address)" o_bm="Bookmarks"
  mapfile -t keys < <(_android_public_keys)
  opts+=("$o_card")
  [ ! -f "$XX_CONFIG_DIR/bookmarks.html" ] || opts+=("$o_bm")
  [ "${#keys[@]}" -gt 0 ] || ui_skip "No AmRRON public PGP keys in this installer yet (config/pgp-keys), so none are copied."
  ui_note "Copies go to the phone's Download/rngr folder, as a spare in case this computer is lost. Passwords and private keys are never copied unless you ask with --include-secrets."
  [ "${#keys[@]}" -eq 0 ] || ui_note "The AmRRON public PGP keys are always copied."
  picks="$(ui_multi "What should be copied?" "$(IFS=,; printf '%s' "${opts[*]}")" "${opts[@]}")" || { picks=""; cancelled=1; }
  if [ -z "$picks" ] && [ "${#keys[@]}" -eq 0 ]; then
    ui_skip "Nothing was copied."
    [ "$cancelled" = 1 ] || and_mark_done copy
    return 0
  fi
  and_sh "mkdir -p /sdcard/Download/rngr/pgp-keys" >/dev/null || {
    and_fail "Could not create Download/rngr on the phone." "Unlock the phone and run: ${XX_PREFIX} android --step copy"
    return 1
  }
  if grep -qxF -- "$o_card" <<< "$picks"; then
    id_load
    if [ "${AND_SECRETS:-0}" = 1 ]; then pw="$(secret_get winlink 2>/dev/null)" || pw=""; fi
    # mktemp -d makes the folder mode 700, so the card (which may hold the password) stays private.
    card="$(mktemp -d "$XX_CACHE_DIR/android-card.XXXXXX")/station-card.txt" || { log_error "Could not make a temporary folder. Free some disk space."; return 1; }
    {
      printf 'Ranger station card (copied from this station on %s)\n\n' "$(date '+%Y-%m-%d')"
      if id_is_nocall "${XX_CALL:-}"; then
        printf 'Callsign:        none yet (listen only; add it with: %s user --edit)\n' "$XX_PREFIX"
      else
        printf 'Callsign:        %s\n' "$XX_CALL"
      fi
      printf 'Grid square:     %s\n' "${XX_GRID:-not set}"
      printf 'Name:            %s\n' "${XX_NAME_OP:-not set}"
      id_is_nocall "${XX_CALL:-}" || printf 'Winlink address: %s@winlink.org\n' "$XX_CALL"
      [ -z "$pw" ] || printf 'Winlink password: %s\n' "$pw"
    } > "$card" || { rm -rf "${card%/*}"; log_error "Could not write the station card. Check free disk space."; return 1; }
    _android_push "$card" /sdcard/Download/rngr || rc=1
    rm -rf "${card%/*}"
    if [ -n "$pw" ]; then
      ui_note "Your Winlink password is on the card in plain text (you asked for --include-secrets). Anyone holding the unlocked phone can read it."
    elif [ "${AND_SECRETS:-0}" = 1 ]; then
      ui_note "No Winlink password is saved on this computer, so none was added (set one with: ${XX_PREFIX} user)."
    fi
  fi
  if grep -qxF -- "$o_bm" <<< "$picks"; then
    _android_push "$XX_CONFIG_DIR/bookmarks.html" /sdcard/Download/rngr || rc=1
    ui_note "Open Download/rngr/bookmarks.html in Fennec to use the bookmarks."
  fi
  if [ "${#keys[@]}" -gt 0 ]; then
    for k in "${keys[@]}"; do _android_push "$k" /sdcard/Download/rngr/pgp-keys || rc=1; done
    _android_import_keys "${keys[@]}" || ui_note "In OpenKeychain: the + button > Import from file > Download/rngr/pgp-keys, one key at a time."
    ui_note "In PGPony: Keys > Import > Download/rngr/pgp-keys, one key at a time."
  fi
  if [ "$rc" -ne 0 ]; then
    and_fail "Some files did not copy (see above)." "Unlock the phone and run: ${XX_PREFIX} android --step copy"
    return 1
  fi
  and_mark_done copy
}

_step_finish() {
  ui_header "Finish" ""
  printf '%s\n' \
    "  [ ] Set a screen-lock PIN (Settings > Security). Write recovery details down somewhere safe." \
    "  [ ] Download offline maps in CoMaps while you still have internet." \
    "  [ ] Pair the radio over Bluetooth and test your radio apps with Wi-Fi OFF." \
    "      Only one app can use the radio's Bluetooth TNC at a time: disconnect one before using another." \
    "  [ ] Keep apps updated through Obtainium. ATAK-CIV updates through Aurora Store (same signing key as Google Play)." \
    "      The ATAK plugins are built for ATAK 5.6.0: an update to 5.7 breaks them until new plugin builds exist." \
    "      Consider turning off auto-update for ATAK in Aurora Store (open ATAK there > menu > exclude from updates)." \
    "  [ ] The record of switched-off apps is $AND_DIR/removed.tsv" \
    "      (undo: ${XX_PREFIX} android --restore --all)." \
    "  [ ] Turn USB debugging off when you no longer need this computer to manage the phone."
  and_mark_done finish
  if ui_confirm "Turn off USB debugging on the phone now? (Turn it back on in Developer options when you need this again.)"; then
    if and_sh "settings put global adb_enabled 0" >/dev/null; then
      ui_ok "USB debugging is off. You can unplug the phone."
    else
      ui_note "USB debugging could not be turned off from here. On the phone: Settings > System > Developer options > USB debugging: off."
    fi
  fi
  ui_ok "Phone setup is complete."
}

# --- Running steps ----------------------------------------------------------------------

_android_is_phone_step() { [[ " $AND_PHONE_STEPS " == *" $1 "* ]]; }

# _android_run_step <name>: connect first when the step needs the phone.
_android_run_step() {
  if _android_is_phone_step "$1" && [ -z "$AND_SERIAL" ]; then
    and_connect "${AND_WANT_SERIAL:-}" || return 1
  fi
  "_step_$1"
}

# _android_status: steps done, for every phone with saved progress.
_android_status() {
  local d s any=0
  for d in "$XX_STATE_DIR"/android/*/; do
    [ -d "$d" ] || continue
    any=1
    printf 'Phone %s:\n' "$(head -n 1 "$d/serial" 2>/dev/null || basename "$d")"
    for s in $AND_PHONE_STEPS; do
      if [ -f "$d/steps" ] && grep -qxF -- "$s" "$d/steps"; then printf '  ✓ %s\n' "$s"; else printf '  · %s\n' "$s"; fi
    done
  done
  [ "$any" = 1 ] || printf 'No phone has been set up yet. Steps: %s\n' "$AND_STEPS"
}

# _android_guided: the whole walkthrough; continues where a connected phone left off.
_android_guided() {
  local list start="" s pick rc running=0
  ui_header "Android phone setup"
  # A phone with saved progress already connected: carry on from its first open step.
  list="$(and_devices 2>/dev/null)" || list=""
  if [ "$(printf '%s\n' "$list" | grep -c "$(printf '\t')device$" || [ $? -eq 1 ])" -eq 1 ] && [ -z "${AND_WANT_SERIAL:-}" ]; then
    s="$(printf '%s\n' "$list" | awk -F'\t' '$2 == "device" { print $1 }')"
    if and_valid_serial "$s" && [ -s "$(and_serial_dir "$s")/steps" ]; then
      and_use_serial "$s" || return 1
      for s in $AND_PHONE_STEPS; do
        and_step_done "$s" || { start="$s"; break; }
      done
      [ -n "$start" ] || start=finish
      ui_note "Phone $AND_SERIAL was set up part way before; carrying on at: $start"
    fi
  fi
  if [ -z "$start" ]; then
    pick="$(ui_choose "Where are you starting?" \
      "A new phone, or one I will factory reset (start at the beginning)" \
      "The phone is set up and USB debugging is on (connect now)")" || {
      ui_skip "Nothing was done. Run '${XX_PREFIX} android' when you are ready."
      return 0
    }
    case "$pick" in A\ new*) start=prep ;; *) start=usb ;; esac
  fi
  # Starting at "usb" the phone may have ATAK already: look once it is connected.
  case "$start" in usb|copy|finish) ;; *) _android_prefetch_atak ;; esac
  for s in $AND_STEPS; do
    [ "$s" = "$start" ] && running=1
    [ "$running" = 1 ] || continue
    rc=0
    _android_run_step "$s" || rc=$?
    case "$rc" in
      0) ;;
      3) ui_skip "Skipped $s for now; run '${XX_PREFIX} android --step $s' to finish it." ;;
      *) printf 'Stopped at step "%s". Fix the problem above, then run "%s android" again to carry on.\n' "$s" "$XX_PREFIX" >&2
         return 1 ;;
    esac
    if [ "$s" = usb ] && [ "$start" = usb ]; then _android_prefetch_atak; fi
    case "$s" in prep|reset) _android_pause "Press Enter to continue." ;; esac
  done
}

cmd_main() {
  local step="" restore=0 status=0 rc=0
  local -a restore_pkgs=()
  AND_WANT_SERIAL=""; AND_MODEL=""; AND_BRAND=""; AND_DRY_RUN=0; AND_SECRETS=0
  AND_PRESETS=""; AND_FILES="$(_android_default_files)"
  while [ $# -gt 0 ]; do
    case "$1" in
      -h|--help) _android_usage; return 0 ;;
      --step|--serial|--model|--files|--presets)
        if [ $# -lt 2 ] || [ -z "$2" ]; then
          printf '%s needs a value. See: %s android --help\n' "$1" "$XX_PREFIX" >&2
          return 2
        fi
        case "$1" in
          --step) step="$2" ;;
          --serial) AND_WANT_SERIAL="$2" ;;
          --model) AND_MODEL="$2" ;;
          --files) AND_FILES="$2" ;;
          --presets) AND_PRESETS="$2" ;;
        esac
        shift ;;
      --dry-run) AND_DRY_RUN=1 ;;
      --include-secrets) AND_SECRETS=1 ;;
      --status) status=1 ;;
      --restore) restore=1 ;;
      --all) [ "$restore" = 1 ] || { printf '%s\n' "--all only goes with --restore." >&2; return 2; }; restore_pkgs=(--all) ;;
      -*)
        printf 'Unknown option: %s\n' "$1" >&2
        _android_usage >&2
        return 2 ;;
      *)
        if [ "$restore" = 1 ] && and_valid_pkg "$1"; then
          restore_pkgs+=("$1")
        elif [ "$restore" = 1 ]; then
          printf '%s is not an Android package name (it looks like com.example.app). See: %s android --status\n' "$1" "$XX_PREFIX" >&2
          return 2
        else
          printf 'Unknown option: %s\n' "$1" >&2
          _android_usage >&2
          return 2
        fi ;;
    esac
    shift
  done
  if [ -n "$step" ] && [[ " $AND_STEPS " != *" $step "* ]]; then
    printf 'Unknown step: %s. Steps: %s\n' "$step" "$AND_STEPS" >&2
    return 2
  fi
  if [ -n "$AND_WANT_SERIAL" ] && ! and_valid_serial "$AND_WANT_SERIAL"; then
    printf 'That --serial does not look like a phone serial: %s (see: adb devices)\n' "$AND_WANT_SERIAL" >&2
    return 2
  fi
  if [ -n "$AND_MODEL" ] && ! and_model_field "$AND_MODEL" name >/dev/null; then
    printf 'Unknown --model %s. Choose one of: %s\n' "$AND_MODEL" "$(and_model_rows | cut -f1 | tr '\n' ' ')" >&2
    return 2
  fi
  case "$AND_FILES" in /*) ;; *) AND_FILES="$PWD/$AND_FILES" ;; esac
  if [ "$restore" = 1 ] && [ "${#restore_pkgs[@]}" -eq 0 ]; then
    printf 'Say what to restore: %s android --restore --all   or   --restore <package>\n' "$XX_PREFIX" >&2
    return 2
  fi
  if [ "$(id -u)" = 0 ]; then
    log_error "Run this as your normal user, not root or with sudo: the phone trusts your user's ADB key."
    return 1
  fi
  if [ "$status" = 1 ]; then _android_status; return 0; fi
  log_mark_latest
  if [ "$restore" = 1 ]; then
    and_connect "$AND_WANT_SERIAL" || return 1
    and_restore "${restore_pkgs[@]}"
    return
  fi
  if [ -n "$step" ]; then
    _android_run_step "$step" || rc=$?
    [ "$rc" -ne 3 ] || rc=1
    return "$rc"
  fi
  _android_guided
}
