import QtQuick
import QtTest

import "../BarIcons.js" as BarIcons

TestCase {
  name: "BarIcons"

  function test_options_have_distinct_labels_and_glyphs() {
    var opts = BarIcons.options()
    verify(opts.length >= 12)
    var labels = {}
    var glyphs = {}
    for (var i = 0; i < opts.length; i++) {
      var opt = opts[i]
      verify(String(opt.label || "").length > 0)
      verify(String(opt.glyph || "").length > 0)
      verify(!labels[opt.label], "duplicate label: " + opt.label)
      verify(!glyphs[opt.glyph], "duplicate glyph: " + opt.glyph)
      labels[opt.label] = true
      glyphs[opt.glyph] = true
    }
  }

  function test_default_is_spotify() {
    compare(BarIcons.DEFAULT_ICON, "Spotify")
    compare(BarIcons.normalizedBarIcon(undefined), "Spotify")
    compare(BarIcons.normalizedBarIcon(null), "Spotify")
    compare(BarIcons.normalizedBarIcon(""), "Spotify")
    compare(BarIcons.normalizedBarIcon("   "), "Spotify")
    compare(BarIcons.normalizedBarIcon("nope"), "Spotify")
  }

  function test_normalizedBarIcon_accepts_known_values_case_insensitively() {
    compare(BarIcons.normalizedBarIcon("Spotify"), "Spotify")
    compare(BarIcons.normalizedBarIcon("spotify"), "Spotify")
    compare(BarIcons.normalizedBarIcon("  HEART  "), "Heart")
    compare(BarIcons.normalizedBarIcon("Music note"), "Music note")
  }

  function test_glyph_returns_matching_glyph_and_falls_back() {
    compare(BarIcons.glyph("Spotify"), "")
    compare(BarIcons.glyph("Heart"), "󰋑")
    compare(BarIcons.glyph("unknown"), "")
    compare(BarIcons.glyph(""), "")
  }

  function test_options_returns_a_copy() {
    var a = BarIcons.options()
    var b = BarIcons.options()
    verify(a !== b)
    compare(a.length, b.length)
    var size = a.length
    a.push({label: "X", glyph: "Y"})
    compare(BarIcons.options().length, size)
  }
}
