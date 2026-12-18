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
