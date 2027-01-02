# Paperhead — projektets CLAUDE.md

Thomas Ditzel taler dansk: svar, commit-beskeder, kommentarer og UI-tekster er på dansk.
Dette repo (TPixel/apps, **offentligt**) er GitHub Pages: alt der pushes til `main` ligger
på https://tpixel.github.io/apps/ efter ca. 60–80 sekunder. **Push = produktion.**

## Hvad Paperhead er

En personlig notesbog, "alt ud af hovedet": Thomas skriver tanker, opgaver, idéer og lister ind
ét sted, og bogen sorterer dem på faner, viser dem som håndskrevne sider og kobler sig på resten
af hans elektroniske verden (kalender, påmindelser, kontakter, events, vejr, priser, egne
sensorer). Retningen (besluttet 20/12-2026): en **levende "tryllebog"** — sjov og indbydende,
men først og fremmest overskuelig, enkel og pålidelig. Hver side og måler skal svare på ét
spørgsmål ved ét blik. Stilen er papir, håndskrift (Caveat), blæk og orange (`--orange:#E8820A`).

Paperhead er tre lag:

| Lag | Hvor | Rolle |
|---|---|---|
| **Bogen** | `hoved-bog.html` (én fil, HTML+CSS+JS, ~3.700 linjer) | Hele brugerfladen. Kører i Safari/PWA, Mac-appen og iOS-appen |
| **Skallerne** | `paperhead-mac/`, `paperhead-ios/`, `paperhead-bro/`, `hovedet-watch/` | Tynde native apps om bogen: Siri/App Intents, widget, native bro til EventKit |
| **API'et** | `~/lightcrew-api` (Cloudflare Worker + D1, host `https://lightcrew-api.thomas-5c5.workers.dev`) | Gemmer alt; regel- og AI-sortering; opsætning synkes mellem enheder |

Udenfor dette repo, men en del af systemet:

- `~/time-app/hoved-auto/` — Mac mini-automatik via launchd: `hoved-auto.sh` ("kør hoved", hver 2. time, kører Claude CLI), `soeg-events.sh` (06:30, events til Plakaten), `synk-kontakter.sh`. De sender livstegn til API'ets `puls`, som bogen viser under System → Forbindelse og på I dag.
- `~/.config/hoved/noegle` — adgangsnøglen til API'et (se Sikkerhed).
- Genvejen "Paperhead" i Apple Genveje (`~/Documents/Genveje/byg-paperhead-genvej.py`) — deling fra andre apps og Siri uden appen.
- `paperhead-worker/` — lille Cloudflare Worker der proxyer paperhead.app → tpixel.github.io/apps (forside `paperhead-forside.html`, `/bog` = bogen).

Andet i repoet, som ikke er Paperhead: `fryser*.html` (fryseren), `plader.html`/`vinyl.html`,
`duesseldorf.html`, `hoved.html`/`hoved-dash.html` (gamle Hoved-flader, kører stadig), `rapporter/`
(HTML-rapporter som "undersøg"-funktionen laver), `wiim-bro/`.

## Sikkerhed — læs før du rører noget

- **Nøglen må aldrig stå i chatten, i output, i en commit eller i en fil der ikke er gitignoreret.** Repoet er offentligt. `Noegle.swift` genereres af byg-scripts og er gitignoreret (`paperhead-mac/.gitignore`, rod-`.gitignore`). Skriv aldrig nøglen ud med `cat`/`echo`; send den med curl sådan:
  `curl --variable noegle@$HOME/.config/hoved/noegle --expand-header 'Authorization: Bearer {{noegle:trim}}' <url>`
- Bogen gemmer nøglen i localStorage (`kontaktNoegle`) og viser låseskærm ved 401. Tast den aldrig ind i en side på Thomas' vegne; test i stedet i Mac-appen, hvor den allerede er låst op.
- Alle `/api/hoved*`, `/api/boglister`, `/api/foelger`, `/api/events`, `/api/kontakter`, `/api/priser`, `/api/stroem` kræver Bearer. `/api/fryser` er bevidst åben.

## Sådan arbejder du i bogen (`hoved-bog.html`)

1. Ret i filen. Tæl `const BOGVERSION='vNN'` én op pr. deploy (vises under System).
2. Syntakstjek sidste `<script>` med node:
   `node -e 'const h=require("fs").readFileSync("hoved-bog.html","utf8");const m=[...h.matchAll(/<script>([\s\S]*?)<\/script>/g)];new Function(m[m.length-1][1].replace(/^/,"return;"));console.log("ok")'`
   Test rene funktioner (routing, formatering) i node ved at klippe blokken ud, før du deployer.
