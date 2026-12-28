-- Alles, was man zum Einstellen ändern kann: Preise, Gebühren, Fahrgäste, Sprüche, Ämter. Geld steht in Cent.
local D = {}

D.TARIF = {grund = 400, km = 950, minute = 50, mindest = 900}
D.KLASSEN = {
  standard = {name = "Flitz Standard", faktor = 1.0},
  komfort = {name = "Flitz Komfort", faktor = 1.35},
  xl = {name = "Flitz XL", faktor = 1.5},
}
-- Die Provision, die Flitz behält, sinkt mit deinem Rang
D.RAENGE = {
  {name = "Neuling", fahrten = 0, schnitt = 0, provision = 0.25},
  {name = "Bronze", fahrten = 10, schnitt = 4.0, provision = 0.21},
  {name = "Silber", fahrten = 30, schnitt = 4.3, provision = 0.17},
  {name = "Gold", fahrten = 75, schnitt = 4.6, provision = 0.13},
  {name = "Platin", fahrten = 150, schnitt = 4.8, provision = 0.10},
}
D.GEBUEHR = {schein = 15000, anmelden = 25000, hu = 6000, innenreinigung = 4500, versicherung = 2500,
             fehlalarm = 15000, storno = 300}
D.HU_FAHRTEN = 25          -- so viele Fahrten gilt eine Hauptuntersuchung
D.HU_FRUEH = 5            -- ab so vielen Restfahrten kann man sie erneuern
D.HU_ZUSTAND = 0.75        -- so heil muss das Auto dafür sein
D.MAX_AUTOS = 5
-- Das Flitz-Konto. startgeld reicht für Schein, Anmeldung und die erste Versicherung und lässt sich nicht auszahlen.
-- Vorschuss: gibt es unter "unter", zurück kommt er mit dem Anteil "rate" von jeder Einnahme. pleite: ab hier darf man neu anfangen
D.KONTO = {startgeld = 50000, vorschuss = 30000, zurueck = 36000, unter = 25000, rate = .30, pleite = 15000}
D.START = 4.8              -- mit diesem Schnitt fängt man an
D.START_NEU = 3.5          -- und mit diesem, wenn Flitz einen schon mal rausgeworfen hat
D.WERTUNGEN = 25           -- so viele Bewertungen zählen, ältere fallen weg
D.SCHLECHT = 3             -- unter diesem Schnitt kommen nur noch schwierige Fahrgäste
D.RAUSWURF = 2             -- unter diesem wirft Flitz dich mit deinem Auto raus
D.ANGEBOT_S = 30          -- so lange kann man eine Bestellung annehmen

D.EXTRAS = {
  {id = "kamera", name = "Dashcam", preis = 40000, text = "Beweist Abzocke. Flitz ersetzt dir geprellte Fahrten."},
  {id = "scheibe", name = "Trennscheibe", preis = 60000, text = "Aggressive Fahrgäste greifen seltener an."},
  {id = "bezuege", name = "Abwischbare Bezüge", preis = 25000, text = "Innenreinigung kostet nur die Hälfte."},
  {id = "snacks", name = "Wasser und Snacks", preis = 1500, stueck = 5, text = "Fünf Portionen. Mehr Trinkgeld, weniger Übelkeit."},
  {id = "warner", name = "Blitzerwarner", preis = 250000, schalter = true, text = "Piept, wenn du auf einen festen Blitzer zufährst. Je näher, desto schneller."},
}

-- ---- Fahrer-Abo. preis je Spieltag, an dem du fährst. provision: so viele Punkte weniger behält Flitz, aber nie unter mindestens.
-- schneller: Bestellungen kommen so viel öfter. serie: Serienprämie mal so viel ----
D.ABOS = {
  {id = "plus", name = "Flitz Plus", preis = 800, provision = .05, mindestens = .05, richtungen = 3},
  {id = "pro", name = "Flitz Pro", preis = 3500, provision = .08, mindestens = .02, richtungen = 99, versicherung = true, panne = true, schneller = 1.3},
  {id = "max", name = "Flitz Max", preis = 6000, provision = 1, mindestens = 0, richtungen = 99, versicherung = true, panne = true, schneller = 1.6, serie = 2, schutz = true},
}
-- ---- Gefragtes Viertel, Zielrichtung, Serie, automatisch annehmen ----
D.ZONE = {weit = {700, 3500}, faktor = {1.3, 1.4, 1.5, 1.6}, hoechstens = 2.2, stunden = {4, 6}}  -- stunden: im Spiel
D.RICHTUNG = {frei = 1, da = 600, auswahl = 8}
D.SERIE = {stufen = {{3, 500}, {6, 1200}, {10, 2500}}, zaehlt = {ok = true}, egal = {storno = true, polizei = true}}
D.AUTOMATIK = {ab = 2000, sterne = 4.5}

D.ANTRAG_S = 4            -- so lange dauert ein Antrag

-- Was der Fahrgast übel nimmt. abzug: Sterne je Mal, max: höchstens so viel, bussgeld: Cent, blitzer: Chance darauf
D.VERGEHEN = {
  unfall = {name = "Unfall", abzug = .8, max = 3, bussgeld = 8000, punkte = 1},
  fussgaenger = {name = "Fußgänger angefahren", abzug = 1.6, max = 4, bussgeld = 25000, punkte = 3},
  rot = {name = "Rote Ampel", abzug = .7, max = 2.5, bussgeld = 9000, punkte = 2},
  tempo = {name = "Zu schnell", abzug = .6, max = 2, bussgeld = 6000, punkte = 1},
  gegen = {name = "Gegenverkehr", abzug = .6, max = 2, bussgeld = 10000, punkte = 2},
  gehweg = {name = "Gehweg", abzug = .5, max = 1.5, bussgeld = 5000, punkte = 1},
  bremse = {name = "Vollbremsung", abzug = .25, max = 1},
  sprung = {name = "Sprung", abzug = .5, max = 1.5},
  kontrolle = {name = "Polizeikontrolle", abzug = .4, max = .8},
  tanken = {name = "Tanken mit Fahrgast", abzug = .4, max = .8},
  schuss = {name = "Schüsse", abzug = 3, max = 3},
}
D.VERGEHEN_REIHE = {"schuss", "fussgaenger", "unfall", "rot", "gegen", "tempo", "gehweg", "sprung", "bremse", "kontrolle", "tanken"}
-- Wie empfindlich ein Typ ist: 1 normal, 0 egal. alle gilt für alles, was nicht einzeln dasteht
D.NERVEN = {
  normal = {alle = 1}, eilig = {alle = .8, tempo = 0, rot = .3, gegen = .5, bremse = .5, kontrolle = 2.5, tanken = 2.5}, tourist = {alle = 1.2},
  betrunken = {alle = .6, sprung = 0, bremse = 1.5}, junkie = {alle = .5, schuss = .3}, betrueger = {alle = .8}, aggressiv = {alle = 1.3, schuss = .2},
  vip = {alle = 2}, fluechtig = {alle = .3, tempo = 0, rot = 0}, kurier = {alle = .5, unfall = 1.2, sprung = 1.5},
}
D.LAUNE_RAUS = 1.6        -- sinkt die Laune darunter, will der Fahrgast sofort aussteigen

