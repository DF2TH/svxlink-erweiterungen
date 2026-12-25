# SvxLink-Erweiterungen für FM-Relais

Erweiterungen für [SvxLink](https://github.com/sm0svx/svxlink) auf dem Raspberry Pi,
entstanden im Betrieb eines 70-cm-FM-Relais. Für die Amateurfunk-Gemeinschaft:
nutzen, anpassen, weiterbasteln – es ist Experimentalfunk.

*SvxLink add-ons for FM repeaters on the Raspberry Pi (status display, web status,
text-to-speech announcements, weather, MoWaS warnings, remote relays). Documentation is in German.*

## Pakete

| Paket | Version | Inhalt |
|---|---|---|
| [SvxLink-Textansage](SvxLink-Textansage/) | 1.2 | Textdateien als Sprachansage über das Relais senden (Piper), auf Wunsch mit Wetter zur Stundenkennung. |
| [SvxLink-Wetteransage](SvxLink-Wetteransage/) | 1.0 | Temperatur und Bewölkung jede Stunde mit der langen Kennung (DWD über Bright Sky, Piper). |
| [SvxLink-Relais-Display](SvxLink-Relais-Display/) | 1.2 | Statusseite für ein Display am Raspberry Pi (Relais, Sender, Signalstärke, Reflektor, MoWaS). |
| [SvxLink-Webstatus](SvxLink-Webstatus/) | 1.3 | Live-Status des Relais auf einer WordPress-Seite (Plugin + Sender auf dem Pi), mit Signalstärke. |
| [SvxLink-MoWaS](SvxLink-MoWaS/) | 1.2 | MoWaS-Warnmeldungen mit Piper-Sprachausgabe über das Relais aussenden. |
| [SvxLink-Ansagen](SvxLink-Ansagen/) | 1.0 | 24-Stunden-Zeitansage, Morsekennung ohne /R, Sprechgruppen mit Namen. |
| [SvxLink-Fernschaltung](SvxLink-Fernschaltung/) | 1.0 | Vier Relais per DTMF schalten, mit PIN-Schutz und Sperre nach Fehlversuchen. |

Jedes Paket hat eine eigene **Anleitung als PDF** im Ordner und ein Installationsskript.
Fertige ZIP-Dateien gibt es unter **Releases**.

## Installation (Kurzform)

Auf dem Raspberry Pi, im entpackten Paketordner:

```
sudo ./installieren.sh
```

Das Skript kopiert die Dateien an ihren Platz, legt Sicherungen vorhandener Dateien an
und überschreibt keine bestehenden Einstellungen in `/etc/svxlink`. Danach die
Hinweise am Ende der Ausgabe und die Anleitung beachten.

Voraussetzungen: SvxLink 26.05 (oder neuer) mit deutschem Sprachpaket, Raspberry Pi OS
Bookworm oder neuer. Die Sprachausgabe nutzt [Piper](https://github.com/rhasspy/piper)
mit der Stimme „Thorsten“ (`install-piper.sh` in den betreffenden Paketen).

## Hinweise

- Die Pakete sind im Relaisbetrieb erprobt, aber ohne Gewähr. Bitte vor dem Einsatz
  an einem öffentlichen Relais in Ruhe testen.
- Zugangsdaten (PIN, Schlüssel, Passwörter) sind in den Paketen leer und werden nur
  auf dem eigenen Pi eingetragen. Bitte keine ausgefüllten Konfigurationsdateien
  in Forks oder Issues hochladen.
- Wetterdaten: Deutscher Wetterdienst (DWD), bereitgestellt über [Bright Sky](https://brightsky.dev).

## Dank

Die Sprechgruppen-Ansagen im Paket **SvxLink-Ansagen** (`tg_*.wav`) und das Verfahren dazu
aus `NordWestLink.tcl` stammen von der **NordWestLink-Community**, insbesondere von
Chris, DF5KX, und Nils, DO6NP. Diese Teile fallen nicht unter meine Lizenz; die Rechte
liegen bei ihren Urhebern. Vielen Dank!

Das Paket **SvxLink-Fernschaltung** beruht auf dem Modul
[Module-Remote-Relay](https://github.com/F8ASB/Module-Remote-Relay) von Juan, F8ASB,
und wurde für SvxLink 26.05 neu geschrieben und erweitert. Idee und Aufbau des
ursprünglichen Moduls stammen von F8ASB. Merci !
Die Veröffentlichung erfolgt mit freundlicher Zustimmung von F8ASB.

Das Paket **SvxLink-MoWaS** beruht auf Dateien und Einstellungen des **DARC e.V.,
Referat Notfunk**, und wurde überarbeitet und erweitert. Die Rechte an den
ursprünglichen Teilen liegen beim DARC e.V. Danke an das Notfunkreferat!

## Lizenz

Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>

Freie Software unter der **GNU General Public License, Version 2 oder später**
(GPL-2.0-or-later), siehe [LICENSE](LICENSE). Ohne jede Gewährleistung.
Ausgenommen sind die oben unter „Dank“ genannten Teile.

Fragen, Fehler und Verbesserungen gerne als Issue oder Pull Request.

73!
