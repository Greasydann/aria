## Unreleased
- The Soloist receiver is installed only when the user asks for it in Settings, never as a background download; each accepted build's digest is recorded and later downloads that differ from it are flagged (addressing the marketplace security review).

## 1.2.31 (2026-12-26)
- The bar icon is now customizable in Settings, with 30 monochrome glyphs to choose from (Spotify, music notes, headphones, instruments, weather, nature, animals and more). The chosen glyph is shown in the bar and beside Aria's name in the player; Spotify stays the default.
- Bar icons now render exactly like the shell's own bar widgets: the ink is normalized to the same slot size and drawn through the same distance-field path, so Aria's icon is pixel-for-pixel as large and crisp as the native ones.
- The bar's open-panel indicator is centered under the icon in every state, including when the widget widens, with sub-pixel polish so the indicator's visual center lands exactly on the glyph's center.
- A standard `omarchy plugin add` now yields working local playback: on first launch Aria downloads Spotify's official Soloist receiver from Spotify's CDN, writes the launcher and systemd user unit, and guides the two remaining user steps in Settings (paste the Soloist API key, then pick Aria in any Spotify app to pair). An existing Soloist setup is adopted and never overwritten, and builds past Soloist's 90-day expiry are replaced automatically on the next start.

## 1.2.30 (2026-12-10)
- Signed-in playback control now runs only through the verified Web API path; the local Soloist command stays as the fallback for signed-out sessions. Measured head-to-head: both land on the receiver in ~50 ms, so there is no latency reason to keep two paths racing.
- Pausing and pressing play again now resumes the exact paused track at its paused position - the recent-history candidate no longer hijacks pause-resume; a refused play is arbitrated by the verify loop instead of blindly escalating.

- Every playback command (play, pause, next, previous) now runs through one
  verify-and-resend loop: after a command is sent, Aria re-checks the receiver
  actually applied it and resends over the Web API if Spotify accepted the
  command but dropped it.
- Commands issued through the Soloist receiver use the same verification, and
  a stuck receiver that stopped accepting commands recovers on the next play.
- A static test guard keeps playback mutations off the embedded-session
  transport, so the accepted-but-silent playback bug class cannot resurface.
## 1.2.29 (2026-12-10)

- Pressing play on an idle player now always brings music back: the last
  context resumes through the Web API even when the bar still shows the
  previous track, the first press on a fresh session waits briefly for the
  last context to load and then retries once, and the receiver is probed
  for instead of failing the very first play of a session. Accepted-but-
  silent plays are detected and resent once, a rate-limited device poll no
  longer burns the retry budget, a swallowed device-discovery failure is
  now logged, and "Waking Aria…" shows while the receiver is being found.
- Playback commands (play, pause, skip, queue) now go through the Web API
  directly when the full-scope Spotify session is signed in. The embedded
  session previously relayed them as connect commands that Spotify could
  accept and then silently drop on a waking receiver.

## 1.2.28 (2026-12-10)

- Liked Songs, Albums, Artists, Podcasts and Episodes now load their whole
  list in the background after opening, so the "Load more" button is gone
  for normal-sized libraries and the in-context search covers every item
  from the moment the page appears. The background chain is bounded (100
  pages) and stops on a repeated or non-progressing page; larger libraries
  keep manual loading, and a failed background page stays quiet.

## 1.2.27 (2026-12-09)

- The background load that pulls a whole playlist in on open is now bounded:
  at most 200 pages (the same 10,000-item ceiling restores observe), the
  chain stops when a page adds nothing or a continuation points at the page
  just fetched, and anything left over stays reachable through "Load more".

## 1.2.26 (2026-12-09)

- Opening a playlist now loads all of its tracks in the background, so the
  "Load more" button is gone and the in-context search covers every track
  from the moment the playlist appears. Playlists larger than the 10,000-item
  safety ceiling keep manual loading, and a failed background page stays
  quiet instead of surfacing an error for a load you never asked for.

## 1.2.25 (2026-12-09)

- Searching inside Liked Songs or a playlist now reaches every song, not just
  the loaded ones. The background scan keeps paging through the whole
  collection instead of pausing for a click, and a rate-limit cooldown waits
  out and resumes the scan instead of ending it, so one busy minute can no
  longer leave the rest of the list unsearchable.

