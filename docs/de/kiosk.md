---
title: Kiosk-Einrichtung
description: Kite AOS als einzigen Launcher auf dem gebooteten Android-12-GSI installieren, AOSP-Apps per ADB entschlacken und Helligkeit und Screen per MQTT steuern.
order: 20
section: Kiosk
---

Sobald das GSI bootet, kommt der entspannte, brick-sichere Teil: reines ADB, kein Flashen. Ein pures
AOSP-12-GSI hat keinen Play Store und keine Google-Dienste, es gibt also kaum etwas zu entfernen und
nichts, was gegen die Kiosk-App arbeitet.

## Was du brauchst

- Das Tablet im A12-GSI gebootet, USB-Debugging an (Einstellungen → Über das Tablet → 7× auf
  *Build-Nummer*, dann Entwickleroptionen → *USB-Debugging*)
- Einen Kite-AOS-Build (ARM64) in `kiosk/apk/`
- `kiosk/kite.env` mit deiner Dashboard-URL und dem MQTT-Broker (`kite.env.example` kopieren)

## Ausführen

```bash
cp kiosk/kite.env.example kiosk/kite.env   # DASHBOARD_URL und MQTT-Daten eintragen
cd kiosk
./setup.sh
```

`setup.sh` läuft in sieben Schritten:

1. Voraussetzungen prüfen (adb, Kite-APK, `kite.env`)
2. verbinden, Android 12 / arm64 prüfen
3. die AOSP-Demo-Apps entfernen (Musik, Galerie, Kamera, Uhr, Drucken, …)
4. prüfen, ob Einstellungen-App und WLAN noch laufen
5. Kite AOS installieren
6. System einstellen: Bildschirm bleibt an, keine Sperre, Gestennavigation; Kite bekommt
   Berechtigungen, Geräteadmin und die HOME-Rolle; der AOSP-Launcher fliegt raus, damit Kite einziger
   Startbildschirm ist
7. ein Neustart-Test, damit alles sauber wieder hochkommt

Bei Schritt 6 pausiert das Skript für den einen manuellen Schritt am Tablet: Kite-Wizard durchklicken,
Konfiguration aus `Download/kite-config.json` importieren, MQTT-Passwort eintragen und bei Home
Assistant anmelden.

> [!NOTE]
> Das MQTT-Passwort steht nie in `kite.env` — du gibst es einmal am Tablet ein.

## Home Assistant

Kite meldet sich per MQTT-Discovery an; Home Assistant legt die Entitäten automatisch an
(`walldisplay_<name>_*`): Helligkeit, Lautstärke, Bildschirm an/aus, Neuladen, Startseite, Cache leeren,
dazu Sensoren für App-Version, aktuelle URL, Uptime und IP sowie ein Verbindungs-Binärsensor.

## Rückgängig

```bash
./setup.sh --restore
```

Das stellt die entfernten Apps und den AOSP-Launcher als Startbildschirm wieder her (solange das Tablet
noch bootet).
