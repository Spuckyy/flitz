-- Eine Fahrt von der Bestellung bis zur Bewertung.
local D, W, S, K, A, P = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("karte"), require("polizei")
local B, O, G, T, X, L = require("fahrstil"), require("plaetze"), require("gaeste"), require("ziele"), require("faelle"), require("liefern")
local C, E, U, N, M = require("streife"), require("alltag"), require("sprache"), require("abo"), require("markt")
local Y, J = require("tacho"), require("miete")
local Q, R = require("versicherung"), require("abend")
local F = {online = false, angebot = nil, f = nil, grund = nil}
local naechstes = 0        -- wann die nächste Bestellung kommt
local STEHT = 1.2          -- langsamer als das zählt als angehalten, m/s

local function sagt(f, art, s)
  local l = D.SPRUCH[art]
  if l and not l[1] then l = l[f.typ] or l.normal end
  if not l then return end
  local t = U(S.wahl(l))
  if t:find("%s", 1, true) then t = t:format(f.name) end
  S.sag(f.name, t, s)
end
local function hinweis(t) S.hinweis(t, "Flitz") end

-- ---- Online und Bestellungen ----
function F.lage()
  local stunde = S.stunde()
  local n = W.nachfrage(stunde, S.wochentag(), S.regen())
  return n, W.aufschlag(n)
end
local function plane()
  local n = W.nachfrage(S.stunde(), S.wochentag(), false)
  local gut = W.grenze(K.schnitt() - 3.5, .3, 1.4)
  naechstes = S.zeit() + (12 + math.random() * 30) * 1000 / (n + .35) / gut / (N.hat("schneller") or 1) / R.schneller()
end
function F.geh_online()
  local warum = K.einwand(S.auto())
  if warum then return hinweis(warum) end
  J.tag()
  warum = K.einwand(S.auto())  -- vielleicht war das Geld für den Mietwagen weg
  if warum then return hinweis(warum) end
  N.tag()
  Q.tag()
  F.online = true
  naechstes = S.zeit() + math.random(4, 10) * 1000
end
function F.geh_offline(warum)
  if F.online and warum then hinweis(warum) end
  F.online = false
  if F.angebot then
    A.weg(F.angebot.karte)
    F.angebot = nil
  end
end

local function ziel_ab(p)
  return math.random() < .15 and O.zwischen(p, 2600, 6500) or O.zwischen(p, 600, 2600) or O.zwischen(p, 2600, 6500)
end

-- Legt eine Bestellung in die App und zeigt sie an
local function biete(a, titel)
  a.bis = S.zeit() + D.ANGEBOT_S * 1000
  F.angebot = a
  if M.nimmt_an(a) then
    A.melde(U("Automatisch angenommen: %s nach %s, %s.", a.name, a.zielname, W.geld(a.summe or a.preis)))
    F.annehmen()
    return true
  end
  a.karte = {titel = U("%s: %s", titel, W.geld(a.summe or a.preis)) .. (a.aufschlag > 1 and "  " .. U("(%s-fach)", W.sterne(a.aufschlag)) or ""),
    text = U("%s, %s Sterne, nach %s, %s", a.name, W.sterne(a.sterne), a.zielname, W.strecke(a.meter)),
    optionen = {"Annehmen", "Ablehnen"}, dauer = D.ANGEBOT_S,
    fn = function(i) if F.angebot == a then if i == 1 then F.annehmen() else F.ablehnen() end end end}
  A.zeige(a.karte)
  return true
end
local function frei(auto) return not (F.f or F.angebot or L.l) and S.auto() == auto end

function F.essen_angebot()
  local auto = S.auto()
  local _, auf = F.lage()
  local eil = K.s.modus == "eil"
  local a = (eil and L.suche_eil or L.suche)(S.ort(S.ich()), auf)
  if not a or not frei(auto) then return false end
  return biete(a, eil and "Eilkurier" or "Essen ausliefern")
end

-- Wer bestellt: jemand Neues, aber niemand von der Sperrliste
local function jemand(typ)
  local t = D.TYPEN[typ]
  local n, m
  for _ = 1, 12 do
    local w = S.wahl(t.modelle)
    n, m = S.wahl(D.NAMEN[w[2]]), w[1]
    if not G.ist_gesperrt(n, m) then break end
  end
  return {typ = typ, name = n, modell = m, sterne = W.grenze(t.sterne + (math.random() - .5) * .5, 1, 5)}
end