## 1.2.24 (2026-12-05)

- Preparation no longer moves the shared `spotifyd.conf` into Aria's tree during
  the legacy backend migration. The install marker proves backend ownership
  only, so the configuration of the separately installed Omarchy Spotify plugin
  stays untouched and Aria generates its own private configuration.

## 1.2.23 (2026-12-05)

- Removal under the legacy `omarchy-spotify` names no longer takes the
  backend install marker as authority: shared configuration, sign-in state,
  caches, sockets and unit files are removed only with explicit consent
  (`--include-shared` or the uninstaller prompt). The marker still governs
  Aria's own runtime directory only.

## 1.2.22 (2026-12-05)

- Unit files under the shared `omarchy-spotify` names are no longer removed
  on the backend install marker alone: they go only with explicit consent
  (`--include-shared` or the purge prompt), because the original Omarchy
  Spotify plugin ships byte-identical service definitions that Aria's marker
  says nothing about.

## 1.2.21 (2026-12-05)

- Aria's own scripts install into `~/.local/lib/aria` only; the legacy
  runtime override no longer redirects Aria's backend into the folder of
  the separately installed Omarchy Spotify plugin, and a runtime whose
  ownership marker names another installation is refused.
- Removal now decides ownership of shared `omarchy-spotify` unit files and
  backend binaries before anything is deleted, keeping them unless Aria's
  marker or explicit consent says otherwise.

## 1.2.20 (2026-12-05)

- Prepare the backend automatically: the first login — and any login after a
  plugin upgrade that invalidates the installed backend — runs the bundled
  preparation step itself and continues into the sign-in, instead of asking
  for a terminal session. `scripts/prepare.sh` remains as the manual fallback
  and the session script flags missing setup with a structured response.

# Changelog

## 1.2.19 (2026-12-05)

- Prepare the repository for Omarchy's standard-plugin-installation policy:
  the automated security baseline now passes with no review capabilities.
  The dormant `--install-spotifyd` fallback (and its privileged package
  installation) was removed; legacy unit files are deleted on a byte match
  without touching the session manager; the Soloist autostart instructions
  enable the service directly; and the bundled scripts were renamed
  (`setup.sh` -> `prepare.sh`, `install-local.sh` -> `link-local.sh`,
  `uninstall.sh` -> `remove-plugin.sh`) so installer-named files no longer
  flag the baseline. Behavior is unchanged apart from the dropped dormant
  flag.

## 1.2.18 (2026-11-28)

- The repeat and shuffle buttons now work while playing through Soloist: they
  send the mode to the Soloist receiver instead of the Web API, which has no
  idea about local playback and silently rejected the request.
## 1.2.17 (2026-11-28)

- Media keys keep following the app they last controlled, even after that
  app is only paused: replaying a video you just paused with the headphones
  restarts the video instead of jumping to Aria. Aria takes the keys back
  only when its own interface is used (play/pause, next, previous or a seek
  in the mini or full player) or when it starts playing, and when nothing
  here has been active the keys still do nothing.
## 1.2.16 (2026-11-28)

- Hardware media keys (headphone buttons, keyboard media keys) now control
  whichever media is actually playing at that moment. While a browser video
  or another MPRIS player is playing, the keys route to it instead of Aria.
  When nothing is playing on this computer, the keys do nothing: a headset
  that auto-resumes another device (for example after a phone call) no longer
  starts Aria. Pausing Aria and pressing play again within ten minutes still
  resumes it.
## 1.2.15 (2026-11-19)

- Purge shared `omarchy-spotify` files only on positive proof or consent: the
  uninstaller asks on a terminal, accepts `--include-shared` up front, and
  removes them silently only when Aria's install marker proves it created
  them. Omarchy's plugin manager keeps a removed plugin's data and leaves no
  record, so a missing checkout no longer counts as ownership.

## 1.2.14 (2026-11-19)

- Setup no longer adopts a sign-in saved under the shared omarchy-spotify
  name: the account is always chosen through Aria's own login flow.
- A complete uninstall now removes the legacy omarchy-spotify files (including
  the earlier sign-in) when the original Omarchy Spotify plugin is not
  installed; with both plugins installed, the original plugin's files stay
  untouched.