3. Commit **kun de filer du har rørt**: `git commit -o hoved-bog.html -m "Bogen vNN: …"`. Afslut commit-beskeder med `Co-Authored-By: Claude Fable 5.1 <noreply@anthropic.com>`.
4. `git push origin HEAD`, og vent til Pages har den: løkke med `curl -s https://tpixel.github.io/apps/hoved-bog.html | grep -q "BOGVERSION='vNN'"`.
5. Se det i Mac-appen: menuen **Vis → Genindlæs bogen** (bundle `dk.ditzel.paperhead`, computer-use `app_menu`). Efter genindlæsning står bogen på det lukkede omslag; fanerne på kanten åbner den. Browser-panelet viser kun låseskærmen (ingen nøgle), men siden kører og kan inspiceres med JS.
6. iPhone og iPad henter den nye udgave næste gang bogen åbnes (Pages og telefonen cacher ~10 min).

**To sessioner må aldrig redigere `hoved-bog.html` samtidig.** Aftal hvem der har filen; den anden holder sig til Swift, worker eller rapporter.

### Bogens indre (navne du får brug for)

- Sider er `.sektion#s-<id>`; faner på kanten `.fane[data-s=<id>]`; sidetal i `SIDETAL`; `skiftSide(id)`; `aktSide()`; `FANE_FOR` mapper undersider til hovedfane.
- Noter ligger i `alleNoter` (hentet med `?status=alle&limit=1000`). Filtre `erKontakt/erLink/erHoldMeat/erOpgave/erGave/erBogFilm/erMcLog/erMcNyt/erEvent/erTrack/erVedl/erIde/erRapport/erProjekt`; `erSaer` = egne sider der holdes ude af de almindelige lister; `noteFane(r)` og `FANE_NAVN` afgør hvor en note hører hjemme (bruges også af Register).
- `visLister()` tegner alle lister efter hver hentning; `fyld(id,rows,tom)`; `noteHtml(r)`; ✓ på en linje = `fjernNote` (aaben→udfoert→arkiv, aldrig delete).
- Skriv-sidens auto-routing: `RUTE_REGLER` (første træffer vinder), `RUTE_ALIAS` (#tag tvinger), `RUTE_TAG`, `RUTE_UNDERTAG`, `ruteTekst()`, `gemRutet()`; egne sider gemmes `sorter:false` + PATCH `behandlet:1`. Skrivelinjer på siderne bruger `nyLinje(input,tag,note,efter)`.
- Lister: `opgLister`/`hmLister` fra `/api/boglister` (type `opgaver`/`husmoede`), `aktivOpgListe`/`aktivHmListe`, lister slettes aldrig.
- Egne faner (fritekst, fanetræ med træk-og-slip): `egneFaner.liste`, `egenSider`, `egenVisSide`, udtræk `traekUd` (springer markørlinjen over, kører ved blur), `indstil.fanetrae/fanenavne/fanerskjult`, `anvendFaner()`.
- Tandhjul øverst til venstre på alle sider: `visTandlap()`, sidens punkter i `lapSidensPunkter(akt)`, hjælp = sidens `.noegle`/`.hjaelp`. Dialoger: `spoerg/bekraeft/besked` (papirlap) — **aldrig** `alert/prompt/confirm`.
- Indstillinger: `INDSTILLINGER`, `indstilVal(n)`, `gemIndstil()`; "hjaelp" fra skjuler `.dato:not(#dato):not(#dagDato)`, `.noegle`, `.tom`. "fanekant" = `paa` sætter `body.pr-fanepaa` (v64): fanerne og gruppefanerne ligger på bogens højre kant i stedet for at stikke ud, body mister de 54 px luft til højre. Opsætning (forside, indstillinger, egne faner, fotos) synkes via `/api/hoved/opsaet`.
- Forbindelse/puls: `forbStatus()`, `PULS_KRAV`, System-fanen pulserer rødt ved udeblivelse.
- I dag (side 2): `visDag()` med målere (`ring()`, `vejrKort()`, `dagslysSvg()`), vejr fra Open-Meteo (Tisvilde 56.05/12.07, cache 30 min i `bogVejr`), strøm fra elprisenligenu.dk (DK2), brændstof via `/api/priser`; `dagBro()` fylder kalender/påmindelser når broen findes.
- Native bro: `window.paperhead.native(kald, arg)` → Promise, findes **kun** i apperne (feature-detektér). Kald og svar står i `paperhead-ios/LÆSMIG.md` → "Native bro": `bro.info`, `kalender.naeste {dage}`, `paamindelser.aabne {liste?}`, `paamindelser.fuldfoer {id}`, `paamindelser.ny {titel,…}`. Datoer er ISO-8601 UTC. Fejl afvises med dansk `.message` og `.kode` (`adgang` = mangler tilladelse → én stille linje, aldrig en fejlboks).

### Bladring — ingen rulning (v65, 29/12-2026)
Thomas: "jeg vil ikke scrolle, men have nye sider — gælder hele Paperhead". `bladre()` deler den aktive sektion i sider efter papirets højde: børnene er enheder (lister `#l-*`, `.sd3grid` og `[data-blad]` deles i deres børn), de der ikke er på den viste side får `.blad-skjult`. `BLAD_FAST` (`.rubrik,.skrivlinje,.sorter,.regsoeg`) står på hver side. Sidefod »— 23 · 2/3 —«, æselører (`.oere`) i hjørnerne, piletaster og swipe bladrer; MutationObserver på `#side` + klik måler igen. Egne faner og kladden deler selv. **Ny fane/liste: læg listen i et `#l-*`-element eller sæt `data-blad`, og lad være med at lave noget der skal rulles.**

Bogens side er altid 682 px høj i layout-px (skallerne skalerer bogen), så det er dét mål en side skal passe i. Mac-skallens »Vis → Genindlæs bogen« bruger `reloadFromOrigin()` — Pages sender `max-age=600`, så en almindelig reload viste op til 10 min gammel bog.

### Indkøb (v68, 2/1-2027)

Fanen "Indkøb" er én fælles indkøbsliste: noter med `#indkøb` (`erIndkoeb`), grupperet i kategorier i butikkens
rækkefølge. Ordbogen er `indkoeb-kategorier.json` i dette repo (hentes af bogen med `_fetch`, cache i localStorage
`bogInkOrd`) — samme fil læses af `~/time-app/hoved-auto/indkoeb-synk.py`, så de to gætter ens: et ord rammer helt,
som forstavelse fra 4 bogstaver eller som del af ordet fra 5; længste ord vinder (`inkGaet` ↔ `kategori_gaet`).
Overstyring pr. vare ligger i notens `handling` som `kat:<id>`. **Ryd** (v71–v73, knap i overskriften `h1.rubrik > .inkryd`) arkiverer alle købte
`#indkøb`-noter (status `arkiv` → væk fra bogen og fra Noter-noten); er der ingen købte, spørger den om hele listen skal ryddes.
Overskriftens tekst står i `span.rtekst`, fordi fane-omdøbningen ellers overskriver hele `h1` og sletter knappen — brug
samme mønster hvis andre faner får knapper i overskriften. `.dato`/`.noegle` er skjult når »Vis hjælpetekster« er slået fra
(`.pr-udenhjaelp`), så knapper må ikke bo dér. Tryk på varen = købt (`udfoert`, vises overstreget under
»Købt i dag« i 24 t), tryk på den lille kategori = flyt. Skriv-siden ruter rene dagligvarer (`erDagligvarer`: hvert ord
dækket af ordbogen, småord/mængder i `stopord` undtaget) til Indkøb uden #tag; `#indkøb`/`#indkøbsliste` tvinger.
Nye varer gemmes `sorter:false` + PATCH `behandlet:1, resultat:'indkøbsliste', kategori:'Indkøb'`, så "kør hoved"
ikke leverer dem til Påmindelser (skill'en har en undtagelse for #indkøb).

**Noter-spejlet (Maya):** `indkoeb-synk.py` (launchd `com.ditzel.hoved.indkoeb`, hvert 3. minut, `install-indkoeb.sh`,
log `~/Library/Logs/hoved-indkoeb.log`, tilstand `~/.config/hoved/indkoeb-synk.json`) holder den delte note **»#Indkøb«**
i Apple Noter som en **ægte tjekliste** (afkrydsningscirkler) med kategori-overskrifter, begge veje (2/1-2027, Thomas' krav:
"det skal virke ligesom Noters afkrydsningscirkel — et hak slår igennem alle steder"). Apples scripting kan hverken lave eller
læse tjeklister (`body` giver `<ul><li>`), så scriptet går to omveje: det **læser** noten direkte i Noters database
(`~/Library/Group Containers/group.com.apple.notes/NoteStore.sqlite`, `ZICNOTEDATA.ZDATA` = gzip+protobuf; afsnitsstil 103 =
tjekliste, `done`-flag pr. linje) og **skriver** gennem Noter selv (System Events: ⌘F finder linjen, Format → Tjekliste /
Sæt hak ved / Fjern hak, indsæt/slet linjer med tastetryk). Noter kommer derfor kort i forgrunden, kun når der er noget at
ændre. Regler: ny linje i noten → ny #indkøb-note (kilde `noter`, kategori fra ordbogen, flyttes under den rigtige
overskrift); hak i noten ↔ `udfoert`; linje slettet i noten → `udfoert` og kommer ikke igen; købt > 24 timer eller arkiveret
→ linjen fjernes; en linje VI skrev, som Maya flytter under en anden overskrift → `kat:<id>`. Efter hver skrivning læses
databasen igen og hak der sidder forkert rettes (Noter lader en indsat linje arve nabolinjens hak); tilstanden gemmes som
det der FAKTISK står i noten. Hvis strukturen er i stykker (manglende/tomme/ukendte overskrifter) skrives noten forfra
(`set body` + tjekliste pr. afsnit); `--skriv-forfra` tvinger det, `--vis` viser noten som databasen ser den, `--toer` er
tørkørsel. TCC under launchd regnes på den python der kører jobbet — `indkoeb-synk.sh` vælger Homebrews
`/opt/homebrew/Cellar/python@3.14/3.14.7/…/bin/python3.14`, som Thomas 2/1-2027 gav Fuld diskadgang (databasen),
Tilgængelighed (tastetryk) og Automatisering → Noter + System Events (dialog ved første kørsel). Skifter python-stien, skal
de tre tilladelser gives igen.
**Sikkerhed (efter uheld 2/1-2027 kl. 15:36, hvor den delte note blev slettet permanent):** en manuel kørsel og
launchd-jobbet kørte samtidig, `findHeleLinjen` sagde "fundet" ved tom markering, Delete-tasten ramte notelisten og et
senere Retur bekræftede "Slet og stop deling". Derfor: (1) flock-lås i `~/.config/hoved/indkoeb-synk.lock` — kun én
kørsel ad gangen; (2) hver handling starter med ⌘F og læser markeringen via ⌘C med vagtværdi (Noter melder hverken fokus
eller markering til Accessibility) — er den markerede tekst ikke præcis linjen, sendes INGEN tastetryk; (3) `note_id`
læses fra tilstandsfilen (den nye note er `…/ICNote/p15584`; den gamle p15576 findes ikke mere). Kør aldrig scriptet i
hånden uden låsen, og test aldrig mod den delte note — lav en testnote. API-kald skal have en `User-Agent` (Cloudflare giver 403 til Python-urllib). Puls `indkoeb`.

### 3D Print (v62, 25/12-2026)

Fanen "3D Print" er sedler (`.sd3`) i stedet for linjer: én pr. `#3dprint`-note. Tilstanden står i notens `handling`
(`3d:ny` → `3d:soeger` → `3d:vaelg` → `3d:byg` → `3d:bygger` → `3d:klar`, eller `3d:fejl`), og alt agentens arbejde som JSON i `resultat`:
`{praemis, fund:[{titel,kilde,url,billede,note}], egen:{beskrivelse}, valg: <index|'egen'>, aendringer, version, filer:{3mf,stl,scad,png}, print:{materiale,lag,support,orientering,tid,note}, beskrivelse, fejl}`.
Bogen skriver kun `valg`, `aendringer`, `version`, `status` og sætter `handling` til `3d:byg`/`3d:ny`; agenten
`~/time-app/hoved-auto/print3d.sh` (launchd `com.ditzel.hoved.print3d`, hvert 10. minut, `install-print3d.sh`) gør resten:
claude CLI med websøgning finder modeller (MakerWorld, Printables, Thingiverse), claude (opus) skriver OpenSCAD, `/Applications/OpenSCAD.app` renderer
STL/3MF/PNG til `3d/<slug>/v<N>/` her i repoet (pushes → Pages-URL'er på sedlen) og en kopi til `~/Documents/3D-Print-og-CAD/Paperhead/`.
Thomas printer på Bambu Lab → 3MF er hovedfilen, printnoter efter Bambu Studio. `./print3d.sh <id>` gentager trinnet for én seddel.
Billeder på fundene: `hoved-auto/print3d-billeder.py` henter dem fra Printables' GraphQL-API og MakerWorlds design-API (begge åbne, ingen nøgle); Thingiverse og Cults3D svarer 403, så dér vises sitets favicon. `print3d.sh billeder` opdaterer billederne på eksisterende sedler. Agenten committer kun stien `3d/<slug>/v<N>` — rør aldrig `3d/` fra en anden session samtidig.

## Skallerne

- **Mac:** `paperhead-mac/byg.sh` (ren `swiftc`, ingen Xcode), `./byg.sh installer` lægger den i /Programmer. Gennemsigtigt vindue, bogen svæver. Test mod en lokal bog: `open -n Paperhead.app --args -bog http://localhost:8765/hoved-bog.html`; selvtest af broen: `-brotest <kald> [-broarg '{…}']`. Ad hoc-signeret → macOS kan spørge om kalender/påmindelser igen efter hver ombygning; TCC-dialogen kan kun Thomas klikke.
- **iOS/iPad:** `paperhead-ios/byg.sh` (simulator "iPhone 17 Pro"), `./byg.sh iphone`, `./byg.sh ur`. Xcode-projekt `paperhead-ios/xcode/Paperhead.xcodeproj`, bundle `dk.ditzel.paperhead`, gratis team FVABDQ8JK6 → **profiler udløber efter 7 dage**. Siri/App Intents i `PaperheadIntents.swift`, widget i `PaperheadWidget.swift`. Læs `paperhead-ios/LÆSMIG.md` først.
- **Broen:** `paperhead-bro/PaperheadBro.swift` deles af begge skaller (EventKit). Nye native kilder lægges her som nye kald, ikke som særkode i én skal.
- **Ur:** `hovedet-watch/` kører kun i simulator; det fysiske ur er parkeret (se hukommelsen).

## API'et (`~/lightcrew-api/src/index.js`)

Ruter: `/api/hoved` (GET/POST), `/api/hoved/<id>` (POST = patch, fx `{status:'arkiv'}`), `/api/hoved/opsaet`, `/api/hoved/morgen`, `/api/hoved/config`, `/api/hoved/sorter`, `/api/hoved/vedligehold/koer`, `/api/boglister`, `/api/foelger`, `/api/events`, `/api/kontakter`, `/api/priser`, `/api/stroem`, `/api/fryser*`, plus Time App-ruter (`/api/ugeseddel`, `/api/bilag`, …).
Deploy: `npx wrangler deploy` kræver Node 22 (`export PATH="$HOME/.nvm/versions/node/v22.22.3/bin:$PATH"`) og **køres af Thomas selv** (auto-mode blokerer den). Lokal test: launch-konfigurationen "Lightcrew API (wrangler dev, lokal)", port 8799.
Brug aldrig Energi Data Service fra bogen eller workeren (svarer tomt/fejler fra begge). Elprisen lige nu virker med CORS.

## Værktøj og faldgruber på Mac'en

- `python3` i PATH er en tom binær: brug `/usr/bin/python3 -I`.
- Headless "kør hoved" (launchd) kan ikke skrive filer eller køre git/gh; levér via API'et.
- GitHub Pages' fil-visning i editorens browserpanel kører ingen JS; brug den rigtige URL eller Mac-appen.
- Sensorerne på hjemmenettet (ESP32, `http://192.168.1.40/status`) kan ikke hentes fra en https-side; de skal ind via et puls-kald fra Mac'en til API'et.

## Dokumenter og status

- `PAPERHEAD-LAYOUT.md` — layout- og UX-gennemgang (20/12-2026). Fund 1–3, 5–8 er rettet i v55–v58; åbent: fund 4 (trykflader og klippede faner på iPhone-bredde), Caveat fra Google Fonts, hårdkodede skriftstørrelser.
- `PAPERHEAD-APP-STORE.md` — funktionskort og hvad App Store kræver: bogen bundtet i appen (ikke hentet fra Pages), multi-bruger og login, AI i workeren, betalt udviklerkonto. Mac-automatikken kan ikke sælges med.
- Idé-kataloget er GitHub-issues i TPixel/apps og den egne fane "Noter til Paperhead" i bogen (læs den via `/api/hoved/opsaet` → `faner.liste`).
- Arbejdet er delt i spor der kan køre parallelt, fordi de rører hver deres filer: **bogen** (`hoved-bog.html`), **skallerne** (Swift/Xcode), **API'et** (`~/lightcrew-api`), **design** (rapporter). Én session pr. spor, aldrig to på samme fil.