D.STREIFE = {auto = "buffalo6", lack = 0x845C4327, beamte = {"s_m_x_vb_policeambient_00", "s_f_x_vb_policeambient_00"},
             ersatz = "s_m_x_vc_policedispatch_00"}

local ALLTAG = {
  {"a_f_x_aa_genpop_casual_mixed_mid_00", "w"}, {"a_m_x_aa_genpop_casual_mixed_mid_00", "m"}, {"a_f_y_aa_genpop_casual_mixed_mid_00", "w"},
  {"a_m_y_aa_genpop_casual_mixed_mid_00", "m"}, {"a_f_x_aa_genpop_mixed_mixed_mid_02", "w"}, {"a_m_x_aa_genpop_mixed_mixed_mid_02", "m"},
  {"a_f_o_kl_genpop_casual_mixed_mid_00", "w"}, {"a_m_o_kl_genpop_casual_mixed_mid_00", "m"},
}
local NACHT = {
  {"a_f_y_aa_nightlife_casual_mixed_mid_00", "w"}, {"a_m_y_aa_nightlife_casual_mixed_mid_00", "m"},
  {"a_f_y_aa_localnightlife_casual_mixed_mid_00", "w"}, {"a_m_y_aa_localnightlife_casual_mixed_mid_00", "m"},
  {"a_f_y_aa_raver_nightlife_mixed_mid_00", "w"}, {"a_m_y_aa_raver_nightlife_mixed_mid_00", "m"},
  {"a_m_x_aa_internationalbros_nightlife_mixed_mid_00", "m"}, {"a_f_x_aa_hiphop_nightlife_mixed_mid_00", "w"},
}

-- tag, nacht: wie oft der Typ vorkommt. sterne: seine Bewertung in der App. raus: Chance, dass er nach "Raus!" geht.
-- zureden: Chance je Versuch. bleibt: Chance, dass er am Ziel sitzen bleibt. angriff: Chance nach dem Rauswurf.
D.TYPEN = {
  normal = {tag = 44, nacht = 28, sterne = 4.8, raus = 1, zureden = 1, bleibt = 0, angriff = 0, trinkgeld = 0.5, modelle = ALLTAG},
  eilig = {tag = 16, nacht = 6, sterne = 4.6, raus = 1, zureden = 1, bleibt = 0, angriff = 0, trinkgeld = 0.6, modelle = {
    {"a_f_m_aa_corporate_formal_mixed_high_00", "w"}, {"a_m_m_aa_corporate_formal_mixed_high_00", "m"}, {"a_f_x_aa_cellericaexecutive_mixed_mixed_mid_00", "w"}}},
  tourist = {tag = 16, nacht = 8, sterne = 4.9, raus = 1, zureden = 1, bleibt = 0, angriff = 0, trinkgeld = 0.75, modelle = {
    {"a_f_x_aa_tourist_mixed_mixed_mid_00", "w"}, {"a_m_x_aa_tourist_mixed_mixed_mid_00", "m"}, {"a_f_o_aa_tourist_mixed_mixed_high_00", "w"},
    {"a_m_o_aa_tourist_mixed_mixed_high_00", "m"}, {"a_m_y_aa_tourist_casual_mixed_mid_00", "m"}}},
  betrunken = {tag = 4, nacht = 28, sterne = 4.3, raus = 0.55, zureden = 0.5, bleibt = 0.3, angriff = 0.1, trinkgeld = 0.5, modelle = NACHT},
  junkie = {tag = 7, nacht = 10, sterne = 3.6, raus = 0.4, zureden = 0.35, bleibt = 0.35, angriff = 0.15, trinkgeld = 0.05, modelle = {
    {"a_m_x_aa_junkie_mixed_mixed_low_00", "m"}, {"a_f_x_aa_junkie_mixed_mixed_low_00", "w"}, {"a_m_x_aa_tweaker_mixed_mixed_low_00", "m"},
    {"a_f_x_aa_tweaker_mixed_mixed_low_00", "w"}}},
  betrueger = {tag = 8, nacht = 9, sterne = 3.9, raus = 0.5, zureden = 0.3, bleibt = 0, angriff = 0.05, trinkgeld = 0, modelle = {
    {"a_m_y_aa_criminalscammer_casual_mixed_low_00", "m"}, {"a_m_y_aa_genpop_casual_mixed_mid_00", "m"}, {"a_f_x_aa_genpop_casual_mixed_low_00", "w"},
    {"a_m_x_aa_genpop_casual_mixed_low_00", "m"}}},
  aggressiv = {tag = 5, nacht = 11, sterne = 3.4, raus = 0.25, zureden = 0.15, bleibt = 0.35, angriff = 0.45, trinkgeld = 0, modelle = {
    {"a_m_x_aa_criminalcity_casual_mixed_mid_00", "m"}, {"a_m_x_aa_criminalcitycrime_casual_mixed_mid_00", "m"},
    {"a_m_y_aa_criminalinnercity_casual_mixed_low_00", "m"}, {"a_f_x_aa_criminalcity_mixed_mixed_mid_00", "w"}}},
}
D.SCHWIERIG = {"betrunken", "junkie", "betrueger", "aggressiv"}
D.REIHE = {"normal", "eilig", "tourist", "betrunken", "junkie", "betrueger", "aggressiv"}  -- feste Reihenfolge fürs Auslosen

