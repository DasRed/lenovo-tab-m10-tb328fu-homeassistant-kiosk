---
title: Fehlersuche
description: Unisoc-Bootloops ohne UART lesen: die 2-Sekunden-gegen-10-Sekunden-Regel, das init_user0_failed-Recovery und was uboot_log und sysdumpdb verraten.
order: 30
section: Kiosk
---

Der Großteil des Tages mit diesem Gerät ging für Bootloops drauf. So unterscheidest du sie und liest
das Wenige, das dir die Hardware ohne angelötete UART gibt.

## Die Dauer verrät die Stufe

- **Loop unter 2–3 Sekunden** (Logo blitzt, sofort Reboot) → der **Bootloader (LK)** blockt, bevor der
  Kernel startet. Ein Signatur-/AVB-Problem in `vbmeta`, `boot` oder `vendor_boot`. Auf diesem Gerät
  heißt das: ein verändertes `vbmeta`, das der Lenovo-signierte Bootloader verwirft.
- **Loop um die 10–15 Sekunden** (Logo bleibt stehen) → der Kernel ist gestartet und **Android `init`
  crasht**. Verity, Mounts, SELinux oder Treble. Auf diesem Gerät: ein GSI, das durch dm-verity fällt,
  weil es nicht mit dem gebackenen GSI-Key signiert ist.
- **Recovery mit `init_user0_failed` / NEED TO WIPE USERDATA** → fast geschafft. Das System ist gebootet,
  nur die Daten des Hauptbenutzers ließen sich nicht anlegen. [userdata wipen](gsi.md#5-userdata-wipen).

## Logs ohne UART lesen

`adb` ist im Loop tot und der signierte Stock-FDL2 verweigert `read_mem`, aber `spd_dump` kann
Partitionen direkt vom eMMC lesen. Zwei sind nützlich:

- **`uboot_log`** — das Bootloader-Log. Es zeigt `g_sprd_vboot_cmdline`, inklusive
  `androidboot.veritymode=enforcing`, und das AVB-Ergebnis je Partition.
- **`sysdumpdb`** — der Unisoc-Crash-Dump. Nur bei echtem Kernel-Panic gefüllt; ein sauberer, von init
  ausgelöster Reboot lässt ihn leer (`Not exception mode. do nothing`).

```bash
# in der spd_dump-FDL-Sitzung in einen Ordner lesen:
r uboot_log r sysdumpdb
```

Dann die Dumps nach Strings durchsuchen:

```bash
strings -n 6 uboot_log.bin | grep -iE 'veritymode|avb_slot_verify|vbmeta'
strings -n 6 sysdumpdb.bin | grep -iE 'panic|init|selinux|mount'
```

## Den Signaturschlüssel prüfen

`avbtool` verrät, mit welchem Schlüssel ein `vbmeta` oder ein GSI signiert ist:

```bash
python3 avbtool.py info_image --image vbmeta_a.bin   # Public key (sha1), Chain-Descriptors
```

Auf dem TB328FU ist das Stock-`vbmeta` mit Lenovos eigenem Schlüssel signiert, nicht mit dem
AOSP-Testkey — deshalb bootet ein selbst signiertes `vbmeta` nie.

> [!TIP]
> Wenn du dir nur eine Regel merkst: Fass `vbmeta` nicht an. Alles, was hier scheiterte, hat es angefasst.
