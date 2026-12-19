# Kveldslys

Lokal menylinjeapp for macOS 14 eller nyere. Ingen eksterne avhengigheter.

Klikk på solnedgangen i menylinjen, slå på Kveldslys og juster temperatur og lysstyrke. Første gang er filteret av. Appen husker innstillingene. Tidsplanen gjelder når hovedbryteren er på. Standardperioden er 20.00–07.00. Like klokkeslett betyr hele døgnet.

## Start ved innlogging

Med appen installert i `~/Applications` kjører du `./login.sh install` én gang. Da åpner macOS Kveldslys i menylinjen med filteret av ved hver innlogging. Temperatur, lysstyrke og tidsplan beholdes. Manuell oppstart bruker sist lagrede innstillinger. Kjør `./login.sh remove` for å fjerne automatisk start.

## Utvikling

Åpne Package.swift i Xcode, eller kjør fra prosjektmappen med Swift 6.

    swift test
    ./build.sh
    open .build/Kveldslys.app

Avslutt kjørende versjon før du installerer en ny lokal kopi.

    ditto .build/Kveldslys.app ~/Applications/Kveldslys.app
    open ~/Applications/Kveldslys.app

## Skjermstøtte

CoreGraphics leser hver skjerms fargetabell og skalerer RGB-kanalene. Kelvin-verdiene er omtrentlige. Dimming endrer pikselverdiene og lar baklyset stå. Se egne maskinvarevalg nedenfor. HDR, Night Shift, True Tone og annen fargestyring kan påvirke resultatet.

Slå av filteret eller velg Avslutt for å gjenopprette tabellene på tilkoblede skjermer. Ved tvungen avslutning kan gjenopprettingen utebli. Logg ut og inn igjen hvis skjermen blir stående med feil farger.

## Sol og snarveier

Åpne tannhjulet og velg Manuell, Klokke eller Sol. I solmodus velger du en by eller ber macOS hente posisjonen én gang. Ved reise må du oppdatere stedet. Koordinatene fra macOS avrundes til 0,1 grad og lagres lokalt. Kveldslys sender dem ingen steder.

Solmodus beregner solhøyden lokalt med NOAAs tilnærming. Fra solnedgang (−0,833°) til slutten av borgerlig skumring (−6°) øker filteret gradvis til valgt styrke. Ved daggry går det motsatt vei. Ved midnattssol forblir filteret av. Uten valgt sted venter solmodus.

Hold Ctrl + Tilvalg + Kommando og trykk K for å slå hovedbryteren av eller på. Venstre pil gir varmere skjerm, høyre kaldere. Opp og ned endrer lysstyrken i trinn på fem prosentpoeng. Snarveiene endrer målnivået og følger tidsplanen.

## Maskinvarevalg i tannhjulmenyen

Begge valgene starter avslått, følger aktivt filter og gjelder til appen avsluttes.

- **Anti-dithering** setter `enableDither` til av på alle tilgjengelige IOMobileFramebufferShim-kontrollere. Appen leser verdien tilbake. Dette påvirker driveren, og en ekstern skjerm kan fortsatt bruke egen dithering. Fargeoverganger kan vise tydeligere trinn.
- **Fast baklys på 100 %** setter maskinvarelysstyrken på den innebygde skjermen til maks bare når Mac-en bruker strøm fra laderen. På batteri gjenopprettes tidligere lysstyrke. Når laderen kobles til igjen, gjenopptas fast baklys hvis bryteren fortsatt står på og filteret er aktivt. Ved ukjent strømkilde forblir fast baklys på pause. Bekreft først og juster deretter lysstyrken i Kveldslys. Skjermen kan bli mye lysere og bruke mer strøm. Modusen kontrollerer nivået hvert femte sekund og etter vekking. Den kan overstyre lysstyrketastene og automatisk lysstyrke. Slå av automatisk lysstyrke i macOS hvis nivået varierer. Kveldslys endrer ikke denne systeminnstillingen.

Fast baklys gir et fast settpunkt og programvaredimming. Det slår ikke av PWM-kretsen eller lokal dimming på XDR-paneler. Driververdier viser ikke lysutbyttet over tid. Bekreftelse av fysisk flimmer krever måling, for eksempel med fotodiode og oscilloskop.

Når filteret blir inaktivt eller appen avsluttes normalt, forsøker Kveldslys å gjenopprette verdiene fra før aktivering. Ved tvungen avslutning starter du appen igjen for et nytt gjenopprettingsforsøk i samme macOS-økt. Ved feil kan du justere lysstyrken manuelt etter avslutning og starte Mac-en på nytt. Funksjonene bruker udokumenterte grensesnitt i IOKit og DisplayServices og kan slutte å virke etter macOS-oppdateringer.
