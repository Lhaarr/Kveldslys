# Kveldslys for Windows 11

## Kom i gang

1. Åpne [Windows-byggene på GitHub](https://github.com/Lhaarr/Kveldslys/actions/workflows/windows.yml) mens du er logget inn med tilgang til repoet.
2. Velg siste vellykkede kjøring og last ned **Kveldslys-Windows-x64** under Artifacts. Pakk ut ZIP-filen til en fast mappe på PC-en.
3. Start `Kveldslys.exe`. Appen er selvstendig og usignert. Den krever ingen separat .NET-installasjon. Windows kan vise en SmartScreen-advarsel. Kontroller filens opphav før du åpner den.
4. Klikk på solnedgangen i systemstatusfeltet, eventuelt under pilen ved klokken. Slå på filteret. Velg **Innstillinger → Start ved innlogging** hvis du vil ha appen klar med filteret av hver gang du logger inn.

Velg blant sju farger eller dra i skyveknappene. Fargetemperaturen er omtrentlig. Høyreklikk på ikonet for å slå filteret av eller avslutte. Slå av oppstart før du flytter eller sletter filen. Appen lagrer innstillingene lokalt i `%LOCALAPPDATA%\Kveldslys\settings.json` og bruker oppstartsverdien `Kveldslys` i `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`.

## Styring

Hold **Ctrl + Alt + Shift** og trykk **K** for å bytte mellom av og på, **← / →** for varmere eller kaldere farge og **↑ / ↓** for lysstyrke. Esc skjuler panelet.

- **Manuell** bruker valgt styrke så lenge bryteren er på.
- **Klokkeslett** bruker lokal tid fra venstre klokkeslett til høyre. Like tider betyr hele døgnet.
- **Solnedgang og daggry** bruker samme gradvise solberegning som Mac-versjonen. Velg en by eller hent posisjonen én gang med Windows' posisjonstjeneste. Koordinatene avrundes til 0,1 grad og lagres lokalt. Oppdater ved reise.

## Skjermstøtte

Windows Magnification API bruker én fargematrise på hele skrivebordet. Andre systemfiltre, HDR, grafikkdrivere og fullskjermspill kan påvirke resultatet. Avslutt normalt for å gjenopprette forrige fargematrise. Hvis et filter blir stående etter et krasj, logg ut og inn igjen.

Fast baklys er manuelt og avslått ved oppstart. På bærbare PC-er med WMI-støtte setter det det første kompatible panelet til 100 % mens filteret er aktivt. Dette kan gi kraftig lys og høyere strømforbruk. Skjermens PWM kan fortsatt være aktiv. Hvis lysstyrken ikke gjenopprettes ved avslutning, juster den i Windows. Appen endrer ingen innstillinger for dithering. Det finnes ingen generell Windows-kontroll som tilsvarer Mac-driverens bryter.

## Utvikling

Bruk .NET 10 SDK. Kjør fra rotmappen.

```powershell
dotnet run --project windows/Tests -c Release
dotnet publish windows/Kveldslys -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true -o windows/Kveldslys/bin/dist
```

GitHub Actions tester filterlogikken, bygger x64-filen og åpner panelet med filteret av. Test faktisk fargegjengivelse, WMI, hurtigtaster, innlogging og gjenoppretting på en Windows-PC.
