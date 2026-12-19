# Kveldslys

Lokal menylinjeapp for macOS 14 eller nyere. Ingen eksterne avhengigheter.

Klikk på solnedgangen i menylinjen, slå på Kveldslys og juster temperatur og lysstyrke. Første gang er filteret av. Appen husker innstillingene. Tidsplanen gjelder når hovedbryteren er på. Standardperioden er 20.00–07.00. Like klokkeslett betyr hele døgnet.

## Utvikling

Åpne Package.swift i Xcode, eller kjør fra prosjektmappen med Swift 6.

    swift test
    ./build.sh
    open .build/Kveldslys.app

Avslutt kjørende versjon før du installerer en ny lokal kopi.

    ditto .build/Kveldslys.app ~/Applications/Kveldslys.app
    open ~/Applications/Kveldslys.app

## Skjermstøtte

CoreGraphics leser hver skjerms fargetabell og skalerer RGB-kanalene. Kelvin-verdiene er omtrentlige. Dimming endrer pikselverdiene og lar baklyset stå. Appen styrer ikke PWM eller temporal dithering. HDR, Night Shift, True Tone og annen fargestyring kan påvirke resultatet.

Slå av filteret eller velg Avslutt for å gjenopprette tabellene på tilkoblede skjermer. Ved tvungen avslutning kan gjenopprettingen utebli. Logg ut og inn igjen hvis skjermen blir stående med feil farger.

## Sol og snarveier

Åpne tannhjulet og velg Manuell, Klokke eller Sol. I solmodus velger du en by eller ber macOS hente posisjonen én gang. Ved reise må du oppdatere stedet. Koordinatene fra macOS avrundes til 0,1 grad og lagres lokalt. Kveldslys sender dem ingen steder.

Solmodus beregner solhøyden lokalt med NOAAs tilnærming. Fra solnedgang (−0,833°) til slutten av borgerlig skumring (−6°) øker filteret gradvis til valgt styrke. Ved daggry går det motsatt vei. Ved midnattssol forblir filteret av. Uten valgt sted venter solmodus.

Hold Ctrl + Tilvalg + Kommando og trykk K for å slå hovedbryteren av eller på. Venstre pil gir varmere skjerm, høyre kaldere. Opp og ned endrer lysstyrken i trinn på fem prosentpoeng. Snarveiene endrer målnivået og følger tidsplanen.

## Flimmer

IOKit har konstanter for dithering, og enkelte Apple Silicon-drivere viser en enableDither-egenskap. Den alene bekrefter ingen bestemt type dithering eller støtte for å slå den av. Appen endrer ingen driverinnstillinger. Måling av fysisk flimmer krever separat utstyr.