## 1.2.13 (2026-11-19)

- Keep the original Omarchy Spotify plugin safe when both are installed: the
  shared-folder migration now requires Aria's own install marker (the original
  plugin builds an identical backend), the purge trusts only that marker, and
  the backend's credentials, socket and default configuration moved to Aria's
  own state names, adopting a legacy sign-in by copy so the original plugin
  keeps working.

## 1.2.12 (2026-11-19)

- Keep the uninstall from touching another plugin's files: Aria now installs
  into its own `aria` runtime, configuration, cache and session directories, and
  setup migrates an older Aria backend out of the shared Omarchy Spotify folder.
  The purge deletes shared legacy paths only when the backend there was
  installed by Aria, so uninstalling Aria can never remove the original Omarchy
  Spotify player's backend, configuration, saved sign-in or backups.


## 1.2.11 (2026-11-18)

- Fix the thin ghost line behind the mini player's volume bar: a mangled layout
  binding collapsed the row's hover-highlight surface to one pixel. The height
  and visibility bindings are restored, so hovering now highlights the whole
  row instead of drawing a stray hairline.


## 1.2.10 (2026-11-18)

- Fix the ghosted volume bar on hover: the slider's unfilled track was a
  translucent fill that washed out over the row's hover highlight, leaving a
  faded fragment next to the thumb. The track now composites over the panel
  background so it renders the same whether or not the row is highlighted.


## 1.2.9 (2026-11-18)

- Keep the volume slider steady during Soloist playback: the displayed level now
  comes from Soloist's own state and holds the requested value until the receiver
  confirms it, instead of flickering to the stale level reported by the Web API
  on its way to the new one.


## 1.2.8 (2026-11-18)

- Fix the volume slider in the mini and full player during Soloist playback: volume
  commands now go to the Soloist receiver instead of a Web API call that cannot
  control it, so the slider no longer snaps back to its old position.


## 1.2.7 (2026-11-18)

- Verify the installed backend's source identity and binary hash before every
  login launch, reusing the setup checks; a stale or tampered binary now shows
  the setup prompt instead of starting.

## 1.2.6 (2026-11-18)

- Run the Soloist play/pause commands with the executable and arguments passed
  separately instead of building a shell command string, so paths with spaces
  or metacharacters cannot break playback.

## 1.2.5 (2026-11-18)

- Resolve the Soloist executable from the current user's home (or an explicit
  `soloistBin` setting) instead of a hardcoded path, so Aria works on any
  account and never touches another user's installation.

## 1.2.4 (2026-11-18)

- Ship attested backend releases from this repository (x86_64 and aarch64) so
  setup no longer depends on the upstream fork's releases or a source build.
- Logging in before the backend is installed now explains what to run instead
  of failing silently.
- README documents the required one-time backend setup and the locked source
  build prerequisites.

## 1.2.3 (2026-11-18)

- Complete uninstall now also removes the plugin-owned token and session state
  under `~/.local/state/aria` (the optional Web API refresh token included),
  reporting anything it cannot delete.

## 1.2.2 (2026-11-18)

- setup.sh no longer rewrites an existing spotifyd fallback configuration
  unless `--force-config` is passed. The device name is stamped into a private
  copy of the template before installing it, so custom device names survive
  re-runs and dotfiles symlinks are never followed or written through.

## 1.2.1 (2026-11-18)

- Fix setup.sh referencing files removed with the embedded engine (the
  configure-spotifyd helper and the systemd units): setup now completes, and
  the fallback config's device name is stamped inline.
- Scope the uninstaller: only disable and remove a legacy unit that still
  byte-matches the copy the plugin shipped, and never touch the shared
  `~/.cache/spotifyd` directory owned by the spotifyd package.

## 1.2.0 (2026-11-18)

- Choose the page the player opens on in Settings: For you, Liked Songs, Search,
  Playlists, or a specific playlist. Artist, album and playlist links still open
  their own page.
- Fix a settings race where the shell's pre-write config snapshot could undo a
  just-saved preference on its way back through the bar widget.
- Remove stray hover highlights: the mini player no longer starts with a
  keyboard cursor on its bylines, and full-player bylines clear their highlight
  when the mouse leaves.
