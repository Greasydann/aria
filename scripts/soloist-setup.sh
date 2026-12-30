#!/usr/bin/env bash
# Prepares Spotify's official Soloist receiver so Aria's standard installation
# plays on this computer without a terminal:
#
#   status       Print a machine-readable state (the default action).
#   install      Download the official build when missing or expired, write the
#                launcher and systemd unit when they do not exist, and enable
#                the unit. Never overwrites an existing setup (adopt, never
#                clobber).
#   save-key     Read an API key from stdin (never argv) and hand it to Soloist's
#                own `setup-api-key`, which stores it in its data directory.
#   start        Start the receiver through systemd, falling back to the
#                launcher when no unit is available.
#   pair         Stop the receiver, run the official `--pair` authentication
#                (the user picks Aria in a Spotify app device list), then
#                start the receiver again.
#
# The state is one KEY=VALUE per line:
#   bin=ok|missing|expired
#   key=saved|missing
#   unit=enabled|missing
#   daemon=running|stopped
#   login=yes|no|unknown
#
# Builds are fetched from Spotify's own CDN at setup time and are never
# redistributed with the plugin; Soloist builds expire after 90 days, which the
# `install` action also fixes. An existing Soloist installation is detected and
# adopted: nothing this script did not create is ever overwritten.
set -euo pipefail

umask 077

script_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

bin_override=""
action="status"

usage() {
  sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case $1 in
    --bin)
      [[ $# -ge 2 ]] || { echo "soloist-setup.sh: --bin requires a path" >&2; exit 2; }
      bin_override=$2
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    status|install|save-key|start|pair)
      action=$1
      shift
      ;;
    *)
      echo "soloist-setup.sh: unknown action: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

config_root=${XDG_CONFIG_HOME:-"$HOME/.config"}
data_root=${XDG_DATA_HOME:-"$HOME/.local/share"}
bin_dir=${ARIA_RUNTIME_DIR:-"$HOME/.local/bin"}
bin_path=$bin_dir/soloist
if [[ -n $bin_override ]]; then
  bin_path=$bin_override
fi
bin_dir=$(dirname -- "$bin_path")

soloist_dir=$config_root/soloist
launch_sh=$soloist_dir/launch.sh
unit_dir=$config_root/systemd/user
unit_file=$unit_dir/soloist.service
wants_dir=$unit_dir/default.target.wants

cdn_base=https://soloist-builds.spotifycdn.com
case $(uname -m) in
  x86_64) cdn_path=soloist_release_x86_64.tar.gz ;;
  aarch64) cdn_path=soloist_release_arm64.tar.gz ;;
  armv7l) cdn_path=soloist_release_arm32.tar.gz ;;
  *)
    echo "soloist-setup.sh: unsupported architecture: $(uname -m)" >&2
    exit 11
    ;;
esac

bin_state=missing
if [[ -x $bin_path ]]; then
  if "$bin_path" --version >/dev/null 2>&1; then
    bin_state=ok
  else
    version_code=$("$bin_path" --version >/dev/null 2>&1; echo $?)
    if [[ $version_code == 10 ]]; then
      bin_state=expired
    else
      bin_state=missing
    fi
  fi
fi

daemon_running=0
if systemctl --user is-active --quiet soloist.service 2>/dev/null; then
  daemon_running=1
elif pgrep -x soloist >/dev/null 2>&1; then
  daemon_running=1
fi

login_state=unknown
daemon_status=""
if (( daemon_running )) && [[ -x $bin_path ]]; then
  daemon_status=$(timeout 5 "$bin_path" ctl status 2>/dev/null || true)
  case $daemon_status in
    *"logged in: yes"*) login_state=yes ;;
    *"logged in: no"*) login_state=no ;;
  esac
fi

# A working key is proven by any of: Soloist's own stored credential (the
# official `setup-api-key` flow keeps an encrypted blob at
# `<data dir>/credentials/api_key`; the blob cannot be read back, so only its
# existence is checked), the documented env file of an adopted installation,
# or a daemon that is logged in.
key_state=missing
if (( daemon_running )) && [[ $login_state == yes ]]; then
  key_state=saved
elif [[ -f $soloist_dir/env ]] && grep -q '^SOLOIST_API_KEY=.\+' "$soloist_dir/env" 2>/dev/null; then
  key_state=saved
else
  for soloist_data in "$data_root/soloist" "${XDG_STATE_HOME:-"$HOME/.local/state"}/soloist"; do
    if [[ -f $soloist_data/credentials/api_key ]]; then
      key_state=saved
      break
    fi
  done
fi

digest_state() {
  # none = nothing accepted yet; recorded = the current build matches the
  # accepted digest; changed = the current build differs from it.
  if [[ ! -x $bin_path || ! -f ${XDG_STATE_HOME:-"$HOME/.local/state"}/aria/soloist-digest ]]; then
    echo none
    return
  fi
  if sha256sum "$bin_path" | awk '{print $1}' \
      | grep -q "^$(cat "${XDG_STATE_HOME:-"$HOME/.local/state"}/aria/soloist-digest")\$"; then
    echo recorded
  else
    echo changed
  fi
}

print_status() {
  printf 'bin=%s\n' "$bin_state"
  printf 'key=%s\n' "$key_state"
  printf 'digest=%s\n' "$(digest_state)"
  if [[ -f $unit_file ]] && systemctl --user is-enabled --quiet soloist.service 2>/dev/null; then
    echo "unit=enabled"
  else
    echo "unit=missing"
  fi
  if (( daemon_running )); then
    echo "daemon=running"
  else
    echo "daemon=stopped"
  fi
  printf 'login=%s\n' "$login_state"
}