-- extra: "halt", "geteilt", "stamm" oder nil. Ohne typ und extra entscheidet der Zufall
function F.neues_angebot(typ, extra)
  local ich = S.ort(S.ich())
  local flug = extra == "flughafen"
  -- Beim Großen Abend geht es zum Ort hin, von dort weg oder erst mal näher heran
  local abend = not typ and not extra and R.auftrag(ich) or nil
  local dort = abend and {x = abend.e.x, y = abend.e.y, z = ich.z}
  if abend then typ = abend.typ end
  local r = flug and S.strasse_um(ich, 20, 100, 14) or abend and abend.wie == "weg" and S.strasse_um(dort, 20, 220, 14) or S.strasse_um(ich, 140, 420, 14) or S.strasse_um(ich, 60, 200, 8)
  if not r then return false end
  if flug then typ = S.wahl({"tourist", "tourist", "eilig", "normal"}) end
  local ziel = flug and O.zwischen(r.pos, 2600, 6500) or abend and abend.wie == "hin" and {abend.e.n, abend.e.v, dort.x, dort.y} or abend and abend.wie == "her" and O.richtung(r.pos, dort) or not abend and M.richtung_ziel(r.pos) or ziel_ab(r.pos)
  if not ziel then return false end
  local auto = S.auto()
  local e = auto and K.eintrag(auto)
  if not e then return false end
  local schlecht = K.schnitt() < D.SCHLECHT
  if not typ and not extra then typ = M.besonders(auto) end
  local stamm = extra == "stamm" and K.s.gaeste[1] or not typ and not schlecht and G.waehle() or nil
  local a
  if stamm then
    a = {typ = stamm.typ, name = stamm.n, modell = stamm.m, sterne = 4.9, stamm = stamm, zusatz = U("Stammgast, Fahrt Nr. %d mit dir", stamm.fahrten + 1)}
  else
    a = jemand(typ or W.typ(S.stunde(), math.random(), schlecht, K.s.filter))
  end
  local _, auf = F.lage()
  local gefragt
  auf, gefragt = M.aufschlag(auf, r.pos)
  if abend and abend.wie ~= "her" then
    auf, gefragt = R.aufschlag(auf, abend.wie), false
    a.abend = {tag = abend.e.tag, art = abend.e.art, spruch = abend.spruch, froh = abend.froh}
    a.zusatz = U(abend.wie == "hin" and "%s, alle wollen hin" or "%s, alle wollen heim", U(R.name(abend.e)))
  end
  local art = D.TYPEN[a.typ]
  a.heikel = art.heikel ~= nil
  if a.heikel then a.zusatz = U("%s, Ärger möglich", art.heikel) elseif a.typ == "vip" then a.zusatz = "Doppelter Preis, Fehler zählen doppelt" end
  if not flug and not a.zusatz then a.zusatz = gefragt and "Gefragtes Viertel" or K.s.richtung and U("Richtung %s", K.s.richtung.n) or nil end
  local ende = {x = ziel[3], y = ziel[4]}
  local strecke, titel = S.abstand(ende, r.pos), stamm and "Stammgast" or a.abend and "Großer Abend" or a.heikel and "Heikle Fahrt" or a.typ == "vip" and "Flitz Black" or flug and "Flughafenfahrt" or "Neue Fahrt"
  if flug then a.zusatz = U("Vom Flughafen, %s Zuschlag", W.geld(D.FLUGHAFEN.zuschlag)) end
  S.luft_holen()
  -- Zwischenstopp oder zweiter Fahrgast, nur mit umgänglichen Leuten
  local nett = a.typ == "normal" or a.typ == "tourist" or a.typ == "eilig"
  local z = not typ and nett and math.random() or 1
  if extra == "halt" or not extra and z < D.HALT.anteil then
    local laden, lang = O.auf_dem_weg(r.pos, ende, O.laden)
    if laden then
      a.halt = {art = "laden", x = laden[3], y = laden[4], name = laden[1]}
      strecke, titel, a.zusatz = lang, "Fahrt mit Zwischenstopp", U("Kurzer Halt: %s", laden[1])
    end
  elseif extra == "geteilt" or not extra and not K.s.richtung and z > 1 - D.HALT.geteilt and z < 1 then
    local ort, lang = O.auf_dem_weg(r.pos, ende)
    local ziel2 = O.zwischen(ende, 400, 2200)
    local _, _, _, plaetze = S.modell(auto)
    if ort and ziel2 and plaetze >= 2 and a.typ ~= "eilig" then
      local m = jemand(math.random() < .6 and "normal" or "tourist")
      if m.name == a.name then m.name = m.name .. " B." end
      local dort = {x = ziel2[3], y = ziel2[4]}
      m.meter = O.weit(ort, dort) * 1.3
      m.dauer = m.meter / 13 + 30
      m.ziel, m.zielname, m.viertel, m.aufschlag, m.startname = dort, ziel2[1], ziel2[2], auf, ort[1]
      m.preis = math.floor(W.preis(m.meter, m.dauer, e.klasse, auf) * D.HALT.rabatt / 10) * 10
      a.mit, a.halt = m, {art = "zustieg", x = ort[3], y = ort[4], name = ort[1]}
      strecke, titel, a.zusatz = lang, "Geteilte Fahrt", U("Unterwegs steigt %s zu", m.name)
    end
  end
  S.luft_holen()
  local da = O.naechster(r.pos, 250)
  a.start, a.startname = r.pos, S.strassenname(r.pos) or da and da[1] or "Straßenrand"
  a.ziel, a.zielname, a.viertel, a.aufschlag = ende, ziel[1], ziel[2], auf
  a.meter = strecke * 1.3
  a.dauer = a.meter / 13 + 30
  a.anfahrt = S.abstand(ich, r.pos) * 1.3
  a.preis = W.preis(a.meter, a.dauer, e.klasse, auf * (art.faktor or 1))
  if flug then a.preis = a.preis + D.FLUGHAFEN.zuschlag end
  if a.mit then a.preis = math.floor(a.preis * D.HALT.rabatt / 10) * 10 end
  a.summe = a.preis + (a.mit and a.mit.preis or 0) + (a.halt and a.halt.art == "laden" and D.HALT.geld or 0)
  -- Beim Suchen vergehen ein paar Bilder: vielleicht ist man inzwischen offline oder ausgestiegen
  if not frei(auto) then return false end
  return biete(a, titel)
end
-- Eine Vorbestellung antreten
function F.termin(z)
  local auto = S.auto()
  if not F.online then F.geh_online() end
  if not F.online or not frei(auto) then return end
  E.termin_weg(z)
  local ich = S.ort(S.ich())
  F.angebot = {typ = z.typ, name = z.n, modell = z.m, sterne = 4.9, termin = z, start = {x = z.x, y = z.y}, startname = z.ort, ziel = {x = z.zx, y = z.zy},
    zielname = z.ziel, viertel = z.viertel, meter = z.meter, dauer = z.meter / 13 + 30, aufschlag = 1, preis = z.preis, anfahrt = S.abstand(ich, z) * 1.3, bis = S.zeit() + 1000}
  F.annehmen()
end

function F.annehmen()
  local a = F.angebot
  if not a then return end
  A.weg(a.karte)
  a.karte, F.angebot = nil, nil
  K.s.angenommen = K.s.angenommen + 1
  if a.essen then return L.starte(a) end
  a.phase, a.seit, a.gefahren, a.vergehen = "anfahrt", S.zeit(), 0, {}
  a.frist = S.zeit() + (a.anfahrt / 8 + 75) * 1000
  F.f = a
  S.ziel({x = a.start.x, y = a.start.y, z = a.start.z or S.ort(S.ich()).z}, "friendly")
end
function F.ablehnen()
  if not F.angebot then return end
  if not F.angebot.essen and not F.angebot.heikel then M.serie_aus() end
  A.weg(F.angebot.karte)
  F.angebot = nil
  K.s.abgelehnt = K.s.abgelehnt + 1
  plane()
end

-- Eine heikle Bestellung bei der Polizei melden
function F.melden()
  local a = F.angebot
  if not a or not a.heikel then return end
  A.weg(a.karte)
  F.angebot = nil
  K.gutschrift("Hinweis an die Polizei", D.HEIKEL.melden)
  K.speichern()
  hinweis(U("Gemeldet. Die Polizei bedankt sich mit %s.", W.geld(D.HEIKEL.melden)))
  plane()
end

-- ---- Ende einer Fahrt ----
local function abrechnung(f, art)
  local anteil = W.grenze((f.gefahren or 0) / math.max(1, f.meter), 0, 1)
  local r = {art = art, name = f.name, maengel = W.liste(f.vergehen), preis = 0, trinkgeld = 0, ersatz = 0}
  f.ende = (art == "rauswurf" or art == "polizei" or art == "panik") and art or nil
  if art ~= "storno" and art ~= "tot" and art ~= "weg" then
    r.sterne, r.wieso = W.bewertung(f, f.typ)
  elseif art == "weg" or art == "storno" and math.random() < .4 then
    r.sterne, r.wieso = 1, "rache"
  end
  if art == "ok" then
    r.preis = f.preis + (f.extra or 0)
    r.trinkgeld = W.trinkgeld(f.preis, r.sterne, f.typ, f.snack or (f.draht or 0) > 0, math.random(), math.random())
    if f.stamm and r.sterne >= 4 and r.trinkgeld == 0 and math.random() < .6 then  -- wer dich mag, gibt öfter was
      r.trinkgeld = math.max(100, math.floor(f.preis * .15 / 100 + .5) * 100)
    end
    if f.abend and f.abend.froh and r.sterne >= 4 and r.trinkgeld == 0 and math.random() < D.ABEND.froh then  -- der Sieg macht großzügig
      r.trinkgeld = math.max(100, math.floor(f.preis * .15 / 100 + .5) * 100)
    end
    if f.typ == "junkie" and math.random() < .2 then
      r.geplatzt = true
      r.ersatz = (K.s.extras.kamera or N.hat("schutz")) and r.preis or r.preis // 2 // 100 * 100
      r.preis, r.trinkgeld = 0, 0
    end
  elseif art == "stehengelassen" then
    r.sterne, r.wieso = 1, "stehengelassen"
  elseif art == "gefluechtet" then  -- er hatte genug von deinem Fahrstil
    r.sterne, r.preis = 1, math.floor(f.preis * anteil / 200) * 100
  elseif art == "storno" then
    r.preis = D.GEBUEHR.storno
    if N.hat("schutz") or math.random() < (K.s.extras.kamera and .95 or .25) then r.ersatz = math.floor(f.preis * math.max(.3, anteil) / 100) * 100 end
  elseif art == "rauswurf" or art == "polizei" then
    r.preis = math.floor(f.preis * anteil / 100) * 100
    if K.s.extras.kamera or art == "polizei" then r.sterne, r.wieso = nil, nil end  -- Flitz glaubt dir und löscht die Rachebewertung
    if art == "polizei" and K.s.extras.kamera then r.ersatz = 2500 end
    if art == "polizei" and f.heikel then r.ersatz = D.HEIKEL.belohnung end
  end
  r.provision = N.provision(r.preis)
  r.summe = r.preis - r.provision + r.trinkgeld + r.ersatz
  return r
