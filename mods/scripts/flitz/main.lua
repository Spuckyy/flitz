-- Flitz: ein Fahrdienst mit eigener App, Zulassung, Fahrgästen, Polizei und Bewertungen.
math.randomseed(vh.ticks())
local S, K, A, F = require("spiel"), require("konto"), require("karte"), require("fahrt")
local H, V, E, C, U = require("handy"), require("flotte"), require("alltag"), require("streife"), require("sprache")
local M, L, Y, J = require("markt"), require("liefern"), require("tacho"), require("miete")
local I, R, T = require("firma"), require("abend"), require("tempomat")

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
  if S.ich() then T.tick() Y.tick(F.online or F.f ~= nil or L.l ~= nil) else Y.zeigt = false end
end)
-- Was nur etwa alle zwei Sekunden nötig ist, reihum: nie zwei davon im selben Bild
local REIHUM = {
  function() U.pruefe() S.aufraeumen() end,
  function() S.miss("Flotte", V.tick) end,
  function() S.miss("Alltag", E.tick, F.online) end,
  function() S.miss("Markt", M.tick, F.online, F.f ~= nil or L.l ~= nil) end,
  function() S.miss("Mietwagen", J.tick, F.online) end,
  function()
    local aktiv = F.online or F.f ~= nil or L.l ~= nil
    S.miss("Großer Abend", R.tick, aktiv)
    if aktiv then I.tag() end
  end,
}
local dran = 0
vh.every(2000 // #REIHUM, function()
  if not S.ich() then return end
  dran = dran % #REIHUM + 1
  REIHUM[dran]()
end)
vh.after(3000, K.frag_geld)
-- Die erste Frage nach einem Kennzeichen kostet einmal rund 40 ms. Lieber jetzt an irgendeinem Auto als beim ersten Einsteigen
vh.after(2000, function()
  while not H.bereit do vh.wait(200) end
  S.bilder_warten(40)
  for _ = 1, 20 do
    local ich = S.ich()
    local ok, l = pcall(vh.nearby, "vehicle", ich and S.ort(ich) or {x = 0, y = 0, z = 0}, 150)
    if ok and l and l[1] then return S.kennzeichen(l[1]) end
    vh.wait(500)
  end
end)
-- Damit man nachsehen kann, was Flitz wirklich kostet: eine Minute messen, wenn das Laden vorbei ist
vh.after(30000, function()
  local function miss(wann)
    vh.perf("reset")
    vh.wait(60000)
    local schnitt, spitze = vh.perf()
    if schnitt then vh.log(U("Flitz braucht im Schnitt %.2f ms je Bild, höchstens %.1f ms", schnitt, spitze or 0) .. " (" .. U(wann) .. ")") end
  end
  miss(F.online and "online" or "offline")
  while not F.online do vh.wait(5000) end
  miss("online")
end)
-- Die Modelle der Fahrgäste schon jetzt nachschlagen, eins nach dem anderen, damit später nichts ruckelt. Nur beim ersten Mal,
-- danach stehen die Nummern im Speicher
vh.after(5000, function()
  local D = require("daten")
  local function hol(name)
    local bekannt = S.modell_bekannt(name)
    S.modellnummer(name)
    if not bekannt then vh.wait(120) end
  end
  for _, t in ipairs(D.REIHE) do for _, m in ipairs(D.TYPEN[t].modelle) do hol(m[1]) end end
  for _, a in ipairs(D.MIETE.arten) do for _, n in ipairs(a.modelle) do hol(n) end end
  for n in pairs(D.BLACK.modelle) do hol(n) end
  for _, m in ipairs({D.STREIFE.auto, D.STREIFE.beamte[1], D.STREIFE.beamte[2]}) do hol(m) end
  C.aufwaermen()
  S.modelle_merken()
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
  S.modelle_merken()
  K.speichern()
end)
vh.log(U("Flitz %s ist da. Handy-App oder Bild auf.", vh.mod.version))
