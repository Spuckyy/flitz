-- Polizei im Verkehr: eine Streife ist unterwegs, sieht Verstöße, hält dich an und kontrolliert. Dazu die festen Blitzer.
local D, W, S, K = require("daten"), require("wirtschaft"), require("spiel"), require("konto")
local A, B, O, P = require("karte"), require("fahrstil"), require("plaetze"), require("polizei")
local nav, U = require("nav"), require("sprache")
local C = {lauf = nil, streife = nil}
-- Setzt fahrt.lua: vorher() räumt offene Fragen weg, nachher(was) sagt dem Fahrgast Bescheid, verboten() nimmt dich vom Netz
C.vorher, C.nachher, C.verboten = function() end, function() end, function() end
local STEHT = 1.2
local naechste, ruhe, kontrolle_ruhe = nil, 0, 0

local ECHTE  -- Modellnummern der Beamten des Spiels
local function echte()
  if ECHTE then return ECHTE end
  ECHTE = {}
  for _, k in ipairs({"vb", "vc", "bv", "ca", "ha", "kc", "lc", "lx", "mc", "pg"}) do
    for _, g in ipairs({"m", "f"}) do
      local n = S.modellnummer("s_" .. g .. "_x_" .. k .. "_policeambient_00")
      if n then ECHTE[n] = true end
      S.luft_holen()
    end
  end
  return ECHTE
end
C.aufwaermen = echte

-- Wer von der Polizei dich gerade sieht, oder nil
local function zeuge(auto)
  local s = C.streife
  if s and S.lebt(s.b1) and S.sieht(s.b1, auto, D.POLIZEI.sicht) then return s.b1 end
  local ok, l = pcall(vh.nearby, "ped", S.ort(auto), D.POLIZEI.sicht)
  for _, p in ipairs(ok and l or {}) do
    if ECHTE and ECHTE[vh.model_key(p)] and S.lebt(p) and S.sieht(p, auto, D.POLIZEI.sicht) then return p end
  end
end

-- ---- Die Kontrolle ----
local function frage(l, titel, text, optionen)
  local antwort
  l.frage = {titel = titel, text = text, optionen = optionen}
  local k = {titel = titel, text = text, optionen = optionen, dauer = 25, fn = function(i) antwort = i or 1 end}
  l.karte = k
  A.zeige(k)
  P.bis(27000, function() return antwort or l.abbruch end)
  A.weg(k)
  l.frage, l.karte = nil, nil
  return antwort or 1
end
local function strafe(l, wofuer, cent, punkte)
  cent = math.floor(cent / 100 + .5) * 100
  K.bussgeld(wofuer, cent)
  l.weg = K.punkte(punkte)
  return punkte > 0 and U("%s und %s", W.geld(cent), W.zahl_punkte(punkte)) or W.geld(cent)
end

-- Prüft Fahrer und Papiere. -> Satz, was dabei herauskam
local function papiere(l, auto)
  local e = K.eintrag(auto)
  if S.zustand(auto) < .5 then return U("Ihr Auto ist nicht verkehrssicher. %s.", strafe(l, "Auto nicht verkehrssicher", D.POLIZEI.mangel, 1)) end
  if e and math.min(e.reifen or 100, e.bremsen or 100) < 10 then return U("Reifen oder Bremsen sind abgefahren. %s.", strafe(l, "Abgefahrene Reifen oder Bremsen", D.POLIZEI.mangel, 1)) end