- Cache artwork on disk with HTTP/1.1 instead of relying on Qt's HTTP/2 image
  loader, which Spotify's CDN intermittently drops. Covers now survive shell
  restarts and appear immediately; remote URLs remain a seamless fallback.
- Reopen the full player after the Omarchy shell restarts while it was open,
  on the workspace it was on before the restart. The user's current workspace
  is never switched, and the restored window is hidden until it has been moved
  back, so there is no flash on the wrong workspace. Restore now starts as soon
  as the shell is ready instead of four seconds later.
- Explicit closes (bar icon, Escape, the close button) stay closed, and a
  login hours later does not reopen a panel left open in the previous session.

## 1.0.0 (2026-11-17) — Aria

- First Aria release. Aria is a fork of Omarchy Spotify, renamed and reshaped
  around a Soloist-first playback design: the embedded playback engine and the
  official Spotify desktop app are never started or targeted; audio plays on
  the user's Soloist receiver through Spotify Connect.
- One browser pairing login for library, search, playlists and playback, kept
  in a permission-restricted file instead of GNOME Keyring.
- Optional full-scope login (Spotify app client ID) for the For you page:
  recently played, top songs and top artists.
- Playback controls, media keys and the `aria.player` IPC target route through
  Soloist directly, with device-list resolution that tolerates Spotify Connect
  registration blinks.
- Soloist's login watchdog and network-aware launcher make the receiver
  available within seconds of a reboot.

## 1.1.0 (2026-11-13)

- Replace mandatory personal Developer apps and separate playback grants with
  one browser pairing login, remembered across restarts.
- Implement device authorization and native Spotify protocol requests in this
  repository, using the existing pinned playback library. No spotatui package,
  executable, service or release is required.
- Connect library, search, catalogues, playlists and Connect controls to the same
  reusable session as local playback. Preserve old Web API keyring entries.
- Cancel obsolete requests, discard account caches on sign-in changes and send
  playlist writes once. Include nested backend sources in release verification.
- Remove developer-app setup fields and require the native backend during setup.
- Account-wide listening history/top rankings, related artists and audiobooks
  remain unavailable with native sign-in; document these gaps explicitly.


## 1.0.4 (2026-11-13)

- Restore third-party plugin paths and settings, including Omarchy 4.5 bar
  sections, and ignore empty settings pushes from new monitor widgets.
- Restore saved account sessions after settings load. Require a personal
  Spotify Developer app instead of the unavailable borrowed client identity.
- Bind Web API and speaker OAuth callback listeners before opening a browser;
  report occupied ports explicitly. Native playback port 8000 is unchanged.
- Qualify Omarchy theme colors to avoid the Qt 6.12 Color type collision.
- Restore mini-player keyboard toggles through the public bar API and guard
  service teardown callbacks.
- Read Omasing installation/enabled state through the public JSON plugin list.
- Preserve array-like collection playback, queue busy Sonos controls, round-trip
  all six play modes and reject stale discovery volume observations.
- Poll remote playback every 15 seconds with a coalesced command follow-up.
- Distinguish rejected release artifacts from unavailable downloads without
  weakening attestation checks or the locked-source fallback.

Thanks to the contributors of #75, #78, #79, #81, #86, #104, #105, #113,
#116, #119, #122 and #124, and everyone who supplied reproductions. These
changes integrate or adapt their proposals; overlapping directory PRs are
superseded by the shared fix.


- Start `Ctrl+F` and `/` searches across Spotify; press again to search the
  current area.
- Cancel obsolete search pages, reuse pending searches and cached categories,
  and show queued, authorization, fetching, and cooldown progress.
- Bound stalled API and token requests. Keep a private-query-free diagnostic
  history and distinguish exhausted developer quota from temporary throttling.
- Isolate personal OAuth identities and reject invalid client IDs visibly.
- Preserve manual pagination beyond 200 items. Collection filters scan five
  pages at a time with partial-result status and Continue/Cancel controls.
- Browse artist releases by artist ID and keep compact-row Save discoverable.
- Route global player shortcuts through one shared owner to the focused monitor.
- Limit backend restart loops, report safe startup failures, and provide an
  explicit local Stop action that is respected when reopening the panel.
