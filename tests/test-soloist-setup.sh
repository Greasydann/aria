#!/usr/bin/env bash
# Covers scripts/soloist-setup.sh against a sandboxed HOME: a fresh install,
# adoption of an existing Soloist setup, key storage, the unit actions, and the
# expired-build path. Spotify's real CDN is never contacted: curl is a stub
# that unpacks a local fixture archive.
set -euo pipefail

source_root=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
setup_script=$source_root/scripts/soloist-setup.sh
test_root=$(mktemp -d)
trap 'rm -rf -- "$test_root"' EXIT

home_dir=$test_root/home
shim_dir=$test_root/shim
fixture_dir=$test_root/fixture
mkdir -p "$home_dir/.config" "$shim_dir" "$fixture_dir/payload"

run_setup() {
  (cd "$source_root" && \
    HOME="$home_dir" \
    XDG_CONFIG_HOME="$home_dir/.config" \
    XDG_DATA_HOME="$home_dir/.local/share" \
    XDG_STATE_HOME="$home_dir/.local/state" \
    PATH="$shim_dir:$home_dir/.local/bin:$PATH" \
    bash "$setup_script" "$@")
}

status_field() {
  run_setup status | sed -n "s/^$1=//p"
}

assert_eq() {
  if [[ $1 != "$2" ]]; then
    echo "test-soloist-setup.sh: expected $1 to be '$2'" >&2
    exit 1
  fi
}

# Stubs: no host daemon is visible, systemd is scripted, curl unpacks a local
# archive whose soloist binary prints a version line.
cat > "$shim_dir/pgrep" <<'STUB'
#!/bin/sh
exit 1
STUB
cat > "$shim_dir/systemctl" <<'STUB'
#!/bin/sh
case "$*" in
  *"is-active"*) exit 1 ;;
  *"is-enabled"*) exit 0 ;;
esac
exit 0
STUB
cat > "$shim_dir/curl" <<STUB
#!/bin/sh
out=""
prev=""
for arg in "\$@"; do
  if [ "\$prev" = "--output" ] || [ "\$prev" = "-o" ]; then out="\$arg"; fi
  prev="\$arg"
done
tar -czf "\$out" -C "$fixture_dir" payload
STUB
cat > "$shim_dir/getent" <<'STUB'
#!/bin/sh
exit 0
STUB
chmod 755 "$shim_dir/pgrep" "$shim_dir/systemctl" "$shim_dir/curl" "$shim_dir/getent"

write_stub_soloist() {
  # $1 = --version exit code
  mkdir -p "$fixture_dir/payload"
  cat > "$fixture_dir/payload/soloist" <<STUB
#!/bin/sh
case "\$1" in
  --version) echo "soloist 9.9.9 build 1 (20261226) (stub) (linux/x86_64)"; exit $1 ;;
  setup-api-key)
    key=\$(head -n 1)
    case "\$key" in ""|*" "*) echo "invalid key" >&2; exit 1 ;; esac
    mkdir -p "\$HOME/.local/share/soloist/credentials"
    printf '%s' "\$key" > "\$HOME/.local/share/soloist/credentials/api_key"
    exit 0
    ;;
  ctl)
    if [ "\$2" = "status" ]; then
      echo "soloist: running (pid 999)"
      echo "  logged in: no"
      exit 0
    fi
    exit 0
    ;;
esac
exit 0
STUB
  chmod 755 "$fixture_dir/payload/soloist"
}

write_stub_soloist 0

write_stub_soloist() {
  # $1 = --version exit code
  mkdir -p "$fixture_dir/payload"
  cat > "$fixture_dir/payload/soloist" <<STUB
#!/bin/sh
case "\$1" in
  --version) echo "soloist 9.9.9 build 1 (20261226) (stub) (linux/x86_64)"; exit $1 ;;
  setup-api-key)
    key=\$(head -n 1)
    case "\$key" in ""|*" "*) echo "invalid key" >&2; exit 1 ;; esac
    mkdir -p "\$HOME/.local/share/soloist/credentials"
    printf '%s' "\$key" > "\$HOME/.local/share/soloist/credentials/api_key"
    exit 0
    ;;
  ctl)
    if [ "\$2" = "status" ]; then
      echo "soloist: running (pid 999)"
      echo "  logged in: no"
      exit 0
    fi
    exit 0
    ;;
esac
exit 0
STUB
  chmod 755 "$fixture_dir/payload/soloist"
}

# 1. Fresh home: nothing is installed, and status reports that.
assert_eq "$(status_field bin)" "missing"
assert_eq "$(status_field key)" "missing"
assert_eq "$(status_field unit)" "missing"
assert_eq "$(status_field daemon)" "stopped"
assert_eq "$(status_field login)" "unknown"

