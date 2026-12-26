#!/usr/bin/env bash
set -euo pipefail

source_root=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$source_root"

for command_name in qmllint omarchy; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "test.sh: missing test command: $command_name" >&2
    exit 1
  }
done

if command -v cargo >/dev/null 2>&1; then
  cargo fmt --manifest-path backend/Cargo.toml --all -- --check
  cargo test --locked --manifest-path backend/Cargo.toml --quiet
  cargo clippy --locked --manifest-path backend/Cargo.toml --all-targets -- -D warnings
fi

qml_test_runner=/usr/lib/qt6/bin/qmltestrunner
[[ -x $qml_test_runner ]] || {
  echo "test.sh: Qt 6 qmltestrunner is missing: $qml_test_runner" >&2
  exit 1
}

omarchy plugin validate .
# Lint each file separately: a single qmllint invocation over the whole
# list can abort on large multi-file inputs, which would mask real issues.
for qml_file in Api.js OAuth.js BarIcons.js AuthManager.qml \
  NativeSession.qml SpotifyApi.qml SearchController.qml FilterScanController.qml SpotifyConnectManager.qml Service.qml SoloistSetup.qml \
  ArtworkCache.qml BarWidget.qml PlaybackSlider.qml ArtistLinks.qml MediaByline.qml MediaRow.qml MediaCollection.qml \
  ArtistSearchSection.qml LyricsView.qml RetryImage.qml ShortcutHint.qml \
  TransportButton.qml Panel.qml; do
  qmllint -I /usr/share/omarchy/shell "$qml_file"
done

QT_QPA_PLATFORM=offscreen "$qml_test_runner" \
  -input tests \
  -import "$source_root" \
  -o -,txt

PYTHONDONTWRITEBYTECODE=1 python3 "$source_root/tests/test_connect_helper.py"
PYTHONDONTWRITEBYTECODE=1 python3 "$source_root/tests/test_oauth_listener.py"
PYTHONDONTWRITEBYTECODE=1 python3 "$source_root/tests/test_artwork_cache.py"
"$source_root/tests/test-scripts.sh"
"$source_root/tests/test-soloist-setup.sh"
"$source_root/scripts/test-quickshell.sh"

if rg -n 'QtWebEngine|WebEngineView|WebView|playerctl|node_modules' \
  --glob '*.qml' --glob '*.js' --glob '*.sh' --glob '*.service' \
  --glob '!scripts/test.sh' .; then
  echo "test.sh: forbidden heavyweight runtime dependency found" >&2
  exit 1
fi

# Structural regression guard for the silent-drop bug: playback mutations
# must never ride the embedded native session (its connect commands get
# accepted and then dropped by Spotify). Only the transport itself and the
# session component may reference the native request entry point.
if rg -n 'nativeSession\.request' --glob '*.qml' . \
  | rg -v '(^|/)SpotifyApi\.qml:|(^|/)NativeSession\.qml:'; then
  echo "test.sh: playback mutations must not use the native session transport" >&2
  exit 1
fi

echo "All validation and tests passed."
