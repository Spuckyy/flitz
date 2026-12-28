-- Die App "Flitz": auf dem Handy im Spiel (Kachel auf dem Startbildschirm) und als Tafel am Bildschirmrand,
-- falls man das Handy gerade nicht herausholen kann. Beide zeigen dasselbe.
local D, W, S, K = require("daten"), require("wirtschaft"), require("spiel"), require("konto")
local A, F, Z, P = require("karte"), require("fahrt"), require("amt"), require("polizei")
local G, T, X, L, V = require("gaeste"), require("ziele"), require("faelle"), require("liefern"), require("flotte")
local C, E, O, U = require("streife"), require("alltag"), require("plaetze"), require("sprache")
local N, M = require("abo"), require("markt")
local Y, J = require("tacho"), require("miete")
local Q, R = require("versicherung"), require("abend")
local H = {offen = nil, tab = 1, fokus = 1, stapel = {}}  -- stapel: geöffnete Unterseiten, zurück geht eine Ebene hoch

H.APP = vh.joaat("flitz_fahrdienst")
local SYMBOL = 0x7F76BAFA77B67264   -- das graue Ersatzsymbol des Spiels
local START = 0xE15DE0A1            -- eine Kachel des Startbildschirms wurde gewählt

local TINTE, GELB, WEISS, GRUND = 0x1B2333FF, 0xF7B91EFF, 0xFFFFFFFF, 0xF1F3F7FF
local GRAU, LINIE, GRUEN, ROT = 0x5A6478FF, 0xD9DEE7FF, 0x0E7C5FFF, 0xB93227FF
local RAND = .055

-- ---- Zeichnen in 0 bis 1 des Handybildschirms ----
local ox, oy, bw, bh = 0, 0, 1, 1
local function rect(x, y, w, h, c) vh.draw.rect(ox + x * bw, oy + y * bh, w * bw, h * bh, c) end
local function karte(x, y, w, h, c, r) vh.draw.gradient(ox + x * bw, oy + y * bh, w * bw, h * bh, c, c, false, (r or .012) * bh) end
local function text(t, x, y, s, c, a, schrift) vh.draw.text(U(t), ox + x * bw, oy + y * bh, s * bh, c, a or 0, schrift or 0) end
local breiten, zahl = {}, 0
local function breite(t, s)
  local k = s .. t
  if breiten[k] then return breiten[k] end
  if zahl > 600 then breiten, zahl = {}, 0 end
  local w, h = vh.screen()
  local b = w and vh.text_width(t, s, 0) * w / h * 2 or 0
  if b <= 0 then return utf8.len(t) * s * 1.02 end
  breiten[k], zahl = b, zahl + 1
  return b
end
local function kuerze(t, s, max)
  t = U(t)
  if breite(t, s) <= max then return t end
  local n = utf8.len(t)
  while n > 1 and breite(t:sub(1, utf8.offset(t, n) - 1) .. "…", s) > max do n = n - 1 end
  return t:sub(1, utf8.offset(t, n) - 1) .. "…"
end
local function absatz(t, x, y, s, c, max)
  local zeile = ""
  t = U(t)
  for wort in t:gmatch("%S+") do
    local neu = zeile == "" and wort or zeile .. " " .. wort
    if breite(neu, s) > max and zeile ~= "" then
      text(zeile, x, y, s, c)
      y, zeile = y + s * 1.35, wort
    else
      zeile = neu
    end
  end
  text(zeile, x, y, s, c)
  return y + s * 1.35
end
local function stern(x, y, r, c)
  local p = {}
  for i = 0, 9 do
    local w, d = -math.pi / 2 + i * math.pi / 5, i % 2 == 0 and r or r * .42
    p[i] = {ox + (x + math.cos(w) * d * 2) * bw, oy + (y + math.sin(w) * d) * bh}
  end
  local mx, my = ox + x * bw, oy + y * bh
  for i = 0, 9 do
    local a, b = p[i], p[(i + 1) % 10]
    vh.draw.poly({mx, my, a[1], a[2], b[1], b[2]}, c)
  end
end
local function sterne(x, y, n, r)
  for i = 1, 5 do stern(x + (i - 1) * r * 4.8, y, r, i <= n and GELB or LINIE) end
end
local function zeile(links, rechts, y, c)
  rechts = U(rechts)
  text(kuerze(links, .022, .88 - breite(rechts, .022) - .03), RAND, y, .022, GRAU)
  text(rechts, 1 - RAND, y, .022, c or TINTE, 2)
  return y + .034
end
local function titel(t, y) text(t, RAND, y, .032, TINTE) return y + .052 end

-- ---- Seiten: zeichnen ihren Inhalt ab y und geben ihre Knöpfe zurück ----
local function meldung(ok, warum) if not ok then S.hinweis(warum, "Flitz") end end
local function knopf(t, fn, info, farbe) return {t = t, fn = fn, info = info, farbe = farbe} end