end
local function gespraech(l, auto)
  if S.angetrunken() then
    S.sag("Polizei", "Sie haben getrunken. Der Schein bleibt hier.", 5)
    K.bussgeld("Alkohol am Steuer", D.POLIZEI.alkohol)
    K.s.sperre, l.weg = D.PUNKTE.sperre_s, true
    return U("Alkohol am Steuer: %s, der Schein ist gesperrt.", W.geld(D.POLIZEI.alkohol))
  end
  if not l.grund then
    S.sag("Polizei", "Allgemeine Verkehrskontrolle. Führerschein und Papiere, bitte.", 5)
    vh.wait(4500)
    local mangel = papiere(l, auto)
    S.sag("Polizei", mangel and "Das geht so nicht." or "Alles in Ordnung. Gute Fahrt!", 4)
    return mangel or "Kontrolle bestanden."
  end
  local v = D.VERGEHEN[l.grund]
  S.sag("Polizei", ({rot = "Die Ampel war rot. Schon gesehen, oder?", tempo = "Wissen Sie, wie schnell Sie waren?", gegen = "Falsche Straßenseite. Erklären Sie mir das.",
    gehweg = "Der Gehweg ist für Fußgänger.", fussgaenger = "Sie haben jemanden angefahren!", unfall = "Das hat ganz schön geknallt."})[l.grund], 5)
  local o = {"Zugeben", "Ausreden"}
  if K.s.extras.kamera then o[3] = "Dashcam zeigen" end
  local i = frage(l, "Polizeikontrolle", U("%s: %s", v.name, U("%s und %s", W.geld(v.bussgeld), W.zahl_punkte(v.punkte))), o)
  if l.abbruch then return end
  if i == 2 then
    if math.random() < D.POLIZEI.ausrede + (K.schnitt() > 4.5 and .1 or 0) then
      S.sag("Polizei", "Na gut. Dieses Mal bleibt es bei einer Verwarnung.", 5)
      return "Nur eine Verwarnung."
    end
    S.sag("Polizei", "Die Ausrede höre ich heute zum dritten Mal. Das wird teurer.", 5)
    return U("%s: %s.", v.name, strafe(l, {"Bußgeld: %s", v.name}, v.bussgeld * D.POLIZEI.teurer, v.punkte))
  elseif i == 3 then
    if math.random() < D.POLIZEI.video[l.grund] then
      S.sag("Polizei", "Stimmt, das Video zeigt es. Da war nichts. Gute Fahrt.", 5)
      return "Dein Video hat dich entlastet."
    end
    S.sag("Polizei", "Danke für das Beweisvideo. Gegen Sie.", 5)
  else
    S.sag("Polizei", "Ehrlich ist gut. Zahlen müssen Sie trotzdem.", 5)
  end
  return U("%s: %s.", v.name, strafe(l, {"Bußgeld: %s", v.name}, v.bussgeld, v.punkte))
end

local function stoerung(l)
  if l.abbruch then return true end
  if not S.da(l.wagen) or not S.lebt(l.b1) or not S.da(l.auto) then l.abbruch = "weg" return true end
  if S.gesucht() then l.abbruch = "gesucht" return true end
end
local function geflohen(l)
  l.abbruch = "flucht"
  l.weg = K.punkte(D.POLIZEI.flucht_punkte)
  S.fahndung(1)
  S.hinweis(U("Du bist vor der Kontrolle geflohen: %d Punkte, und jetzt wirst du gesucht.", D.POLIZEI.flucht_punkte), "Polizei")
end

local function szene(l)
  l.text, l.ende = "Polizei: Fahr rechts ran", S.zeit() + D.POLIZEI.halt_s * 1000
  S.versuch("VEHICLE::SET_VEHICLE_SIREN", l.wagen, true)
  A.melde("Die Polizei will dich anhalten. Fahr rechts ran und bleib stehen.")
  C.vorher()
  local neu, steht = 0, nil
  while S.zeit() < l.ende and not stoerung(l) do
    local t = S.zeit()
    if t > neu then
      neu = t + 2500
      nav.drive(l.b1, l.wagen, S.ort(l.auto), {speed = 24, radius = 12, timeout_ms = 6000})
    end
    if S.tempo(l.auto) < STEHT then steht = steht or t else steht = nil end
    if steht and t - steht > 1500 then break end
    vh.wait(200)
  end
  if l.abbruch then return end
  if not steht then return geflohen(l) end

  l.steht, l.text, l.ende = S.zeit(), "Kontrolle: Bleib stehen", nil
  P.bis(8000, function() return S.abstand(S.ort(l.wagen), S.ort(l.auto)) < 22 or stoerung(l) end)
  if l.abbruch then return end
  P.nachruecken(l)
  S.versuch("TASK::TASK_VEHICLE_TEMP_ACTION", l.b1, l.wagen, 27, 3000)  -- anhalten
  vh.wait(800)
  S.aussteigen(l.b1)
  P.bis(4000, function() return not S.sitzt(l.b1, l.wagen) end)
  S.geh_zu(l.b1, S.ich(), 2.2, 1.5)
  local function weg() return S.tempo(l.auto) > 5 and S.abstand(S.ort(l.auto), S.ort(l.b1)) > 25 end
  P.bis(12000, function() return S.abstand(S.ort(l.b1), S.ort(S.ich())) < 4 or weg() or stoerung(l) end)
  if l.abbruch then return end
  if weg() then return geflohen(l) end
  local satz = gespraech(l, l.auto)
  if l.abbruch then return end
  if weg() then return geflohen(l) end
  vh.wait(2500)
  S.hinweis(U(satz) .. (l.weg and " " .. U("Dein Schein ist gesperrt.") or ""), "Polizei")
  l.fertig = true
