# Paperhead i App Store — funktionskort og oplæg

*2. december 2026 · bygger videre på Hoved-rapport #93 (31. oktober) med det der er sket siden: egen iOS-app med Siri, Mac-app, synk af forside og tracking.*

## Kort sagt

Paperhead består af tre lag. Kun de to første kan følge med i App Store:

| Lag | Hvad | Kan andre få det? |
|---|---|---|
| **Bogen** (hoved-bog.html i iOS-app, Mac-app, Safari, webapp) | Faner, noter, lister, tracking, forside, adresser | Ja, det er produktet |
| **Workeren** (lightcrew-api, Cloudflare D1) | Gemmer alt, regel-sortering, valgfri AI-sortering, morgen-checkliste, GitHub-issues, forside-synk | Ja, efter multi-bruger-ombygning |
| **Din Mac-automatik** (Claude Code hver 2. time + scripts) | Rapporter, køb-kurv, events-agent, Påmindelser, Apple Notes, kontakt-synk | Nej, kører med dine konti på din Mac |

Optællingen nedenfor giver **32 funktioner i alt**. **21 virker uden AI**, **3 er delvist AI** (fungerer uden, bliver bedre med), og **8 kræver Claude**. Af de otte er kun én drevet af Claude API i workeren (AI-sortering, som allerede falder tilbage til regler). De syv andre kræver Claude Code på din Mac og er dét, der ikke kan sælges med.

Konklusionen er den samme som i oktober, men afstanden er kortere: appen, Siri, Mac-udgaven og synk findes nu. Det der mangler, er brugeradskillelse i workeren, login, og de native dele Apple kræver for at godkende en app, der ellers er en indpakket hjemmeside.

## 1. Funktionskort

**Uden AI** = virker med API'et alene (regler, lister, synk). **AI i worker** = Claude API kaldt fra Cloudflare, kan sælges med (koster øre pr. note). **Claude Code** = din Mac-automatik, kan ikke sælges med. **Apple** = hvilken Apple-teknologi funktionen bruger i dag.

### Fanger og skriver (virker uden AI)

| # | Funktion | Uden AI | AI i worker | Claude Code | Apple i dag |
|---|---|---|---|---|---|
| 1 | Skriv: note med auto-routing til fane (regler i bogen) | Ja | | | |
| 2 | Tags og chips | Ja | | | |
| 3 | Kladde | Ja | | | |
| 4 | Datoer (logbog) | Ja | | | |
| 5 | Diktering på Skriv-siden | Ja i Safari | | | Web Speech; i iOS-appen bruges tastaturets Siri-diktering i stedet (mikrofon-knappen skjules i WKWebView) |
| 6 | "Hey Siri, Paperhead" | Ja | | | App Intents i Paperhead-appen (ny) |
| 7 | Del til Paperhead fra andre apps | Ja | | | Genveje-genvejen (share sheet), ikke en share extension |
| 8 | Watch-app med hurtigknapper og diktering | Ja | | | watchOS, SwiftUI (venter på ur i teamet) |
| 9 | Mac-app i eget vindue | Ja | | | WKWebView-wrapper, ad hoc-signeret |

### Læser og ordner (virker uden AI)