end

-- Was eine Bewertung auslöst, kommt als Nachricht aufs Handy. vorher: Nummer des Rangs vor der Fahrt
local function folgen(eintrag, vorher)
  local was = K.folgen(eintrag)
  if was == "raus" then
    K.speichern()
    F.geh_offline()
    return A.melde(U("Dein Schnitt ist unter 2 Sterne gefallen. Flitz wirft dich raus und sperrt dein Auto (%s). Du kannst nur mit einem anderen Auto neu anfangen.", eintrag.name))
  end
  if was == "schlecht" then
    K.s.modus = "fahrt"  -- unter 3 Sternen gibt es auch keine Lieferungen
    A.melde("Dein Schnitt ist unter 3 Sterne. Ab jetzt bekommst du nur noch schwierige Fahrgäste. Fahr sehr gut, um wieder hochzukommen. Unter 2 fliegst du raus.")
  elseif was == "gut" then
    A.melde("Du bist wieder über 3 Sterne. Ab jetzt kommen auch wieder normale Fahrgäste.")
  end
  local rang, nr = K.rang()
  if was or nr == vorher then return end
  A.melde(U("%s: %s. Flitz behält jetzt %d %% von jeder Fahrt.", nr > vorher and "Aufgestiegen" or "Abgestiegen", rang.name, math.floor(N.satz() * 100 + .5)))
end

F.folgen = folgen
L.nach = function(eintrag, rang)
  folgen(eintrag, rang)
  E.anstrengend(D.MUEDE.essen)
  plane()
end

local function verabschiede(ped, auto)
  if not S.da(ped) then return end
  if auto and S.sitzt(ped, auto) then S.aussteigen(ped) else S.geh_weg(ped) end
  S.vergiss(ped, 60000)
end
-- Der zweite Fahrgast einer geteilten Fahrt fährt nach dem ersten allein weiter: ab da ist das eine ganz normale Fahrt
local WEITER = {ok = true, rauswurf = true, storno = true, gefluechtet = true, polizei = true, weg = true, stehengelassen = true}
local starte_fahrt
local function zweiter(f, art)
  local m = f.mit
  if not m then return end
  if m.drin and WEITER[art] and S.lebt(m.ped) and S.sitzt(m.ped, f.auto) then return m end
  m.weg = true
  verabschiede(m.ped, S.da(f.auto) and f.auto)
end