D.NAMEN = {
  w = {"Mia", "Carmen", "Destiny", "Olivia", "Rosa", "Hailey", "Valentina", "Joyce", "Brianna", "Lena", "Yolanda", "Kim", "Sofia", "Tanisha", "Paula"},
  m = {"Tyler", "Carlos", "DeShawn", "Kevin", "Miguel", "Brent", "Andre", "Luis", "Todd", "Hector", "Jamal", "Rick", "Pablo", "Wayne", "Noah"},
}

D.SPRUCH = {
  hallo = {
    normal = {"Hi, Flitz für %s?", "Hallo! %s, das bin ich.", "Super, das ging ja schnell."},
    eilig = {"Bitte schnell, ich bin schon viel zu spät!", "Fahren Sie los, mein Termin wartet nicht!"},
    tourist = {"Wow, ist das hier immer so heiß?", "Ist es wahr, dass hier Alligatoren im Pool schwimmen?"},
    betrunken = {"Heeey, da is ja mein Taxi! Du bis der Beste, weissu das?", "Nur noch ... nur noch heim. Oder doch in die nächste Bar?"},
    junkie = {"Alles cool, alles cool. Fahr einfach, ja?", "Hast du Licht hinten? Nee? Gut. Besser so."},
    betrueger = {"Hey Chef! Schönes Auto. Was kostet dich so was?", "Na dann mal los, Meister."},
    aggressiv = {"Hat ja ewig gedauert! Los jetzt.", "Was glotzt du so? Fahr!"},
  },
  unterwegs = {
    normal = {"Netter Wagen. Fahren Sie das hauptberuflich?", "Der Verkehr wird auch jedes Jahr schlimmer.", "Kann ich hinten das Fenster aufmachen?"},
    eilig = {"Geht das nicht ein bisschen schneller?", "Noch wie viele Minuten? Ich brauche eine Zahl!"},
    tourist = {"Oh, warten Sie, das muss ich fotografieren!", "Zu Hause glaubt mir das keiner.", "Gibt es hier irgendwo guten Kuchen?"},
    betrunken = {"Ich hab meinem Ex geschrieben. War das schlau?", "Lauter! Das is mein Lied!", "Wieso dreht sich dein Auto?"},
    junkie = {"Der Wagen da hinten folgt uns. Seit gestern.", "Mir ist kalt. Ist dir kalt? Mir ist heiß.", "Hast du mal zwanzig Dollar?"},
    betrueger = {"Sag mal, wie funktioniert das eigentlich, wenn man storniert?", "Mein Akku ist gleich leer, nur so als Info."},
    aggressiv = {"Du fährst wie meine Oma!", "Noch einmal so bremsen und es knallt!", "Ich geb dir einen Stern, wetten?"},
  },
  unfall = {
    normal = {"Pass doch auf!", "Sind Sie wahnsinnig?!", "Ich will hier lebend raus!", "Mein Kaffee!"},
    eilig = {"Dafür habe ich keine Zeit! Weiter, weiter!"},
    tourist = {"Oh Gott! Fahren hier alle so?"},
    betrunken = {"Huch! Hat's geknallt oder war ich das?"},
    aggressiv = {"Noch einmal und ich knall dir eine!"},
  },
  fussgaenger = {
    normal = {"Da war ein Mensch! Halten Sie an!", "Sie haben jemanden angefahren!"},
    betrunken = {"War das ... 'ne Bodenwelle?"},
    junkie = {"Ich hab nichts gesehen. Du auch nicht."},
  },
  rot = {
    normal = {"Die Ampel war rot!", "Rot heißt anhalten, oder?"},
    eilig = {"War das rot? Egal, weiter!"},
    tourist = {"Darf man hier bei Rot fahren?"},
    betrunken = {"Rot, grün, is doch alles bunt."},
    junkie = {"Nicht bei Rot! Willst du die Bullen hier haben?"},
    aggressiv = {"Bist du farbenblind oder was?"},
  },
  tempo = {
    normal = {"Bitte langsamer, ich habe Familie!", "Das hier ist keine Rennstrecke!"},
    eilig = {"Endlich mal einer, der Gas gibt!"},
    tourist = {"Langsamer, bitte! Ich sehe ja gar nichts von der Stadt."},
    betrunken = {"Wuuuhuuu! Schneller!"},
    junkie = {"Fahr unauffällig, Mann!"},
    aggressiv = {"Willst du uns umbringen, du Clown?"},
  },
  gegen = {
    normal = {"Falsche Seite! Das ist die falsche Seite!", "Uns kommen Autos entgegen!"},
    tourist = {"Fährt man hier links?!"},
  },
  gehweg = {normal = {"Das ist ein Gehweg!", "Hier laufen Leute!"}, eilig = {"Kreativ. Aber bitte nicht nochmal."}},
  bremse = {
    normal = {"Aua, mein Nacken!", "Muss man so bremsen?"},
    betrunken = {"Nich so bremsen, sonst kommt's hoch ..."},
    aggressiv = {"Noch einmal so bremsen und es knallt!"},
  },
  sprung = {normal = {"Alle vier Räder! Auf den Boden!", "Das ist kein Flugzeug!"}, betrunken = {"Nochmal! Nochmal!"}},
  reicht = {"Mir reicht's. Halten Sie an, ich steige aus!", "Sofort anhalten! Ich laufe lieber."},
  brav = {"Sie fahren ja richtig angenehm.", "So entspannt bin ich selten gefahren worden."},
  umweg = {"Moment, das ist doch die falsche Richtung?", "Nehmen Sie extra einen Umweg?"},
  uebel = {"Mir is ... halt an. Halt sofort an!", "Oh nein. Der letzte Shot kommt wieder hoch. Anhalten!"},
  besser = {"Puh. Geht wieder. Danke, dass du angehalten hast.", "Frische Luft. Okay. Weiter."},
  passiert = {"Ups. Das tut mir jetzt echt leid mit dem Sitz.", "Das war so nich geplant ..."},
  stopp = {"Halt mal kurz an, ich muss nur eben einen Kumpel sprechen. Zehn Sekunden!"},
  weiter = {"Erledigt. Fahr, fahr, fahr!"},
  storno = {"Komisch, mein Handy hat die Fahrt storniert. Fahr ruhig weiter, ich geb dir später was.",
            "Oh, storniert? Muss ein Fehler sein. Ist ja nicht mehr weit, oder?"},
  stress = {"Halt die Klappe und fahr, sonst fass ich dir ins Lenkrad!", "Das ist mein Auto, solange ich drin sitze. Kapiert?"},
  bleibt = {
    betrunken = {"Nur noch fünf Minuten schlafen ... is grad so gemütlich.", "Ich wohn jetzt hier."},
    junkie = {"Ich steig nicht aus. Da draußen warten die.", "Kann ich nicht einfach mitfahren? Nur heute Nacht?"},
    betrueger = {"Ich hab bezahlt! Also fast. Ich bleib sitzen.", "Beweis erst mal, dass ich storniert habe."},
    aggressiv = {"Zwing mich doch.", "Ich steig aus, wann ICH will!"},
    normal = {"Moment, ich suche noch meine Sachen."},
  },
  nein = {"Vergiss es.", "Nö.", "Kannst du mal sehen, wie egal mir das ist.", "Ruf doch deine Mama an."},
  gehtraus = {"Schon gut, schon gut! Ich geh ja.", "Tsss. Schlechtester Fahrer der Stadt.", "Okay, okay. Bleib locker."},
  angriff = {"Jetzt reicht's! Komm her!", "Du willst Ärger? Kriegst du!"},
  tschuess = {
    normal = {"Danke, schönen Tag noch!", "Perfekt, danke fürs Fahren!"},
    eilig = {"Endlich. Danke, ich muss los!"},
    tourist = {"Das war besser als die Stadtrundfahrt!"},
    betrunken = {"Du bis mein bester Freund. Wie heißt du noch mal?"},
    junkie = {"Du hast mich nie gesehen, klar?"},
    betrueger = {"War nett mit dir, Chef."},
    aggressiv = {"Wurde auch Zeit."},
  },
  angst = {"Die Polizei?! Lassen Sie mich sofort raus!", "Damit will ich nichts zu tun haben! Anhalten!"},
  falschesauto = {"Das ist nicht das Auto aus der App. Da steige ich nicht ein."},
}