write_launcher() {
  # A fresh install uses Soloist's stored key (saved through setup-api-key), so
  # the launcher never needs the key on a command line. Existing launchers,
  # including the env-file variant, are adopted untouched.
  cat > "$launch_sh" <<'EOF'
#!/bin/sh
set -eu
SOLOIST_DIR=${SOLOIST_DIR:-"$HOME/.config/soloist"}
soloist=${SOLOIST_BIN:-"$HOME/.local/bin/soloist"}
# Wait for the network so the first Connect advertisement succeeds.
for _ in $(seq 1 60); do
  if getent hosts spotify.com >/dev/null 2>&1; then
    break
  fi
  sleep 1
done
exec "$soloist" --device-name Aria --integrator-name aria --ws 127.0.0.1:0 "$@"
EOF
  chmod 755 "$launch_sh"
}

write_unit() {
  mkdir -p "$unit_dir" "$wants_dir"
  cat > "$unit_file" <<'EOF'
[Unit]
Description=Aria Spotify playback receiver

[Service]
ExecStart=%h/.config/soloist/launch.sh

[Install]
WantedBy=default.target
EOF
  if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable soloist.service 2>/dev/null || true
  fi
  ln -sfn "$unit_file" "$wants_dir/soloist.service"
}

do_install() {
  mkdir -p "$bin_dir" "$soloist_dir"
  if [[ $bin_state == ok ]]; then
    echo "soloist-setup.sh: keeping the existing Soloist build" >&2
  else
    tmpdir=$(mktemp -d)
    trap 'rm -rf "$tmpdir"' EXIT
    echo "soloist-setup.sh: downloading Soloist from Spotify's CDN ($cdn_path)" >&2
    curl -fsSL --retry 2 --output "$tmpdir/soloist.tar.gz" "$cdn_base/$cdn_path"
    tar -xzf "$tmpdir/soloist.tar.gz" -C "$tmpdir"
    downloaded=$(find "$tmpdir" -type f -name soloist -perm -u+x | head -n 1)
    if [[ -z $downloaded ]]; then
      echo "soloist-setup.sh: the downloaded archive has no soloist executable" >&2
      exit 12
    fi
    # Spotify publishes no checksums for official Soloist builds, so the
    # first accepted download cannot be pinned. Every later download must
    # match the previously accepted build's digest BEFORE it is installed or
    # executed; a mismatch stops the install.
    downloaded_digest=$(sha256sum "$downloaded" | awk '{print $1}')
    state_dir=${XDG_STATE_HOME:-"$HOME/.local/state"}/aria
    digest_file=$state_dir/soloist-digest
    if [[ -f $digest_file ]] && ! grep -q "^$downloaded_digest\$" "$digest_file"; then
      echo "soloist-setup.sh: the downloaded Soloist build does not match the previously accepted build; refusing to install it" >&2
      exit 14
    fi
    # Atomic replace in the target directory so a partially written binary is
    # never started.
    install -m 755 "$downloaded" "$bin_dir/.soloist.new"
    mv -f "$bin_dir/.soloist.new" "$bin_path"
    mkdir -p "$state_dir"
    printf '%s\n' "$downloaded_digest" > "$digest_file"
    chmod 600 "$digest_file"
    if ! "$bin_path" --version >/dev/null 2>&1; then
      echo "soloist-setup.sh: the installed Soloist build does not run" >&2
      exit 13
    fi
    echo "soloist-setup.sh: installed $("$bin_path" --version 2>/dev/null | head -n 1)" >&2
  fi
  if [[ ! -e $launch_sh ]]; then
    write_launcher
    echo "soloist-setup.sh: wrote $launch_sh" >&2
  fi
  if [[ ! -f $unit_file ]]; then
    write_unit
    echo "soloist-setup.sh: wrote $unit_file" >&2
  fi
}

do_save_key() {
  key=
  IFS= read -r key || true
  key=${key%$'\r'}
  # Browser pastes often carry stray leading/trailing spaces; strip those but
  # reject any whitespace inside the key itself.
  key=$(printf '%s' "$key" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
  if [[ -z $key || ${#key} -gt 256 || $key =~ [[:space:]] ]]; then
    echo "soloist-setup.sh: the pasted API key looks invalid" >&2
    exit 14
  fi
  if [[ ! -x $bin_path ]]; then
    echo "soloist-setup.sh: Soloist is not installed yet" >&2
    exit 15
  fi
  # The key travels through stdin only: it never appears in a command line or
  # a process listing. Soloist stores it in its own data directory.
  printf '%s\n' "$key" | "$bin_path" setup-api-key >/dev/null
}

do_start() {
  if [[ -f $unit_file ]] && command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user start soloist.service
    return
  fi
  if [[ -x $launch_sh ]]; then
    setsid "$launch_sh" >/dev/null 2>&1 &
    return
  fi
  echo "soloist-setup.sh: nothing to start; run the install action first" >&2
  exit 16
}

do_pair() {
  if [[ ! -x $launch_sh ]]; then
    echo "soloist-setup.sh: no launcher to pair with; run the install action first" >&2
    exit 16
  fi
  if systemctl --user is-active --quiet soloist.service 2>/dev/null; then
    systemctl --user stop soloist.service || true
  fi
  # Foreground by design: the player runs this as an asynchronous process and
  # the user needs time to open a Spotify app and pick Aria.
  pair_code=0
  "$launch_sh" --pair || pair_code=$?
  do_start || true
  return $pair_code
}

case $action in
  status)
    print_status
    ;;
  install)
    do_install
    print_status
    ;;
  save-key)
    do_save_key
    print_status
    ;;
  start)
    do_start
    ;;
  pair)
    do_pair
    ;;
esac
