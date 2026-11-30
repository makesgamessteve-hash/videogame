-- From the bedroom start, walk forward to the desk: the KITE-16 prompt appears and
-- interacting shows the "booting" message. Run twice to check determinism.
local T = require("lib")

return function()
  local game = require("main")
  local i18n = require("i18n")
  local hud = require("hud")
  i18n.set("en")
  T.wait(2)
  T.shot("bedroom_start")
  T.hold("W", 2.0)
  T.expect(game.player.z < 1.2, "player reached the desk")
  T.expect(game.player.z > 0.7, "desk blocks the player")
  T.expect(game.target and game.target.id == "kite", "looking at the KITE-16")
  T.shot("bedroom_desk")
  -- German prompt
  T.press("F2")
  T.expect(i18n.lang() == "de", "switched to German")
  T.expect(i18n.t(game.target.prompt, { key = "E" }) == "E: KITE-16 benutzen", "German prompt")
  T.wait(2)
  T.shot("bedroom_desk_de")
  T.press("F2")
  T.press("E")
  T.expect(game.mode == "computer", "sitting at the KITE-16")
  T.expect(bs.sound_active() > 0, "boot beep is playing")
  T.wait(2)
  T.shot("kite_desktop")
end