-- Was unter einer Bewertung steht, je nach Hauptgrund
D.KOMMENTAR = {
  top = {"Alles bestens, gerne wieder.", "Ruhige Fahrt, freundlicher Fahrer.", "Pünktlich und sauber."},
  ok = {"War in Ordnung.", "Angekommen bin ich, passt."},
  unfall = {"Hat unterwegs andere Autos gerammt.", "Mein Nacken tut immer noch weh."},
  tempo = {"Fährt wie auf der Flucht.", "Viel zu schnell. Hatte Angst."},
  rot = {"Rote Ampeln sind für ihn nur Deko.", "Bei Rot durchgefahren, mit mir im Auto."},
  fussgaenger = {"Hat jemanden angefahren. Ich bin immer noch fertig.", "Nie wieder. Der arme Mensch."},
  gegen = {"Fuhr minutenlang auf der falschen Seite."},
  gehweg = {"Abkürzung über den Gehweg. Muss das sein?"},
  bremse = {"Bremst, als wäre es eine Prüfung für Sitzgurte."},
  sprung = {"Wir sind geflogen. Mit einem Auto."},
  langsam = {"Hat ewig gedauert.", "Mein Termin war vorbei, bevor ich da war."},
  spaet = {"Musste lange auf ihn warten."},
  dreckig = {"Der Sitz klebte. Frag nicht.", "Hier roch es nach fremdem Abend."},
  anhalten = {"Er wollte nicht anhalten. Selber schuld."},
  abgesetzt = {"Hat mich irgendwo rausgelassen."},
  rauswurf = {"Hat mich einfach rausgeworfen!", "Unverschämt. Mitten auf der Straße!"},
  rache = {"Wegen dem musste ich mit der Polizei reden.", "Voll unfreundlich, ein Stern."},
  polizei = {"Plötzlich war die Polizei hinter uns her!"},
}

-- ---- Stammgäste und deine Bewertung der Fahrgäste ----
D.GAST = {max = 12, anteil = .22, wird = .45, sperren = 20}
D.OHNE = {unfall = "Unfall", fussgaenger = "Unfall", rot = "rote Ampel", tempo = "Rennen", gegen = "Gegenverkehr", gehweg = "Gehweg",
  bremse = "Vollbremsung", sprung = "Sprünge", kontrolle = "Polizei", tanken = "Tankstopp", schuss = "Schießerei"}

-- ---- Tagesziele: soll ist die Menge, lohn in Cent. Jeden Spieltag werden drei ausgelost ----
D.ZIELE = {
  {id = "fahrten", text = "4 Fahrten ans Ziel bringen", soll = 4, lohn = 4000},
  {id = "sauber", text = "3 Fahrten ohne Verstoß", soll = 3, lohn = 6000},
  {id = "fuenf", text = "3-mal fünf Sterne", soll = 3, lohn = 5000},
  {id = "nacht", text = "2 Fahrten in der Nacht", soll = 2, lohn = 4000},
  {id = "trink", text = "10 $ Trinkgeld", soll = 1000, lohn = 3000, geld = true},
  {id = "km", text = "5 km mit Fahrgast", soll = 5000, lohn = 4000, weg = true},
  {id = "schwierig", text = "1 schwierigen Fahrgast ans Ziel bringen", soll = 1, lohn = 4500},
  {id = "stamm", text = "1 Stammgast fahren", soll = 1, lohn = 3500},
  {id = "essen", text = "2 Essen ausliefern", soll = 2, lohn = 3500},
}
D.ZIEL_BONUS = 5000       -- wenn alle drei geschafft sind

-- ---- Beschwerden ----
D.BESCHWERDE = {strafe = 2000, frist = 2, ersatz = 500, ohne_video = .3,
  chance = {betrueger = .25, aggressiv = .2, junkie = .15, betrunken = .08, normal = .03, eilig = .04, tourist = .02}, womit = {"rot", "tempo", "unfall", "gehweg"}}

-- ---- Fundsachen: wert bekommst du beim Behalten, lohn beim Zurückbringen ----
D.FUND = {chance = .12, max = 3, frist = 4, erwischt = .5, dinge = {
  {"ein Handy", 9000, 2500}, {"eine Geldbörse", 6000, 3000}, {"einen Schlüsselbund", 200, 1500}, {"eine Sonnenbrille", 2500, 1200},
  {"eine Kamera", 12000, 4000}, {"einen Rucksack", 3000, 2000}, {"eine Armbanduhr", 15000, 4500}, {"einen Regenschirm", 300, 800}}}

