---
title: Kiosk setup
description: Install Kite AOS as the only launcher on the booted Android 12 GSI, trim the AOSP apps over ADB and connect brightness and screen to MQTT.
order: 20
section: Kiosk
---

Once the GSI boots, the rest is the easy, brick-proof part: pure ADB, no flashing. A pure AOSP 12 GSI
has no Play Store and no Google services, so there is almost nothing to remove and nothing that fights
the kiosk app.

## What you need

- The tablet booted into the A12 GSI, USB debugging enabled (Settings → About → tap *Build number* 7×,
  then Developer options → *USB debugging*)
- A Kite AOS build (ARM64) in `kiosk/apk/`
- `kiosk/kite.env` with your dashboard URL and MQTT broker (copy `kite.env.example`)

## Run it

```bash
cp kiosk/kite.env.example kiosk/kite.env   # fill in DASHBOARD_URL and MQTT settings
cd kiosk
./setup.sh
```

`setup.sh` runs seven steps:

1. check prerequisites (adb, Kite APK, `kite.env`)
2. connect, verify Android 12 / arm64
3. remove the AOSP demo apps (music, gallery, camera, clock, printing, …)
4. check the Settings app and Wi-Fi still work
5. install Kite AOS
6. configure the system: screen stays on, no lock, gesture navigation; Kite gets its permissions, device
   admin and the HOME role; the AOSP launcher is removed so Kite is the sole home app
7. a reboot test to make sure everything comes back up cleanly

At step 6 the script pauses for the one manual step on the tablet: run the Kite wizard, import the
config from `Download/kite-config.json`, enter the MQTT password and sign in to Home Assistant.

> [!NOTE]
> The MQTT password is never stored in `kite.env` — you enter it once on the tablet.

## Home Assistant

Kite announces itself over MQTT discovery; Home Assistant creates the entities automatically
(`walldisplay_<name>_*`): brightness, volume, screen on/off, reload, home, clear cache, plus sensors for
app version, current URL, uptime and IP, and a connection binary sensor.

## Undo

```bash
./setup.sh --restore
```

This restores the removed apps and the AOSP launcher as the home app (as long as the tablet still boots).