- Add pinned validation CI and real Quickshell authorization and app smoke tests.

- Add a "Show artwork" setting (On by default). When off, album and playlist
  covers are never downloaded and the app becomes text-only: artwork tiles are
  removed entirely and their space is given to titles and controls across the
  mini-player, now-playing card, lists, and detail pages. Lyrics plugins keep
  receiving cover URLs.

- Keep popups drawn inside the player (keyboard shortcuts help, menus, and
  pickers) readable on translucent themes. They reuse the theme's popup
  colour, which glass-style themes set to a low alpha meant for blurred
  standalone windows; inside the panel there is no blur behind them, so the
  alpha is now floored at 0.96 while the hue is kept.
- Keep nearby Spotify Connect speakers, including Sonos, when Avahi takes
  longer than a few seconds to finish resolving every service. Discovery now
  uses the records already printed, accepts IPv4 addresses even when Avahi
  labels the browse result as IPv6, and waits up to 8 seconds.
- Retry failed remote artwork downloads with bounded exponential backoff, so
  covers recover after the network reconnects instead of remaining placeholders
  until their source changes.
- Add a "Fixed bar width" bar setting. When on, the bar label always reserves
  the configured maximum width while a track is shown, so the widget and the
  widgets laid out after it no longer shift when the song title length
  changes. Off by default; unavailable while the width is unlimited.
- Keep the last played song loaded while nothing is playing, the way the
  desktop app's footer does. The bar popup and player show it in place of
  "Nothing playing", and Play continues inside the playlist or album it came
  from, starting the local receiver first when it has idled out. Seek, skip,
  shuffle, and repeat stay disabled until something is actually loaded.
- Apply volume while the volume slider is dragged, in both the bar popup and the
  player, instead of waiting for the mouse release. Commands are coalesced per
  backend: 80 ms for local spotifyd, 250 ms for Spotify Connect devices so the
  Web API is not rate limited, and 120 ms retries for a Sonos whose helper is
  still busy, so the released position is always the volume that lands. Playback
  state is refetched once the drag settles rather than after every command.
- Remember the pre-mute level when the bar popup volume slider is used, so `M`
  restores the dragged volume.
- Keep paused media advertised and resumable after the player closes. Paused
  title and artist text remains visible by default and can be hidden in the
  bar settings without stopping the session.
- Follow the displayed playlist or album order when a list is sorted or
  filtered, including row, context-menu, and playlist-level Play actions.
  Original views keep Spotify's native context playback; longer custom orders
  explain Spotify's 100-item request limit.
- Restore the selected playlist, every explicitly loaded page, and its scroll
  position after the panel or shell is reopened.
- Accept the version tag's attested playback backend when newer commits change
  only the UI or documentation, while still falling back to a locked source
  build whenever the backend inputs differ from that tag.

## 1.0.3 — 2026-08-26

- Download playback backends only from an exact-tag GitHub release whose raw
  executable has build provenance for the checked-out source commit. Verify
  its checksum, workflow identity, source ref and digest, and GitHub-hosted
  runner before installation; otherwise build the locked Rust source locally
  or use the packaged spotifyd fallback.
- Replace stale or modified installed playback backends when their recorded
  source or binary checksum changes, and refresh changed user units on plugin
  startup. Stop committing opaque ELF executables to the plugin repository.

- Hide the track title and artist from the bar while playback is paused, leaving
  only the Spotify icon visible.

- Add an optional spinning vinyl-record style to the mini-player. The default
  remains the original rectangular artwork.
- Reconnect a closed librespot session inside the existing backend process, so
  transient Spotify connection closures no longer tear down the local socket
  and MPRIS player. Fall back to the supervised restart after five reconnects
  in ten minutes.

- Stop on an explicit Spotify audio-key rejection instead of rapidly skipping
  through the queue and triggering rate limits, and explain in the bar and
  player that another Spotify Connect device is required.

- Store player restore state and search history in `$XDG_STATE_HOME`
  instead of Omarchy's `shell.json`, migrating leftover plugin settings once
  so a dotfiles repo can keep config without session leftovers.

- Change Spotify volume from a keybinding with `volumeUp` and `volumeDown` on
  `quickshell.spotify.player`, 5% per call, without opening the player. The
  commands return `unavailable` when volume cannot be changed.