-- ---- Zwischenstopps und geteilte Fahrten ----
D.HALT = {anteil = .18, geteilt = .10, warten = 18, geld = 400, rabatt = .75}
D.LADEN = {"supermarket", "super market", "mini mart", "food mart", "chow mart", "convenience", "pharmacy", "liquor", "food store", "bait shop", "gift s"}

-- ---- Essen ausliefern. zustand: was ein Patzer dem Essen antut, in Prozent ----
D.ESSEN = {grund = 500, km = 700, steht = 4, schaden = {unfall = 35, fussgaenger = 25, sprung = 25, bremse = 10, gehweg = 5}}
D.KUECHE = {"burger", "pizza", "taco", "diner", "restaurant", "caf", "coffee", "bakery", "grill", "seafood", "kitchen", "bbq", "chicken", "sushi",
  "deli$", "donut", "bistro", "eatery", "steakhouse"}

-- ---- Flotte. Eine Schicht dauert schicht_s Sekunden Spielzeit am PC ----
D.FLOTTE = {schicht_s = 300, fahrten = 3, preis = {1400, 3200}, handgeld = 5000}

local mehr = {
  stamm = {"Da bin ich wieder! Schön, dass du es bist.", "Ah, mein Lieblingsfahrdienst!", "Wie immer pünktlich. Los geht's."},
  kurzhalt = {"Bin gleich zurück, nicht wegfahren!", "Nur ganz kurz, ja?"},
  haltfertig = {"So, hab alles. Weiter geht's.", "Danke fürs Warten!"},
  zweiter = {"Hi! Wir teilen uns die Fahrt, oder?", "Hallo zusammen! %s, ich fahre mit."},
}
for k, v in pairs(mehr) do D.SPRUCH[k] = v end
for k, v in pairs({
  stehengelassen = {"Ist einfach ohne mich weitergefahren!", "Ich war nur kurz im Laden. Weg war das Auto."},
  essen_top = {"Heiß, heil und schnell. Danke!", "Kam genau richtig an."},
  essen_matsch = {"Die Pizza sah aus wie ein Unfall.", "Alles durcheinander in der Tüte."},
  essen_spaet = {"Kalt. Alles kalt.", "Ich war schon fast verhungert."},
  essen_weg = {"Mein Essen kam nie an."},
  beschwerde = {"Ich habe mich bei Flitz beschwert."},
  fund = {"Hat meine Sachen einfach behalten!"},
  fundweg = {"Meldet sich nicht wegen meiner Sachen."},
  fund_top = {"Hat mir meine Sachen zurückgebracht. Großartig!"},
  fahrer = {"Dein Fahrer war unfreundlich.", "Der Wagen kam, die Laune nicht."},
  fahrer_top = {"Sehr netter Fahrer aus deiner Flotte."},
}) do D.KOMMENTAR[k] = v end

-- ---- Polizei im Verkehr ----
-- Alle takt_s Sekunden (von, bis) fährt eine Streife in deiner Nähe herum, solange du für Flitz unterwegs bist
D.POLIZEI = {takt_s = {100, 220}, sicht = 80, halt_s = 25, pause_s = 180, kontrolle = .2, kontrolle_pause_s = 480,
  ausrede = .3, teurer = 1.5, video = {rot = .35, unfall = .6, fussgaenger = .3, tempo = .1, gegen = .1, gehweg = .1},
  sieht = {rot = true, tempo = true, gegen = true, gehweg = true, fussgaenger = true, unfall = true},
  flucht_punkte = 3, alkohol = 50000, mangel = 6000}
D.PUNKTE = {max = 8, sperre_s = 480, danach = 4, schulung = 12000, abbau = 3, sauber = 5}
-- ---- Feste Blitzer: jeder so vielte Ort hat einen ----
-- Der Blitzerwarner aus den Extras. ab: Meter bis zum Blitzer, takt_ms: Pause zwischen zwei Tönen
D.WARNER = {weit = 320, laut = .45, stufen = {{ab = 90, takt_ms = 400}, {ab = 180, takt_ms = 800}, {ab = 999, takt_ms = 1500}}}
D.BLITZER = {jeder = 14, weit = 28, ab = 1.15, pause_s = 20}

-- ---- Auto: Tank, Reifen, Bremsen ----
D.TANK = {reichweite = 18000, warnung = 15, preis = 45, strom = 28, pannendienst = 6000, reserve = 12, naehe = 28}  -- preis: Cent je Prozent
D.STROM = {raiden = true, cyclone = true, neon = true, tezeract = true, voltic = true, surge = true, khamelion = true, omnisegt = true, iwagen = true, virtue = true}
D.WERKSTATT = {weit = 300000, warnung = 20, naehe = 32, reifen = 9000, bremsen = 7000, muster = {"auto repair", "autocare", "body shop", "autoshop", "auto shop", "customs", "repair & salvage", "tires", "auto center"}}
D.SCHADEN = {bremse = {bremsen = 1}, sprung = {reifen = 1}, unfall = {bremsen = .5, reifen = 1}, gehweg = {reifen = .5}}

-- ---- Flughafen, Termine, Wünsche, Steuern, Müdigkeit ----
D.FLUGHAFEN = {x = -1540, y = -265, naehe = 170, vor = {1, 3}, takt_s = {12, 25}, zuschlag = 1000}
D.TERMIN = {chance = .15, max = 2, stunden = {3, 9}, faktor = 1.3, bonus = 1500, kulanz = .5}
D.WUENSCHE = {
  {"Machst du bitte die Musik leiser?", "Musik leiser", "Klar", "Mein Auto, meine Musik"},
  {"Können wir einfach ruhig sein? Langer Tag.", "Ruhe", "Natürlich", "Ich rede gern"},
  {"Mir ist kalt. Machst du die Klimaanlage aus?", "Klimaanlage aus", "Mach ich", "Bleibt an"},
  {"Hilfst du mir nachher mit dem Gepäck?", "Hilfe mit dem Gepäck", "Gerne", "Lieber nicht"},
  {"Kann ich mein Handy bei dir laden?", "Handy laden", "Hier ist das Kabel", "Geht nicht"},
}
D.WUNSCH = {chance = .3, ja = .4, nein = .5}
D.STEUER = {tage = 7, satz = .12}
D.MUEDE = {fahrt = 7, essen = 4, warnung = 80, wieder = 60, pause = .5, kaffee = 25, kaffee_preis = 500}

