-- Der Alltag eines Fahrers: Tank und Verschleiß, Müdigkeit, Punkte, Steuern, Vorbestellungen und die Schlange am Flughafen.
local D, W, S, K, A, O, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("karte"), require("plaetze"), require("sprache")
local N, Q = require("abo"), require("versicherung")
local E = {schlange = nil, nah = {}}  -- nah: Tankstelle, Werkstatt oder Café, an dem du gerade stehst
E.arbeitet = function() return false end  -- ob gerade eine Fahrt oder Lieferung läuft, setzt fahrt.lua

local function strom(e) return e.name and D.STROM[e.name:lower():gsub("%s.*", "")] or false end
E.strom = strom
function E.wort(e) return strom(e) and "Akku" or "Tank" end

-- ---- Tanken und Werkstatt ----
function E.tankpreis(e) return math.ceil((100 - (e.tank or 100)) * (strom(e) and D.TANK.strom or D.TANK.preis) / 100) * 100 end
function E.tanken(e, fn)
  K.zahle(E.tankpreis(e), strom(e) and "Laden" or "Tanken", function(ok, warum)
    if ok then e.tank, e.gewarnt = 100, nil K.speichern() end
    fn(ok, ok and (strom(e) and "Der Akku ist voll." or "Der Tank ist voll.") or warum)
  end, true)
end
function E.reparieren(e, teil, fn)
  K.zahle(D.WERKSTATT[teil], teil == "reifen" and "Neue Reifen" or "Neue Bremsen", function(ok, warum)
    if ok then e[teil], e.warnung = 100, nil K.speichern() end
    fn(ok, ok and (teil == "reifen" and "Neue Reifen sind drauf." or "Neue Bremsen sind drin.") or warum)
  end, true)
end
function E.kaffee(fn)
  K.zahle(D.MUEDE.kaffee_preis, "Kaffee", function(ok, warum)
    if ok then
      K.s.muede = math.max(0, K.s.muede - D.MUEDE.kaffee)
      if K.s.muede < 100 then K.s.erschoepft = nil end
      K.speichern()
    end
    fn(ok, ok and "Schon wacher." or warum)
  end, true)
end
-- Zeigt den Weg zum nächsten Ort aus einer Liste
function E.weg_nach(z)
  local p = S.ort(S.ich())
  S.ziel({x = z.x, y = z.y, z = p.z})
  E.marke = {x = z.x, y = z.y}
  return W.strecke(S.abstand(p, z) * 1.3)
