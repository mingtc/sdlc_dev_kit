#!/usr/bin/env bash
# KIT-CLASS: KIT — the ONE place that says which system the kit does not run on, asked by the scripts a person runs first.
#
# kit_platform_check
#   Returns 0 on every system but a Windows shell. In Git Bash, MSYS2 or Cygwin it refuses, exit 1, `platform-windows-shell`,
#   through the caller's kit_refuse, before the caller has changed anything. There git writes a folder as C:/x where bash calls
#   it /c/x, so the board worktree reads as a stranger and day one stops half way with commits made.
#   WSL is Linux here (`uname -s` says so) and passes. bash's OSTYPE is read first: a Git Bash whose PATH is broken has no `uname`.
# Callers: install-kit.sh, setup.sh, scripts/kit-init.sh, scripts/kit-upgrade.sh, each after it has answered --help.
kit_platform_check() {
  case "${OSTYPE:-}" in
    msys*|cygwin*) ;;
    *) case "$(uname -s 2>/dev/null || true)" in MINGW*|MSYS*|CYGWIN*) ;; *) return 0 ;; esac ;;
  esac
  kit_refuse 1 platform-windows-shell \
    "Error: this is Git Bash on Windows (or MSYS2 or Cygwin), which the kit does not support. Nothing was changed." \
    "Next: use WSL 2. If this PC has none, installing it is the operator's act: in PowerShell as administrator, run  wsl --install  and restart Windows. Then open Ubuntu, clone the project (or unzip the kit) under your home folder there, ~/ and not /mnt/c, and run this command again in that window."
}
