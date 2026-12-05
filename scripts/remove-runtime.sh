#!/usr/bin/env bash
set -euo pipefail

purge=0
include_shared=0
purge_failed=0
for arg in "$@"; do
  case "$arg" in
  --purge) purge=1 ;;
  --include-shared) include_shared=1 ;;
  *)
    echo "Usage: scripts/remove-runtime.sh [--purge] [--include-shared]" >&2
    exit 2
    ;;
  esac
done

config_root=${XDG_CONFIG_HOME:-"$HOME/.config"}
cache_root=${XDG_CACHE_HOME:-"$HOME/.cache"}
state_root=${XDG_STATE_HOME:-"$HOME/.local/state"}
session_runtime_root=${XDG_RUNTIME_DIR:-/tmp}
backend_unit_file="$config_root/systemd/user/omarchy-spotify.service"
fallback_unit_file="$config_root/systemd/user/omarchy-spotifyd.service"
# Aria keeps everything it installs inside its own tree. The omarchy-spotify
# locations are the legacy ones this plugin inherited from its fork point and
# are also used by the original Omarchy Spotify plugin, so they are only
# touched on positive proof that Aria installed them (see the ownership
# decision below).
config_dir="$config_root/aria"
build_cache_dir="$cache_root/aria"
aria_state_dir="$state_root/aria"
session_runtime_dir="$session_runtime_root/aria"
# Aria's own runtime is always dedicated to Aria: the legacy
# OMARCHY_SPOTIFY_RUNTIME_DIR override belongs to the original plugin and is
# read below only to reason about the shared omarchy-spotify locations.
runtime_dir=${ARIA_RUNTIME_DIR:-"$HOME/.local/lib/aria"}
legacy_config_dir="$config_root/omarchy-spotify"
legacy_build_cache_dir="$cache_root/omarchy-spotify"
legacy_state_dir="$state_root/omarchy-spotify"
legacy_session_runtime_dir="$session_runtime_root/omarchy-spotify"
legacy_runtime_dir=${OMARCHY_SPOTIFY_RUNTIME_DIR:-"$HOME/.local/lib/omarchy-spotify"}
backend_binary="$runtime_dir/omarchy-spotify-backend"
backend_source_id_file="$runtime_dir/backend-source.sha256"
backend_binary_hash_file="$runtime_dir/backend-binary.sha256"
backend_origin_file="$runtime_dir/backend-origin"

require_safe_path() {
  local label=$1 value=$2

  [[ $value == /* && $value != / ]] || {
    echo "remove-runtime.sh: refusing unsafe $label path: $value" >&2
    exit 3
  }
}

require_safe_path "configuration root" "$config_root"
require_safe_path "cache root" "$cache_root"
require_safe_path "state root" "$state_root"
require_safe_path "Aria state" "$aria_state_dir"
require_safe_path "session runtime root" "$session_runtime_root"
require_safe_path "backend runtime" "$runtime_dir"
runtime_dir_is_dedicated=0
if [[ ${runtime_dir##*/} == aria ]]; then
  runtime_dir_is_dedicated=1
fi

plugin_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

# True when a directory holds a backend that Aria installed. The only reliable
# record is the installed-by marker Aria's installer writes: the original
# Omarchy Spotify plugin builds from the same source lineage, so identity
# checks against this checkout cannot tell the two apart. A shared directory
# without the marker belongs to the other plugin and is never removed.
runtime_is_ours() {
  local dir=$1
  [[ -f "$dir/installed-by" ]] && grep -q '^aria' "$dir/installed-by" 2>/dev/null
}

# Everything under the omarchy-spotify names is shared with the original
# Omarchy Spotify plugin. Data directories are removed on positive proof that
# Aria installed them - the installed-by marker in the legacy runtime
# directory - or when the operator explicitly asks for it (--include-shared,
# or the prompt below). The marker records backend ownership only: systemd
# unit files are NOT covered by it, because the original plugin ships
# byte-identical definitions from the same fork lineage, so units are
# removed on explicit consent alone. A missing checkout proves nothing:
# Omarchy's plugin manager keeps a removed plugin's data on disk for
# reinstall, so these files can still belong to the other plugin. When in
# doubt, this purge keeps them.
legacy_shared_owned=0
runtime_is_ours "$legacy_runtime_dir" && legacy_shared_owned=1

legacy_remove_shared=0
units_remove_shared=0
legacy_kept=0
if (( include_shared )); then
  legacy_remove_shared=1
  units_remove_shared=1