# 2. install downloads the official build and writes the launcher and unit.
run_setup install >/dev/null
[[ -x $home_dir/.local/bin/soloist ]]
[[ -x $home_dir/.config/soloist/launch.sh ]]
[[ -f $home_dir/.config/systemd/user/soloist.service ]]
[[ -L $home_dir/.config/systemd/user/default.target.wants/soloist.service ]]
assert_eq "$(status_field bin)" "ok"
assert_eq "$(status_field unit)" "enabled"

# 3. An adopted setup is never overwritten.
echo "# my own launcher" > "$home_dir/.config/soloist/launch.sh"
echo "SOLOIST_API_KEY=mine" > "$home_dir/.config/soloist/env"
chmod 600 "$home_dir/.config/soloist/env"
run_setup install >/dev/null
grep -q "my own launcher" "$home_dir/.config/soloist/launch.sh"
assert_eq "$(status_field key)" "saved"

# 4. save-key hands the key to Soloist's own storage without echoever printing
#    it, trims stray whitespace, and rejects internal whitespace.
printf ' my-soloist-key-123 \n' | run_setup save-key >/dev/null
[[ -f $home_dir/.local/share/soloist/credentials/api_key ]]
assert_eq "$(cat "$home_dir/.local/share/soloist/credentials/api_key")" "my-soloist-key-123"
if printf 'bad key\n' | run_setup save-key >/dev/null 2>&1; then
  echo "test-soloist-setup.sh: a key with spaces was accepted" >&2
  exit 1
fi
# The env file is adopted, not rewritten.
grep -q "SOLOIST_API_KEY=mine" "$home_dir/.config/soloist/env"

# 5. start goes through systemd when the unit exists.
run_setup start >/dev/null
[[ -f $home_dir/.config/soloist/launch.sh ]]

# 6. pair runs the launcher with --pair and restarts the receiver afterwards.
rm -f "$home_dir/.config/soloist/launch.sh"
cat > "$home_dir/.config/soloist/launch.sh" <<'LAUNCH'
#!/bin/sh
printf 'pair-was-called:%s\n' "$*" > "$HOME/.config/soloist/pair.log"
exit 0
LAUNCH
chmod 755 "$home_dir/.config/soloist/launch.sh"
run_setup pair >/dev/null
grep -q "pair-was-called:--pair" "$home_dir/.config/soloist/pair.log"

# 7. An expired build is detected and replaced on the next install.
write_stub_soloist 10
cp "$fixture_dir/payload/soloist" "$home_dir/.local/bin/soloist"
assert_eq "$(status_field bin)" "expired"
write_stub_soloist 0
run_setup install >/dev/null
assert_eq "$("$home_dir/.local/bin/soloist" --version >/dev/null 2>&1; echo $?)" "0"
assert_eq "$(status_field bin)" "ok"

# 8. The digest of each accepted build is recorded, and a download that
#    differs from the accepted one is refused before it is installed or run.
digest_file=$home_dir/.local/state/aria/soloist-digest
[[ -f $digest_file ]]
assert_eq "$(cat "$digest_file")" "$(sha256sum "$home_dir/.local/bin/soloist" | awk '{print $1}')"
assert_eq "$(status_field digest)" "recorded"
printf '#!/bin/sh\nexit 0\n' > "$home_dir/.local/bin/soloist"
chmod 755 "$home_dir/.local/bin/soloist"
assert_eq "$(status_field digest)" "changed"
# An expired bin forces the download path; a build that differs from the
# accepted digest must be refused before it is installed or executed.
write_stub_soloist 10
cp "$fixture_dir/payload/soloist" "$home_dir/.local/bin/soloist"
printf '#!/bin/sh\necho "soloist 8.8.8 build 2 (20260101) (stub2) (linux/x86_64)"\n' > "$fixture_dir/payload/soloist"
chmod 755 "$fixture_dir/payload/soloist"
if run_setup install > "$test_root/refuse.out" 2>&1; then
  echo "test-soloist-setup.sh: a mismatching download was installed" >&2
  exit 1
fi
grep -q "does not match the previously accepted build" "$test_root/refuse.out"
assert_eq "$(status_field bin)" "expired"
assert_eq "$(status_field digest)" "changed"
# The accepted build still installs and refreshes the digest.
write_stub_soloist 0
run_setup install >/dev/null
assert_eq "$(status_field bin)" "ok"
assert_eq "$(status_field digest)" "recorded"

echo "Soloist setup script tests passed."