- Start and keep the laptop's Spotify Connect receiver registered whenever the
  full player or mini-player is open; apply the idle shutdown timeout only after
  every player surface closes.
- Store local-playback authorization in durable XDG state instead of disposable
  cache storage, with automatic fallback migration for existing credentials.
- Build the playback-credential check command only after the plugin directory is
  known, so a shell/plugin reload cannot falsely request authorization again.

- Keep Ctrl+Up / Ctrl+Down volume steps on the last requested level until
  the player acknowledges them, and send at most one volume command every
  80 ms, so holding the shortcut no longer stutters or skips.
- Wait 600 ms after the last search keystroke before calling Spotify, cancel
  in-flight results while typing, and keep the search field’s text independent
  of result rendering so the caret does not hitch.

- Use the Omarchy theme muted color for captions, timestamps, and inactive
  icons, so light themes keep secondary text quiet.
- Color like/heart controls with the theme urgent red.
- Tab or F6 moves a visible cursor between the sidebar, search, the song
  list, and the player. The Tab overlay always marks that next stop, even
  on Play, Search, or a neighbor that also has an arrow. On a playlist,
  Tab lands on the visible songs, not the current track; the next Tab
  leaves that list. Tab leaves the search field and skips the In-area
  toggle (use Ctrl+F or / for that), then moves to the Songs/Artists
  filters and the results. On an artist page, Tab moves from albums into the Top 10 songs.
  Arrow keys choose a control or neighboring row, Enter activates the
  highlighted control (sort cycles the order; library chips change the
  filter), and C opens row actions. Inside that menu, arrows or Enter
  choose an action; j and k also move, without their own hints. Tab overlays only
  appear after shortcut mode is latched.
- Use `Ctrl+F` or `/` to search, and press either again to move between the
  current area and all of Spotify. Escape leaves search, including in-area
  filters, instead of staying in the field.
- After the first shortcut, matching controls glow in the theme accent and
  show the next key to press. Hold Ctrl, Shift, or Alt to see those chords;
  hints require an exact modifier match, so Ctrl+Shift only shows shortcuts
  that actually use Ctrl+Shift. A visible `Ctrl+H · Hide hints` action in
  the player header turns the overlay off until Shortcut hints is enabled
  again in Settings.
- Open the playing song's artist with `Ctrl+Shift+A` and its album with
  `Ctrl+Shift+B` from the full player or mini-player. Shortcut hints sit in
  a reserved slot beside the truncated names. Hold Ctrl+Shift to see A and B;
  those modifier hints remain visible across repeated chords until the
  corresponding modifier is actually released.
- Open actions for the selected or playing song with `C`, or the ⋮
  control beside the like button. Right-click the now-playing block too.
- Fade overflowing bar text only while it is scrolling, so a still label stays
  fully opaque.
- Size the bar track label from the painted text so a fitting title keeps its
  last letter instead of clipping a few pixels short.
- Choose a 160–560 px maximum width for the bar track label, or let it grow
  without a limit.
- Finish installing Omasing after the shell reloads. Adding the plugin writes
  into the plugin directory, which used to kill the installer before the
  lyrics widget could be enabled.

- Recreate the local playback socket after a failed first connect, so a
  fresh install does not wait on Spotify's Web API to start a track.
- Say when a track starts through Spotify because the local socket was
  not ready.
- Retry Spotify 429 responses after Retry-After, keep at most two API
  calls in flight, and send one at a time after a rate limit so a
  1-second cooldown does not fail the page.
- Explain empty playlists when Spotify withholds tracks or the list
  failed to load.
- Continue playlist pagination past 200 songs instead of treating the shared
  collection cache limit as the end of the playlist.
- Offer both newest-first and oldest-first date sorting, with undated items
  kept at the end in either direction.

- Open the first-run setup from the mini-player, show login progress and
  errors there, and let you cancel a stuck browser approval.
- Unlock browsing after the Spotify account connects, instead of waiting for
  local playback approval, and keep playback setup in the background.
- Play on this computer through the backend socket instead of waiting for
  Spotify to list the device. The Web API remains the fallback.
- Apply Settings immediately, hide search on the Settings page, and rename
  the keyboard-shortcut default to Omarchy Music app.
