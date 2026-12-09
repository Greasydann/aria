import QtQuick

Item {
  id: root
  property string query: ""
  property bool active: false
  property bool loading: false
  property bool hasMore: false
  property bool blocked: false
  property double cooldownUntil: 0
  property double clock: Date.now()
  readonly property bool waitingForCooldown: cooldownUntil > clock
  property int itemCount: 0
  // Pages fetched per scan episode. The pause is a safety valve for
  // pathological cases, not a feature: a realistic Liked Songs or playlist
  // fits well inside it, so an in-context search reaches every song without
  // anyone pressing "Continue scan". Resume grants a fresh budget.
  property int pageBudget: 200
  property int pagesRequested: 0
  property bool paused: false
  property bool awaitingPage: false
  property int countBeforeRequest: 0
  readonly property bool available: query.trim() !== "" && hasMore
  signal requestNext()

  function reset() {
    pagesRequested = 0
    awaitingPage = false
    paused = false
    schedule()
  }
  function cancel() { paused = true; stepTimer.stop() }
  // A rate-limit cooldown waits out the scan instead of ending it: the
  // cooldown clock restarts scheduling once the window has passed, so a
  // long search still finishes. Only a manual cancel or a real error stops
  // it for good.
  function cooldownWait() {
    clock = Date.now()
    stepTimer.stop()
    cooldownTimer.restart()
  }
  function resume() { pagesRequested = 0; paused = false; schedule() }
  function schedule() {
    if (active && available && !paused && !blocked && !waitingForCooldown) stepTimer.restart()
    else stepTimer.stop()
  }
  function step() {
    if (!active || !available || paused || blocked || waitingForCooldown || loading) return
    if (awaitingPage) {
      awaitingPage = false
      if (itemCount <= countBeforeRequest) { cancel(); return }
    }
    if (pagesRequested >= pageBudget) { cancel(); return }
    countBeforeRequest = itemCount
    awaitingPage = true
    pagesRequested++
    requestNext()
  }
  onQueryChanged: reset()
  onActiveChanged: { if (!active) cancel(); else schedule() }
  onLoadingChanged: if (!loading) schedule()
  onHasMoreChanged: schedule()
  onItemCountChanged: schedule()
  onBlockedChanged: if (blocked) cancel()
  onCooldownUntilChanged: cooldownWait()
  Timer {
    id: cooldownTimer
    interval: 1000
    repeat: true
    running: root.active && root.waitingForCooldown
    onTriggered: {
      root.clock = Date.now()
      if (!root.waitingForCooldown) {
        stop()
        root.schedule()
      }
    }
  }
  Timer { id: stepTimer; interval: 350; onTriggered: root.step() }
}
