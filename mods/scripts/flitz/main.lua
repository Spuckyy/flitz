-- Flitz: ein Fahrdienst mit eigener App, Zulassung, Fahrgästen, Polizei und Bewertungen.
math.randomseed(vh.ticks())
local S, K, A, F = require("spiel"), require("konto"), require("karte"), require("fahrt")
local H, V, E, C, U = require("handy"), require("flotte"), require("alltag"), require("streife"), require("sprache")
local M, L, Y, J = require("markt"), require("liefern"), require("tacho"), require("miete")

U.pruefe()

H.start()
A.melde, V.nach = H.nachricht, F.folgen

-- Die einzige eigene Taste, falls sich das Handy gerade nicht herausholen lässt
local _, belegt = vh.input_claim({0x21}, "Flitz-App ohne Handy")
if belegt and belegt ~= "" and not belegt:find(vh.mod.name, 1, true) then  -- nach dem Neuladen meldet sich noch der eigene alte Anspruch
  vh.log(U("Bild auf gehört schon %s, die App geht nur auf dem Handy", belegt))
else
  vh.hotkey("PAGEUP", H.tafel)
end

vh.every(200, function()
  if not S.ich() then return end
  S.miss("Fahrt", F.tick)
end)
vh.every(100, function()
  if S.ich() then Y.tick(F.online or F.f ~= nil or L.l ~= nil) else Y.zeigt = false end
end)
vh.every(2000, function()
  if not S.ich() then return end
  U.pruefe()
  S.aufraeumen()
  V.tick()
  S.miss("Alltag", E.tick, F.online)
  S.miss("Markt", M.tick, F.online, F.f ~= nil or L.l ~= nil)
  S.miss("Mietwagen", J.tick, F.online)
end)
vh.after(3000, K.frag_geld)
-- Die Modelle der Fahrgäste schon jetzt nachschlagen, eins nach dem anderen, damit später nichts ruckelt
vh.after(5000, function()
  local D = require("daten")
  for _, t in ipairs(D.REIHE) do for _, m in ipairs(D.TYPEN[t].modelle) do S.modellnummer(m[1]) vh.wait(120) end end
  for _, a in ipairs(D.MIETE.arten) do for _, n in ipairs(a.modelle) do S.modellnummer(n) vh.wait(120) end end
  for n in pairs(D.BLACK.modelle) do S.modellnummer(n) vh.wait(120) end
  for _, m in ipairs({D.STREIFE.auto, D.STREIFE.beamte[1], D.STREIFE.beamte[2]}) do S.modellnummer(m) vh.wait(120) end
  C.aufwaermen()
end)

vh.on_frame(function()
  F.bild()
  H.bild()
  A.bild(H.offen ~= nil)
  Y.bild(H.offen ~= nil or H.handy_auf)
end)

vh.on("player_died", function() F.stopp("Du warst im Krankenhaus. Geh wieder online, wenn es dir besser geht.") end)
vh.on("mission_started", function() F.stopp("Eine Mission läuft. Flitz macht Pause.") end)

vh.on_unload(function()
  F.entladen()
  J.entladen()
  S.aufraeumen(true)
  K.speichern()
end)
vh.log(U("Flitz %s ist da. Handy-App oder Bild auf.", vh.mod.version))