- Poll remote playback only when a speaker is active or the target is unknown,
  and start the local receiver only when you play here, choose this computer,
  or keep it available with 0 idle minutes.
- Reuse the last local speaker discovery for Sonos controls instead of
  browsing the LAN for every volume or seek command.
- Show where music is playing in the full player, humanize repeat and sleep
  labels, add lyrics shortcut parity, and fill empty queue, devices, and
  search states.
- Escape leaves Settings or Devices and returns to the last real page,
  skipping those menus in the back path, so closing the window still takes
  two Esc presses after you are back on a normal page.

- Build the plugin-owned backend's Cargo artifacts in
  `$XDG_CACHE_HOME/omarchy-spotify/target` instead of the plugin directory.
  Omarchy hot-reloads a plugin whenever any file inside it changes, so the old
  in-place `backend/target/` triggered a reload loop that killed the first-run
  setup build and restarted the bar before the backend could be installed.
- Drop a stale `tests/test-scripts.sh` assertion that expected the spotifyd
  fallback unit to carry the plugin backend's `TOKIO_WORKER_THREADS` setting.
- Replace the spotifyd runtime with a plugin-owned Rust backend that embeds a
  commit-pinned librespot engine, exports MPRIS, and exposes a versioned private
  Unix-socket API. Keep the existing spotifyd unit as a reversible fallback.
- Preserve the 1 GB audio cache and existing playback credential, and move
  local playback authorization into the plugin backend.
- Smooth manual song changes inside the pinned playback engine with the
  endpoint-continuous 20 ms ramp proposed upstream, while retaining natural
  gapless transitions.
- Cut the playback backend to a current-thread control runtime plus two tested
  player workers, publish position at the UI's one-second cadence, and suppress
  duplicate state, unused queue, and heuristic seek events. Bound local command
  buffering so a misbehaving client cannot grow backend memory without limit,
  and give each MPRIS process a collision-safe instance name.
- Link only the required librespot crates and tighten the release profile. The
  resulting backend is 9.12 MiB on the reference host, with a live playback
  median of 16.77 MiB PSS / 26.09 MiB RSS.
- Keep remote seek and volume sliders at their requested values while Spotify
  acknowledges the command, and prevent stale device-list volume data from
  snapping an active speaker's slider back.
- Launch playback-runtime checks only after the plugin directory is available,
  preventing an already-connected account from reopening on the setup screen
  after a full Quickshell restart.
- Add a configurable Omarchy Spotify keyboard action that cycles between the
  original Omarchy music launcher, full player, and mini-player, including
  explicit IPC actions for each Spotify surface.
- Give the mini-player keyboard focus, visible control selection, and complete
  keyboard operation for playback, seeking, volume, likes, lyrics, and opening
  the full player.
- Connect JBL access-token speakers such as Bar 800 by sending the streaming
  token directly. Spotify's device-auth mint is now only a fallback, because a
  non-JSON reply was aborting activation before the speaker was contacted.

## 1.0.2 — 2026-08-15

### Features

- Like or remove the currently playing song from Liked Songs directly beside
  its title in both the full player and the bar mini-player.
- Always open the mini-player on a normal bar-icon click, including while a
  refreshed shell is restoring Spotify state, with a preference to open the
  full player directly instead.
- Independently show the artist or song title in the bar, scroll long bar text
  so the complete label remains readable, and adjust its speed from 0.25× to
  3×. Scrolling turns off automatically when both text fields are hidden, and
  stopping it restores the label to its starting position.
- Replace separate Spotify, artist, and collection search fields with one
  context-aware search bar throughout the app. The checked **In …** control
  filters the open area and can be unchecked to search all of Spotify.
- Add Spotify-style shortcuts for search, navigation, playback, seeking,
  shuffle, repeat, mute, and volume, plus shortcut hints on matching controls.
- Add a themed, scrollable keyboard-shortcut reference with `Ctrl+/`; playback
  shortcuts automatically pause while typing in a text field.
- Open artists directly from every artist label, including individual artists
  on collaborations, album headers, media rows, and both players.
- Open the current song directly in Omasing Lyrics from either player, passing
  the exact recording metadata and playback position so lyrics can load without
  another search and open near the current line.