local function schluss(art)
  local f = F.f
  if not f then return end
  F.f = nil
  A.zeile = nil
  if f.karte then A.weg(f.karte) end
  S.ziel_weg()
  if P.lauf and art ~= "polizei" then P.abbrechen() end
  local danach = zweiter(f, art)
  if art == "vorher" then  -- noch keiner eingestiegen
    if S.da(f.ped) then S.geh_weg(f.ped) S.vergiss(f.ped, 60000) end
    local auto = S.auto()
    folgen(auto and K.eintrag(auto), select(2, K.rang()))
    plane()
    return
  end
  local _, rang = K.rang()
  local r = abrechnung(f, art)
  local eintrag = r.sterne and K.bewertet(r.sterne, f.name, r.wieso)
  K.heute()
  K.s.fahrten, K.s.tag.fahrten = K.s.fahrten + 1, K.s.tag.fahrten + 1
  if r.summe > 0 then K.gutschrift({"Fahrt mit %s", f.name}, r.summe) end
  if f.eintrag then
    f.eintrag.hu, f.eintrag.fahrten = f.eintrag.hu - (f.eintrag.miete and 0 or 1), f.eintrag.fahrten + 1
  end
  local gast = G.nach_fahrt(f, r, eintrag)
  T.nach_fahrt(f, r)
  X.nach_fahrt(f, r)
  E.nach_fahrt(f, r, f.eintrag and f.eintrag.klasse or "standard")
  local serie, abend = M.nach_fahrt(art), R.nach_fahrt(f, r)
  K.speichern()
  F.letzte = r
  local zeilen = {r.trinkgeld > 0 and U("%s mit %s Trinkgeld", W.geld(r.summe), W.geld(r.trinkgeld)) or W.geld(r.summe)}
  zeilen[1] = r.sterne and U("%s, %s von %s.", zeilen[1], W.zahl_sterne(r.sterne), f.name) or zeilen[1] .. "."
  if r.maengel ~= "" then zeilen[#zeilen + 1] = U("Abzug: %s", r.maengel) .. "." end
  if r.geplatzt then zeilen[#zeilen + 1] = U("Die Karte von %s wurde abgelehnt.", f.name) end
  if art == "storno" then zeilen[#zeilen + 1] = U(r.ersatz > 0 and "Dein Einspruch gegen die Stornierung war erfolgreich." or "Dein Einspruch wurde abgelehnt. Eine Dashcam hätte geholfen.") end
  if f.eintrag and f.eintrag.hu <= 0 then zeilen[#zeilen + 1] = U("Die Hauptuntersuchung ist fällig.") end
  if serie then zeilen[#zeilen + 1] = serie end
  if abend then zeilen[#zeilen + 1] = abend end
  if gast then zeilen[#zeilen + 1] = gast end
  hinweis(table.concat(zeilen, " "))
  folgen(f.eintrag, rang)
  if danach then return starte_fahrt(danach, f.auto, f.eintrag, S.zeit()) end
  plane()
end
F.schluss = schluss

-- Der Fahrgast steigt aus, danach fn()
local function raus(f, fn, rennt)
  f.phase, f.raus_seit, f.danach, f.rennt = "aussteigen", S.zeit(), fn, rennt
  if f.karte then A.weg(f.karte) f.karte = nil end
  S.aussteigen(f.ped)
end

-- ---- Ärger ----
local function steht(f) return S.tempo(f.auto) < STEHT end

function F.polizei()
  local f = F.f
  if not f or not S.da(f.ped) or P.lauf then return end
  if S.gesucht() then return hinweis("Du wirst selbst gesucht. Da ruft man besser nicht an.") end
  if not steht(f) then return hinweis("Halt erst an, bevor du die Polizei rufst.") end
  if f.karte then A.weg(f.karte) f.karte = nil end
  local vorher = f.phase
  f.phase = "polizei"
  P.rufen({ped = f.ped, auto = f.auto, name = f.name, grund = f.aerger == true or f.heikel == true, fertig = function(ergebnis)
    if F.f ~= f then return end
    if ergebnis == "abgeholt" then return schluss("polizei") end
    if ergebnis == "tot" then return schluss("tot") end
    if ergebnis == "fehlalarm" then
      K.s.guthaben, K.s.ausgaben = K.s.guthaben - D.GEBUEHR.fehlalarm, K.s.ausgaben + D.GEBUEHR.fehlalarm
      K.buche("Bußgeld Fehlalarm", -D.GEBUEHR.fehlalarm)
      hinweis(U("Bußgeld für den Fehlalarm: %s", W.geld(D.GEBUEHR.fehlalarm)))
      return raus(f, function() schluss("rauswurf") end)
    end
    f.phase = vorher
    hinweis(ergebnis == "weggefahren" and "Du bist weggefahren. Die Streife kommt nicht mehr." or
            ergebnis == "gesucht" and "Die Streife hat jetzt andere Sorgen: dich." or "Gerade ist keine Streife frei. Versuch es noch mal.")
  end})
end

-- Alles, was man tun kann, wenn einer nicht aussteigen will oder Stress macht
local function aerger_karte(f, titel, text)
  if f.karte or P.lauf then return end
  f.aerger = true
  local k
  k = {titel = titel, text = text, optionen = {"Zureden", "Rauswerfen", "Polizei"}, fn = function(i)
    f.karte = nil
    if i == 1 then F.zureden() elseif i == 2 then F.rauswerfen() else F.polizei() end
  end}
  k.still = f.gemeldet  -- nur beim ersten Mal eine Nachricht
  f.gemeldet = true
  f.karte = k
  A.zeige(k)
end

function F.zureden()
  local f = F.f
  if not f or f.phase ~= "weigert" and f.phase ~= "unterwegs" then return end
  if f.storniert and not steht(f) then
    f.pause = S.zeit() + 2500
    return hinweis("Halt erst an.", 4)
  end
  f.versuche = (f.versuche or 0) + 1
  f.pause = S.zeit() + 3500
  if math.random() < D.TYPEN[f.typ].zureden then
    if f.phase == "weigert" or f.storniert then
      sagt(f, "gehtraus")
      return raus(f, function() schluss(f.storniert and "storno" or "ok") end)
    end
    f.aerger = false
    S.sag(f.name, S.wahl({"Is ja gut. Ich sag nichts mehr.", "Okay, okay. Sorry."}))
  else
    sagt(f, "nein")
  end
end

function F.rauswerfen()
  local f = F.f
  if not f or f.phase ~= "weigert" and f.phase ~= "unterwegs" then return end
  if not steht(f) then
    f.pause = S.zeit() + 2500
    return hinweis("Halt erst an.", 4)
  end
  local t = D.TYPEN[f.typ]
  f.versuche = (f.versuche or 0) + 1
  -- Mit jedem Versuch gibt er eher auf
  if math.random() < t.raus + (f.versuche - 1) * .15 then
    sagt(f, "gehtraus")
    local angriff = f.aerger and math.random() < t.angriff * (K.s.extras.scheibe and .4 or 1)
    return raus(f, function()
      if angriff and S.lebt(f.ped) then
        sagt(f, "angriff")
        f.angriff = true
        S.angreifen(f.ped)
      end
      schluss(f.storniert and "storno" or "rauswurf")
    end)
  end
  f.aerger = true
  f.phase = "weigert"
  f.pause = S.zeit() + 3500
  sagt(f, "bleibt")
end

function F.abbrechen()
  local f = F.f
  if not f then return end
  if f.phase == "anfahrt" or f.phase == "einsteigen" then
    K.bewertet(2, f.name, "spaet")
    M.serie_aus()
    K.speichern()
    hinweis(U("Du hast die Fahrt mit %s abgesagt. Das gibt zwei Sterne.", f.name))
    if f.auto and S.sitzt(f.ped, f.auto) then S.aussteigen(f.ped) end
    schluss("vorher")
  end
end

-- "Hier rauslassen": nah am Ziel ist das ganz normal
function F.hier()
  local f = F.f
  if not f or f.phase ~= "unterwegs" then return end
  if not steht(f) then return hinweis("Halt erst an.", 4) end
  f.abgesetzt = S.abstand(S.ort(f.auto), f.ziel) > 150
  if f.abgesetzt then return F.rauswerfen() end
  F.angekommen(f)
end

function F.snack()
  local f = F.f
  if not f or f.phase ~= "unterwegs" or f.snack or K.s.snacks < 1 then return end
  K.s.snacks, f.snack = K.s.snacks - 1, true
  K.speichern()
  S.sag(f.name, S.wahl({"Oh, für mich? Danke!", "Snacks! Du bist ein Engel.", "Kühles Wasser, perfekt."}))
end

function F.angekommen(f)
  if f.storniert or f.will_raus then return end
  local soll = f.meter / 11 + 60
  f.verspaetung = math.max(0, (S.zeit() - f.los) / 1000 / soll - 1.15)
  if math.random() < D.TYPEN[f.typ].bleibt then
    f.phase, f.aerger, f.pause = "weigert", true, S.zeit() + 2500
    S.ziel_weg()
    return sagt(f, "bleibt")
  end
  if f.gesucht and not S.gesucht() then f.extra = (f.extra or 0) + D.HEIKEL.abgehaengt end
  sagt(f, "tschuess")
  raus(f, function() schluss("ok") end)
end

-- ---- Was unterwegs passieren kann ----
local function ereignisse(f)
  local e = {}
  local function dazu(anteil, fn) e[#e + 1] = {wann = anteil, fn = fn} end
  for _, w in ipairs({.18, .5, .82}) do dazu(w + math.random() * .08, function() if not f.uebel and not f.storniert and not f.karte then sagt(f, "unterwegs") end end) end
  local bittet = (f.typ == "normal" or f.typ == "eilig" or f.typ == "tourist") and math.random() < D.WUNSCH.chance
  if not bittet and D.GESPRAECH[f.typ] and math.random() < D.GESPRAECH_CHANCE then dazu(.1 + math.random() * .12, function() F.gespraech(f) end) end
  if bittet then
    dazu(.12 + math.random() * .3, function()
      if f.karte or f.will_raus then return end
      local w = S.wahl(D.WUENSCHE)
      S.sag(f.name, w[1], 6)
      f.karte = {titel = U("%s hat eine Bitte", f.name), text = U(w[2]) .. ".", optionen = {w[3], w[4]}, dauer = 20, fn = function(i)
        f.karte = nil
        f.wunsch = i == 1
        S.sag(f.name, i == 1 and S.wahl({"Danke, sehr nett!", "Super, danke dir."}) or S.wahl({"Na gut. Schade.", "Okay ..."}))
      end}
      A.zeige(f.karte)
    end)
  end
  if f.typ == "betrunken" and math.random() < .6 then
    dazu(.3 + math.random() * .35, function()
      if f.snack and math.random() < .5 then return end
      f.uebel = S.zeit() + 20000
      sagt(f, "uebel", 6)
      hinweis("Halt in 20 Sekunden an, sonst landet es auf dem Sitz.", 6)
    end)
  elseif f.typ == "junkie" and math.random() < .5 then
    dazu(.3 + math.random() * .3, function()
      sagt(f, "stopp", 6)
      f.karte = {titel = U("%s will kurz anhalten", f.name), text = "Ein Umweg kostet Zeit, bringt aber 5 $ extra.", optionen = {"Okay, ich halte", "Nein"}, dauer = 12,
        fn = function(i)
          f.karte = nil
          if i == 1 then f.stopp = {bis = S.zeit() + 60000} else S.sag(f.name, "Mann, bist du geizig.") end
        end}
      A.zeige(f.karte)
    end)
  elseif f.typ == "betrueger" then
    dazu(.4 + math.random() * .35, function()
      if (f.draht or 0) > 0 and math.random() < .6 then return end  -- du hast ihm die Lust auf Tricks genommen
      f.storniert, f.aerger = true, true
      sagt(f, "storno", 7)
      hinweis(U("%s hat die Fahrt storniert, sitzt aber noch im Auto. Ab hier verdienst du nichts mehr.", f.name), 8)
      f.pause = S.zeit() + 4000
      S.ziel_weg()
    end)
  elseif f.typ == "aggressiv" and math.random() < .7 then
    dazu(.3 + math.random() * .4, function()
      if (f.draht or 0) > 0 then return end  -- wer gut zuredet, hat keinen Stress
      sagt(f, "stress", 6)
      if f.will_raus then return end
      f.aerger, f.pause = true, S.zeit() + 1500
    end)
  end
  if f.typ == "fluechtig" and math.random() < D.HEIKEL.gesucht then
    dazu(.25 + math.random() * .2, function()
      if f.will_raus or S.gesucht() then return end
      f.gesucht = true
      sagt(f, "gesucht", 6)
      S.fahndung(1)
      hinweis(U("Die Polizei sucht %s. Häng sie ab, dann gibt es %s extra.", f.name, W.geld(D.HEIKEL.abgehaengt)))
    end)
  elseif f.typ == "kurier" and math.random() < D.HEIKEL.kontrolle then
    dazu(.25 + math.random() * .4, function() if not f.will_raus then C.anhalten(f.auto) end end)
  end
  table.sort(e, function(a, b) return a.wann < b.wann end)
  return e
end

-- Der Fahrgast fragt etwas, du antwortest in der App. Wer nicht antwortet, verliert nichts
function F.gespraech(f, g)
  if f.karte or f.will_raus or f.storniert or f.aerger or f.uebel or C.lauf then return end
  g = g or S.wahl(D.GESPRAECH[f.typ])
  local l = {g[2], g[3], g[4]}
  for i = #l, 2, -1 do local j = math.random(i) l[i], l[j] = l[j], l[i] end
  local k
  k = {titel = U("%s redet mit dir", f.name), text = g[1], optionen = {l[1][1], l[2][1], l[3][1]}, dauer = 30, gespraech = true, fn = function(i)
    if f.karte == k then f.karte = nil end
    if not i or F.f ~= f then return end
    f.draht = l[i][2]
    S.sag(f.name, S.wahl(D.REAKTION[f.draht]))
  end}
  f.karte = k
  S.sag(f.name, g[1], 7)
  A.zeige(k)
end

-- Wie du fährst: der Fahrgast sagt was, die Laune sinkt, manchmal blitzt es
local function fahrstil(f, t)
  for _, k in ipairs(B.tick(f.stil, t)) do
    local warnung = k == "tempo" and not f.gewarnt or k == "bremse" and not f.gebremst  -- beim ersten Mal nur ein Wort
    if warnung and k == "bremse" then
      f.gebremst, f.stil.ruhe.bremse = true, t + 4000
    elseif warnung then
      f.gewarnt, f.stil.ruhe.tempo = true, t + 4000
      if f.typ ~= "eilig" then hinweis(U("Hier sind %d %s erlaubt. Beim nächsten Mal kostet es Sterne.", Y.schild(f.stil.limit or 22), Y.einheit())) end
    else
      f.vergehen[k] = (f.vergehen[k] or 0) + 1
    end
    f.patzer = t
    if not f.will_raus and not f.storniert then sagt(f, k, 4) end
    if k == "bremse" and f.uebel then f.uebel = math.min(f.uebel, t + 4000) end  -- keine gute Idee
    if f.mit and f.mit.drin and not warnung then f.mit.vergehen[k] = (f.mit.vergehen[k] or 0) + 1 end
    C.vergehen(k, f.auto)
  end
  f.laune = W.laune(f.vergehen, f.typ)
  if f.laune < D.LAUNE_RAUS and not f.will_raus and not f.storniert and not f.aerger then
    f.will_raus = t
    sagt(f, "reicht", 6)
    S.ziel_weg()
    hinweis(U("%s hat genug von deinem Fahrstil. Halt an.", f.name))
  end
  if not f.gelobt and not next(f.vergehen) and f.gefahren > f.meter * .55 then
    f.gelobt = true
    if f.typ == "normal" or f.typ == "tourist" then sagt(f, "brav") end
  end
end

-- Schüsse mit Fahrgast: die meisten wollen sofort weg
local function schuesse(f)
  if not f.geschossen or f.vergehen.schuss then return end
  f.vergehen.schuss = 1
  if f.mit and f.mit.drin then f.mit.vergehen.schuss = 1 end
  sagt(f, "schuss", 6)
  if D.COOL[f.typ] or f.storniert or f.will_raus then return end
  f.will_raus = S.zeit()
  S.ziel_weg()
  hinweis(U("%s hat Angst und will sofort raus. Halt an.", f.name))
end
-- Jedes Bild, denn ein Schuss ist kürzer als ein Schritt
function F.bild()
  local f = F.f
  if f and f.phase == "unterwegs" and not f.geschossen and S.schiesst() then f.geschossen = true end
end

-- Wohin es gerade geht
function F.wohin(f)
  if f.phase == "anfahrt" then return f.start end
  if f.halt then return f.halt.punkt or f.halt end
  return f.punkt or f.ziel
end
-- Ab hier sitzt der Fahrgast im Auto und es geht los
function starte_fahrt(f, auto, eintrag, t)
  F.f = f
  f.auto, f.eintrag, f.phase, f.los, f.zuletzt, f.tick, f.stil = auto, eintrag, "unterwegs", t, S.ort(auto), t, B.neu(auto, t)
  f.muede = K.s.muede >= D.MUEDE.warnung
  f.gefahren, f.dreckig = f.gefahren or 0, f.dreckig or eintrag.dreckig
  f.luft = math.max(1, S.abstand(f.zuletzt, f.ziel))
  f.nah = f.luft
  f.plan = f.plan or ereignisse(f)
  if f.halt then f.halt.frist = t + (S.abstand(f.zuletzt, f.halt) * 1.3 / 8 + 120) * 1000 end
  local w = F.wohin(f)
  S.ziel({x = w.x, y = w.y, z = w.z or f.zuletzt.z})
end
-- Eine Figur erscheint am Gehweg bei p. gilt(): braucht man sie noch? danach(ped oder nil)
local function auftauchen(o, p, gilt, danach)
  vh.after(0, function()
    local platz = S.gehweg(p, 14) or {x = p.x + 3, y = p.y + 3, z = p.z}
    local ped = S.figur({o.modell, "a_m_y_aa_genpop_casual_mixed_mid_00"}, platz, math.random() * 6)
    if not gilt() then if ped then vh.delete_entity(ped) end return end
    if ped then
      o.ped, o.start = ped, platz
      S.steh(ped)
      if o.typ == "betrunken" then S.betrunken(ped, .8) elseif o.typ == "junkie" then S.betrunken(ped, .35) end
      S.ziel_weg()
      S.ziel(platz, "friendly")
    end
    danach(ped)
  end)
end

-- ---- Unterwegs anhalten ----
local function halt_fertig(f, t, spruch)
  if f.wartet then f.los = f.los + (t - f.wartet.seit) end  -- das Warten zählt nicht als Verspätung
  f.halt, f.wartet, f.phase = nil, nil, "unterwegs"
  f.zuletzt, f.stil = S.ort(f.auto), B.neu(f.auto, t)
  f.nah = S.abstand(f.zuletzt, f.ziel)
  S.ziel({x = f.ziel.x, y = f.ziel.y, z = f.zuletzt.z})
  if spruch then sagt(f, spruch) end
end
local function ohne_zweiten(f, t, warum)
  local m = f.mit
  m.weg, f.mit = true, nil
  verabschiede(m.ped, f.auto)
  hinweis(U(warum, m.name))
  halt_fertig(f, t)
end
local function zustieg(f, h, t, d, v)
  local m = f.mit
  if not m.ped then
    if t > h.frist and d > 40 then return ohne_zweiten(f, t, "%s wollte nicht länger warten.") end
    if h.punkt and d < 120 and not m.kommt then
      m.kommt = true
      auftauchen(m, h.punkt, function() return F.f == f and f.halt == h and not m.weg end, function(ped)
        if not ped then return ohne_zweiten(f, S.zeit(), "%s ist nicht aufgetaucht.") end
        h.punkt = m.start
      end)
    end
    return
  end
  if not S.lebt(m.ped) then return ohne_zweiten(f, t, "%s kann nicht mehr mitfahren.") end
  if S.sitzt(m.ped, f.auto) then
    m.drin, m.vergehen = true, {}
    halt_fertig(f, t)
    return sagt(m, "zweiter")
  end
  local weit = S.abstand(S.ort(f.auto), S.ort(m.ped))
  if not m.steigt then
    if t > h.frist and weit > 40 then return ohne_zweiten(f, t, "%s wollte nicht länger warten.") end
    if weit > 18 or v > STEHT then return end
    local _, _, _, plaetze = S.modell(f.auto)
    m.sitz = S.platz(f.auto, plaetze)
    if not m.sitz then return ohne_zweiten(f, t, "%s hat keinen Platz mehr.") end
    m.steigt = t
    S.einsteigen(m.ped, f.auto, m.sitz, 1.5)
  elseif weit > 25 then  -- losgefahren, bevor die Tür zu war
    m.steigt = nil
    vh.native("TASK::CLEAR_PED_TASKS", m.ped, false, false)
    S.steh(m.ped)
  elseif t - m.steigt > 14000 then
    S.hineinsetzen(m.ped, f.auto, m.sitz)
  end
end
local function halt(f, t, p, v)
  local h = f.halt
  O.haltepunkt(h, p)
  local d = S.abstand(p, h.punkt or h)
  h.d = d
  if h.art == "zustieg" then return zustieg(f, h, t, d, v) end
  if h.punkt and d < 22 and v < STEHT and not f.uebel and not f.stopp then
    f.phase, f.wartet = "warten", {seit = t, bis = t + D.HALT.warten * 1000}
    if f.karte then A.weg(f.karte) f.karte = nil end
    sagt(f, "kurzhalt")
    S.ziel_weg()
    S.aussteigen(f.ped)
  end
end

local function unterwegs(f, t)
  local p, v = S.ort(f.auto), S.tempo(f.auto)
  local weg = S.abstand(p, f.zuletzt)
  if weg < 120 then f.gefahren = f.gefahren + weg end  -- größere Sprünge sind Teleports
  f.zuletzt = p
  fahrstil(f, t)
  schuesse(f)
  -- Übelkeit
  if f.uebel then
    if v < STEHT then
      f.steht_seit = f.steht_seit or t
      if t - f.steht_seit > 3000 then f.uebel, f.steht_seit = nil, nil sagt(f, "besser") end
    elseif t > f.uebel then
      f.uebel, f.steht_seit, f.nichtgehalten = nil, nil, true
      f.eintrag.dreckig = true
      S.versuch("VEHICLE::SET_VEHICLE_DIRT_LEVEL", f.auto, 9.0)
      sagt(f, "passiert")
      hinweis("Der Innenraum muss gereinigt werden. Das geht in der App unter Auto.")
      K.speichern()
    else
      f.steht_seit = nil
    end
  end
  -- Kurzer Halt für den Junkie
  if f.stopp then
    if v < STEHT then
      f.stopp.seit = f.stopp.seit or t
      if t - f.stopp.seit > 9000 then
        f.stopp, f.extra = nil, 500
        sagt(f, "weiter")
      end
    else
      f.stopp.seit = nil
      if t > f.stopp.bis then f.stopp = nil S.sag(f.name, "Du hast gesagt, du hältst an!") end
    end
  end
  -- Ereignisse nach Fortschritt
  local fort = 1 - math.min(1, S.abstand(p, f.ziel) / f.luft)
  fort = math.max(fort, math.min(.9, f.gefahren / f.meter * .8))
  if f.plan[1] and fort >= f.plan[1].wann and v > 2 then table.remove(f.plan, 1).fn() end
  -- Falsche Richtung
  local rest = S.abstand(p, f.ziel)
  f.nah = math.min(f.nah, rest)
  if f.halt then f.nah = rest end  -- der Umweg ist ja bestellt
  if rest > f.nah + 500 and not f.umweg and not f.storniert then f.umweg = true sagt(f, "umweg") end
  if f.aerger and t > (f.pause or 0) and not f.karte then
    aerger_karte(f, U(f.storniert and "%s hat storniert und bleibt sitzen" or "%s macht Stress", f.name), "Zum Rauswerfen und für die Polizei musst du anhalten.")
  end
  if f.storniert then return end
  if f.will_raus then
    if v < STEHT then return raus(f, function() schluss("gefluechtet") end, f.vergehen.schuss ~= nil) end
    return
  end
  if f.halt then return halt(f, t, p, v) end
  -- Am Ziel: nah dran gibt es den genauen Haltepunkt an der Straße
  if not f.punkt then f.punkt = O.haltepunkt(f.ziel, p) end
  local d = f.punkt and math.min(S.abstand(p, f.punkt), rest) or rest
  if d < 22 and v < STEHT and not f.uebel then F.angekommen(f) end
end

-- ---- Die Abschnitte ----
local PHASE = {}
function PHASE.anfahrt(f, t)
  local ich = S.ich()
  if f.termin then
    f.frist = t + (f.termin.um + D.TERMIN.kulanz - S.uhr()) * 120000
    if not f.start.z then f.start = O.haltepunkt(f.start, S.ort(ich)) or f.start end
  end
  local d = S.abstand(S.ort(ich), f.start)
  if t > f.frist and d > 40 then
    K.bewertet(3, f.name, "spaet")
    M.serie_aus()
    hinweis(U("%s wollte nicht länger warten und hat storniert.", f.name))
    return schluss("vorher")
  end
  if d < 120 and f.start.z and not f.ped and not f.kommt then
    f.kommt = true
    return auftauchen(f, f.start, function() return F.f == f end, function(ped)
      if ped then return end
      hinweis(U("%s ist nicht aufgetaucht. Die Fahrt entfällt.", f.name))
      schluss("vorher")
    end)
  end
  if not f.ped then return end
  if not S.lebt(f.ped) then return schluss("vorher") end
  local auto = S.auto()
  if d > 16 or not auto or S.tempo(auto) > STEHT then return end
  local e = K.eintrag(auto)
  if not e then
    if not f.falsch then f.falsch = true sagt(f, "falschesauto") end
    return
  end
  local _, _, _, plaetze = S.modell(auto)
  local sitz = S.platz(auto, plaetze)
  if not sitz then return end
  f.auto, f.eintrag, f.sitz, f.phase, f.seit = auto, e, sitz, "einsteigen", t
  f.dreckig = e.dreckig
  f.wartezeit = math.max(0, (t - f.frist) / 60000)
  S.einsteigen(f.ped, auto, sitz, d > 8 and 2.0 or 1.0)
end

function PHASE.einsteigen(f, t)
  if not S.lebt(f.ped) or not S.da(f.auto) then return schluss("vorher") end
  if S.sitzt(f.ped, f.auto) then
    starte_fahrt(f, f.auto, f.eintrag, t)
    if f.termin and S.uhr() <= f.termin.um + .05 then
      f.extra = (f.extra or 0) + D.TERMIN.bonus
      hinweis(U("Pünktlich! %s Bonus.", W.geld(D.TERMIN.bonus)))
    end
    local g = f.stamm
    if g and g.mangel then return S.sag(f.name, U("Hallo wieder! Heute aber ohne %s, ja?", D.OHNE[g.mangel])) end
    if g then return sagt(f, "stamm") end
    if f.abend then return S.sag(f.name, R.spruch(f), 6) end
    return sagt(f, "hallo")
  end
  if S.abstand(S.ort(f.auto), S.ort(f.ped)) > 25 then  -- losgefahren, bevor er drin war
    f.phase = "anfahrt"
    vh.native("TASK::CLEAR_PED_TASKS", f.ped, false, false)
    S.steh(f.ped)
    f.start = S.ort(f.ped)
    return S.ziel(f.start, "friendly")
  end
  if t - f.seit > 14000 then S.hineinsetzen(f.ped, f.auto, f.sitz) end
end

function PHASE.unterwegs(f, t)
  if not S.lebt(f.ped) then return schluss("tot") end
  if not S.sitzt(f.ped, f.auto) then return schluss(f.storniert and "storno" or "weg") end
  if S.gesucht() and not f.heikel then  -- wer selbst etwas ausgefressen hat, bleibt sitzen
    if not f.panik then f.panik = true sagt(f, "angst", 6) end
    if S.tempo(f.auto) < STEHT then return raus(f, function() schluss("panik") end, true) end
  end
  unterwegs(f, t)
  f.tick = t
  -- Der Fahrer ist ausgestiegen und weggegangen
  if S.abstand(S.ort(S.ich()), S.ort(f.auto)) > 60 then
    f.allein = f.allein or t
    if t - f.allein > 20000 and F.f == f then raus(f, function() schluss("rauswurf") end) end
  else
    f.allein = nil
  end
end

-- Der Fahrgast ist kurz im Laden
function PHASE.warten(f, t)
  if not S.lebt(f.ped) then return schluss("tot") end
  if not S.da(f.auto) then S.geh_weg(f.ped) S.vergiss(f.ped, 60000) return schluss("weg") end
  local w, drin = f.wartet, S.sitzt(f.ped, f.auto)
  if drin and (w.zurueck or t - w.seit > 8000) then
    f.extra = (f.extra or 0) + D.HALT.geld
    return halt_fertig(f, t, "haltfertig")
  end
  if drin then return end
  if not w.draussen then
    w.draussen = true
    local o = S.neben(f.auto, 9, 2)
    S.geh_nach(f.ped, S.gehweg(o, 12) or o)
  end
  local weit = S.abstand(S.ort(f.auto), S.ort(f.ped))
  if weit > 60 then
    w.weg = w.weg or t
    if t - w.weg > 15000 then
      S.geh_weg(f.ped)
      S.vergiss(f.ped, 60000)
      return schluss("stehengelassen")
    end
  else
    w.weg = nil
  end
  if t < w.bis then return end
  if not w.zurueck or t - w.auftrag > 9000 and weit > 25 then
    w.zurueck, w.auftrag = w.zurueck or t, t
    S.einsteigen(f.ped, f.auto, f.sitz, 1.5)
  elseif weit <= 25 and t - w.auftrag > 14000 then
    S.hineinsetzen(f.ped, f.auto, f.sitz)
  end
end

function PHASE.weigert(f, t)
  if not S.lebt(f.ped) then return schluss("tot") end
  if not S.sitzt(f.ped, f.auto) then return schluss(f.storniert and "storno" or "rauswurf") end
  if t > (f.pause or 0) then
    aerger_karte(f, U("%s will nicht aussteigen", f.name), S.wahl({"Bleib ruhig stehen. Was machst du?", "Irgendwie muss er oder sie raus."}))
  end
end

function PHASE.polizei(f)
  if not S.lebt(f.ped) and not P.lauf then schluss("tot") end
end

function PHASE.aussteigen(f, t)
  local drin = S.sitzt(f.ped, f.auto)
  if drin and t - f.raus_seit < 8000 then return end
  if drin then S.versetzen(f.ped, S.neben(f.auto, 2.2, -1)) end
  local ped, fn = f.ped, f.danach
  fn()
  if S.lebt(ped) and not f.angriff then
    if f.rennt then S.renn_weg(ped) else S.geh_weg(ped) end
  end
  if S.da(ped) then S.vergiss(ped, f.angriff and 120000 or 60000) end
end

local ZEILE = {
  anfahrt = function(f, t)
    local d = S.abstand(S.ort(S.ich()), f.start)
    return U("Hol %s ab: %s", f.name, f.startname), d < 16 and "Halt an" or f.termin and U("%s, um %s Uhr", W.strecke(d), E.uhrzeit(f.termin.um)) or U("%s, noch %d s", W.strecke(d), math.max(0, (f.frist - t) // 1000))
  end,
  einsteigen = function(f) return U("%s steigt ein", f.name), "Bleib kurz stehen" end,
  unterwegs = function(f, t)
    if f.uebel then return U("%s ist schlecht", f.name), U("Halt an: noch %d s", math.max(0, (f.uebel - t) // 1000)), 0xFF8A70FF end
    if f.storniert then return "Fahrt storniert", U("%s sitzt noch im Auto", f.name), 0xFF8A70FF end
    if f.will_raus then return U("%s will aussteigen", f.name), "Halt sofort an", 0xFF8A70FF end
    if f.stopp then return U("Kurzer Halt für %s", f.name), "Bleib zehn Sekunden stehen" end
    local h = f.halt
    if h then
      local weg = S.abstand(S.ort(f.auto), h.punkt or h)
      return h.art == "laden" and U("Zwischenstopp: %s", h.name) or U("Hol %s dazu: %s", f.mit.name, h.name), weg < 18 and "Halt an" or W.strecke(weg)
    end
    local d = S.abstand(S.ort(f.auto), f.punkt or f.ziel)
    return U("%s nach %s", f.name, f.zielname), d < 22 and "Halt an" or U("%s, %s, Laune %d von 5", W.strecke(d), W.geld(f.preis), math.floor((f.laune or 5) + .5)), (f.laune or 5) < 3 and 0xFF8A70FF or nil
  end,
  warten = function(f, t)
    local rest = (f.wartet.bis - t) // 1000
    return U("%s ist kurz im Laden", f.name), rest > 0 and U("Warte noch %d s", rest) or U("%s kommt zurück", f.name)
  end,
  weigert = function(f) return U("%s will nicht aussteigen", f.name), "Bleib stehen", 0xFF8A70FF end,
  polizei = function() return P.lauf and P.lauf.text or "Polizei", "Bleib beim Auto" end,
  aussteigen = function(f) return U("%s steigt aus", f.name), "Bleib kurz stehen" end,
}

-- ---- Verbindung zur Polizei im Verkehr ----
E.arbeitet = function() return F.f ~= nil or L.l ~= nil end
function C.vorher()
  local f = F.f
  if f and f.karte then A.weg(f.karte) f.karte = nil end
  if F.angebot then A.weg(F.angebot.karte) F.angebot = nil plane() end
end
function C.nachher(was, l)
  local f, t = F.f, S.zeit()
  if L.l then L.l.auto = nil end
  if not f then return end
  local d = l.steht and t - l.steht or 0  -- so lange stand die Fahrt still
  for _, k in ipairs({"los", "uebel", "pause", "frist", "patzer"}) do if f[k] then f[k] = f[k] + d end end
  if f.stopp then f.stopp.bis = f.stopp.bis + d end
  if f.halt and f.halt.frist then f.halt.frist = f.halt.frist + d end
  if f.phase ~= "unterwegs" then return end
  f.stil = B.neu(f.auto, t)
  if was ~= "fertig" then return end
  f.vergehen.kontrolle = (f.vergehen.kontrolle or 0) + 1
  if f.mit and f.mit.drin then f.mit.vergehen.kontrolle = (f.mit.vergehen.kontrolle or 0) + 1 end
  if f.typ == "kurier" and not f.will_raus then
    if math.random() < D.HEIKEL.gefunden then
      K.bussgeld("Verdächtiges Paket", D.HEIKEL.strafe)
      l.weg = K.punkte(D.HEIKEL.punkte) or l.weg
      f.will_raus = t
      S.ziel_weg()
      return A.melde(U("Die Polizei hat das Paket gefunden: %s und %s. %s will raus, halt an.", W.geld(D.HEIKEL.strafe), W.zahl_punkte(D.HEIKEL.punkte), f.name))
    end
    hinweis("Glück gehabt. Das Paket hat keiner gesehen.")
  end
  sagt(f, "kontrolle", 5)
  if f.typ == "junkie" and not f.storniert and not l.weg and math.random() < .5 then
    f.will_raus = t
    S.ziel_weg()
    hinweis(U("%s will nach der Kontrolle sofort raus. Halt an.", f.name))
  end
end
function C.verboten()
  local f = F.f
  F.geh_offline()
  A.melde(U("Dein Schein ist für %d Minuten gesperrt. Solange darfst du niemanden fahren.", math.ceil(K.s.sperre / 60)))
  if L.l and L.l.art ~= "fund" then L.absagen("Ohne Schein darfst du nicht weiter liefern.") end
  if f and f.phase == "unterwegs" and not f.storniert then
    f.will_raus = S.zeit()
    S.ziel_weg()
  elseif f and (f.phase == "anfahrt" or f.phase == "einsteigen") then
    schluss("vorher")
  end
end
-- An der Tankstelle, während jemand im Auto sitzt
function F.getankt()
  local f = F.f
  if not f or f.phase ~= "unterwegs" then return end
  f.vergehen.tanken = (f.vergehen.tanken or 0) + 1
  sagt(f, "tanken")
end

local sucht = false
local function schritt(t)
  local f = F.f
  if f then
    PHASE[f.phase](f, t)
    f = F.f
    A.zeile = f and {ZEILE[f.phase](f, t)} or nil
    return
  end
  if L.l then
    E.schlange = nil
    L.tick(t)
    A.zeile = L.l and {L.zeile(t)} or nil
    return
  end
  if F.angebot then
    if t > F.angebot.bis then F.ablehnen() end
    return
  end
  if not F.online then return end
  A.zeile = nil
  local z = vh.game_state()
  if z and (z.cutscene or z.dead or z.loading or z.faded_out) or S.gesucht() then
    naechstes = math.max(naechstes, t + 8000)
    return
  end
  local auto = S.auto()
  if auto and K.einwand(auto) then return F.geh_offline(K.einwand(auto)) end
  -- Am Flughafen stellt man sich an und bekommt dafür lange Fahrten
  local flug
  if auto and K.s.modus == "fahrt" and K.schnitt() >= D.SCHLECHT then
    flug = E.schlange_tick(t, S.ort(auto), S.tempo(auto) < STEHT)
    if E.schlange then
      A.zeile = {"Warteschlange am Flughafen", E.schlange.vor > 0 and U("Vor dir: %d", E.schlange.vor) or "Du bist als Nächstes dran"}
      if not flug then return end
      naechstes = 0
    end
  end
  if C.lauf then return end
  if auto and not A.zeile then
    local wo, weit = R.hinweg(S.ort(auto))
    if wo then A.zeile = {U("Großer Abend: %s", wo), U("Fahr hin, %s", W.strecke(weit))} end
  end
  if t > naechstes and auto and not A.karte and not sucht then
    sucht = true
    vh.after(0, function()
      local ok, gefunden = pcall(K.s.modus ~= "fahrt" and F.essen_angebot or F.neues_angebot, nil, flug and "flughafen" or nil)
      sucht = false
      if not ok then vh.log(U("Bestellung: %s", tostring(gefunden))) end
      if not F.online and F.angebot then F.geh_offline() end
      if not (ok and gefunden) then naechstes = S.zeit() + 6000 end
    end)
  end
end

function F.tick()
  local t = S.zeit()
  -- Während der Kontrolle steht die Fahrt still
  if not (C.lauf and C.lauf.steht) then schritt(t) end
  if C.lauf then A.zeile = {C.zeile(t)} end
  if (F.online or F.f or L.l) and not S.gesucht() then
    local f = F.f
    C.tick(t, S.auto(), f and f.phase == "unterwegs" or L.l and L.l.art ~= "fund" and L.l.phase == "bringen")
  elseif C.streife and not C.lauf then
    C.streife_weg()
  end
end

-- Mission, Tod oder Neuladen: die Fahrt endet ohne Folgen
function F.stopp(warum)
  local f = F.f
  if f then
    if S.da(f.ped) and f.auto and S.sitzt(f.ped, f.auto) then S.aussteigen(f.ped) end
    schluss("vorher")
  end
  L.stopp()
  C.abbrechen()
  A.zeile = nil
  F.geh_offline(warum)
end
function F.entladen()
  C.entladen()
  P.entladen()
  if F.f and S.da(F.f.ped) then vh.delete_entity(F.f.ped) end
  if F.f and F.f.mit and S.da(F.f.mit.ped) then vh.delete_entity(F.f.mit.ped) end
  S.ziel_weg()
end
return F