for k, v in pairs({
  kontrolle = {normal = {"Oh nein, die Polizei."}, eilig = {"Das darf nicht wahr sein. Mein Termin!"}, tourist = {"Darf ich das fotografieren?"},
    betrunken = {"Psst. Ganz normal gucken."}, junkie = {"Mann, die Bullen! Ich bin gar nicht da."}, aggressiv = {"Super gemacht, du Held."}},
  tanken = {normal = {"Müssen wir das jetzt machen?"}, eilig = {"Tanken? Jetzt?!"}},
}) do D.SPRUCH[k] = v end
D.KOMMENTAR.kontrolle = {"Wir wurden angehalten. Peinlich.", "Polizeikontrolle mit mir auf der Rückbank."}
D.SPRUCH.schuss = {normal = {"Sie haben geschossen! Ich will hier raus!", "Oh Gott, eine Waffe! Lassen Sie mich gehen!"}, tourist = {"Ist das hier normal?! Ich steige aus!"},
  junkie = {"Okay ... das hab ich nicht gesehen."}, aggressiv = {"Ha! Endlich mal einer mit Eiern."}}
D.COOL = {junkie = true, aggressiv = true, fluechtig = true, kurier = true}  -- die bleiben auch nach Schüssen sitzen
D.KOMMENTAR.schuss = {"Hat während der Fahrt um sich geschossen!", "Der Fahrer war bewaffnet. Und wie."}
D.KOMMENTAR.tanken = {"Hat mit mir im Auto getankt."}
D.KOMMENTAR.wunsch = {"Hat meine Bitte einfach ignoriert."}
D.KOMMENTAR.muede = {"Hat dauernd gegähnt. Gruselig."}
D.KOMMENTAR.versetzt = {"Ich habe vorbestellt und stand allein da."}

-- ---- Mietwagen. preis je Spieltag, an dem du fährst. schaden: so viel kostet ein Totalschaden ----
D.MIETE = {bringen = 2000, schaden = 60000, arten = {
  {id = "stadt", name = "Kleiner Preis", preis = 4000, modelle = {"primo", "asterope2", "stanier"}, text = "Eine normale Limousine."},
  {id = "xl", name = "Viel Platz", preis = 6500, modelle = {"minivan", "vivanite", "speedo"}, text = "Fährt als Flitz XL, bringt mehr je Fahrt."},
  {id = "black", name = "Luxus", preis = 11000, modelle = {"schafter3", "tailgater2", "baller8"}, text = "Damit darfst du Flitz Black fahren."},
}}

-- ---- Flitz Black: anteil der Bestellungen, faktor auf den Preis ----
D.BLACK = {schnitt = 4.7, fahrten = 10, zustand = .9, anteil = .5, modelle = {}}
for n in ("windsor2 schafter3 schafters baller2 baller8 cavalcade3 jubilee granger3600lx tailgater2 dubsta astron toros raiden landstalker2 reblagts"):gmatch("%S+") do D.BLACK.modelle[n] = true end

-- ---- Heikle Fahrten ----
D.HEIKEL = {tag = .05, nacht = .1, gesucht = .6, abgehaengt = 3000, kontrolle = .5, gefunden = .5, strafe = 20000, punkte = 2, melden = 1500, belohnung = 5000}

-- Diese drei werden nicht ausgelost wie die anderen. faktor: so viel mehr zahlen sie
D.BESONDERE = {"vip", "fluechtig", "kurier"}
D.TYPEN.vip = {tag = 0, nacht = 0, faktor = 2, sterne = 4.9, raus = 1, zureden = 1, bleibt = 0, angriff = 0, trinkgeld = .8, modelle = D.TYPEN.eilig.modelle}
D.TYPEN.fluechtig = {tag = 0, nacht = 0, faktor = 2.2, heikel = "Will schnell weg", sterne = 3.8, raus = .6, zureden = .5, bleibt = 0, angriff = .3, trinkgeld = .5, modelle = D.TYPEN.aggressiv.modelle}
D.TYPEN.kurier = {tag = 0, nacht = 0, faktor = 2.4, heikel = "Verdächtiges Paket", sterne = 4, raus = .6, zureden = .5, bleibt = 0, angriff = .2, trinkgeld = .3, modelle = D.TYPEN.betrueger.modelle}
D.BESCHWERDE.chance.vip = .06
for art, l in pairs({
  hallo = {vip = {"Guten Tag. Diskret und ruhig, bitte.", "Schöner Wagen. So habe ich mir das vorgestellt."}, fluechtig = {"Fahr! Fahr einfach los!", "Keine Fragen. Nur weg hier."}, kurier = {"Das Paket bleibt bei mir. Fahr ganz normal.", "Schau nicht so auf das Paket."}},
  unterwegs = {vip = {"Ich habe gleich eine Telefonkonferenz.", "Sehr angenehm hier hinten."}, fluechtig = {"Siehst du jemanden hinter uns?", "Schneller, Mann!"}, kurier = {"Keine Schlaglöcher, klar?", "Was schaust du in den Spiegel?"}},
  tempo = {fluechtig = {"Ja, genau so!"}, kurier = {"Langsamer! Wir fallen auf."}, vip = {"Wir sind hier nicht beim Rennen."}},
  rot = {fluechtig = {"Ampeln sind was für andere."}, kurier = {"Bist du verrückt? Fahr unauffällig!"}},
  kontrolle = {fluechtig = {"Das war knapp. Weiter!"}, kurier = {"Ganz ruhig bleiben. Ganz ruhig."}, vip = {"Das wird Flitz noch von mir hören."}},
  tschuess = {vip = {"Vorzüglich. Ich empfehle Sie weiter."}, fluechtig = {"Du hast mich nie gefahren, okay?"}, kurier = {"Gute Arbeit. Vergiss die Adresse."}},
}) do for typ, t in pairs(l) do D.SPRUCH[art][typ] = t end end
D.SPRUCH.gesucht = {"Mist, die suchen mich! Häng sie ab!", "Sirenen! Bloß nicht anhalten!"}