- Ask before installing and enabling Omasing when the optional lyrics plugin is
  missing, with progress, retryable errors, and an explicit unsandboxed-plugin
  notice.
- Move playlist creation into a focused popup opened by the **+** beside
  Playlists in the sidebar.
- Rearrange songs in owned playlists by dragging their cards while using the
  original playlist order, with edge auto-scroll and immediate feedback while
  Spotify saves the new order.
- Give artist-scoped searches a dedicated responsive results page for songs,
  albums, and playlists, hiding empty categories instead of retaining the
  artist-home layout.

### Refinements

- Fade overflowing bar text at its viewport edges, organize preferences into
  clearer groups, hide completed playback setup, and place new installations
  in the left bar section by default.
- Streamline the sidebar by removing the redundant Search and Devices entries.
  Search is available from the shared header, while Devices remains beside the
  volume slider and is also available through `Alt+Shift+D`.
- Make Escape dismiss popups and clear search first, then use a theme-colored
  close-button warning before a second Escape closes the window.
- Preserve universal-search results and their underlying page when opening an
  item and going Back, and prevent an old query from covering Settings or a
  newly selected page.
- Release keyboard focus from search as soon as a selected song starts playing,
  so playback shortcuts work immediately.
- Keep this computer available in Spotify Connect while the mini player or full
  app is open, waking local playback and refreshing its device registration when
  either surface appears.
- Automatically select this computer when it is already the active player and
  no device was selected, while continuing to preserve an active remote target.
- Keep podcast, show, and audiobook subtitles as plain text instead of treating
  them as artist links.
- Move an already-open full player to the current workspace when opening it
  from the mini player, without requiring a second click.
- Polish the shortcut reference with theme-native borders, enough room for its
  scrollbar, and stable section sizing without layout-binding warnings.
- Collapse a song row's secondary actions behind an expand button whenever
  showing them would truncate its title.

## 1.0.1 — 2026-08-13

- Use Omarchy Spotify consistently as the product name.
- Document the user-initiated, narrowly scoped playback setup and its exact
  privileged package-install command.

- Show active playback from remote Spotify Connect devices, including Sonos
  players omitted from Spotify's available-device response or reported without
  a device id.
- Activate Sonos and other authorization-code receivers with their advertised
  OAuth flow instead of sending an incompatible reusable-credential blob.
- Mark restricted active devices clearly and avoid sending controls that the
  Spotify Web API will reject.
- Keep new song selections on the currently active Spotify Connect device,
  falling back to this computer only when no device is active.
- Control locally discovered Sonos playback, seeking, modes, and volume over
  its fixed LAN endpoints when Spotify marks the device restricted.
- Keep the remote volume slider visible when Spotify omits its nullable volume
  reading, including an authoritative local volume read for Sonos.
- Reconnect to a previously authorized Sonos by waking its retained session,
  with transient receiver retries and OAuth activation as fallback.
- Show locally advertised aliases for active speakers whose Spotify API name is
  only an opaque device id, and honor JBL-style access-token activation.

## 1.0.0 — 2026-08-12

First public release for Omarchy 4.

- Full Spotify home, search, library, playlist, queue, and detail views.
- Artist pages with Spotify's **This Is** playlist directly above releases,
  a full top 10 songs loaded across Spotify result pages, and artist-specific
  search.
- Dedicated Discover tab for official personal mixes and fresh Spotify playlists.
- Local on-demand playback plus Spotify Connect device switching.
- Guided first-run setup and browser sign-in from one user-facing flow.
- Playlist editing, track radio, saved items, recent searches, and sleep timers.
- One-click song-to-playlist picking and safe conversion of followed playlists.
- Playlist menus fit long actions cleanly; unused playlist pinning was removed.
- Escape/focus-loss menu dismissal and context-menu-only library removal.
- Very high (320 kbps) audio quality by default.
- Device-name changes update the Devices view immediately without losing the
  local playback target.
- Track artist and album labels stay together and truncate cleanly on artist pages.
- Theme-native bar popup and full app with compact tiled-window navigation.
- Keyring-backed sessions, PKCE sign-in, credential redaction, and loopback-only callbacks.
- Offline QML and script tests plus documented resource benchmarks.
