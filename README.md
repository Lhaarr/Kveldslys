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