-- ---- Gespräche: {Frage, {Antwort, Wirkung}, ...}. 1 gefällt, 0 ist egal, -1 ärgert ----
D.GESPRAECH_CHANCE = .45
D.DRAHT = {gut = .4, schlecht = .6}
D.REAKTION = {[1] = {"Ha, du gefällst mir!", "Genau so sehe ich das auch.", "Schön, dass du das sagst."}, [0] = {"Hm. Na ja.", "Aha."}, [-1] = {"Wie bitte?", "Das war jetzt unnötig.", "Dann eben nicht."}}
D.GESPRAECH = {
  normal = {
    {"Mein Chef will, dass ich am Wochenende arbeite. Was würdest du tun?", {"Klar Nein sagen", 1}, {"Kommt aufs Geld an", 0}, {"Stell dich nicht so an", -1}},
    {"Ich habe heute Geburtstag und keiner hat dran gedacht.", {"Alles Gute! Der erste bin ich", 1}, {"Passiert mal", 0}, {"Wundert mich nicht", -1}},
    {"Ist der Job eigentlich gefährlich?", {"Nicht mit netten Leuten wie dir", 1}, {"Manchmal", 0}, {"Nur wenn einer zu viel fragt", -1}},
  },
  eilig = {
    {"Schaffen wir das noch pünktlich?", {"Ich kenne den schnellsten Weg", 1}, {"Mal sehen", 0}, {"Fahr halt früher los", -1}},
    {"Ich muss gleich vor 40 Leuten reden. Mir ist schlecht.", {"Tief durchatmen, das wird gut", 1}, {"Aha", 0}, {"Oh je, da wäre ich auch nervös", -1}},
  },
  tourist = {
    {"Was muss man hier unbedingt gesehen haben?", {"Den Strand bei Sonnenaufgang", 1}, {"Steht alles im Internet", 0}, {"Nichts, alles überlaufen", -1}},
    {"Beißen die Alligatoren wirklich?", {"Nur wenn man zu nah rangeht", 1}, {"Keine Ahnung", 0}, {"Am liebsten Touristen", -1}},
  },
  betrunken = {
    {"Soll ich meinen Ex anrufen?", {"Gib mir lieber das Handy", 1}, {"Musst du wissen", 0}, {"Ja, sofort!", -1}},
    {"Bin ich zu laut?", {"Sing ruhig weiter", 1}, {"Geht schon", 0}, {"Ja, viel zu laut", -1}},
  },
  junkie = {
    {"Hörst du das auch?", {"Das ist nur der Motor", 1}, {"Nein", 0}, {"Ja, sie kommen näher", -1}},
    {"Hältst du mich für einen Verlierer?", {"Jeder hat mal ein schlechtes Jahr", 1}, {"Ich fahre nur", 0}, {"Ehrlich? Ja", -1}},
  },
  betrueger = {
    {"Prüft Flitz eigentlich jede Stornierung?", {"Jede, mit GPS und Zeit", 1}, {"Weiß ich nicht", 0}, {"Nein, nie", -1}},
    {"Bist du neu in dem Job?", {"Ich kenne jeden Trick", 1}, {"Geht so", 0}, {"Ja, erster Tag", -1}},
  },
  aggressiv = {
    {"Hast du ein Problem mit mir?", {"Nein, harter Tag, was?", 1}, {"Ich fahre nur", 0}, {"Ja, und zwar ein großes", -1}},
    {"Alle wollen mich heute ärgern!", {"Hier hast du deine Ruhe", 1}, {"Aha", 0}, {"Wird schon an dir liegen", -1}},
  },
  vip = {
    {"Sie wissen, wer ich bin?", {"Ja, und es bleibt unter uns", 1}, {"Ein Fahrgast", 0}, {"Kann ich ein Foto machen?", -1}},
    {"Wie lange fahren Sie schon für Flitz Black?", {"Ich kenne jeden Schleichweg", 1}, {"Eine Weile", 0}, {"Geht Sie nichts an", -1}},
  },
  fluechtig = {{"Du stellst keine Fragen, oder?", {"Welche Fragen?", 1}, {"Ich fahre nur", 0}, {"Was hast du angestellt?", -1}}},
  kurier = {{"Willst du wissen, was da drin ist?", {"Nein, geht mich nichts an", 1}, {"Ein Geschenk?", 0}, {"Mach mal auf", -1}}},
}
D.KOMMENTAR.gespraech = {"Der Fahrer hat einen seltsamen Humor.", "Unfreundlich. Ich wollte nur reden."}

-- ---- Großer Abend: Spiele, Konzerte und Clubnächte rund um echte Orte ----
-- Namen genau wie in orte.lua. Nach einer Änderung quelle/orte_ordnen.lua aufrufen
D.ABENDORTE = {
  stadion = {"Allied Crystal Stadium", "Capri City Jackals Stadium", "Sahara Arena", "Fleeca Field", "Belville Baseball Field", "Boone Speedway", "Gellhorn International Raceway", "Ambrosia Rodeo"},
  konzert = {"Genesis Harlan Concert Hall", "Galina Ballet Opera House", "Capri Concert Hall", "Melody Theater", "Spire Theatre", "Trinity Theater", "Cellerica Conference Hall"},
  club = {"Malibu", "Elements Bar & Lounge", "Laurie's Cocktail Lounge", "Crystal Beach Club", "The Shore Club", "Rosa's Cocktail Bar", "The Atoll Bar & Grill", "Merlin's Palace Casino", "Kowaachobee Hotel & Casino",
    "Wild Goat Tavern", "The Thirsty Wolf", "Tiki Bar", "Back Paddlers Raw Bar", "Jacob's Tavern Bar"},
}
-- hin: in diesen Stunden wollen alle dorthin, weg: danach wollen alle heim (25 ist ein Uhr nachts). gaeste: wer dann einsteigt
-- chance: wie oft unter der Woche etwas los ist, am Wochenende immer. stufen: Fahrten und Prämie
D.ABEND = {chance = .6, weit = 7000, nah = 350, faktor = {hin = 1.4, weg = 1.8}, hoechstens = 2.5, schneller = 2.5, flotte = 1.25, froh = .5,
  stufen = {{2, 4000}, {4, 10000}, {7, 25000}}, arten = {
  stadion = {name = "Großes Spiel", hin = {17, 20}, weg = {22, 25}, gaeste = {hin = {"normal", "normal", "tourist", "betrunken"}, gewonnen = {"normal", "betrunken", "betrunken", "tourist"}, verloren = {"normal", "betrunken", "aggressiv"}}},
  konzert = {name = "Konzert", hin = {18, 20}, weg = {22, 25}, gaeste = {hin = {"normal", "normal", "tourist", "eilig"}, weg = {"normal", "normal", "tourist", "betrunken"}}},
  club = {name = "Clubnacht", hin = {21, 24}, weg = {26, 29}, gaeste = {hin = {"normal", "tourist", "betrunken"}, weg = {"betrunken", "betrunken", "normal", "aggressiv"}}},
}}
D.ABENDSPRUCH = {
  stadion = {hin = {"Zum Stadion! Heute gewinnen wir.", "Schaffen wir es noch vor dem Anpfiff?"}, gewonnen = {"Gewonnen! Hast du das gehört? Wir haben gewonnen!", "Was für ein Spiel! Heute zahle ich gern."},
    verloren = {"Frag nicht, wie es ausging.", "Der Schiri war blind. Fahr einfach."}},
  konzert = {hin = {"Ich habe seit Monaten auf dieses Konzert gewartet!", "Vorne an der Bühne, das ist der Plan."}, weg = {"Ich höre immer noch alles gedämpft.", "Die Zugabe war das Beste!"}},
  club = {hin = {"Heute wird getanzt!", "Stehe ich auf der Gästeliste? Gleich wissen wir es."}, weg = {"Meine Füße! Bitte einfach nur nach Hause.", "Der DJ hat den ganzen Laden zerlegt."}},
}

