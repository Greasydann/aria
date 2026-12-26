import QtQuick
import Quickshell.Io

// Prepares Spotify's official Soloist receiver so a standard installation can
// play on this computer. The mechanical parts (downloading the official build,
// writing the launcher and unit, storing the API key, starting the daemon)
// run through scripts/soloist-setup.sh; the only steps that need the user are
// pasting the API key and picking Aria in a Spotify app, which the Settings
// page guides. An existing Soloist setup is adopted, never overwritten.
Item {
  id: root

  visible: false
  required property string pluginDir
  // Where the receiver binary lives (or should be installed): the resolved
  // soloistBin setting.
  property string soloistBin: ""
  property bool checked: false
  property string binState: "unknown" // ok | missing | expired
  property bool keySaved: false
  property bool unitEnabled: false
  property bool daemonRunning: false
  property string loginState: "unknown" // yes | no | unknown
  property bool installing: false
  property bool savingKey: false
  property bool pairing: false
  // Smoke tests and guests run with this off so a host without Soloist never
  // triggers a real CDN download from a test run.
  property bool autoInstall: true
  property string lastError: ""
  // Soloist's stored credential exists but a stopped daemon cannot prove it,
  // so the player remembers the successful save until the status agrees.
  property bool keyJustSaved: false
  readonly property bool binReady: checked && binState === "ok"
  readonly property bool keyReady: binReady && (keySaved || keyJustSaved)
  readonly property bool needsInstall: checked && !binReady && !installing
  readonly property bool needsKey: binReady && !keyReady && !savingKey
  readonly property bool ready: keyReady && loginState === "yes"

  signal changed()

  function applyStatusText(text) {
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
      var eq = line.indexOf("=")
      if (eq <= 0) continue
      var key = line.slice(0, eq)
      var value = line.slice(eq + 1).trim()
      if (key === "bin" && ["ok", "missing", "expired"].indexOf(value) >= 0)
        root.binState = value
      else if (key === "key")
        root.keySaved = value === "saved"
      else if (key === "unit")
        root.unitEnabled = value === "enabled"
      else if (key === "daemon")
        root.daemonRunning = value === "running"
      else if (key === "login" && ["yes", "no", "unknown"].indexOf(value) >= 0)
        root.loginState = value
    }
    root.checked = true
    if (root.binState === "ok") root.keyJustSaved = root.keyJustSaved && !root.keySaved
    if (root.pendingAutoInstall) {
      root.pendingAutoInstall = false
      if (root.autoInstall && !root.binReady) root.install()
    }
    root.changed()
  }

  function refresh() {
    if (statusProcess.running) return
    lastError = ""
    statusProcess.running = true
  }

  function ensureReady() {
    // Startup path: report the state once, then install what is missing or
    // expired without asking. The key and pairing steps stay user-guided.
    pendingAutoInstall = true
    refresh()
  }

  function install() {
    if (installing || !pluginDir) return
    installing = true
    lastError = ""
    installProcess.command = [pluginDir + "/scripts/soloist-setup.sh", "install", "--bin", soloistBin]
    installProcess.running = true
  }

  function saveKey(key, callback) {
    if (savingKey) return
    savingKey = true
    lastError = ""
    saveKeyCallback = callback || null
    saveKeyProcess.command = [pluginDir + "/scripts/soloist-setup.sh", "save-key", "--bin", soloistBin]
    saveKeyProcess.running = true
    // Write after the process has opened its stdin.
    Qt.callLater(function() {
      if (saveKeyProcess.running) saveKeyProcess.write(String(key) + "\n")
    })
  }

  function pair() {
    // Stops the receiver, runs the official pairing (the user picks Aria in
    // any Spotify app's device list), then starts the receiver again.
    if (pairing || !pluginDir) return
    pairing = true
    lastError = ""
    pairProcess.command = [pluginDir + "/scripts/soloist-setup.sh", "pair", "--bin", soloistBin]
    pairProcess.running = true
  }

  property var saveKeyCallback: null
  // Set by ensureReady(): the first status report may trigger one automatic
  // install of a missing or expired build. Later refreshes never re-download
  // on their own; a failed download is retried from Settings.
  property bool pendingAutoInstall: false

  function parseAndReport(text) {
    applyStatusText(text)
  }

  Process {
    id: statusProcess
    command: root.pluginDir ? [root.pluginDir + "/scripts/soloist-setup.sh", "status", "--bin", root.soloistBin] : []
    stdout: StdioCollector { id: statusStdout; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: (code, status) => {
      if (code === 0) root.applyStatusText(statusStdout.text)
      else root.lastError = "Could not check the Soloist receiver"
    }
  }

  Process {
    id: installProcess
    stdout: StdioCollector { id: installStdout; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: (code, status) => {
      root.installing = false
      if (code === 0) root.applyStatusText(installStdout.text)
      else root.lastError = "Installing the Soloist receiver failed. Check the connection and retry from Settings."
      root.changed()
    }
  }

  Process {
    id: saveKeyProcess
    stdinEnabled: true
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: (code, status) => {
      root.savingKey = false
      if (code === 0) {
        root.keyJustSaved = true
        root.lastError = ""
        root.refresh()
      } else {
        root.lastError = "Spotify rejected that API key. Copy it again from the dashboard page."
      }
      if (root.saveKeyCallback) {
        var callback = root.saveKeyCallback
        root.saveKeyCallback = null
        callback(code === 0)
      }
      root.changed()
    }
  }

  Process {
    id: pairProcess
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: (code, status) => {
      root.pairing = false
      if (code === 0) {
        root.lastError = ""
        root.refresh()
      } else {
        root.lastError = "Pairing did not finish. Pick Aria in a Spotify app's device list while pairing runs."
      }
      root.changed()
    }
  }
}