end
function E.weg_zu(liste)
  local p = S.ort(S.ich())
  local o = O.naechster(p, 20000, liste)
  if not o then return end
  return E.weg_nach({x = o[#o - 1], y = o[#o]})
end

local letzter_ort, letztes_auto
local function verbrauch(auto, e)
  local p = S.ort(auto)
  local weg = letztes_auto == auto and letzter_ort and S.abstand(p, letzter_ort) or 0
  letzter_ort, letztes_auto = p, auto
  if weg > 200 then return end  -- ein Teleport ist keine Fahrt
  e.tank = math.max(0, (e.tank or 100) - weg / D.TANK.reichweite * 100)
  local ab = weg / D.WERKSTATT.weit * 100
  e.reifen, e.bremsen = math.max(0, (e.reifen or 100) - ab), math.max(0, (e.bremsen or 100) - ab)
  if e.tank <= 0 then
    e.tank = D.TANK.reserve
    if N.hat("panne") then
      N.spart(D.TANK.pannendienst)
      return S.hinweis(U("%s leer. Der Pannendienst hilft dir weiter und ist in deinem Abo enthalten.", E.wort(e)), "Flitz")
    end
    if Q.hat("panne") then return S.hinweis(U("%s leer. Der Pannendienst hilft dir weiter, das zahlt deine Versicherung.", E.wort(e)), "Flitz") end
    K.bussgeld("Pannendienst", D.TANK.pannendienst)
    S.hinweis(U("%s leer. Der Pannendienst hilft dir weiter: %s.", E.wort(e), W.geld(D.TANK.pannendienst)), "Flitz")
  elseif e.tank < D.TANK.warnung and not e.gewarnt then
    e.gewarnt = true
    S.hinweis(U("%s fast leer. In der App unter Auto findest du die nächste Tankstelle.", E.wort(e)), "Flitz")
  end
  if math.min(e.reifen, e.bremsen) < D.WERKSTATT.warnung and not e.warnung then
    e.warnung = true
    S.hinweis(e.reifen < e.bremsen and "Die Reifen sind fast am Ende. Fahr bald in eine Werkstatt." or "Die Bremsen sind fast am Ende. Fahr bald in eine Werkstatt.", "Flitz")
  end
end

-- ---- Vorbestellungen ----
function E.uhrzeit(u) u = u % 24 return ("%02d:%02d"):format(math.floor(u), math.floor(u % 1 * 60)) end
function E.termin_vielleicht(f, klasse)
  if #K.s.termine >= D.TERMIN.max or math.random() >= D.TERMIN.chance then return end
  local p = S.ort(S.ich())
  local von = O.zwischen(p, 300, 1800)
  local nach = von and O.zwischen({x = von[3], y = von[4]}, 800, 3500)
  if not nach then return end
  local h = D.TERMIN.stunden
  local meter = O.weit(nach, {x = von[3], y = von[4]}) * 1.3
  local um = math.ceil((S.uhr() + h[1] + math.random() * (h[2] - h[1])) * 4) / 4
  local z = {n = f.name, m = f.modell, typ = f.typ, um = um, x = von[3], y = von[4], ort = von[1], zx = nach[3], zy = nach[4], ziel = nach[1], viertel = nach[2],
    meter = meter, preis = W.preis(meter, meter / 13 + 30, klasse, D.TERMIN.faktor)}
  table.insert(K.s.termine, z)
  A.melde(U("%s möchte dich vorbestellen: %s Uhr bei %s, %s. Absagen geht in der App unter Fahrten.", z.n, E.uhrzeit(um), z.ort, W.geld(z.preis)))
end
function E.termin_weg(z) for i, o in ipairs(K.s.termine) do if o == z then table.remove(K.s.termine, i) return true end end end
-- Ein Termin beginnt eine Stunde vorher und verfällt kurz danach
function E.termin_reif(z) local d = z.um - S.uhr() return d <= 1 and d >= -D.TERMIN.kulanz end
local function termine()
  local u = S.uhr()
  for i = #K.s.termine, 1, -1 do
    local z = K.s.termine[i]
    if u > z.um + D.TERMIN.kulanz then
      table.remove(K.s.termine, i)
      K.bewertet(1, z.n, "versetzt")
      A.melde(U("Du hast den Termin mit %s verpasst: ein Stern.", z.n))
      K.speichern()
    elseif not z.erinnert and z.um - u <= 1 then
      z.erinnert = true
      A.melde(U("Um %s Uhr wartet %s bei %s. Starte die Fahrt in der App.", E.uhrzeit(z.um), z.n, z.ort))
    end
  end
end

-- ---- Flughafen ----
function E.am_flughafen(p) return S.abstand(p, D.FLUGHAFEN) < D.FLUGHAFEN.naehe end
-- -> true, wenn du gerade an der Reihe bist
function E.schlange_tick(t, p, steht)
  if not E.am_flughafen(p) then E.schlange = nil return false end
  local s = E.schlange
  if not s then
    if not steht then return false end
    s = {vor = math.random(D.FLUGHAFEN.vor[1], D.FLUGHAFEN.vor[2]), naechster = t + math.random(D.FLUGHAFEN.takt_s[1], D.FLUGHAFEN.takt_s[2]) * 1000}
    E.schlange = s
  end
  if t < s.naechster then return false end
  s.naechster = t + math.random(D.FLUGHAFEN.takt_s[1], D.FLUGHAFEN.takt_s[2]) * 1000
  if s.vor > 0 then s.vor = s.vor - 1 return false end
  return true
end

-- ---- Steuern ----
local function steuer()
  local w, tag = K.s.woche, S.tag()
  if not w.start or tag < w.start or tag > w.start + 60 then K.s.woche = {start = tag, umsatz = w.umsatz or 0, ausgaben = K.s.ausgaben} return end
  if tag - w.start < D.STEUER.tage then return end
  local gewinn = math.max(0, (w.umsatz or 0) - math.max(0, K.s.ausgaben - (w.ausgaben or 0)))
  local cent = math.floor(gewinn * D.STEUER.satz / 100) * 100
  if cent > 0 then
    K.bussgeld("Steuern der Woche", cent)
    A.melde(U("Die Woche ist um. Auf %s Gewinn zahlst du %s Steuern.", W.geld(gewinn), W.geld(cent)))
  end
  K.s.woche = {start = tag, umsatz = 0, ausgaben = K.s.ausgaben}
  K.speichern()
end

-- ---- Müdigkeit ----
function E.anstrengend(n)
  local vor = K.s.muede
  K.s.muede = math.min(100, vor + n)
  if K.s.muede >= 100 then K.s.erschoepft = true
  elseif vor < D.MUEDE.warnung and K.s.muede >= D.MUEDE.warnung then S.hinweis("Du wirst müde. Mach bald Pause, Fahrgäste merken das.", "Flitz") end
end

-- Nach jeder Fahrt: Fahren ohne Fehler baut Punkte ab
function E.nach_fahrt(f, r, klasse)
  E.anstrengend(D.MUEDE.fahrt)
  if r.art == "ok" and not next(f.vergehen) then
    K.s.sauber = K.s.sauber + 1
    if K.s.sauber >= D.PUNKTE.sauber then
      K.s.sauber = 0
      K.s.punkte = math.max(0, K.s.punkte - 1)
    end
  end
  if r.art == "ok" and (r.sterne or 0) >= 4 and not f.termin and (f.typ == "normal" or f.typ == "eilig" or f.typ == "tourist") then E.termin_vielleicht(f, klasse) end
end

local zuletzt, uhr
-- Alle zwei Sekunden
function E.tick(online)
  local t, u = S.zeit(), S.uhr()
  local s = zuletzt and math.max(0, math.min(5, (t - zuletzt) / 1000)) or 0
  local geschlafen = uhr and u - uhr > 3 and u - uhr < 72
  zuletzt, uhr = t, u
  if K.s.sperre > 0 then
    K.s.sperre = math.max(0, K.s.sperre - s)
    if K.s.sperre <= 0 then
      K.s.punkte = math.min(K.s.punkte, D.PUNKTE.danach)
      A.melde(U("Dein Schein ist wieder frei. Deine Punkte: %d.", K.s.punkte))
      K.speichern()
    end
  end
  if geschlafen then K.s.muede, K.s.erschoepft = 0, nil
  elseif not online and not E.arbeitet() then
    K.s.muede = math.max(0, K.s.muede - D.MUEDE.pause * s / 2)
    if K.s.muede < D.MUEDE.wieder then K.s.erschoepft = nil end
  end
  termine()
  steuer()
  local auto, p = S.auto(), S.ort(S.ich())
  local e = auto and K.eintrag(auto)
  if e then verbrauch(auto, e) else letzter_ort = nil end
  E.nah = {}
  if not auto or S.tempo(auto) < 1.2 then
    if e then
      E.nah.tanken = O.naechster(p, D.TANK.naehe, O.tanken)
      E.nah.werkstatt = O.naechster(p, D.WERKSTATT.naehe, O.werkstatt)
    end
    E.nah.kaffee = K.s.muede > 20 and O.naechster(p, 30, O.kueche) or nil
  end
  if E.marke and S.abstand(p, E.marke) < 30 then
    E.marke = nil
    if not E.arbeitet() then S.ziel_weg() end
  end
end
return E