end

-- grund: das Vergehen oder nil für eine allgemeine Kontrolle
function C.anhalten(auto, grund)
  if C.lauf or P.lauf or S.gesucht() then return false end
  local l = {auto = auto, grund = grund, text = "Polizei", von = S.zeit()}
  C.lauf = l
  vh.after(0, function()
    local s = C.streife
    if s and S.lebt(s.b1) and S.da(s.wagen) and S.abstand(S.ort(s.wagen), S.ort(auto)) < 150 then
      l.wagen, l.b1, l.b2, C.streife = s.wagen, s.b1, s.b2, nil
    end
    local ok, warum = true, nil
    if l.wagen or P.wagen(l, 50, 110) then
      ok, warum = pcall(szene, l)
      if not ok then vh.log(U("Kontrolle: %s", tostring(warum))) end
    end
    if l.karte then A.weg(l.karte) end
    C.lauf = nil
    local t = S.zeit()
    ruhe, naechste = t + D.POLIZEI.pause_s * 1000, nil
    kontrolle_ruhe = t + D.POLIZEI.kontrolle_pause_s * 1000
    K.speichern()
    if not l.geschlossen then
      C.nachher(l.fertig and "fertig" or l.abbruch or "nichts", l, t - l.von)
      if l.weg then C.verboten() end
    end
    if l.abbruch ~= "flucht" and l.abbruch ~= "gesucht" and l.wagen then pcall(P.abfahrt, l) end
    P.raeume(l, 60000)
  end)
  return true
end
function C.abbrechen() if C.lauf then C.lauf.abbruch = C.lauf.abbruch or "ende" end end

-- Ein Verstoß: hat es jemand gesehen?
function C.vergehen(k, auto)
  local e = K.eintrag(auto)
  if e then for teil, n in pairs(D.SCHADEN[k] or {}) do e[teil] = math.max(0, (e[teil] or 100) - n) end end
  K.s.sauber = 0
  if not D.POLIZEI.sieht[k] or C.lauf or S.zeit() < ruhe then return end
  if zeuge(auto) then C.anhalten(auto, k) end
end

-- ---- Feste Blitzer ----
local blitz_ruhe, blitz_pruefen, blitz_nah = 0, 0, nil
-- Blitzerwarner: piept nur, solange du dem Blitzer näher kommst. Die Anzeige dazu malt tacho.lua
local piep_wann = 0
local function warne(n, auto, t)
  local d, v = S.abstand(S.ort(auto), n.p), S.tempo(auto)
  local alt, seit = n.d, n.t
  if not alt or t - seit > 2000 then n.d, n.t = d, t return end
  if t - seit < 350 then return end
  n.d, n.t = d, t
  if v < 3 or (alt - d) / ((t - seit) / 1000) < v * .35 or d > D.WARNER.weit then S.blitzwarnung = nil return end
  S.blitzwarnung = {d = d, schnell = v >= n.limit * D.BLITZER.ab + 1.5, bis = t + 1200}
  if t < piep_wann then return end
  for _, s in ipairs(D.WARNER.stufen) do
    if d < s.ab then piep_wann = t + s.takt_ms break end
  end
  vh.audio.play("piep.wav", {volume = D.WARNER.laut})
end

