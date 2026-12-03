---
title: Überblick
description: Wie ich ein Lenovo Tab M10 3rd Gen (TB328FU) mit einem puren Android-12-GSI zum Home-Assistant-Wandpanel gemacht habe – Kite AOS als einziger Launcher.
order: 0
---

Das Lenovo Tab M10 3rd Gen (TB328FU) ist zu einer kleinen Flotte von Home-Assistant-Wandpanels
dazugekommen, neben vier Blackview Tab90 und ein paar Weelikeit F83W. Das Ziel war wie immer: ein
günstiges Tablet, das rund um die Uhr ein HA-Dashboard zeigt, gesteuert über MQTT. Dieses hier läuft
auf **purem Android 12 GSI** — ohne Google-Dienste, Kite AOS als einziger Launcher.

## Das Gerät

- **Hardware**: Lenovo Tab M10 3rd Gen, Modell **TB328FU** (WiFi), Unisoc T610 / UMS512, 10,1"-Panel quer
- **Werks-Firmware**: Android 12, `TB328FU_S200162_250825_ROW`, A/B mit Virtual A/B, dynamische Partitionen
- **Bootloader**: gesperrt; `fastboot flashing unlock` liefert `unknown command`

## Warum es knifflig ist

Lenovos Bootloader erzwingt einen eigenen AVB-Schlüssel. Der übliche GSI-Tipp — Verity per gepatchtem
`vbmeta` abschalten — führt hier nur zu Bootloops, weil der Bootloader jedes veränderte `vbmeta`
verwirft. Es geht genau andersherum: `vbmeta` komplett stock lassen und das **offizielle, signierte
Android-12-GSI** flashen. Lenovo hat Googles GSI-Keys (`q`/`r`/`s-gsi`) in `/vendor/avb/` gebacken, der
Werks-Vendor vertraut einem offiziellen A12-GSI also über Verified Boot — genau so, wie Google es vorsieht.

> [!IMPORTANT]
> Die Decke ist Android 12. Es sind nur die `q`/`r`/`s-gsi`-Keys (Android 10/11/12) gebacken. Ein
> A13/A14/A15-GSI ist mit einem Schlüssel signiert, den der Vendor nicht kennt, fällt durch Verity und bootet nicht.

## Status

Läuft. Ein TB328FU umgebaut und als Wandpanel im Betrieb. Eigenes Gerät, zu Studienzwecken; das
Entsperren löscht das Gerät und kann die Garantie kosten.

## Wie es weitergeht

- [GSI flashen](gsi.md) — der ganze Weg: entsperren, `vbmeta` stock, offizielles A12-GSI, userdata-Wipe
- [Kiosk-Einrichtung](kiosk.md) — Kite AOS, MQTT, Home Assistant
- [Fehlersuche](troubleshooting.md) — die Unisoc-Bootloop-Heuristik und wie man die Logs liest