local function tief(fn) return function() H.stapel[#H.stapel + 1] = {fn = fn, fokus = H.fokus} H.fokus, H.sicher = 1, nil end end
local function hoch()
  local s = table.remove(H.stapel)
  if s then H.fokus, H.sicher = s.fokus, nil end
  return s ~= nil
end
local function sag(t) if t then S.hinweis(t, "Flitz") end end
local function antwort(ok, t) sag(t) end

-- ---- Unterseiten ----
local function seite_ziele(y)
  y = titel("Tagesziele", y)
  for _, z in ipairs(T.heute()) do
    local t, stand, lohn, anteil = T.text(z)
    karte(RAND, y, .89, .105, WEISS)
    text(kuerze(t, .022, .81), RAND + .04, y + .012, .022, TINTE)
    text(stand, RAND + .04, y + .044, .020, z.fertig and GRUEN or GRAU)
    text(W.geld(lohn), 1 - RAND - .04, y + .044, .020, GRUEN, 2)
    rect(RAND + .04, y + .082, .81, .008, LINIE)
    rect(RAND + .04, y + .082, .81 * anteil, .008, z.fertig and GRUEN or GELB)
    y = y + .117
  end
  y = absatz(U("Alle drei geschafft: %s extra. Morgen im Spiel gibt es neue.", W.geld(D.ZIEL_BONUS)), RAND, y + .004, .021, GRAU, .88)
  return {knopf("Zurück", hoch)}, y + .012
end
local function seite_bewerten(y)
  local z = G.offen
  if not z then return {knopf("Zurück", hoch)}, titel("Schon bewertet", y) end
  y = titel(U("%s bewerten", z.n), y)
  y = absatz(z.aerger and "Es gab Ärger. Gibst du ein oder zwei Sterne, schickt Flitz dir seltener solche Fahrgäste." or
    "Die Fahrt war friedlich. Wer grundlos schlecht bewertet, bekommt es zurück.", RAND, y, .021, GRAU, .88) + .012
  local k = {}
  for _, n in ipairs({5, 4, 3, 2, 1}) do
    k[#k + 1] = knopf(W.zahl_sterne(n), function() sag(G.bewerte(n)) hoch() end, nil, n >= 4 and GRUEN or n <= 2 and ROT or nil)
  end
  k[#k + 1] = knopf("Sperren", function() G.sperre({n = z.n, m = z.m}) sag(U("%s kann dich nicht mehr bestellen.", z.n)) hoch() end, "Kann dich nie wieder bestellen", ROT)
  return k, y
end
local function seite_beschwerde(y)
  local b = K.s.beschwerde
  if not b then return {knopf("Zurück", hoch)}, titel("Beschwerde erledigt", y) end
  y = titel(U("Beschwerde von %s", b.n), y)
  y = absatz(U("Vorwurf: %s.", D.VERGEHEN[b.k].name) .. " " .. U(b.video and "Deine Dashcam hat alles aufgenommen. Das Video zeigt aber auch, wenn es stimmt." or
    "Ohne Dashcam steht Aussage gegen Aussage."), RAND, y, .021, GRAU, .88)
  y = zeile("Antworte innerhalb von", W.zahl_fahrten(b.rest + 1), y + .006) + .008
  return {knopf(b.video and "Video einreichen" or "Widersprechen", function() sag(X.widersprechen()) hoch() end, b.video and "War es wahr, kostet es doppelt" or "Klappt selten", GRUEN),
    knopf("Strafe zahlen", function() sag(X.akzeptieren()) hoch() end, U("%s und zwei Sterne", W.geld(D.BESCHWERDE.strafe)))}, y
end
local function seite_fund(s)
  return function(y)
    y = titel("Fundsache", y)
    y = absatz(U("%s hat %s bei dir vergessen und wartet bei %s.", s.n, s.was, s.ort), RAND, y, .021, TINTE, .88)
    y = zeile("Zeit noch", W.zahl_fahrten(s.rest + 1), y + .006) + .008
    return {knopf("Zurückbringen", function()
      if F.f or F.angebot or L.l then return sag("Bring erst zu Ende, was gerade läuft.") end
      L.bring_zurueck(s)
      H.stapel = {}
      H.fokus = 1
    end, U("%s Finderlohn und fünf Sterne", W.geld(s.lohn)), GRUEN),
      knopf("Behalten", function() sag(X.behalten(s)) hoch() end, U("%s, kann aber auffliegen", W.geld(s.wert)), ROT)}, y
  end
end
local function seite_leute(name, liste, leer, wie, fn)
  return function(y)
    y = titel(name, y)
    local k = {}
    for i, g in ipairs(liste()) do
      k[i] = knopf(g.n, function()
        if H.sicher == i then H.sicher = nil fn(g) else H.sicher = i end
      end, H.sicher == i and wie or g.fahrten and U("%s mit dir", W.zahl_fahrten(g.fahrten)) or "Gesperrt")
    end
    if #k == 0 then
      y = absatz(leer, RAND, y, .021, GRAU, .88) + .012
      k[1] = knopf("Zurück", hoch)
    end
    return k, y
  end
end
local seite_gaeste = seite_leute("Stammgäste", function() return K.s.gaeste end, "Noch keine. Wer dir fünf Sterne gibt, bestellt dich vielleicht wieder.", "Noch mal drücken zum Sperren", G.sperre)
local seite_gesperrt = seite_leute("Gesperrte Fahrgäste", function() return K.s.gesperrt end, "Du hast niemanden gesperrt.", "Noch mal drücken zum Entsperren", G.entsperre)

local function seite_fahrer(a)
  return function(y)
    local f = a.fahrer
    if not f then return {knopf("Zurück", hoch)}, titel("Nicht mehr angestellt", y) end
    y = titel(f.n, y)
    sterne(RAND + .02, y + .010, f.k, .010)
    y = y + .036
    y = zeile("Auto", a.name, y)
    y = zeile("Stand", V.zustand(a), y, (V.bedarf(a)) and ROT or GRUEN)
    y = zeile("Lohn", U("%d %% der Einnahmen", f.anteil), y)
    y = zeile("Fahrten", tostring(f.fahrten), y)
    y = zeile("Hat dir gebracht", W.geld(f.brachte), y, GRUEN)
    y = zeile("Untersuchung", a.hu > 0 and U("noch %s", W.zahl_fahrten(a.hu)) or "fällig", y) + .010
    local k = {}
    local was, preis, danach = V.bedarf(a)
    if was then
      k[1] = knopf(was, function()
        K.zahle(preis, {was:gsub(" bezahlen", "") .. " %s", a.name}, function(ok, warum)
          if ok then danach() K.speichern() end
          meldung(ok, warum)
        end)
      end, W.geld(preis), GRUEN)
    end
    k[#k + 1] = knopf("Kündigen", function()
      if H.sicher ~= "k" then H.sicher = "k" return end
      V.kuendigen(a)
      hoch()
    end, H.sicher == "k" and "Noch mal drücken zum Kündigen" or "Das Auto ist danach wieder frei", ROT)
    return k, y
  end
end
local function seite_flotte(y)
  y = titel("Deine Flotte", y)
  y = absatz("Angestellte fahren mit deinen anderen Autos, solange du spielst. Gute kosten mehr und machen weniger Ärger.", RAND, y, .021, GRAU, .88) + .010
  local k = {}
  for _, a in ipairs(K.s.autos) do
    if a.fahrer then k[#k + 1] = knopf(a.fahrer.n .. ", " .. a.name, tief(seite_fahrer(a)), V.zustand(a), V.bedarf(a) and ROT or nil) end
  end
  for _, b in ipairs(V.bewerber()) do
    k[#k + 1] = knopf(U("%s einstellen", b.n), function() V.einstellen(b, antwort) end,
      U("Können %d von 5, %d %% Lohn, %s Handgeld", b.k, b.anteil, W.geld(b.handgeld)), GRUEN)
  end
  if #k == 0 then k[1] = knopf("Zurück", hoch) end
  return k, y
end

-- Firma, Versicherung und Großer Abend stehen in seiten.lua
local X2 = require("seiten")({H = H, titel = titel, absatz = absatz, zeile = zeile, knopf = knopf, tief = tief, hoch = hoch, sag = sag, antwort = antwort, karte = karte, text = text, rect = rect, sterne = sterne,
  kuerze = kuerze, RAND = RAND, TINTE = TINTE, GRAU = GRAU, GRUEN = GRUEN, ROT = ROT, WEISS = WEISS, GELB = GELB, flotte = tief(seite_flotte)})
local function seite_termin(z)
  return function(y)
    y = titel("Vorbestellung", y)
    y = absatz(U("%s wartet bei %s und will nach %s.", z.n, z.ort, z.ziel), RAND, y, .021, TINTE, .88) + .006
    y = zeile("Abholung", U("%s Uhr", E.uhrzeit(z.um)), y)
    y = zeile("Jetzt ist es", U("%s Uhr", E.uhrzeit(S.uhr())), y)
    y = zeile("Preis", W.geld(z.preis), y)
    y = zeile("Pünktlich dazu", W.geld(D.TERMIN.bonus), y, GRUEN) + .010
    local k = {}
    if E.termin_reif(z) then
      k[1] = knopf("Fahrt starten", function()
        if F.f or F.angebot or L.l then return sag("Bring erst zu Ende, was gerade läuft.") end
        F.termin(z)
        if F.f then H.stapel, H.fokus = {}, 1 end
      end, nil, GRUEN)
    else
      y = absatz("Starten kannst du ab einer Stunde vorher.", RAND, y, .021, GRAU, .88) + .010
    end
    k[#k + 1] = knopf("Termin absagen", function() E.termin_weg(z) K.speichern() hoch() end, "Kostet nichts")
    return k, y
  end
end
-- ---- Mietwagen und Flitz Black ----
local function seite_miete(y)
  y = titel("Mietwagen", y)
  local m = K.s.miete
  if m then
    local e = J.eintrag()
    if e then y = zeile("Dein Mietwagen", e.name, y, GRUEN) y = zeile("Kennzeichen", e.schild, y) end
    y = zeile("Je Spieltag", W.geld(J.art(m.id).preis), y)
    local s = Q.eigen(J.schaden())
    y = zeile("Schaden bisher", s > 0 and W.geld(s) or "Keiner", y, s > 0 and ROT or GRUEN) + .012
    return {knopf(J.fehlt() and "Mietwagen holen" or "Herbringen lassen", function() J.bringen(antwort) end, J.fehlt() and "Kostenlos" or W.geld(D.MIETE.bringen), GRUEN),
      knopf("Zurückgeben", function() J.zurueck(antwort) end, s > 0 and U("Der Schaden kostet %s", W.geld(s)) or "Kostet nichts", ROT)}, y
  end
  y = absatz("Ohne Anmeldung und Untersuchung. Die Miete zahlst du nur an Spieltagen, an denen du fährst. Schäden zahlst du bei der Rückgabe.", RAND, y, .021, GRAU, .88) + .008
  local a = D.MIETE.arten[H.fokus]
  if a then y = absatz(a.text, RAND, y, .021, TINTE, .88) end
  local k = {}
  for i, x in ipairs(D.MIETE.arten) do k[i] = knopf(x.name, function() J.nimm(x.id, antwort) end, U("%s je Spieltag", W.geld(x.preis))) end
  return k, y + .012
end
local function miet_knopf()
  local e = K.s.miete and J.eintrag()
  return knopf("Mietwagen", tief(seite_miete), e and (J.fehlt() and "Wartet auf dich" or e.name) or U("Ab %s je Spieltag", W.geld(D.MIETE.arten[1].preis)), e and GRUEN or nil)
end
local function seite_black(y)
  y = titel("Flitz Black", y)
  y = absatz("Gäste mit Geld: doppelter Preis und mehr Trinkgeld. Dafür zählt jeder Fehler doppelt.", RAND, y, .021, GRAU, .88) + .010
  local l, passt = M.black(S.auto())
  for _, z in ipairs(l) do y = zeile(z[1], z[2] and "Passt" or "Fehlt", y, z[2] and GRUEN or ROT) end
  y = absatz(not K.s.black and "Ausgeschaltet." or passt and "Alles passt. Die Bestellungen kommen von selbst." or "Ein Luxusauto gibt es auch als Mietwagen.", RAND, y + .010, .021, TINTE, .88) + .012
  return {knopf(K.s.black and "Ausschalten" or "Einschalten", function() K.s.black = not K.s.black K.speichern() end, nil, not K.s.black and GRUEN or nil), miet_knopf()}, y
end
-- ---- Abo, Zielrichtung, automatisch annehmen, letzte Tage ----
local function prozent(v) return U("%d %%", math.floor(v * 100 + .5)) end
local function seite_abo(y)
  y = titel("Fahrer-Abo", y)
  local a, gebucht = K.s.abo, N.gebucht()
  if gebucht then
    y = zeile("Dein Abo", gebucht.name, y, GRUEN)
    y = zeile("Bisher bezahlt", W.geld(a.bezahlt), y)
    y = zeile("Bisher gespart", W.geld(a.gespart), y, a.gespart >= a.bezahlt and GRUEN or ROT)
    if N.ruht() then y = absatz("Ruht unter 3 Sternen und kostet solange nichts.", RAND, y, .020, ROT, .88)
    elseif a.danach then y = absatz(a.danach == "ende" and "Gekündigt. Heute gilt es noch." or U("Ab morgen: %s.", N.plan(a.danach).name), RAND, y, .020, GRAU, .88) end
  else
    y = absatz(U("Kostet nur an Spieltagen, an denen du fährst.") .. (K.s.probe and "" or " " .. U("Der erste Tag ist gratis.")), RAND, y, .021, GRAU, .88)
  end
  y = y + .010
  -- Was das gewählte Abo kann
  local p = D.ABOS[H.fokus] or gebucht or D.ABOS[1]
  karte(RAND, y, .89, .262, WEISS)
  text(p.name, RAND + .04, y + .012, .028, TINTE)
  text(U("%s am Tag", W.geld(p.preis)), 1 - RAND - .04, y + .016, .022, TINTE, 2)
  local punkte = {U("Flitz behält %s statt %s", prozent(N.satz(p)), prozent(K.rang().provision)), p.richtungen > 9 and "Zielrichtung, so oft du willst" or U("Zielrichtung %d-mal am Tag", p.richtungen)}
  if p.versicherung then punkte[#punkte + 1] = "Versicherung und Pannendienst gratis" end
  if p.schneller then punkte[#punkte + 1] = U("Bestellungen kommen %s-mal so schnell", W.sterne(p.schneller)) end
  if p.serie then punkte[#punkte + 1] = "Doppelte Serienprämie" end
  if p.schutz then punkte[#punkte + 1] = "Geprellte Fahrten werden voll ersetzt" end
  for i, t in ipairs(punkte) do
    rect(RAND + .04, y + .034 + i * .033, .012, .006, GELB)
    text(kuerze(t, .020, .76), RAND + .075, y + .026 + i * .033, .020, GRAU)
  end
  local k = {}
  for i, o in ipairs(D.ABOS) do
    local mein = gebucht == o
    k[i] = knopf(mein and U("%s, dein Abo", o.name) or o.name, function() N.buche(o.id, antwort) end,
      mein and (a.danach and "Drücken und behalten" or "Läuft") or U("%s je Spieltag", W.geld(o.preis)), mein and GRUEN or nil)
  end
  if gebucht and a.danach ~= "ende" then k[#k + 1] = knopf("Abo kündigen", function() N.kuendige(antwort) end, "Geht jeden Tag", ROT) end
  return k, y + .276
end
local function abo_knopf()
  local p = N.gebucht()
  return knopf("Fahrer-Abo", tief(seite_abo), p and (N.ruht() and U("%s, ruht", p.name) or p.name) or K.s.probe and "Weniger abgeben, mehr verdienen" or "Der erste Tag ist gratis", not p and GRUEN or nil)
end
local function seite_richtung(y)
  y = titel("Zielrichtung", y)
  local r = K.s.richtung
  if r then
    y = absatz(U("Du bekommst nur Fahrten Richtung %s.", r.n), RAND, y, .021, TINTE, .88) + .012
    return {knopf("Ausschalten", function() M.richtung_aus() hoch() end, "Wieder Fahrten in alle Richtungen")}, y
  end
  local rest = M.richtung_rest()
  y = absatz("Wähl ein Viertel. Dann kommen nur Fahrten, die dich näher heranbringen.", RAND, y, .021, GRAU, .88)
  y = zeile("Heute noch", rest > 9 and "So oft du willst" or U("%d-mal", math.max(0, rest)), y + .006, rest <= 0 and ROT or nil) + .008
  local k = {}
  for i, v in ipairs(O.viertel_um(S.ort(S.ich()), 1000, 9000)) do
    if i > D.RICHTUNG.auswahl then break end
    k[i] = knopf(v.n, function()
      local ok, t = M.richtung_setzen(v)
      sag(t)
      if ok then hoch() end
    end, U("%s entfernt", W.strecke(v.d)))
  end
  if #k == 0 then k[1] = knopf("Zurück", hoch) end
  return k, y
end
local function seite_annehmen(y)
  y = titel("Automatisch annehmen", y)
  y = absatz("Dann musst du beim Fahren nicht aufs Handy schauen.", RAND, y, .021, GRAU, .88) + .012
  local k = {}
  for i, w in ipairs({{"aus", "Aus", "Du entscheidest jedes Mal"}, {"gute", "Nur gute Fahrten", U("Ab %s und %s Sternen", W.geld(D.AUTOMATIK.ab), W.sterne(D.AUTOMATIK.sterne))}, {"alle", "Alle", "Auch schwierige Fahrgäste"}}) do
    local an = K.s.annehmen == w[1]
    k[i] = knopf(w[2], function() K.s.annehmen = w[1] K.speichern() end, an and "Ausgewählt" or w[3], an and GRUEN or nil)
  end
  return k, y
end
local TAGE = {[0] = "So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"}
local function seite_tage(y)
  y = titel("Letzte Tage", y)
  local l, max, summe, fahrten = {}, 1, 0, 0
  if K.s.tag.umsatz > 0 or K.s.tag.fahrten > 0 then l[1] = K.s.tag end
  for _, t in ipairs(K.s.tage) do if #l < 7 then l[#l + 1] = t end end
  for _, t in ipairs(l) do max, summe, fahrten = math.max(max, t.umsatz), summe + t.umsatz, fahrten + t.fahrten end
  if #l == 0 then return {knopf("Zurück", hoch)}, absatz("Noch leer. Nach deiner ersten Fahrt siehst du hier jeden Tag.", RAND, y, .021, GRAU, .88) + .012 end
  for i, t in ipairs(l) do
    local heute = t.datum == S.datum()
    text(heute and "Heute" or TAGE[t.w] or "", RAND, y + .004, .021, TINTE)
    rect(.20, y + .006, .48, .020, LINIE)
    rect(.20, y + .006, .48 * t.umsatz / max, .020, heute and GRUEN or GELB)
    text(W.geld(t.umsatz), 1 - RAND, y + .004, .021, TINTE, 2)
    y = y + .042
  end
  y = zeile("Zusammen", W.geld(summe), y + .012)
  y = zeile("Fahrten", tostring(fahrten), y)
  if fahrten > 0 then y = zeile("Im Schnitt je Fahrt", W.geld(summe // fahrten), y) end
  return {knopf("Zurück", hoch)}, y + .012
end
local function seite_blitzer(y)
  y = titel("Bekannte Blitzer", y)
  if #K.s.blitzer == 0 then y = absatz("Du wurdest noch nirgends geblitzt. Feste Blitzer stehen immer an derselben Stelle und werden hier gemerkt.", RAND, y, .021, GRAU, .88) end
  for i = 1, math.min(14, #K.s.blitzer) do y = zeile(K.s.blitzer[i], "", y) end
  return {knopf("Zurück", hoch)}, y + .012
end
-- Was hier vor Ort geht: tanken, Werkstatt, Kaffee
local function vor_ort(k, nur_tanken)
  local auto = S.auto()
  local e = auto and K.eintrag(auto)
  if e and E.nah.tanken and (e.tank or 100) < 95 then
    k[#k + 1] = knopf(E.strom(e) and "Aufladen" or "Volltanken", function()
      if S.tempo(auto) > 1.2 then return sag("Halt erst an.") end
      E.tanken(e, function(ok, t) sag(t) if ok then F.getankt() end end)
    end, F.f and F.f.phase == "unterwegs" and U("%s, nervt den Fahrgast", W.geld(E.tankpreis(e))) or W.geld(E.tankpreis(e)), GRUEN)
  end
  if nur_tanken then return k end
  if e and E.nah.werkstatt then
    for _, teil in ipairs({"reifen", "bremsen"}) do
      if (e[teil] or 100) < 90 then
        k[#k + 1] = knopf(teil == "reifen" and "Neue Reifen" or "Neue Bremsen", function() E.reparieren(e, teil, antwort) end,
          U("%s, jetzt %d %%", W.geld(D.WERKSTATT[teil]), e[teil] // 1), GRUEN)
      end
    end
  end
  if E.nah.kaffee then k[#k + 1] = knopf("Kaffee trinken", function() E.kaffee(antwort) end, U("%s, macht wacher", W.geld(D.MUEDE.kaffee_preis)), GRUEN) end
  return k
end

-- Was unter Fahrten noch auf dich wartet
local function offenes(k)
  vor_ort(k)
  for _, z in ipairs(K.s.termine) do
    k[#k + 1] = knopf(U("Termin mit %s", z.n), tief(seite_termin(z)), E.termin_reif(z) and U("Jetzt starten, Abholung %s", E.uhrzeit(z.um)) or U("Um %s Uhr", E.uhrzeit(z.um)), E.termin_reif(z) and GRUEN or nil)
  end
  if K.s.beschwerde then k[#k + 1] = knopf(U("Beschwerde von %s", K.s.beschwerde.n), tief(seite_beschwerde), "Wartet auf deine Antwort", ROT) end
  if G.offen then k[#k + 1] = knopf(U("%s bewerten", G.offen.n), tief(seite_bewerten), "Deine letzte Fahrt") end
  for _, s in ipairs(K.s.funde) do k[#k + 1] = knopf(U("Fundsache von %s", s.n), tief(seite_fund(s)), (U(s.was):gsub("^%l", string.upper))) end
  local z = M.zone
  if z and F.online then
    k[#k + 1] = knopf(U("Gefragt: %s", z.n), function() sag(U("Auf der Karte markiert, %s.", E.weg_nach(z))) end, U("%s-fache Preise bis %s Uhr", W.sterne(z.faktor), E.uhrzeit(z.bis)), GRUEN)
  end
  X2.abend_knopf(k)
  k[#k + 1] = knopf("Tagesziele", tief(seite_ziele), U("%d von 3 geschafft", T.geschafft()))
  if K.s.schein then
    k[#k + 1] = knopf("Zielrichtung", tief(seite_richtung), K.s.richtung and U("Nur Fahrten Richtung %s", K.s.richtung.n) or "Aus", K.s.richtung and GRUEN or nil)
    k[#k + 1] = knopf("Automatisch annehmen", tief(seite_annehmen), K.s.annehmen == "alle" and "Alle" or K.s.annehmen == "gute" and "Nur gute Fahrten" or "Aus", K.s.annehmen ~= "aus" and GRUEN or nil)
    for _, w in ipairs({{"fahrt", "Wieder Fahrgäste fahren", K.s.modus == "eil" and "Gerade kommen nur Eilaufträge" or "Gerade kommen nur Lieferungen"}, {"essen", "Essen ausliefern", "Statt Fahrgästen"}, {"eil", "Eilkurier fahren", "Gut bezahlt, aber die Uhr läuft"}}) do
      if K.s.modus ~= w[1] then
        k[#k + 1] = knopf(w[2], function()
          if w[1] ~= "fahrt" and K.schnitt() < D.SCHLECHT then return sag("Unter 3 Sternen gibt es keine Lieferungen.") end
          K.s.modus = w[1]
          L.leer = false
          K.speichern()
        end, w[3])
      end
    end
  end
  return k
end

local function seite_fahrten(y)
  local a, f = F.angebot, F.f
  local p = C.lauf
  if p then
    y = titel("Polizeikontrolle", y)
    if p.frage then
      y = absatz(U("Vorwurf: %s.", p.frage.text), RAND, y, .022, TINTE, .88) + .012
      local k = {}
      local info = {"Normale Strafe", "Klappt manchmal, sonst wird es teurer", "Entlastet dich nur, wenn du recht hast"}
      for i, t in ipairs(p.frage.optionen) do k[i] = knopf(t, function() A.waehle(i) end, info[i]) end
      return k, y
    end
    y = absatz(p.steht and "Bleib stehen, bis die Kontrolle vorbei ist. Wegfahren gilt als Flucht." or "Fahr rechts ran und halt an. Wer weiterfährt, wird gesucht und bekommt Punkte.", RAND, y, .021, GRAU, .88)
    return {}, y
  end
  if a then
    y = titel(a.art == "eil" and "Eilkurier" or a.essen and "Essen ausliefern" or a.abend and "Großer Abend" or a.heikel and "Heikle Fahrt" or a.typ == "vip" and "Flitz Black" or "Neue Fahrt", y)
    local tiefer = a.zusatz and .030 or 0
    karte(RAND, y, .89, .235 + tiefer, WEISS)
    text(a.name, RAND + .04, y + .016, .028, TINTE)
    stern(.79, y + .031, .012, GELB)
    text(W.sterne(a.sterne), 1 - RAND - .04, y + .018, .024, TINTE, 2)
    text(kuerze(U("Von %s", a.startname), .021, .8), RAND + .04, y + .062, .021, GRAU)
    text(kuerze(U("Nach %s, %s", a.zielname, a.viertel), .021, .8), RAND + .04, y + .092, .021, GRAU)
    text(U("%s, Abholung in %s", W.strecke(a.meter), W.strecke(a.anfahrt)), RAND + .04, y + .122, .021, GRAU)
    if a.zusatz then text(kuerze(a.zusatz, .021, .8), RAND + .04, y + .152, .021, GRUEN) y = y + tiefer end
    text(W.geld(a.summe or a.preis), RAND + .04, y + .165, .042, TINTE)
    if a.aufschlag > 1 then text(U("%s-facher Tarif", W.sterne(a.aufschlag)), 1 - RAND - .04, y + .178, .021, GRUEN, 2) end
    y = y + .25
    rect(RAND, y, .89 * W.grenze((a.bis - S.zeit()) / (D.ANGEBOT_S * 1000), 0, 1), .006, GELB)
    local k = {knopf("Annehmen", F.annehmen, nil, GRUEN), knopf("Ablehnen", F.ablehnen, not a.essen and not a.heikel and K.s.serie > 0 and U("Beendet deine Serie von %s", W.zahl_fahrten(K.s.serie)) or nil)}
    if a.heikel then k[3] = knopf("Der Polizei melden", F.melden, U("Bringt %s", W.geld(D.HEIKEL.melden))) end
    return k, y + .024
  end
  local l = L.l
  if l then
    y = titel(l.art == "fund" and "Fundsache" or "Lieferung läuft", y)
    karte(RAND, y, .89, .135, WEISS)
    local z = A.zeile
    text(l.name, RAND + .04, y + .014, .028, TINTE)
    if l.preis then text(W.geld(l.preis), 1 - RAND - .04, y + .016, .024, TINTE, 2) end
    text(kuerze(z and z[1] or "", .021, .8), RAND + .04, y + .062, .021, GRAU)
    text(kuerze(z and z[2] or "", .021, .8), RAND + .04, y + .092, .021, GRAU)
    return {knopf(l.art == "fund" and "Später zurückbringen" or "Lieferung absagen", function() L.absagen() end, l.art ~= "fund" and "Kostet Sterne" or nil)}, y + .155
  end
  if f then
    y = titel(f.phase == "anfahrt" and "Fahrgast abholen" or "Fahrt läuft", y)
    karte(RAND, y, .89, .165, WEISS)
    text(f.name, RAND + .04, y + .014, .028, TINTE)
    text(f.storniert and "Storniert" or W.geld(f.preis), 1 - RAND - .04, y + .016, .024, f.storniert and ROT or TINTE, 2)
    local z = A.zeile
    text(kuerze(z and z[1] or "", .021, .8), RAND + .04, y + .062, .021, GRAU)
    text(kuerze(z and z[2] or "", .021, .8), RAND + .04, y + .092, .021, GRAU)
    text(kuerze(f.zielname .. ", " .. f.viertel, .021, .8), RAND + .04, y + .122, .021, GRAU)
    if f.mit then
      y = y + .036
      text(kuerze(U("Dazu: %s nach %s", f.mit.name, f.mit.zielname), .021, .88), RAND, y + .142, .021, GRAU)
    end
    if f.laune then
      y = y + .036
      text("Laune", RAND, y + .142, .021, GRAU)
      sterne(.24, y + .154, math.floor(f.laune + .5), .010)
      if next(f.vergehen) then
        text(kuerze(W.liste(f.vergehen), .020, .88), RAND, y + .172, .020, ROT)
        y = y + .032
      end
    end
    local k = {}
    if f.phase == "anfahrt" or f.phase == "einsteigen" then
      k[1] = knopf("Fahrt absagen", F.abbrechen, "Gibt zwei Sterne")
    elseif f.phase == "unterwegs" or f.phase == "weigert" then
      if f.karte and not f.aerger then  -- eine Frage des Fahrgasts
        y = absatz(U(f.karte.titel) .. ". " .. U(f.karte.text), RAND, y + .18, .021, TINTE, .88) - .175
        for i, t in ipairs(f.karte.optionen) do k[i] = knopf(t, function() A.waehle(i) end, nil, i == 1 and not f.karte.gespraech and GRUEN or nil) end
      end
      if f.phase == "unterwegs" and K.s.snacks > 0 and not f.snack then k[#k + 1] = knopf("Snack anbieten", F.snack, U("Noch %d", K.s.snacks)) end
      if f.phase == "unterwegs" and not f.storniert then k[#k + 1] = knopf("Hier rauslassen", F.hier) end
      vor_ort(k, true)
      if f.aerger then k[#k + 1] = knopf("Zureden", function() if f.karte then A.weg(f.karte) f.karte = nil end F.zureden() end) end
      k[#k + 1] = knopf("Rauswerfen", function() if f.karte then A.weg(f.karte) f.karte = nil end F.rauswerfen() end)
      k[#k + 1] = knopf("Polizei rufen", F.polizei, f.heikel and U("Bringt %s Belohnung", W.geld(D.HEIKEL.belohnung)) or not f.aerger and "Ohne Grund kostet das" or nil, ROT)
    end
    return k, y + .185
  end
  y = titel(F.online and "Du bist online" or "Du bist offline", y)
  local n, auf = F.lage()
  karte(RAND, y, .89, .125, WEISS)
  text("Nachfrage gerade", RAND + .04, y + .016, .021, GRAU)
  text(n > .75 and "Sehr hoch" or n > .55 and "Hoch" or n > .4 and "Normal" or "Gering", 1 - RAND - .04, y + .016, .021, TINTE, 2)
  rect(RAND + .04, y + .055, .81, .012, LINIE)
  rect(RAND + .04, y + .055, .81 * n, .012, GELB)
  text(auf > 1 and U("Fahrpreise gerade %s-fach", W.sterne(auf)) or "Fahrpreise ohne Aufschlag", RAND + .04, y + .080, .021, GRAU)
  y = y + .145
  local heute = K.s.tag.datum == S.datum() and K.s.tag or {umsatz = 0, fahrten = 0}
  y = zeile("Heute verdient", W.geld(heute.umsatz), y)
  y = zeile("Fahrten heute", tostring(heute.fahrten), y)
  if K.s.serie > 0 then
    local ab, lohn = M.stufe(K.s.serie)
    y = zeile(U("Serie: %d", K.s.serie), U("%s bei %d", W.geld(lohn * (N.hat("serie") or 1)), ab), y, GRUEN)
  end
  local l = F.letzte
  if l then
    y = zeile(U("Letzte Fahrt mit %s", l.name), l.sterne and W.zahl_sterne(l.sterne) or "Keine Wertung", y)
    if l.maengel ~= "" then
      text(kuerze(U("Abzug: %s", l.maengel), .020, .88), RAND, y, .020, ROT)
      y = y + .034
    end
  end
  local warum = K.einwand(S.auto())
  if F.online then
    y = absatz(K.s.modus == "eil" and (L.leer and "Hier gibt es keine Aufträge. Fahr in die Stadt." or "Fahr herum. Eilaufträge kommen von selbst.") or K.s.modus == "essen" and (L.leer and "Hier gibt es kein Restaurant. Fahr in die Stadt." or "Fahr herum. Essensbestellungen kommen von selbst.") or "Fahr herum. Bestellungen kommen von selbst.", RAND, y + .008, .021, GRAU, .88) + .012
    return offenes({knopf("Offline gehen", function() F.geh_offline() end)}), y
  end
  if warum then
    if not K.s.schein and K.s.fahrten == 0 then y = absatz(U("Flitz schenkt dir %s Startgeld. Das reicht für Schein und Anmeldung.", W.geld(D.KONTO.startgeld)), RAND, y + .008, .021, GRUEN, .88) end
    y = absatz(warum, RAND, y + .008, .021, ROT, .88) + .012
    local k = {}
    if S.auto() and not K.gesperrt(S.auto()) or not K.s.schein then k[1] = knopf("Zur Anmeldung", function() H.tab, H.fokus = 2, 1 end, nil, GRUEN) end
    if K.s.schein and (not S.auto() or not K.eintrag(S.auto())) then k[#k + 1] = miet_knopf() end
    return offenes(k), y
  end
  local v = Q.gewaehlt()
  local kosten = K.s.versichert ~= S.datum() and not (v.id == "basis" and N.gebucht() and N.gebucht().versicherung and not N.ruht()) and U("%s %s", v.id == "basis" and "Tagesversicherung" or v.name, W.geld(Q.preis(v))) or nil
  return offenes({knopf("Online gehen", F.geh_online, kosten, GRUEN)}), y + .012
end

local function seite_auto(y)
  y = titel("Dein Auto", y)
  local auto = S.auto()
  local e = auto and K.eintrag(auto)
  local k = {}
  karte(RAND, y, .89, .165, WEISS)
  if auto then
    local _, name, klasse = S.modell(auto)
    text(kuerze(name, .028, .8), RAND + .04, y + .014, .028, TINTE)
    text(U("Kennzeichen %s", S.kennzeichen(auto) or "noch keins"), RAND + .04, y + .062, .021, GRAU)
    text(U("Zustand %d %%", S.zustand(auto) * 100 // 1), RAND + .04, y + .092, .021, GRAU)
    if e then
      text(U(e.dreckig and "%s, innen dreckig" or "%s, innen sauber", D.KLASSEN[e.klasse].name), RAND + .04, y + .122, .021, e.dreckig and ROT or GRUEN)
    else
      text(klasse == "nein" and "Nicht zulassbar" or K.gesperrt(auto) and "Von Flitz gesperrt" or "Nicht angemeldet", RAND + .04, y + .122, .021, ROT)
    end
  else
    text("Du sitzt in keinem Auto", RAND + .04, y + .014, .026, TINTE)
    absatz("Setz dich ans Steuer, dann siehst du hier Zustand und Anmeldung.", RAND + .04, y + .062, .021, GRAU, .8)
  end
  y = y + .185
  if e then
    local function wert(name, v, ab) y = zeile(name, ("%d %%"):format(v // 1), y, v < ab and ROT or GRUEN) end
    wert(E.wort(e), e.tank or 100, D.TANK.warnung)
    wert("Reifen", e.reifen or 100, D.WERKSTATT.warnung)
    wert("Bremsen", e.bremsen or 100, D.WERKSTATT.warnung)
    vor_ort(k)
    local frei = not (F.f or L.l)
    if frei and not E.nah.tanken and (e.tank or 100) < 60 then
      k[#k + 1] = knopf(E.strom(e) and "Zur nächsten Ladestation" or "Zur nächsten Tankstelle", function() local d = E.weg_zu(O.tanken) sag(d and U("Auf der Karte markiert, %s.", d)) end)
    end
    if frei and not E.nah.werkstatt and math.min(e.reifen or 100, e.bremsen or 100) < 60 then
      k[#k + 1] = knopf("Zur nächsten Werkstatt", function() local d = E.weg_zu(O.werkstatt) sag(d and U("Auf der Karte markiert, %s.", d)) end)
    end
  end
  text(U("Angemeldet: %d von %d", K.zahl_autos(), D.MAX_AUTOS), RAND, y, .021, GRAU)
  y = y + .036
  if Z.arbeitet then
    text("Dein Antrag wird bearbeitet ...", RAND, y, .021, GRUEN)
    y = y + .036
  end
  for _, o in ipairs(Z.angebot(auto)) do
    k[#k + 1] = knopf(o.t, o.fn, U("Kostet %s", W.geld(o.preis)), GRUEN)
  end
  if e and e.dreckig then
    local preis = Q.hat("innen") and 0 or D.GEBUEHR.innenreinigung // (K.s.extras.bezuege and 2 or 1)
    k[#k + 1] = knopf("Innenraum reinigen", function()
      if preis == 0 then e.dreckig = false return K.speichern() end
      K.zahle(preis, "Innenreinigung", function(ok, warum) if ok then e.dreckig = false K.speichern() end meldung(ok, warum) end)
    end, preis == 0 and "Zahlt deine Versicherung" or W.geld(preis))
  end
  local schaden = e and not e.miete and not (F.f or L.l) and Q.schaden(auto)
  if schaden then
    k[#k + 1] = knopf("Schaden reparieren", function() Q.reparieren(auto, antwort) end, Q.eigen(schaden) == 0 and "Zahlt deine Versicherung" or W.geld(Q.eigen(schaden)), GRUEN)
  end
  k[#k + 1] = X2.tempomat_knopf()
  if K.s.schein then
    k[#k + 1] = X2.versicherung_knopf()
    k[#k + 1] = miet_knopf()
    k[#k + 1] = knopf("Flitz Black", tief(seite_black), not K.s.black and "Aus" or select(2, M.black(auto)) and "Bereit" or "Doppelter Preis für Luxusfahrten")
    local n = V.zahl()
    local rot = false
    for _, a in ipairs(K.s.autos) do if a.fahrer and V.bedarf(a) then rot = true end end
    k[#k + 1] = knopf("Flotte", tief(seite_flotte), rot and "Ein Auto steht" or n == 0 and "Lass andere für dich fahren" or U("%d Fahrer unterwegs", n), rot and ROT or nil)
    k[#k + 1] = X2.firma_knopf()
  end
  for i, a in ipairs(K.s.autos) do if not a.miete and not a.firma then
    k[#k + 1] = knopf((a.name or "Auto") .. " " .. (a.schild or ""), function()
      if H.sicher == i then
        table.remove(K.s.autos, i)
        H.sicher = nil
        K.speichern()
        if F.online then F.geh_offline() end
      else
        H.sicher = i
      end
    end, H.sicher == i and "Noch mal drücken zum Abmelden" or a.fahrer and U("Fährt gerade %s", a.fahrer.n) or a.hu > 0 and U("Untersuchung noch %s", W.zahl_fahrten(a.hu)) or "Untersuchung fällig")
  end end
  return k, y
end

local function seite_extras(y)
  y = titel("Ausstattung", y)
  local k = {}
  for _, x in ipairs(D.EXTRAS) do
    local hat = x.stueck and K.s.snacks > 0 and U("Noch %d", K.s.snacks) or K.s.extras[x.id] and (not x.schalter and "Eingebaut" or K.s.extras[x.id] == true and "Eingeschaltet" or "Ausgeschaltet")
    k[#k + 1] = knopf(x.name, function()
      if K.s.extras[x.id] then
        if x.schalter then K.s.extras[x.id] = K.s.extras[x.id] ~= true and true or "aus" K.speichern() end
        return
      end
      K.zahle(x.preis, x.name, function(ok, warum)
        if ok then
          if x.stueck then K.s.snacks = K.s.snacks + x.stueck else K.s.extras[x.id] = true end
          K.speichern()
        end
        meldung(ok, warum)
      end)
    end, (hat and hat .. (x.stueck and ", " .. W.geld(x.preis) or "") or W.geld(x.preis)))
  end
  local x = D.EXTRAS[H.fokus]
  if x then y = absatz(x.text, RAND, y, .021, GRAU, .88) end
  return k, math.max(y, .27) + .012
end

local function seite_geld(y)
  y = titel("Flitz-Konto", y)
  text(W.geld(K.s.guthaben), RAND, y - .004, .056, K.s.guthaben < 0 and ROT or TINTE)
  y = y + .072
  local k = {knopf("Bar auszahlen", function()
    K.auszahlen(function(ok, was)
      if ok then S.hinweis(U("%s sind jetzt in deiner Geldbörse.", W.geld(was * 100)), "Flitz") else meldung(false, was) end
    end)
  end, U("Alles über %s", W.geld(D.KONTO.startgeld))), abo_knopf()}
  if K.vorschuss_geht() then
    k[3] = knopf("Vorschuss nehmen", K.nimm_vorschuss, U("%s jetzt, %s zurück", W.geld(D.KONTO.vorschuss), W.geld(D.KONTO.zurueck)))
  end
  k[#k + 1] = knopf("Letzte Tage", tief(seite_tage), "Dein Umsatz je Spieltag")
  if K.pleite() and K.s.schein then
    k[#k + 1] = knopf("Neu anfangen", function()
      if F.online or F.f or L.l or C.lauf or Z.arbeitet then return sag("Geh erst offline.") end
      if H.sicher ~= "neu" then H.sicher = "neu" return end
      H.sicher = nil
      K.neuanfang()
      F.letzte, H.tab, H.fokus = nil, 1, 1
    end, H.sicher == "neu" and "Schein, Autos, Rang weg. Noch mal drücken" or U("Alles auf Anfang mit %s", W.geld(D.KONTO.startgeld)), ROT)
  end
  y = zeile("Auszahlbar", W.geld(K.auszahlbar()), y)
  if K.s.vorschuss > 0 then y = zeile("Vorschuss offen", W.geld(K.s.vorschuss), y, ROT) end
  y = zeile("Insgesamt verdient", W.geld(K.s.verdient), y)
  y = zeile("Gebühren und Ausgaben", W.geld(K.s.ausgaben), y)
  if K.s.woche.start then y = zeile("Nächste Steuer in", U("%d Tagen", math.max(0, K.s.woche.start + D.STEUER.tage - S.tag())), y) end
  y = y + .014
  text("Letzte Buchungen", RAND, y, .024, TINTE)
  y = y + .040
  if #K.s.verlauf == 0 then y = absatz("Noch keine. Nach deiner ersten Fahrt steht sie hier.", RAND, y, .021, GRAU, .88) end
  local viele = #k > 3
  for i = 1, math.min(viele and 4 or 6, #K.s.verlauf) do
    local b = K.s.verlauf[i]
    y = zeile(b.t, W.geld(b.c), y, b.c < 0 and ROT or GRUEN)
  end
  return k, math.max(y + .014, viele and .62 or .70)
end

local TACHO = {{"dienst", "Wenn du für Flitz fährst"}, {"immer", "Immer im Auto"}, {"aus", "Aus"}}
local function tacho_wort() for _, w in ipairs(TACHO) do if w[1] == K.s.tacho then return w[2] end end end
local function seite_tacho(y)
  y = titel("Tempoanzeige", y)
  y = absatz("Unten rechts: Straße, Limit und dein Tempo. Rot heißt, dass es Sterne kosten kann.", RAND, y, .021, GRAU, .88) + .012
  local k = {}
  for i, w in ipairs(TACHO) do
    local an = K.s.tacho == w[1]
    k[i] = knopf(w[2], function() K.s.tacho = w[1] K.speichern() end, an and "Ausgewählt" or nil, an and GRUEN or nil)
  end
  k[#k + 1] = knopf("Einheit", function() K.s.mph = not K.s.mph K.speichern() end, Y.einheit())
  return k, y
end
-- Die Sprache: wie das Spiel oder fest. Die Namen der Sprachen stehen immer in ihrer eigenen Sprache
local function seite_einstellungen(y)
  y = titel("Einstellungen", y)
  text("Sprache der App", RAND, y, .024, TINTE)
  y = absatz("Gilt für die App, alle Meldungen und was die Leute sagen.", RAND, y + .040, .021, GRAU, .88) + .012
  local k = {}
  for i, w in ipairs({{"auto", "Wie das Spiel"}, {"de", "Deutsch"}, {"en", "English"}}) do
    local an = U.wahl == w[1]
    k[i] = knopf(w[2], function()
      U.setze(w[1])
      K.s.sprache = U.wahl
      K.speichern()
    end, an and "Ausgewählt" or w[1] == "auto" and U("Gerade %s", U.spiel == "en" and "English" or "Deutsch") or nil, an and GRUEN or nil)
  end
  k[#k + 1] = knopf("Tempoanzeige", tief(seite_tacho), tacho_wort())
  k[#k + 1] = knopf("Heikle Fahrten", function() K.s.heikel = not K.s.heikel K.speichern() end, K.s.heikel and "An" or "Aus", K.s.heikel and GRUEN or nil)
  return k, y
end
local function seite_profil(y)
  local schnitt = K.schnitt()
  local rang, nr = K.rang()
  y = titel("Deine Bewertung", y)
  text(W.sterne(schnitt), RAND, y - .004, .056, TINTE)
  sterne(.38, y + .030, math.floor(schnitt + .5), .017)
  y = y + .074
  y = zeile("Rang", rang.name, y)
  y = zeile("Flitz behält", prozent(N.satz()), y)
  y = zeile("Fahrten", tostring(K.s.fahrten), y)
  y = zeile("Punkte", U(K.s.sperre > 0 and "%d von %d, Schein gesperrt" or "%d von %d", K.s.punkte, D.PUNKTE.max), y, K.s.punkte >= D.PUNKTE.max - 2 and ROT or nil)
  y = zeile("Müdigkeit", ("%d %%"):format(K.s.muede // 1), y, K.s.muede >= D.MUEDE.warnung and ROT or nil)
  local naechster = D.RAENGE[nr + 1]
  if naechster then
    y = absatz(U(N.aktiv() and "%s ab %d Fahrten und %s Sternen. Ohne Abo behält Flitz dann %d %%." or "%s ab %d Fahrten und %s Sternen. Dann behält Flitz nur noch %d %%.", naechster.name, naechster.fahrten, W.sterne(naechster.schnitt),
      math.floor(naechster.provision * 100 + .5)), RAND, y, .020, GRAU, .88)
  end
  if schnitt < D.SCHLECHT then
    y = absatz("Unter 3 Sternen bekommst du nur schwierige Fahrgäste. Unter 2 wirft Flitz dich mit diesem Auto raus.", RAND, y + .006, .020, ROT, .88)
  end
  y = y + .014
  if y <= .535 then text("Das sagen deine Fahrgäste", RAND, y, .024, TINTE) end  -- sonst ist kein Platz für eine Bewertung
  y = y + .040
  if #K.s.bewertungen == 0 then absatz(U("Noch keine Bewertungen. Du fängst mit %s an.", W.sterne(K.s.start)), RAND, y, .021, GRAU, .88) end
  for _, b in ipairs(K.s.bewertungen) do
    if y > .575 then break end
    sterne(RAND + .02, y + .010, b.s, .008)
    text(b.n, .30, y - .001, .021, TINTE)
    text(kuerze(b.t, .020, .88), RAND, y + .026, .020, GRAU)
    y = y + .062
  end
  return {knopf("Einstellungen", tief(seite_einstellungen), U("Sprache: %s", U.en and "English" or "Deutsch")), abo_knopf(), knopf("Stammgäste", tief(seite_gaeste), tostring(#K.s.gaeste)), knopf("Gesperrte Fahrgäste", tief(seite_gesperrt), tostring(#K.s.gesperrt)), knopf("Bekannte Blitzer", tief(seite_blitzer), tostring(#K.s.blitzer))}, math.max(y, .638)
end

local SEITEN = {{"Fahrten", seite_fahrten}, {"Auto", seite_auto}, {"Extras", seite_extras}, {"Geld", seite_geld}, {"Profil", seite_profil}}
H.knoepfe = {}

function H.male()
  rect(0, 0, 1, 1, GRUND)
  rect(0, 0, 1, .115, GELB)
  -- Auto und Name sind ein Bild, 5,19-mal so breit wie hoch (das Handy ist doppelt so hoch wie breit)
  if H.logo then vh.draw.image(H.logo, ox + RAND * bw, oy + .050 * bh, .52 * bw, .0501 * bh) else text("Flitz", RAND, .050, .044, TINTE) end
  text(W.sterne(K.schnitt()), 1 - RAND, .060, .028, TINTE, 2)
  stern(1 - RAND - breite(W.sterne(K.schnitt()), .028) - .045, .076, .013, TINTE)
  if (F.angebot or C.lauf) and H.tab == 1 and #H.stapel > 0 then H.stapel, H.fokus = {}, 1 end  -- eine Bestellung geht vor
  local unten = H.stapel[#H.stapel]
  local k, y = (unten and unten.fn or SEITEN[H.tab][2])(.145)
  H.knoepfe = k
  H.fokus = math.max(1, math.min(H.fokus, math.max(1, #k)))
  -- Passen nicht alle Knöpfe, rutscht die Liste mit dem Fokus mit
  local hoch = .066
  local platz = math.max(1, (.905 - y) // hoch)
  local von = math.max(1, math.min(H.fokus - platz + 1, #k - platz + 1))
  if H.fokus < von then von = H.fokus end
  for i = von, math.min(#k, von + platz - 1) do
    local b, an = k[i], i == H.fokus
    karte(RAND, y, .89, .058, an and (b.farbe or TINTE) or WEISS)
    if an then rect(RAND + .018, y + .014, .012, .030, GELB) end
    local farbe = an and WEISS or b.farbe or TINTE
    if b.info then
      text(kuerze(b.t, .023, .80), RAND + .055, y + .004, .023, farbe)
      text(kuerze(b.info, .018, .80), RAND + .055, y + .031, .018, an and 0xE6EAF2FF or GRAU)
    else
      text(kuerze(b.t, .024, .80), RAND + .055, y + .015, .024, farbe)
    end
    y = y + hoch
  end
  local rest = #k - (von + platz - 1)
  if rest > 0 then text(U("Noch %d weiter unten", rest), .5, .902, .018, GRAU, 1) end
  rect(0, .925, 1, .075, WEISS)
  rect(0, .925, 1, .002, LINIE)
  for i, s in ipairs(SEITEN) do
    local x = (i - .5) / 5
    if i == H.tab then rect(x - .075, .925, .15, .006, GELB) end
    text(s[1], x, .946, .021, i == H.tab and TINTE or GRAU, 1)
  end
end

-- ---- Ebenen ----
local ebene = {}   -- "handy", "tafel", "name"
local gemalt = 0
local function nimm_auf(was, fn)
  local l, warum = vh.layer_begin(ebene[was])
  if not l then return vh.log(U("keine Ebene: %s", tostring(warum))) end
  ebene[was] = l
  fn()
  vh.layer_end()
  return l
end
local function tafelmass()
  local w, h = vh.screen()
  local f = w and h / w or 9 / 16
  local hoehe = .74
  return 1 - hoehe * .5 * f - .02, .13, hoehe * .5 * f, hoehe
end
function H.zeichne_neu()
  gemalt = vh.ticks()
  if H.offen == "tafel" then
    nimm_auf("tafel", function()
      ox, oy, bw, bh = tafelmass()
      rect(-.02, -.01, 1.04, 1.02, TINTE)
      H.male()
      ox, oy, bw, bh = 0, 0, 1, 1
    end)
  else
    nimm_auf("handy", H.male)
  end
end

-- ---- Bedienung ----
local TASTEN = {UP = "hoch", DOWN = "runter", LEFT = "links", RIGHT = "rechts", ENTER = "ok", BACK = "zurueck"}
local KNOPF = {up = "hoch", down = "runter", left = "links", right = "rechts", a = "ok", b = "zurueck"}
local vorher = {}
local function eingaben()
  local e = {}
  for t, was in pairs(TASTEN) do
    if vh.key_pressed(t) then e[was] = true end
    vh.block_input(t)
  end
  local pad = vh.pad()
  if pad then
    S.sperre(pad)
    for t, was in pairs(KNOPF) do
      if pad[t] and not vorher[t] then e[was] = true end
      vorher[t] = pad[t]
    end
  end
  return e
end
local function merke_pad()  -- ein schon gedrückter Knopf zählt beim Öffnen nicht
  local pad = vh.pad()
  for t in pairs(KNOPF) do vorher[t] = pad and pad[t] or false end
end

function H.oeffne(wie)
  if H.offen == wie then return end
  H.offen, H.sicher, H.stapel = wie, nil, {}
  if F.angebot or F.f or L.l or C.lauf then H.tab, H.fokus = 1, 1 end
  merke_pad()
  K.frag_geld()
  vh.phone_app_badge(H.APP, false)
  H.zeichne_neu()
end
function H.schliesse()
  H.offen, H.per_karte, H.gewaehlt = nil, false, false
end
function H.bediene(e)
  local neu = next(e) ~= nil
  if e.links or e.rechts then
    H.tab = (H.tab - 1 + (e.rechts and 1 or -1)) % #SEITEN + 1
    H.fokus, H.sicher, H.stapel = 1, nil, {}
  elseif e.hoch or e.runter then
    local n = math.max(1, #H.knoepfe)
    H.fokus = (H.fokus - 1 + (e.runter and 1 or -1)) % n + 1
    H.sicher = nil
  elseif e.ok then
    local k = H.knoepfe[H.fokus]
    if k then k.fn() end
  elseif e.zurueck then
    if not hoch() then H.schliesse() end
  end
  if H.offen and (neu or vh.ticks() - gemalt > (F.angebot and 400 or 1000)) then S.miss("App zeichnen", H.zeichne_neu) end
end

-- ---- Die Kachel auf dem Startbildschirm ----
-- Das Spiel zeigt für die Kachel nur sein graues Ersatzbild. Das eigene Logo malt Flitz selbst auf den Handybildschirm,
-- eine eigene Bildsammlung im Spiel führte in 0.9.0 zum Absturz. Die Kachel folgt auf die des Spiels, vier in jeder Reihe.
local gezeigt, platz, blick
local function male_logo()
  if not H.kachelbild or not platz then return end
  local x, y, b = .191 + .2057 * (platz % 4), .373 + .1155 * (platz // 4), .156
  vh.draw.image(H.kachelbild, x - b / 2, y - b / 4, b, b / 2)
end
local function male_start(n)
  platz = n
  nimm_auf("name", function()
    male_logo()
    vh.draw.gradient(.36, .85, .28, .055, GELB, GELB, false, .02)
    vh.draw.text("Flitz", .5, .863, .027, TINTE, 1)
  end)
  nimm_auf("logo", male_logo)
end
local function bilder()
  H.logo = H.logo or vh.texture("logo.png")
  H.kachelbild = H.kachelbild or vh.texture("kachel.png")
end
-- Bilder, Ebenen und das Handy kommen nacheinander dran, sonst hält der Start das Spiel in einem einzigen Bild auf
function H.start()
  H.kachel = vh.phone_app_add(H.APP, SYMBOL)
  if not H.kachel then vh.log(U("keine Kachel auf dem Handy, die App geht mit Bild auf")) end
  -- Abstand in Bildern, nicht in Millisekunden: hängt das Spiel beim Laden, wären sonst alle auf einmal fällig
  vh.after(0, function()
    for _, schritt in ipairs({bilder, function() male_start(nil) end, function() nimm_auf("handy", H.male) end, vh.phone.is_open, vh.phone.selected_app}) do
      S.bilder_warten(40)
      schritt()
    end
    H.bereit = true
  end)
  vh.on("phone_select", function(_, e)
    if type(e) == "table" and e.item == START then
      H.daheim = false  -- eine App geht auf, da hat das Logo nichts zu suchen
      if e.focused == H.APP then H.gewaehlt = true end
    end
  end)
  vh.on("phone_card", function(_, e)
    if type(e) == "table" and e.id == H.sms then H.per_karte, H.tab, H.fokus, H.stapel = true, 1, 1, {} end
  end)
end
function H.nachricht(t)
  bilder()
  nimm_auf("handy", H.male)
  H.sms = vh.phone.text("Flitz", U(t), {seconds = 8, layer = ebene.handy, picture = SYMBOL})
  if H.offen ~= "handy" then vh.phone_app_badge(H.APP, true) end
end

function H.bild()
  if not H.bereit then return end
  local auf = vh.phone.is_open()
  H.handy_auf = auf
  local wahl = auf and vh.phone.selected_app() or nil
  local unsere = auf and wahl == H.APP
  -- Wandert die Auswahl, ist sicher der Startbildschirm zu sehen
  if not auf then H.daheim, blick = false, nil
  elseif wahl ~= blick then
    H.daheim, blick = blick ~= nil, wahl
    local n = #(vh.phone.home_apps() or {})
    n = n > 0 and n < 16 and n or nil
    if n ~= platz then male_start(n) end
  end
  if not auf then H.per_karte = false end
  if not unsere then H.gewaehlt = false end
  if auf and (H.per_karte or unsere and H.gewaehlt) then
    H.oeffne("handy")
  elseif H.offen == "handy" then
    H.offen = nil
  end
  if H.offen == "tafel" and auf then H.offen = nil end
  if H.offen then H.bediene(eingaben()) end
  if H.offen == "tafel" then vh.draw.layer(ebene.tafel) end
  local soll = H.offen == "handy" and "handy" or unsere and "name" or H.daheim and platz and "logo" or nil
  if soll ~= gezeigt then
    if soll then vh.phone.show(ebene[soll]) else vh.phone.hide() end
    gezeigt = soll
  end
end
function H.tafel() if H.offen == "tafel" then H.schliesse() elseif not H.offen then H.oeffne("tafel") end end
return H