elif (( legacy_shared_owned )); then
  legacy_remove_shared=1
elif (( purge )); then
  shared_paths_present=0
  for shared_path in "$legacy_config_dir" "$legacy_build_cache_dir" \
      "$legacy_state_dir" "$legacy_session_runtime_dir" \
      "$legacy_runtime_dir" "$backend_unit_file" "$fallback_unit_file"; do
    if [[ -e $shared_path || -L $shared_path ]]; then
      shared_paths_present=1
      break
    fi
  done
  if (( shared_paths_present )) && [[ -t 0 ]]; then
    echo "Shared Omarchy Spotify files were found. They may belong to the separately"
    echo "installed Omarchy Spotify plugin, which keeps a removed plugin's data on disk."
    prompt_answer=""
    read -r -p "Remove the shared files as part of this purge? [y/N] " prompt_answer \
      || prompt_answer=""
    if [[ $prompt_answer == [yY]* ]]; then
      legacy_remove_shared=1
      units_remove_shared=1
    fi
  fi
fi

legacy_may_remove() {
  (( legacy_remove_shared ))
}

# Legacy units from the embedded-engine generations of this plugin. Current
# installs run the session backend on demand and never install a unit. Remove
# a unit file only when it still byte-matches the last copy this plugin
# shipped; a modified or foreign unit is left alone. The session manager
# drops the removed definitions by itself; Aria never talks to it directly.
remove_legacy_unit() {
  local expected_hash=$1 unit_path=$2
  [[ -f $unit_path ]] || return 0
  local actual_hash
  actual_hash=$(sha256sum -- "$unit_path") || actual_hash=""
  actual_hash=${actual_hash%% *}
  if [[ $actual_hash == "$expected_hash" ]]; then
    rm -f -- "$unit_path"
  else
    echo "remove-runtime.sh: kept modified unit file: $unit_path" >&2
  fi
}
# Legacy unit files are removed on explicit consent alone. The installed-by
# marker in the legacy runtime directory records backend ownership and says
# nothing about these units: the original plugin installs byte-identical
# definitions from the same fork lineage, so a marker-gated purge must leave
# them for the other plugin. A byte match with what this plugin once shipped
# is only a precondition inside remove_legacy_unit, never an ownership proof.
if (( units_remove_shared )); then
  remove_legacy_unit \
    b2d1f3f36ffc518cd1735f7b1b0f4281d092f0157b2b4bffdc78d720dbe70c27 \
    "$backend_unit_file"
  remove_legacy_unit \
    2640dc442c5fea7c7765a02154db297b58751c8daefe8021a8b8a9f85eb6a8c8 \
    "$fallback_unit_file"
else
  for unit_path in "$backend_unit_file" "$fallback_unit_file"; do
    if [[ -e $unit_path || -L $unit_path ]]; then
      echo "Kept shared Omarchy Spotify unit file (the separately installed Omarchy Spotify plugin may still use it): $unit_path"
      legacy_kept=1
    fi
  done
fi

# Aria's own backend files live in a dedicated directory (or in a custom
# ARIA_RUNTIME_DIR whose installed-by marker proves Aria installed them).
# Anything else is left untouched.
backend_files_remove=0
if (( runtime_dir_is_dedicated )); then
  backend_files_remove=1
elif runtime_is_ours "$runtime_dir"; then
  backend_files_remove=1
else
  echo "remove-runtime.sh: kept backend files in a runtime directory without Aria's ownership marker: $runtime_dir" >&2
fi
if (( backend_files_remove )); then
  rm -f -- "$backend_binary" \
    "$backend_source_id_file" "$backend_binary_hash_file" "$backend_origin_file"
fi

if [[ -d $config_dir ]]; then
  if (( purge )); then
    rm -rf -- "$config_dir"
    echo "Removed private configuration."
  else
    backup="${config_dir}.bak.$(date -u +%Y%m%d%H%M%S)"
    mv -- "$config_dir" "$backup"
    echo "Moved configuration to: $backup"
  fi
fi

if [[ -d $legacy_config_dir ]]; then
  if ! legacy_may_remove; then
    echo "Kept shared Omarchy Spotify configuration (the separately installed Omarchy Spotify plugin may still use it)."
    legacy_kept=1
  elif (( purge )); then
    rm -rf -- "$legacy_config_dir"
    echo "Removed legacy spotifyd configuration."
  else
    backup="${legacy_config_dir}.bak.$(date -u +%Y%m%d%H%M%S)"
    mv -- "$legacy_config_dir" "$backup"
    echo "Moved legacy configuration to: $backup"
  fi
