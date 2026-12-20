# Paperhead — iOS-appen

En native app om bogen på https://tpixel.github.io/apps/hoved-bog.html
(afløser `hovedet-ios`). Tre filer plus et Xcode-projekt til signering:

- `main.swift` — fuld skærm WKWebView med mørk baggrund `#0C0C12`. Siden
  håndterer selv safe-area (`viewport-fit=cover` + `env(safe-area-inset-*)`).
  Træk ned i toppen = genindlæs. Eksterne links åbnes i Safari.
- `PaperheadIntents.swift` — Siri/Genveje via App Intents: **»Hey Siri,
  Paperhead«** → Siri spørger »Hvad skal i Paperhead?« → teksten POSTes til
  hoved-API'et med `rute: true` (API'et sorterer i fane som Skriv-siden) →
  Siri svarer »Gemt i Tracking ✓ · Meditation 20 min · i dag«. Virker også
  som handling i Genveje-appen (»Gem i Paperhead«). Andre fraser: »Gem i
  Paperhead«, »Skriv i Paperhead«, »Ny note i Paperhead«, »Notér i Paperhead«.
- `xcode/Paperhead.xcodeproj` — bundle-id `dk.ditzel.paperhead`, team
  FVABDQ8JK6, ikon fra `paperhead-logo.png`. Watch-targetet
  (`PaperheadWatch`, kilde i `../hovedet-watch/`) ligger stadig i projektet,
  men er IKKE indlejret i iPhone-appen (uret mangler i teamet, og det
  blokerede signeringen). Tilføj »Embed Watch Content« + afhængigheden igen
  på target Paperhead, når uret er registreret.

## Nøglen

Adgangsnøglen til API'et kompileres ind fra `~/.config/hoved/noegle` via
`../hovedet-watch/lav-noegle.sh` → `hovedet-watch/Noegle.swift` (gitignoreret,
deles med ur-appen). Appen lægger den også i bogens localStorage
(`kontaktNoegle`) første gang, så bogen ikke spørger efter (gen)installation.
Nøglen må ALDRIG committes — repoet er offentligt.

## Byg og kør

```
./byg.sh            # simulator (iPhone 17 Pro) — bygger, installerer, starter
./byg.sh iphone     # signeret build + installation på tilsluttet iPhone
```

Siri-delen kræver `xcodebuild` (rå `swiftc` laver ikke `Metadata.appintents`),
derfor går alt gennem Xcode-projektet.

### Første gang på en rigtig iPhone

`xcodebuild` kan ikke selv lave provisioning-profilen til det nye bundle-id
(Xcode-kontoen ligger kun i Xcode-appen). Så første gang:

1. Åbn `xcode/Paperhead.xcodeproj` i Xcode, vælg target Paperhead →
   Signing & Capabilities → tjek at Team er valgt (Xcode laver profilen selv).
2. Sæt iPhonen til (kabel eller samme wifi), vælg den som destination, ⌘R.
3. På telefonen: Indstillinger → Generelt → VPN og enhedsadm. → godkend
   udviklercertifikatet (kun første gang).
4. Sig »Hey Siri, Paperhead«. Siri kan først fraserne efter appen er startet
   én gang.

Derefter virker `./byg.sh iphone` fra terminalen. Med gratis Apple-ID udløber
signaturen efter 7 dage (⌘R igen); med betalt konto holder den et år og appen
kan lægges på TestFlight (Product → Archive).

Siger Xcode »No Accounts«, så log ind først: Xcode → Settings → Accounts →
»+« → Apple ID. Derefter kan selve kørslen også startes udefra:
`osascript -e 'tell application "Xcode" to run first workspace document'`
(med iPhonen valgt som active run destination).

## Share sheet

Deling fra andre apps går stadig gennem Genveje-genvejen »Paperhead«
(`~/Documents/Genveje/byg-paperhead-genvej.py`) — appen har ingen
share-extension (det ville kræve app-group og en ekstra target).

## Uret: komplikationer (PaperheadWatchWidget)

`../hovedet-watch/PaperheadWatchWidget.swift` er en WidgetKit-udvidelse til watchOS, indlejret i
`PaperheadWatch.app` (target `PaperheadWatchWidget`, bundle-id
`dk.ditzel.paperhead.watchkitapp.widget`). Den viser de åbne noter fra API'et i fire former:
cirkel (antal), hjørne (antal + "x i dag"), én linje (antal + øverste note) og rektangel/Smart
Stack (to noter med frist). Noter med frist ligger øverst, derefter prioritet. Tryk åbner ur-appen,
og ur-appen genindlæser komplikationen når den har sendt en note. Opdateres ellers hver halve time.