-- ---- Versicherung. preis je Spieltag, an dem du fährst. flotte: dazu für jeden angestellten Fahrer. anteil: so viel zahlst du selbst ----
D.VERSICHERUNG = {
  {id = "basis", name = "Haftpflicht", preis = D.GEBUEHR.versicherung, flotte = 0, anteil = 1, text = "Pflicht für alle. Eigene Schäden zahlst du selbst."},
  {id = "teil", name = "Teilkasko", preis = 4500, flotte = 800, anteil = .5, panne = true, text = "Zahlt die Hälfte: Reparatur, Mietwagen und Unfälle der Flotte. Pannendienst gratis."},
  {id = "voll", name = "Vollkasko", preis = 7500, flotte = 1500, anteil = 0, panne = true, innen = true, text = "Zahlt alles: Reparatur, Mietwagen, Unfälle der Flotte, Pannendienst und Innenreinigung."},
}
-- rabatt: je schadenfreiem Tag, höchstens stufen-mal. Ein Schaden kostet zurueck Stufen. reparatur: so viel kostet ein Totalschaden
D.KASKO = {rabatt = .05, stufen = 6, zurueck = 2, reparatur = 80000, ab = .95}

-- ---- Eigene Firma ----
D.FIRMA = {preis = 100000, fahrten = 20, schnitt = 4.2, namen = {"Sunset Rides", "Vice Shuttle", "Leonida Limo", "Flamingo Cars", "Blue Wave Taxi"},
  stufen = {
    {name = "Garage", preis = 0, autos = 2, kosten = 2000, text = "Platz für 2 Firmenwagen und 1 Auftrag."},
    {name = "Hof mit Werkstatt", preis = 250000, autos = 4, kosten = 5000, service = true, text = "Platz für 4 Firmenwagen und 2 Aufträge. Untersuchungen gratis."},
    {name = "Zentrale", preis = 600000, autos = 8, kosten = 11000, service = true, mehr = .15, text = "Platz für 8 Firmenwagen und 3 Aufträge. Alle Fahrer nehmen 15 % mehr ein."},
  },
  wagen = {{name = "Primo", klasse = "standard", preis = 60000}, {name = "Tailgater", klasse = "komfort", preis = 80000}, {name = "Vivanite", klasse = "xl", preis = 100000}},
  verkauf = .5, ruf = 3,
  -- fahrer: so viele müssen jeden Tag fahren. lohn: je Tag. ruf: ab diesem Ruf fragt der Kunde an
  kunden = {
    {name = "Hotel am Strand", fahrer = 1, tage = 3, lohn = 4000, ruf = 0}, {name = "Zahnarztpraxis", fahrer = 1, tage = 4, lohn = 4500, ruf = 0}, {name = "Privatklinik", fahrer = 1, tage = 5, lohn = 5500, ruf = 3},
    {name = "Nachtclub", fahrer = 2, tage = 3, lohn = 10000, ruf = 3.2}, {name = "Filmcrew", fahrer = 2, tage = 4, lohn = 13000, ruf = 3.6}, {name = "Reederei", fahrer = 3, tage = 5, lohn = 21000, ruf = 4},
    {name = "Flughafen", fahrer = 4, tage = 5, lohn = 32000, ruf = 4.3},
  }}

-- ---- Eilkurier. tempo: Meter je Sekunde, die man schaffen muss, luft: Sekunden dazu. heil: wie stark ein Patzer der Ware schadet ----
-- eil: Zuschlag, wenn noch so viel von der Zeit übrig ist. spaet: je angefangene 20 Sekunden zu spät geht so viel vom Preis ab
D.EIL = {grund = 900, km = 1000, rest = .25, zuschlag = .3, spaet = .15, mindestens = .3, waren = {
  {name = "Dokumente", faktor = 1, tempo = 11, luft = 45, heil = 0}, {name = "Blumen", faktor = 1.1, tempo = 10, luft = 55, heil = 1}, {name = "Elektronik", faktor = 1.3, tempo = 10, luft = 50, heil = .8},
  {name = "Hochzeitstorte", faktor = 1.5, tempo = 9, luft = 60, heil = 1.4}, {name = "Blutkonserven", faktor = 1.7, tempo = 12, luft = 40, heil = .6, klinik = true}}}
D.KLINIK = {"medical center", "clinic", "blood center", "pharmacy"}
for k, v in pairs({
  eil_top = {"Schneller als gedacht. Danke!", "Kurier mit Bleifuß, Ware heil. Perfekt."},
  eil_matsch = {"Das Paket sah schlimm aus.", "Angekommen ja, heil nein."},
  eil_spaet = {"Eilkurier? Das war eher ein Spaziergang."},
  eil_weg = {"Meine Sendung kam nie an."},
}) do D.KOMMENTAR[k] = v end
return D