fi

if (( purge )); then
  if [[ -d $build_cache_dir ]]; then
    rm -rf -- "$build_cache_dir"
    echo "Removed backend build cache."
  fi
  if [[ -d $session_runtime_dir ]]; then
    rm -rf -- "$session_runtime_dir"
    echo "Removed playback sockets and temporary receiver state."
  fi
  if [[ -d $legacy_build_cache_dir ]]; then
    if legacy_may_remove; then
      rm -rf -- "$legacy_build_cache_dir"
      echo "Removed legacy backend build cache."
    else
      echo "Kept shared Omarchy Spotify build cache (the separately installed Omarchy Spotify plugin may still use it)."
      legacy_kept=1
    fi
  fi
  if [[ -d $legacy_state_dir ]]; then
    if legacy_may_remove; then
      rm -rf -- "$legacy_state_dir"
      echo "Removed legacy durable playback authorization and session state."
    else
      echo "Kept shared Omarchy Spotify state (the separately installed Omarchy Spotify plugin may still use it)."
      legacy_kept=1
    fi
  fi
  # The current generation keeps everything plugin-owned under state/aria:
  # the optional Web API refresh token, session memory and the artwork cache.
  # A complete uninstall removes all of it and reports what it could not.
  if [[ -e $aria_state_dir || -L $aria_state_dir ]]; then
    if rm -rf -- "$aria_state_dir"; then
      echo "Removed plugin tokens and session state."
    else
      echo "remove-runtime.sh: failed to remove plugin state: $aria_state_dir" >&2
      purge_failed=1
    fi
  fi
  if [[ -d $legacy_session_runtime_dir ]]; then
    if legacy_may_remove; then
      rm -rf -- "$legacy_session_runtime_dir"
      echo "Removed legacy playback sockets and temporary receiver state."
    else
      echo "Kept shared Omarchy Spotify runtime directory (the separately installed Omarchy Spotify plugin may still use it)."
      legacy_kept=1
    fi
  fi
  if [[ -d $runtime_dir ]]; then
    if (( runtime_dir_is_dedicated )); then
      rm -rf -- "$runtime_dir"
      echo "Removed installed playback backend."
    elif rmdir -- "$runtime_dir" 2>/dev/null; then
      echo "Removed empty custom backend directory."
    else
      echo "Kept unknown files in custom backend directory: $runtime_dir" >&2
    fi
  fi
  if [[ -d $legacy_runtime_dir ]]; then
    if ! legacy_may_remove; then
      echo "Kept shared Omarchy Spotify backend (the separately installed Omarchy Spotify plugin may still use it)."
      legacy_kept=1
    elif [[ ${legacy_runtime_dir##*/} == omarchy-spotify ]]; then
      rm -rf -- "$legacy_runtime_dir"
      echo "Removed legacy installed playback backend."
    elif rmdir -- "$legacy_runtime_dir" 2>/dev/null; then
      echo "Removed empty legacy backend directory."
    else
      echo "Kept unknown files in custom backend directory: $legacy_runtime_dir" >&2
    fi
  fi
  for backup in "$config_root"/omarchy-spotify.bak.*; do
    [[ -e $backup ]] || continue
    if legacy_may_remove; then
      rm -rf -- "$backup"
      echo "Removed old configuration backup: $backup"
    else
      echo "Kept shared Omarchy Spotify backup: $backup (the separately installed Omarchy Spotify plugin may still use it)"
      legacy_kept=1
    fi
  done
  for backup in "$config_root"/aria.bak.*; do
    [[ -e $backup ]] || continue
    rm -rf -- "$backup"
    echo "Removed old configuration backup: $backup"
  done
  if command -v secret-tool >/dev/null 2>&1; then
    for _ in {1..100}; do
      secret-tool clear service aria kind refresh-token >/dev/null 2>&1 || break
    done
    echo "Cleared matching Aria keyring entries."
  fi
else
  rmdir -- "$runtime_dir" 2>/dev/null || true
fi

if (( purge && legacy_kept )); then
  echo "Some shared Omarchy Spotify files were kept: they may belong to the separately"
  echo "installed Omarchy Spotify plugin, which keeps a removed plugin's data on disk."
  echo "Pass --include-shared if Aria installed them and they should be removed too."
fi

if (( purge_failed )); then
  echo "remove-runtime.sh: some plugin files could not be deleted; remove them manually." >&2
  exit 4
fi

echo "Runtime integration removed. The spotifyd package and its own cache were left alone."