- `./byg.sh ur` bygger og starter ur-appen i watch-simulatoren. Komplikationen tilføjes med langt
  tryk på urskiven → Rediger → vælg et felt → Paperhead.
- På et rigtigt ur skal uret først være registreret i teamet: sæt iPhonen til Mac'en med uret
  parret, slå Udviklertilstand til på uret (Indstillinger → Anonymitet og sikkerhed), og se at det
  dukker op under Xcode → Window → Devices and Simulators. Tilføj derefter »Embed Watch Content«
  + afhængigheden til target Paperhead igen og kør `./byg.sh iphone` med
  `-allowProvisioningDeviceRegistration`, så følger ur-appen og komplikationerne med iPhone-appen.

## Native bro

Én generel vej fra bogen (JS) til skallen (Swift), delt af Mac- og iOS-appen:
`../paperhead-bro/PaperheadBro.swift` (Mac: `paperhead-mac/byg.sh` kompilerer den
med; iOS: filen ligger i Xcode-projektet). Begge `main.swift` installerer den på
webviewets konfiguration (`bro.installer(paa:)` + `bro.webView = webView`).

- Et user script ved dokument-start definerer `window.paperhead` **kun i appen**.
  Bogen feature-detekterer: `window.paperhead && typeof paperhead.native==='function'`
  — i Safari/PWA findes den ikke, og "I dag"-blokken på Skriv-siden bliver væk.
- `paperhead.native(kald, arg)` → Promise. Fejl = afvist Promise med dansk
  `.message` og `.kode` (`adgang`, `ukendt`, `argument`, `findes-ikke`, `liste`, `gem`).
  Svaret går tilbage via `evaluateJavaScript("paperhead._svar(id, fejl, data)")`.
- Første gang spørger systemet om adgang (tekster: `NSCalendarsFullAccessUsageDescription`
  / `NSRemindersFullAccessUsageDescription` i begge Info.plist). Nej tak → koden `adgang`
  og teksten »Giv Paperhead adgang til Kalender i Systemindstillinger/Indstillinger«,
  som bogen viser som én stille linje.

Kald (status 2026-12-20, alle via EventKit):

| Kald | Arg | Svar |
|---|---|---|
| `bro.info` | – | `{platform:'mac'\|'ios', version, kald:[…]}` |
| `kalender.naeste` | `{dage:3}` (1–60) | `[{id,titel,start,slut,heldag,kalender,farve,sted}]` fra nu til og med dag N, sorteret |
| `paamindelser.aabne` | `{liste?}` | `[{id,liste,titel,forfald\|null,heldag,prioritet,noter}]` — nærmeste forfald først, uden forfald sidst |
| `paamindelser.fuldfoer` | `{id}` | `{ok:true,id}` |
| `paamindelser.ny` | `{titel, liste?, forfald?, noter?, prioritet?}` | `{id,liste}` — `forfald` som `ÅÅÅÅ-MM-DD` eller ISO-8601 (med klokkeslæt sættes også en alarm) |

Datoer er ISO-8601-strenge (UTC). Bogen (v53/v54) bruger de to første + `fuldfoer` i
"I dag"-blokken under datoen på Skriv: 3 næste begivenheder, 5 nærmeste påmindelser,
○ = markér fuldført; opdateres ved start, fokus og hvert 10. minut.

Test af en lokal bog inden push: `cd ~/apps && python3 -m http.server 8765`, så
`./byg.sh` og `xcrun simctl launch "iPhone 17 Pro" dk.ditzel.paperhead -bog http://localhost:8765/hoved-bog.html`
(Mac: `open -n paperhead-mac/Paperhead.app --args -bog http://localhost:8765/hoved-bog.html`).
Simulatorens kalender er tom — læg en begivenhed ind i Kalender-appen dér.

Selvtest uden at røre bogen: start appen med `-brotest <kald>` (og evt. `-broarg '{"dage":3}'`), så
kalder skallen broen fra JS-siden efter load og logger svaret som »PaperheadBro test …«:

```
xcrun simctl launch "iPhone 17 Pro" dk.ditzel.paperhead -brotest paamindelser.aabne
xcrun simctl spawn "iPhone 17 Pro" log show --last 2m --predicate 'eventMessage CONTAINS "PaperheadBro test"' --style compact
open -n ~/apps/paperhead-mac/Paperhead.app --args -brotest kalender.naeste -broarg '{"dage":7}'   # Mac: log stream --predicate 'process == "Paperhead"'
```

Næste kilder kan hægtes på samme bro: et nyt `case` i `haandter(...)` i PaperheadBro.swift.
