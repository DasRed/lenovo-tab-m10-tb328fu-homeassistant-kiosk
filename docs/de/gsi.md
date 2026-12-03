---
title: GSI flashen
description: Bootloader entsperren, vbmeta stock lassen und das offizielle signierte Android-12-GSI flashen, das der Vendor schon kennt – danach userdata wipen.
order: 10
section: GSI
---

Die eine Kombination, die auf dem TB328FU funktioniert: **stock `vbmeta`** plus ein **offizielles,
signiertes Android-12-GSI**. Alles andere — gepatchtes `vbmeta`, abgeschaltete Verity, inoffizielle
GSIs, neuere Android-Versionen — endet im Bootloop. Diese Seite erklärt, warum, und gibt die genauen
Schritte.

> [!CAUTION]
> Das löscht das Tablet. Nur am eigenen Gerät machen. Das Entsperren kann die Garantie kosten.

## 1. Bootloader entsperren

`fastboot flashing unlock` ist auf diesem Gerät blockiert. Der Weg rein ist der Unisoc-BootROM-Exploit
[CVE-2022-38694](https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader): Er schiebt der BootROM
ein kleines Häppchen an `exec_addr 0x3ee8` unter, das die Signaturprüfung für den First-Stage-Loader
überspringt — danach laufen unsignierte FDLs und Partitionen werden schreibbar. Ein fertiges Kit für
genau dieses Gerät ist [nemvince/tb328fu-fleet](https://github.com/nemvince/tb328fu-fleet).

Nach dem Entsperren meldet das Gerät `unlocked` / `orange`. Auf macOS zum Schreiben **fastbootd**
nutzen (`fastboot reboot fastboot`) — der klassische Bootloader-Fastboot hängt dort beim Schreiben.

## 2. Warum vbmeta stock bleibt

Der Bootloader leitet `androidboot.veritymode=enforcing` aus dem Stock-`vbmeta` ab, das mit Lenovos
eigenem Schlüssel signiert ist. Daraus wird ein Catch-22:

| Vorgehen | Folge |
|----------|-------|
| `vbmeta` patchen (Verity aus) | ungültige Signatur → der Bootloader verwirft es → **~2-Sekunden-Loop** |
| `vbmeta` stock lassen | `enforcing` → ein unsigniertes GSI fällt durch dm-verity → **~10-Sekunden-Loop** |

Der Ausweg steckt im Vendor: Die First-Stage-`fstab` prüft `/system` gegen die in `/vendor/avb/`
gebackenen Google-GSI-Keys (`avb_keys=/avb/q-gsi.avbpubkey:r-gsi:s-gsi`). Ein GSI, das **mit dem
passenden Google-Key signiert** ist, besteht die Verity-Prüfung auch unter `enforcing`. Das ist Googles
eigenes Konzept — siehe [source.android.com](https://source.android.com/docs/setup/create/gsi): "Using
GSI you only need to unlock the device. It's not necessary to disable verify boot."

Das GSI muss also **offiziell und signiert** sein (kein AOSP-Testkey-Build) und **Android 12** (der
neueste gebackene Key ist `s-gsi`).

## 3. GSI besorgen

Das offizielle Android-12-GSI laden, Variante **ARM64** (vanilla, ohne GMS — ideal fürs FOSS-Wandpanel),
von [developer.android.com](https://developer.android.com/about/versions/12/gsi-release-notes). Das ZIP
entpacken, darin liegt `system.img`.

## 4. Nur system flashen

Außer `system` bleibt alles stock — kein `vbmeta`, kein `vendor_boot`, kein `product` löschen. Das ~1 GB
große GSI passt in die Stock-`system`-Partition (1,7 GB).

```bash
adb reboot bootloader
fastboot reboot fastboot
fastboot flash system system.img
fastboot -w
fastboot reboot
```

`Invalid sparse file format at header magic` beim Flashen ist normal (Sparse-Chunks). `Erasing cache
FAILED` von `-w` ist unkritisch.

## 5. userdata wipen

Der erste Boot landet im Recovery:

```text
Can't load Android system. Your data may be corrupt.
*****NEED TO WIPE USERDATA*****
REASON IS: [init_user0_failed]
```

Das ist **kein** Loop — das GSI ist durch Bootloader, dm-verity und init gekommen und erst bei der noch
verschlüsselten userdata gestolpert. Im Recovery **Factory data reset** wählen, bestätigen, wipen und
neu starten lassen. Das GSI formatiert `/data` frisch und bootet direkt zum Launcher (ein gewiptes
Vanilla-GSI überspringt den Einrichtungsassistenten).

> [!NOTE]
> Die AOSP-WebView im A12-GSI ist von 2022. Rendert ein modernes HA-Dashboard schlecht, sideloade eine
> neuere WebView-APK per `adb install -r` — ohne Play Store macht das sonst niemand.

Weiter mit der [Kiosk-Einrichtung](kiosk.md).