local function blitzer(auto, t)
  local warner = K.s.extras.warner == true
  if t > blitz_pruefen then
    blitz_pruefen = t + 1500
    local o = O.naechster(S.ort(auto), warner and D.WARNER.weit + 60 or 130, O.blitzer)
    if o ~= (blitz_nah and blitz_nah.o) then blitz_nah = o and {o = o, x = o[3], y = o[4]} or nil end
    if blitz_nah and not blitz_nah.p then
      local p = S.ort(auto)
      local r = S.strasse({x = blitz_nah.x, y = blitz_nah.y, z = p.z}, 90)
      blitz_nah.p, blitz_nah.limit = r and r.pos, r and B.limit(r.pos)
    end
  end
  local n = blitz_nah
  if warner and n and n.p then warne(n, auto, t) else S.blitzwarnung = nil end
  if not n or not n.p or t < blitz_ruhe then return end
  if S.abstand(S.ort(auto), n.p) > D.BLITZER.weit or S.tempo(auto) < n.limit * D.BLITZER.ab + 1.5 then return end
  blitz_ruhe = t + D.BLITZER.pause_s * 1000
  local v = D.VERGEHEN.tempo
  K.bussgeld({"Geblitzt: %s", n.o[1]}, v.bussgeld)
  local weg = K.punkte(v.punkte)
  local neu = true
  for _, b in ipairs(K.s.blitzer) do if b == n.o[1] then neu = false end end
  if neu then table.insert(K.s.blitzer, 1, n.o[1]) end
  S.hinweis(U("Geblitzt bei %s: %.0f statt %.0f km/h. %s und 1 Punkt.", n.o[1], S.tempo(auto) * 3.6, n.limit * 3.6, W.geld(v.bussgeld)), "Flitz")
  if weg then C.verboten() end
end

-- ---- Die Streife, die im Verkehr mitfährt ----
local function streife_los()
  local l = {bis = S.zeit() + 150000, kontrolle = math.random() < D.POLIZEI.kontrolle}
  C.streife = l
  vh.after(0, function()
    if not P.wagen(l, 110, 190) then
      P.raeume(l, 1)
      if C.streife == l then C.streife = nil end
      return
    end
    S.versuch("VEHICLE::SET_VEHICLE_SIREN", l.wagen, false)
    if C.zu then return P.raeume(l, 1) end
    -- Sie fährt dir erst entgegen und dann mit dem Verkehr
    nav.drive(l.b1, l.wagen, S.ort(S.ich()), {speed = 13, radius = 30, timeout_ms = 25000, on_end = function()
      if C.streife == l and S.lebt(l.b1) and S.da(l.wagen) then vh.native("TASK::TASK_VEHICLE_DRIVE_WANDER", l.b1, l.wagen, 13.0, 0x104087, false) end
    end})
  end)
end
local function streife_weg()
  local l = C.streife
  if not l then return end
  C.streife = nil
  P.raeume(l, 1)
end
C.streife_weg = streife_weg

local eigen  -- der Fahrstil-Beobachter, solange gerade kein Fahrgast und kein Essen an Bord ist
-- Alle 200 ms, solange du für Flitz unterwegs bist. beobachtet: ob fahrt.lua oder liefern.lua schon selbst hinschaut
function C.tick(t, auto, beobachtet)
  if not auto then eigen = nil return end
  if not beobachtet then
    if not eigen or eigen.auto ~= auto then eigen = B.neu(auto, t) end
    for _, k in ipairs(B.tick(eigen, t)) do C.vergehen(k, auto) end
  else
    eigen = nil
  end
  blitzer(auto, t)
  local s = C.streife
  if s then
    if s.wagen and s.b1 and not C.lauf then
      if t > s.bis and S.abstand(S.ort(auto), S.da(s.wagen) and S.ort(s.wagen) or S.ort(auto)) > 90 or not S.lebt(s.b1) or not S.da(s.wagen) then
        streife_weg()
        naechste = nil
      elseif s.kontrolle and t > kontrolle_ruhe and t > ruhe and S.sieht(s.b1, auto, 55) then
        s.kontrolle = false
        C.anhalten(auto)
      end
    end
  elseif not C.lauf and not P.lauf then
    local v = D.POLIZEI.takt_s
    naechste = naechste or t + math.random(v[1], v[2]) * 1000
    if t > naechste and not S.gesucht() then
      naechste = nil
      streife_los()
    end
  end
end
function C.zeile(t)
  local l = C.lauf
  if not l then return end
  return l.text, l.ende and U("Noch %d s", math.max(0, (l.ende - t) // 1000)) or l.frage and "Antworte in der App" or "Der Motor bleibt aus", 0xFF8A70FF
end
function C.entladen()
  C.zu = true
  local l = C.lauf
  if l then l.geschlossen, l.abbruch = true, "ende" end
  for _, x in ipairs({l or {}, C.streife or {}}) do for _, e in ipairs({x.b1 or false, x.b2 or false, x.wagen or false}) do if e and S.da(e) then vh.delete_entity(e) end end end
end
return C
