// Steam's Exit button kills the app, which the game would report as a crash:
// a popup a controller can't dismiss, and reduced graphics from then on.
if (location.protocol === "app:") {
  try { localStorage.removeItem("rbc27-crash-hb"); } catch {}
}