| # | Funktion | Uden AI | AI i worker | Claude Code | Apple i dag |
|---|---|---|---|---|---|
| 10 | Seneste (sidste døgn) | Ja | | | |
| 11 | Åbne noter med status (åben/udført/arkiv) | Ja | | | |
| 12 | Idéer | Ja | | | |
| 13 | Færdige | Ja | | | |
| 14 | Links (delt fra Safari m.m.) | Ja | | | Share sheet via genvejen |
| 15 | Opgaver: lister, nye lister, punkter | Ja | | | |
| 16 | Hold Meat: dagsorden til husmødet | Ja | | | |
| 17 | Tracking: vaner, streaks, observationer, auto-oprettelse, synk via #track | Ja | | | |
| 18 | MC: stamdata og værksted (km, vedligehold) | Ja | | | |
| 19 | Gaver: ønskeliste med ✓ købt | Ja | | | |
| 20 | Events: følg bands/steder (opsætning) | Ja | | | |
| 21 | Morgen-checkliste (#morgen, eftermiddag, aften, weekend) | Ja | | | Vises af "Morgen Liste"-appletten og Genveje |
| 22 | System: indstillinger, nøgle, version, platform-stempel | Ja | | | |
| 23 | Forside-design, materiale, stickers, fotos, nu synket mellem enheder | Ja | | | |

### Delvist AI (virker uden, bedre med)

| # | Funktion | Uden AI | AI i worker | Claude Code | Note |
|---|---|---|---|---|---|
| 24 | Sortering af noter uden hashtag (kategori, prioritet, deadline, titel) | Regler | Claude Sonnet i workeren, natlig cron samler op | | Falder tilbage til regler, når der ingen API-nøgle er. Eneste AI der kan sælges med som den er |
| 25 | Adresser: synk fra Kontakter og gruppering | Synk og regler | | Grupperingen af resten går gennem claude CLI | AppleScript mod Kontakter-appen på Mac'en. Til andre brugere skal det være Contacts-frameworket i selve appen |
| 26 | Projekter: noter bliver til GitHub-issues | Workeren opretter issues uden AI | Klassifikationen "projekt" kommer fra regler eller AI | | Kun relevant for dig; andre brugere har ikke dine repos |

### Kræver Claude

| # | Funktion | AI i worker | Claude Code | Hvad sker der uden |
|---|---|---|---|---|
| 27 | Rapporter: "undersøg …" og "slå op …" bliver til HTML-rapport med facit | | Ja (funktionen undersøg/slaaop) | Noten bliver liggende under Rapport uden svar |
| 28 | Køb-kurven på Gaver og NYT til cyklen: finder pris og butik | | Ja (funktionen koeb) | Ønsket står på listen uden pris og link |
| 29 | Events: agenten søger nettet efter koncerter for de fulgte | | Ja (soeg-events.sh via claude CLI) | Events-siden forbliver tom |
| 30 | Påmindelser: "husk …", #betal, #indkøb, #tvl lander i Apple Påmindelser | | Ja (osascript på Mac'en) | Noten bliver i Åbne. Kan erstattes af EventKit direkte i appen, uden AI |
| 31 | Braindump til Apple Noter (#idé, #bog, #lær) | | Ja | Noten bliver i Idéer, hvilket er fint |
| 32 | "Kør Claude nu" og dashboardets resultat-linjer | | Ja (fyrer en Claude Code-rutine) | Knappen gør ingenting |

Uden for Paperhead, men i samme worker: Fryseren (label-aflæsning med Claude vision), ugeseddel, pakkeliste, bilag. De følger ikke med.

### Hvad det betyder for andre brugere

En fremmed bruger med Paperhead fra App Store får hele bogen (1-23), regelsortering og AI-sortering (24) og Siri. De får ikke rapporter, køb-kurv, events-agent, Påmindelser eller Noter, medmindre vi bygger det ind som native funktioner. To af dem er lette at erstatte uden AI, fordi Apple har rammeværker til det:

- **Påmindelser** via EventKit i appen: "husk …" opretter en påmindelse på telefonen med det samme.
- **Adresser** via Contacts-frameworket: adressebogen læser telefonens egne kontakter.

Rapporter, køb-kurv og events-agent er ægte AI-produkter. De kan senere blive til et abonnement, hvor workeren kalder Claude API, men de er ikke nødvendige for v1.

## 2. Oplæg til udgivelse

### Produktet i v1

"Paperhead, alt ud af hovedet": en notesbog, der selv sorterer det du skriver i faner. Siri-indgang, lister, husmøde, tracking, gaver, motorcykel, forside du selv pynter, synk mellem iPhone, Mac og web. Gratis. AI-sortering med i gratis-udgaven, fordi den koster øre pr. note. Alt der kræver din Mac, holdes ude af produktet.

Det der skal afgøres, før der bygges: skal MC, Hold Meat og Gaver være faste faner, eller skal brugeren selv kunne slå faner til og fra på System-siden? Det sidste er en lille opgave og gør appen generel uden at ødelægge din egen udgave.

### Fase 0: Developer-konto (1 dag, 99 USD/år)

Løser 7-dages-signeringen på telefonen med det samme, giver TestFlight og er forudsætning for alt andet. Teamet FVABDQ8JK6 er et Personal Team i dag. Vælg Individual-konto, medmindre det skal ligge i Ditzel & Co (Organization kræver DUNS-nummer og tager længere tid).

### Fase 1: Multi-bruger i workeren (2-3 dage)

- Tabel `brugere` (id, apple-id-hash, navn, oprettet) og kolonnen `bruger_id` på hoved, boglister, kontakter, kontakt_ret, kv (forside-synk) og events/foelger. Dine rækker bliver bruger 1.
- Login udsteder et signeret token, som appen sender i stedet for den fælles nøgle. Hvert endpoint filtrerer på brugerens id. Din nuværende nøgle bliver ved med at virke for dig og dine scripts.
- AI-prompten i workeren er skrevet til dig (lysdesigner, Time App, LightCrew). Den skal have en neutral udgave, og projekt-taksonomien skal være pr. bruger eller slås fra for andre.
- Onboarding: ny bruger får en tom bog med 3-4 eksempelnoter, der viser hashtags og faner.
- Cloudflare bærer det: gratis-niveauet rækker til hundredvis af brugere, derefter ca. 5 USD om måneden.

### Fase 2: Log ind med Apple (1-2 dage)

Ét tryk, intet password, og det virker også på web-udgaven. Workeren verificerer Apples token og udsteder sit eget. Brugeren kan skjule sin e-mail; vi skal kun bruge Apple-id'et. Med følger App Store-kravet om konto-sletning i appen (guideline 5.1.1): en "Slet min bog"-knap på System-siden, der sletter brugerens rækker.

### Fase 3: Fra wrapper til app Apple godkender (4-6 dage)

Guideline 4.2 afviser apps, der bare viser en hjemmeside. Det vi har nu (App Intents, platform-stempel) hjælper, men rækker ikke. Det der skal til, og som du selv får glæde af:

1. **Offline-visning.** Appen cacher bogen og de seneste noter, så den åbner i flytilstand. Reviewere tester netop det. I dag viser appen en tom mørk skærm uden net.
2. **Share extension.** "Del til Paperhead" indbygget i appen, så genvejen ikke skal importeres. Kræver app group og et ekstra target i Xcode-projektet.
3. **Påmindelser via EventKit** og **adresser via Contacts.** Erstatter din Mac-automatik for alle brugere, og giver appen to rigtige native funktioner.
4. **Widget**: "Forfalder i dag" eller seneste noter.
5. **Notifikationer** ved deadlines. Workeren kender dem allerede.
6. **Share-sheet-indgang til tracking** og Siri-fraser på engelsk, så appen også giver mening uden for Danmark.

Ur-appen kan vente til uret er i teamet; den er ikke et krav.

### Fase 4: Mac-udgaven (1-2 dage, valgfri)

Mac-appen er i dag en ad hoc-signeret WKWebView. Den kan gå i Mac App Store som den er, hvis den sandboxes og signeres med Developer ID, eller den kan erstattes af iOS-appen i "Designed for iPad"-tilstand på Apple Silicon, som så følger gratis med iOS-udgivelsen. Det sidste er mindst arbejde.

### Fase 5: Udgivelsen (1-2 dage plus 1-3 dages review)

- TestFlight først: Maya og et par venner i op til 90 dage pr. build.
- App Store Connect: navn (tjek at "Paperhead" er ledigt; domænet paperhead.app er dit og peger allerede på landingssiden), beskrivelse, skærmbilleder til iPhone og iPad, support-URL og privatlivspolitik på paperhead.app.
- App Privacy-deklaration: vi gemmer noter, kontakter brugeren selv vælger at synke, og Apple-id-hash. Ingen tracking, ingen annoncer, ingen ATT-prompt.
- Dansk og engelsk tekst i App Store. Selve appen må gerne være dansk i v1; sproget er en del af charmen, men det begrænser markedet.

### Økonomi

| Post | Beløb | Note |
|---|---|---|
| Developer-konto | 99 USD/år | Eneste faste udgift |
| Cloudflare Workers + D1 | 0 til 5 USD/md | Gratis-niveau rækker langt |
| AI-sortering (Claude API) | øre pr. note | Med mange brugere skal nogen betale; sæt loft pr. bruger pr. dag |
| Hvis appen koster penge | Apple tager 15 % | Small Business Program under 1 mio. USD/år |

Realistisk model: gratis app med bog, regler og AI-sortering. Senere et lille abonnement ("Paperhead Plus") for rapporter, køb-kurv og events-agent, hvor workeren kalder Claude API med web-søgning. Det er samme funktioner, du får fra din Mac i dag, bare flyttet til skyen.

### Rækkefølge og tid

| Trin | Tid | Afhænger af |
|---|---|---|
| Developer-konto, TestFlight til dig selv | 1 dag | |
| Multi-bruger i workeren | 2-3 dage | |
| Log ind med Apple + konto-sletning | 1-2 dage | Developer-konto |
| Offline, share extension, EventKit, Contacts, widget | 4-6 dage | Developer-konto |
| Skærmbilleder, tekster, privatlivspolitik, review | 1-2 dage + review | Alt ovenfor |

Samlet 2-3 ugers byggearbejde fordelt over faserne. Intet af det er spildt, selv hvis App Store-planen ender på hylden: offline, share extension og Påmindelser direkte fra appen er forbedringer, du selv bruger hver dag.

### Risici

- **4.2-afvisning** trods native funktioner. Modtræk: offline skal være ægte, og share extension, widget og Siri skal med i første indsendelse.
- **Navnet** kan være taget i App Store. Tjek inden skærmbillederne laves.
- **AI-omkostning** ved mange brugere. Modtræk: loft pr. bruger og regelsortering som standard, AI som valg.
- **Din egen udgave** må ikke blive dårligere. Multi-bruger bygges, så bruger 1 er dig med alle nuværende scripts og nøgler intakte.

### Anbefaling

Køb Developer-kontoen nu; den betaler sig alene i sparet besvær med 7-dages-signeringen. Byg derefter offline og share extension, fordi de forbedrer din egen app med det samme og samtidig er Apples adgangskrav. Først når bogen føles færdig, bygges multi-bruger og login, og så er vejen til TestFlight og review kort.
