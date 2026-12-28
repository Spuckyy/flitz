-- App-Seiten für Versicherung, eigene Firma und Großer Abend. handy.lua gibt die Zeichenhilfen h herein.
local D, W, S, K, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("sprache")
local Q, I, R, V, E, N = require("versicherung"), require("firma"), require("abend"), require("flotte"), require("alltag"), require("abo")
local T, Y = require("tempomat"), require("tacho")

return function(h)
  local H, titel, absatz, zeile, knopf, tief, hoch, sag, antwort = h.H, h.titel, h.absatz, h.zeile, h.knopf, h.tief, h.hoch, h.sag, h.antwort
  local RAND, TINTE, GRAU, GRUEN, ROT = h.RAND, h.TINTE, h.GRAU, h.GRUEN, h.ROT
  local M = {}
  -- Ein Knopf, den man zweimal drücken muss
  local function sicher(id, t, info, nochmal, fn)
    return knopf(t, function()
      if H.sicher ~= id then H.sicher = id return end
      H.sicher = nil
      fn()
    end, H.sicher == id and nochmal or info, ROT)
  end

  -- ---- Tempomat ----
  local ARTEN = {{"tempomat", "Tempomat", "Ab 25 km/h Gas geben, dann hält er das Tempo von selbst. Bremsen schaltet ihn ab, wieder Gas geben schaltet ihn ein."},
    {"begrenzer", "Begrenzer", "Gas gibst du selbst. Er lässt dich nur nicht schneller werden."}, {"aus", "Aus", "Du fährst ganz allein."}}
  local function plus() return U("+%d %s", K.s.tempo_plus, Y.einheit()) end
  local function seite_tempomat(y)
    y = titel("Tempomat", y)
    y = absatz("Er richtet sich nach dem Tempolimit der Straße, auch wenn es sich ändert. Bremsen musst du selbst, auch an Ampeln.", RAND, y, .021, GRAU, .88) + .006
    y = absatz(H.fokus == 1 and "Mit 5 bist du vor jedem Blitzer sicher, darüber nicht immer." or (ARTEN[H.fokus - 1] or ARTEN[1])[3], RAND, y, .021, TINTE, .88) + .012
    local k = {knopf("Über dem Limit", function()
      local n = 1
      for i, p in ipairs(T.PLUS) do if p == K.s.tempo_plus then n = i % #T.PLUS + 1 end end
      K.s.tempo_plus = T.PLUS[n]
      K.speichern()
    end, plus())}
    for i, w in ipairs(ARTEN) do
      local an = K.s.tempomat == w[1]
      k[i + 1] = knopf(w[2], function() K.s.tempomat = w[1] K.speichern() end, an and "Ausgewählt" or nil, an and GRUEN or nil)
    end
    return k, y
  end
  function M.tempomat_knopf()
    local m = K.s.tempomat
    return knopf("Tempomat", function() tief(seite_tempomat)() H.fokus = m == "aus" and 2 or 1 end, m == "aus" and "Aus" or U("%s, %s", U(m == "tempomat" and "An" or "Begrenzer"), plus()), m ~= "aus" and GRUEN or nil)
  end

  -- ---- Versicherung ----
  local function seite_versicherung(y)
    local p, mein, gilt = K.s.police, Q.gewaehlt(), Q.aktiv()
    y = titel("Versicherung", y)
    y = zeile("Heute gilt", gilt.name, y, GRUEN)
    if mein ~= gilt then y = zeile("Danach", mein.name, y) end
    y = zeile("Rabatt für schadenfreie Tage", U("%d %%", math.floor(Q.rabatt() * 100 + .5)), y, p.frei > 0 and GRUEN or nil)
    if (p.erstattet or 0) > 0 then y = zeile("Hat schon gezahlt", W.geld(p.erstattet), y, GRUEN) end
    y = absatz((D.VERSICHERUNG[H.fokus] or mein).text, RAND, y + .008, .021, TINTE, .88)
    y = absatz("Je Tag ohne Schaden 5 % weniger, höchstens 30. Jeder gemeldete Schaden kostet dich 10 davon.", RAND, y + .004, .020, GRAU, .88) + .012
    local k = {}
    for i, v in ipairs(D.VERSICHERUNG) do
      local preis = Q.preis(v)
      k[i] = knopf(v.name, function() sag(Q.waehle(v.id)) end, U(v == mein and "%s je Spieltag, gewählt" or "%s je Spieltag", W.geld(preis)), v == mein and GRUEN or nil)
    end
    return k, y
  end
  function M.versicherung_knopf()
    return knopf("Versicherung", tief(seite_versicherung), Q.gewaehlt().name)
  end

  -- ---- Eigene Firma ----
  local function seite_name(y)
    y = titel("Wie soll sie heißen?", y)
    y = absatz(U("Die Gründung kostet %s.", W.geld(D.FIRMA.preis)), RAND, y, .021, GRAU, .88) + .012
    local k = {}
    for i, n in ipairs(D.FIRMA.namen) do
      k[i] = knopf(n, function() I.gruende(n, function(ok, t) sag(t) if ok then hoch() end end) end)
    end
    return k, y
  end
  local function seite_kauf(y)
    y = titel("Firmenwagen kaufen", y)
    y = absatz("Die Wagen fahren nur für deine Fahrer. Beim Verkauf bekommst du die Hälfte zurück.", RAND, y, .021, GRAU, .88)
    y = zeile("Plätze", U("%d von %d", #I.wagen(), I.stufe().autos), y + .006) + .008
    local k = {}
    for i, w in ipairs(D.FIRMA.wagen) do k[i] = knopf(w.name, function() I.kaufe(w, antwort) end, U("%s, %s", D.KLASSEN[w.klasse].name, W.geld(w.preis)), GRUEN) end
    return k, y
  end
  local function seite_wagen(y)
    y = titel("Deine Firmenwagen", y)
    local k = {}
    for i, a in ipairs(I.wagen()) do
      k[i] = sicher(a, a.name .. " " .. a.schild, a.fahrer and U("Fährt gerade %s", a.fahrer.n) or "Kein Fahrer", U("Noch mal drücken: verkaufen für %s", W.geld(I.erloes(a))), function() sag(I.verkaufe(a)) end)
      k[i].farbe = nil
    end
    if #k == 0 then
      y = absatz("Noch keine.", RAND, y, .021, GRAU, .88) + .012
      k[1] = knopf("Zurück", hoch)
    end
    return k, y
  end
  local function seite_auftraege(y)
    local b = K.s.betrieb
    if not b then return {knopf("Zurück", hoch)}, y end
    y = titel("Aufträge", y)
    y = absatz("Kunden zahlen jeden Spieltag, solange genug Fahrer unterwegs sind. Fehlt einer, kostet das Strafe und Ruf.", RAND, y, .021, GRAU, .88) + .006
    for _, a in ipairs(b.auftraege) do
      local k = I.kunde(a.n)
      if k then y = zeile(a.n, U(a.rest == 1 and "%s, noch %d Tag" or "%s, noch %d Tage", W.geld(k.lohn), a.rest), y, GRUEN) end
    end
    y = zeile("Freie Fahrer", tostring(math.max(0, I.fahrend() - I.gebunden())), y) + .010
    local k = {}
    for _, n in ipairs(I.anfragen()) do
      local x = I.kunde(n)
      k[#k + 1] = knopf(n, function() I.nimm_auftrag(n, antwort) end, U("%s am Tag, %d Tage, %s", W.geld(x.lohn), x.tage, U("%d Fahrer nötig", x.fahrer)), GRUEN)
    end
    if #k == 0 then
      y = absatz("Heute fragt niemand mehr an.", RAND, y, .021, GRAU, .88) + .012
      k[1] = knopf("Zurück", hoch)
    end
    return k, y
  end
  local function seite_firma(y)
    local b = I.da()
    if not b then
      y = titel("Eigene Firma", y)
      y = absatz("Kauf Firmenwagen, stell Fahrer ein und nimm feste Aufträge an. Dafür zahlst du jeden Spieltag Miete.", RAND, y, .021, GRAU, .88) + .010
      local l, passt = I.bedingungen()
      for _, z in ipairs(l) do y = zeile(z[1], z[2] and "Passt" or "Fehlt", y, z[2] and GRUEN or ROT) end
      return {passt and knopf("Firma gründen", tief(seite_name), W.geld(D.FIRMA.preis), GRUEN) or knopf("Zurück", hoch)}, y + .012
    end
    local s, n = I.stufe(), I.naechste()
    y = titel(b.name, y)
    y = zeile("Sitz", s.name, y)
    y = zeile("Ruf", U("%s von 5", W.sterne(b.ruf)), y, b.ruf < 2.5 and ROT or GRUEN)
    y = zeile("Firmenwagen", U("%d von %d", #I.wagen(), s.autos), y)
    y = zeile("Fahrer unterwegs", tostring(I.fahrend()), y)
    y = zeile("Kosten je Spieltag", W.geld(s.kosten), y)
    y = zeile("Hat dir gebracht", W.geld(b.brachte), y, GRUEN)
    if b.ruht then y = absatz("Heute fehlt das Geld für die Kosten. Die Firmenwagen stehen bis morgen.", RAND, y, .020, ROT, .88) end
    local k = {
      knopf("Aufträge", tief(seite_auftraege), U("%d von %d laufen", #b.auftraege, b.stufe)),
      knopf("Flotte", h.flotte, "Fahrer einstellen und ansehen"),
      knopf("Firmenwagen kaufen", tief(seite_kauf), U("Ab %s", W.geld(D.FIRMA.wagen[1].preis))),
      knopf("Deine Firmenwagen", tief(seite_wagen), "Ansehen und verkaufen"),
    }
    if n then k[#k + 1] = knopf(U("Ausbauen: %s", n.name), function() I.ausbauen(antwort) end, W.geld(n.preis), GRUEN) end
    k[#k + 1] = sicher("firma", "Firma auflösen", "Die Wagen bringen den halben Preis", "Noch mal drücken zum Auflösen", function() sag(I.aufloesen()) end)
    if n and H.fokus == 5 then y = absatz(n.text, RAND, y + .004, .020, GRAU, .88) end
    return k, y + .012
  end
  function M.firma_knopf()
    local b = I.da()
    return knopf(b and b.name or "Eigene Firma", tief(seite_firma), b and (b.ruht and "Steht heute still" or U("Ruf %s, %s gebracht", W.sterne(b.ruf), W.geld(b.brachte))) or "Wagen, Fahrer, feste Aufträge", b and (b.ruht and ROT or GRUEN) or nil)
  end

  -- ---- Großer Abend ----
  local function uhr(x) return U("%s Uhr", E.uhrzeit(x)) end
  local PHASE = {vorher = "Geht bald los", hin = "Alle wollen hin", mitte = "Läuft gerade", weg = "Alle wollen heim"}
  local function seite_abend(y)
    local e, phase, art = R.jetzt()
    if not e then return {knopf("Zurück", hoch)}, titel("Der Abend ist vorbei", y) end
    y = titel(art.name, y)
    y = absatz(U("%s, %s", e.n, e.v), RAND, y, .022, TINTE, .88) + .004
    y = zeile("Gerade", PHASE[phase], y, (phase == "hin" or phase == "weg") and GRUEN or nil)
    y = zeile("Hinfahrten", U("%s bis %s", E.uhrzeit(art.hin[1]), uhr(art.hin[2])), y)
    y = zeile("Heimfahrten", U("%s bis %s", E.uhrzeit(art.weg[1]), uhr(art.weg[2])), y)
    if phase == "weg" and e.ergebnis then y = zeile("Ergebnis", e.ergebnis == "gewonnen" and "Gewonnen, gute Laune" or "Verloren, dicke Luft", y, e.ergebnis == "gewonnen" and GRUEN or ROT) end
    y = zeile("Deine Fahrten", tostring(e.fahrten), y)
    local ab, lohn = R.stufe(e.fahrten)
    if ab then y = zeile(U("Prämie bei %s", W.zahl_fahrten(ab)), W.geld(lohn), y, GRUEN) end
    if e.geld > 0 then y = zeile("Heute Abend verdient", W.geld(e.geld), y, GRUEN) end
    y = absatz("Erst bringst du Leute hin. Zum Schluss wartest du direkt dort auf die nächsten. Beides ist viel teurer als sonst.", RAND, y + .004, .020, GRAU, .88) + .012
    local k = {}
    if e.dabei then
      k[1] = knopf("Weg zeigen", function() sag(U("Auf der Karte markiert, %s.", E.weg_nach(e))) end, nil, GRUEN)
      k[2] = knopf("Aussteigen", R.aussteigen, "Dann kommen wieder normale Fahrten")
      if E.arbeitet() then table.remove(k, 1) end
    else
      k[1] = knopf("Mitmachen", function() sag(R.mitmachen()) end, "Kostet nichts", GRUEN)
    end
    return k, y
  end
  function M.abend_knopf(k)
    local e, phase, art = R.jetzt()
    if not e or not K.s.schein then return end
    k[#k + 1] = knopf(U("%s: %s", U(art.name), e.n), tief(seite_abend),
      e.dabei and U("Du bist dabei, %s", W.zahl_fahrten(e.fahrten)) or phase == "vorher" and U("Ab %s", uhr(art.hin[1])) or PHASE[phase], (e.dabei or phase == "hin" or phase == "weg") and GRUEN or nil)
  end
  return M
end
