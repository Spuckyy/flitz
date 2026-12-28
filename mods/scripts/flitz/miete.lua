-- Mietwagen von Flitz: ein Auto je Spieltag, an dem du fährst. Es steht als Eintrag mit miete = true in K.s.autos.
local D, W, S, K, A, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("karte"), require("sprache")
local E, Q = require("alltag"), require("versicherung")
local J = {auto = nil, kommt = false}  -- auto: der Wagen in der Welt, solange es ihn gibt

function J.art(id) for _, a in ipairs(D.MIETE.arten) do if a.id == id then return a end end end
function J.eintrag() for i, e in ipairs(K.s.autos) do if e.miete then return e, i end end end
local function modell(art)
  for _, n in ipairs(art.modelle) do
    local k = S.modellnummer(n)
    if k then return k, n end
  end
end

-- Stellt den Wagen an die Straße in deiner Nähe. danach(ok)
local function hinstellen(m, danach)
  J.kommt = true
  vh.after(0, function()
    local ich = S.ort(S.ich())
    local r = S.strasse_um(ich, 12, 45, 14) or S.strasse_um(ich, 30, 120, 10)
    local k = S.modellnummer(m.name)
    local a = r and k and vh.spawn_vehicle(k, r.pos, r.heading)
    if r and k and not a then S.modell_fraglich(m.name) end
    if a then
      vh.entity_owner(a, "Flitz")
      vh.vehicle_plate_set(a, m.schild)  -- geht nur sofort, eine Sekunde später zeichnet das Spiel ein eigenes
      S.eigenes_auto(a)
      J.auto = a
    end
    J.kommt = false
    danach(a ~= nil and a ~= false, a, r and r.pos)
  end)
end
local function zeig_weg(p)
  if not E.arbeitet() then
    J.marke = true
    S.ziel(p, "friendly")
  end
end
local function weg_damit()
  local a = J.auto
  J.auto = nil
  if J.marke then J.marke = nil S.ziel_weg() end
  if a and S.da(a) and S.auto() ~= a then S.vergiss(a, 20000) end
end
local function beende()
  local _, i = J.eintrag()
  if i then table.remove(K.s.autos, i) end
  K.s.miete = false
  weg_damit()
  K.speichern()
end

function J.nimm(id, fn)
  local art = J.art(id)
  if J.kommt then return end
  if K.s.miete then return fn(false, "Gib erst deinen Mietwagen zurück.") end
  if not K.s.schein then return fn(false, "Dafür brauchst du erst den Schein.") end
  if E.arbeitet() then return fn(false, "Bring erst zu Ende, was gerade läuft.") end
  if K.s.guthaben < art.preis then return K.zahle(art.preis, "Mietwagen", fn) end  -- sagt, wie viel fehlt
  local _, name = modell(art)
  if not name then return fn(false, "Gerade ist kein Mietwagen frei.") end
  local m = {id = id, name = name, schild = ("FLITZ%03d"):format(math.random(100, 999)), datum = S.datum(), z = 1}
  hinstellen(m, function(ok, a, p)
    if not ok then return fn(false, "Hier kommt der Mietwagen nicht hin. Geh näher an eine Straße.") end
    K.zahle(art.preis, "Mietwagen", function(bezahlt, warum)
      if not bezahlt then weg_damit() return fn(false, warum) end
      local schluessel, schoen, klasse = S.modell(a)
      K.s.miete = m
      table.insert(K.s.autos, 1, {modell = schluessel, name = schoen, klasse = klasse, schild = m.schild, hu = 99, dreckig = false, fahrten = 0, miete = true})
      K.speichern()
      zeig_weg(p)
      fn(true, U("Dein %s steht %s entfernt.", schoen, W.strecke(S.abstand(S.ort(S.ich()), p))))
      vh.wait(1500)
      local e = J.eintrag()
      if e and S.da(a) then e.schild = S.kennzeichen(a) or e.schild end
    end)
  end)
end

-- Der Wagen ist weit weg oder nach dem Laden verschwunden: er kommt noch mal
function J.fehlt() return not (J.auto and S.da(J.auto)) end
function J.bringen(fn)
  local m = K.s.miete
  if not m or J.kommt then return end
  if E.arbeitet() then return fn(false, "Bring erst zu Ende, was gerade läuft.") end
  if S.auto() and S.auto() == J.auto then return fn(false, "Du sitzt schon drin.") end
  local preis = J.fehlt() and 0 or D.MIETE.bringen
  if K.s.guthaben < preis then return K.zahle(preis, "Mietwagen gebracht", fn) end
  local alt = J.auto
  hinstellen(m, function(ok, a, p)
    if not ok then J.auto = alt return fn(false, "Hier kommt der Mietwagen nicht hin. Geh näher an eine Straße.") end
    if alt and S.da(alt) then S.vergiss(alt, 1) end
    if preis > 0 then K.zahle(preis, "Mietwagen gebracht", function() end) end
    zeig_weg(p)
    fn(true, U("Dein Mietwagen steht %s entfernt.", W.strecke(S.abstand(S.ort(S.ich()), p))))
    vh.wait(1500)
    local e = J.eintrag()
    if e and S.da(a) then e.schild = S.kennzeichen(a) or e.schild end
  end)
end

function J.schaden()
  local m = K.s.miete
  return m and math.floor(math.max(0, .95 - (m.z or 1)) * D.MIETE.schaden / 100 + .5) * 100 or 0
end
local function merke_zustand()
  local m = K.s.miete
  if m and J.auto and S.da(J.auto) then m.z = S.zustand(J.auto) end
end
function J.zurueck(fn)
  if not K.s.miete then return end
  if E.arbeitet() then return fn(false, "Bring erst zu Ende, was gerade läuft.") end
  merke_zustand()
  local ganz = J.schaden()
  local cent = Q.melde(ganz)
  if cent > 0 then K.bussgeld("Schaden am Mietwagen", cent) end
  beende()
  fn(true, cent > 0 and U("Zurückgegeben. Der Schaden kostet %s.", W.geld(cent)) or ganz > 0 and "Zurückgegeben. Den Schaden zahlt deine Versicherung." or "Zurückgegeben. Danke!")
end

-- Ein neuer Spieltag, an dem du fährst, kostet wieder Miete
function J.tag()
  local m, heute = K.s.miete, S.datum()
  if not m or m.datum == heute or E.arbeitet() then return end
  local art = J.art(m.id)
  if not art or K.s.guthaben < art.preis then
    beende()
    return A.melde("Dein Guthaben reicht nicht mehr für den Mietwagen. Flitz hat ihn abgeholt.")
  end
  m.datum = heute
  K.bussgeld("Mietwagen", art.preis)
  local e = J.eintrag()
  if e then e.reifen, e.bremsen = 100, 100 end  -- den Verschleiß zahlt Flitz
  K.speichern()
end

-- Alle zwei Sekunden
function J.tick(online)
  if not K.s.miete then
    if J.auto and not J.kommt then weg_damit() end
    return
  end
  if J.kommt then return end
  if not J.eintrag() then return beende() end  -- Rauswurf oder Neuanfang
  if online then J.tag() end
  if not K.s.miete then return end
  merke_zustand()
  if J.marke and S.auto() == J.auto then
    J.marke = nil
    if not E.arbeitet() then S.ziel_weg() end
  end
end
function J.entladen()
  if J.auto and S.da(J.auto) and S.auto() ~= J.auto then vh.delete_entity(J.auto) end
end
return J
