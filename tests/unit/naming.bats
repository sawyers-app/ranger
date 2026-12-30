#!/usr/bin/env bats
# Naming guard. The project is called Ranger; the command people type is
# `ranger`. Folders, services and files on the computer are `rngr` (never `ranger`: the
# ranger file manager owns ~/.config/ranger and friends).
# The AmRRON name stays only where it names AmRRON's own things.
load '../helpers'

# Files this guard reads: tracked text files, minus planning history and test libraries.
_naming_files() {
  local f
  {
    if git -C "$REPO_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
      git -C "$REPO_ROOT" ls-files
    else
      (cd "$REPO_ROOT" && find . -type f -not -path './.git/*' -not -path './tests/lib/*' | sed 's#^\./##')
    fi
  } | while IFS= read -r f; do
    case "$f" in
      tests/lib/*|.superpowers/*|tests/unit/naming.bats) continue ;;
    esac
    [ -f "$REPO_ROOT/$f" ] || continue
    grep -Iq . "$REPO_ROOT/$f" 2>/dev/null || continue   # skip binary and empty files
    printf '%s\n' "$f"
  done
}

# What may keep the name (matched case-insensitively, then removed from the line):
# AmRRON's web addresses and upstream file names, the app ids and AmRRONNet, AmRRON's data files.
_NAMING_ALLOW='https?://[^[:space:]"'"'"'<>)]*'
_NAMING_ALLOW="$_NAMING_ALLOW"'|gitlab\.com/amrron|amrron\.com|com\.amrron\.listed'
_NAMING_ALLOW="$_NAMING_ALLOW"'|amrronnet'
_NAMING_ALLOW="$_NAMING_ALLOW"'|amrron-(keys|forms|library)|_amrron_(key|pgpony|forms|library)'
_NAMING_ALLOW="$_NAMING_ALLOW"'|amrron_(statrep|spotrep|sitrep|blank_Form)_V5[.0-9]*\.html|amrron-sitrep\.xml'
_NAMING_ALLOW="$_NAMING_ALLOW"'|amrron-actual(-ecc)?\.asc|bookmarks-amrron\.txt|amrron-removals(\.list)?'
_NAMING_ALLOW="$_NAMING_ALLOW"'|amrron-nextnet|AmRRON-(Setup-Script|Vara-setup|TriMode-Setup|PAT-GUI)\.sh|AmRRON_FLMSG'
_NAMING_ALLOW="$_NAMING_ALLOW"'|\.nbems/CUSTOM/AmRRON|ETC/AmRRON'

@test "naming: every AmRRON/amrron left is AmRRON's own (allowlist), never our tool's name" {
  local f n line rest bad=""
  while IFS= read -r f; do
    while IFS=: read -r n line; do
      # Machine names are lower or upper case: only the allowlist may keep them.
      rest="$(printf '%s\n' "$line" | sed -E "s#($_NAMING_ALLOW)##Ig")"
      if printf '%s\n' "$rest" | grep -Eq 'amrron|AMRRON'; then bad="$bad$f:$n:$line"$'\n'; continue; fi
      # Labels people see for OUR things say Ranger: the menu, the bookmarks folder, the station.
      if printf '%s\n' "$rest" | grep -Eq 'AmRRON ·|AmRRON (menu|folder|toolbar folder|Station|station (status|card|installer))|Folder(: | == )\\?"AmRRON'; then
        bad="$bad$f:$n:$line"$'\n'
      fi
    done < <(grep -inE 'amrron' "$REPO_ROOT/$f" 2>/dev/null || true) # allow-fail: no hit in this file is the normal case
  done < <(_naming_files)
  if [ -n "$bad" ]; then
    printf 'These lines use the old project name:\n%s' "$bad" >&2
    return 1
  fi
}

@test "naming: no tracked file has amrron in its name except AmRRON's own data files" {
  local f bad=""
  while IFS= read -r f; do
    case "$f" in
      config/pgp-keys/amrron-actual-ecc.asc|config/bookmarks-amrron.txt|config/android/amrron-removals.list) ;;
      tests/lib/*|.superpowers/*) ;;
      *) case "$f" in *[Aa][Mm][Rr][Rr][Oo][Nn]*) bad="$bad$f"$'\n' ;; esac ;;
    esac
  done < <(_naming_files)
  [ -z "$bad" ] || { printf 'Rename these files:\n%s' "$bad" >&2; return 1; }
}

@test "naming: nothing uses ranger as a folder name (the ranger file manager owns those)" {
  local f n line bad=""
  while IFS= read -r f; do
    while IFS=: read -r n line; do
      bad="$bad$f:$n:$line"$'\n'
    done < <(sed 's#sawyers-app/ranger#REPO#g; s#owns ~/\.config/ranger##' "$REPO_ROOT/$f" | grep -nE '/ranger/|(\.config|\.cache|share|state|Download)/ranger' || true) # allow-fail: no hit is the normal case
  done < <(_naming_files)
  if [ -n "$bad" ]; then
    printf 'These lines use ranger as a folder:\n%s' "$bad" >&2
    return 1
  fi
}

@test "naming: the command is written ranger, never rngr" {
  local f n line bad="" words
  words="$(cd "$REPO_ROOT" && for f in cmd/*.sh addons/*/cmd/*.sh; do f="${f##*/}"; printf '%s|' "${f%.sh}"; done)"
  while IFS= read -r f; do
    while IFS=: read -r n line; do
      bad="$bad$f:$n:$line"$'\n'
    done < <(grep -nE "(^|[^./_[:alnum:]-])rngr (${words}help|--)|[.]local/bin/rngr([^-[:alnum:]]|\$)" "$REPO_ROOT/$f" || true) # allow-fail: no hit is the normal case
  done < <(_naming_files)
  # The switch from the old name (lib/core.sh) and its tests may say it.
  bad="$(printf '%s' "$bad" | grep -vE '^(lib/core\.sh|tests/unit/setup\.bats):' || true)" # allow-fail: nothing left is the good case
  if [ -n "$bad" ]; then
    printf 'These lines use the old command name:\n%s\n' "$bad" >&2
    return 1
  fi
}

@test "naming: brand.sh holds exactly the decided values" {
  run bash -c ". '$REPO_ROOT/lib/brand.sh'; printf '%s|%s|%s|%s\n' \"\$XX_CMD\" \"\$XX_NAME\" \"\$XX_PREFIX\" \"\$XX_DISPLAY_NAME\""
  [ "$status" -eq 0 ]
  [ "$output" = "ranger|rngr|rngr|Ranger" ]
}
