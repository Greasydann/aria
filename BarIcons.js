.pragma library

// Monochrome glyphs from the Material Design Icons and Font Awesome sets
// bundled in the shell's Nerd Font. Keeping the catalog in one plain JS module
// lets the bar widget, the full player's brand mark and Settings share one
// source of truth, and lets qmltestrunner cover it without Quickshell.
var OPTIONS = [
  { label: "Spotify", glyph: "" },     // Font Awesome spotify brand (default)
  { label: "Music note", glyph: "󰎇" },  // mdi-music-note
  { label: "Headphones", glyph: "󰋋" },  // mdi-headphones
  { label: "Disc", glyph: "󰗮" },        // mdi-disc
  { label: "Waveform", glyph: "󱑽" },    // mdi-waveform
  { label: "Play", glyph: "󰐊" },        // mdi-play
  { label: "Star", glyph: "󰓎" },        // mdi-star
  { label: "Heart", glyph: "󰋑" },       // mdi-heart
  { label: "Flame", glyph: "󰈸" },       // mdi-fire
  { label: "Bolt", glyph: "󰶳" },        // mdi-bolt
  { label: "Moon", glyph: "󰽢" },        // mdi-moon-full
  { label: "Sparkle", glyph: "󰫢" },  // mdi-star-four-points
  { label: "Piano", glyph: "󰙽" }, // mdi-piano
  { label: "Guitar", glyph: "󰝱" }, // mdi-guitar-acoustic
  { label: "Radio", glyph: "󰐹" }, // mdi-radio
  { label: "Cassette", glyph: "󰧔" }, // mdi-cassette
  { label: "Boombox", glyph: "󰗜" }, // mdi-boombox
  { label: "Speaker", glyph: "󰓃" }, // mdi-speaker
  { label: "Sun", glyph: "󰖙" }, // mdi-weather-sunny
  { label: "Cloud", glyph: "󰅟" }, // mdi-cloud
  { label: "Snowflake", glyph: "󰜗" }, // mdi-snowflake
  { label: "Leaf", glyph: "󰌪" }, // mdi-leaf
  { label: "Flower", glyph: "󰉊" }, // mdi-flower
  { label: "Rocket", glyph: "󰑣" }, // mdi-rocket
  { label: "Ghost", glyph: "󰊠" }, // mdi-ghost
  { label: "Diamond", glyph: "󰮊" }, // mdi-diamond
  { label: "Coffee", glyph: "󰅶" }, // mdi-coffee
  { label: "Gamepad", glyph: "󰊗" }, // mdi-gamepad-variant
  { label: "Crown", glyph: "󰆥" }, // mdi-crown
  { label: "Cat", glyph: "󰄛" } // mdi-cat
]

var DEFAULT_ICON = "Spotify"

function normalizedBarIcon(value) {
  var wanted = String(value || "").trim().toLowerCase()
  for (var i = 0; i < OPTIONS.length; i++) {
    if (OPTIONS[i].label.toLowerCase() === wanted) return OPTIONS[i].label
  }
  return DEFAULT_ICON
}

function glyph(value) {
  var key = normalizedBarIcon(value)
  for (var i = 0; i < OPTIONS.length; i++) {
    if (OPTIONS[i].label === key) return OPTIONS[i].glyph
  }
  return OPTIONS[0].glyph
}

function options() {
  return OPTIONS.slice()
}
