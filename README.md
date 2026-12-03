# Lenovo Tab M10 (3rd Gen, TB328FU) Home Assistant Kiosk

Turn a Lenovo Tab M10 3rd Gen (TB328FU, Unisoc T610) into a Home Assistant wall panel running a
**pure Android 12 GSI** — no Google services, Kite AOS as the only launcher, controlled over MQTT.

The hard part is the GSI: the stock bootloader enforces Lenovo's own AVB key, so the usual
"disable verity" route only produces boot loops. The trick is to leave `vbmeta` untouched and flash
the **official, signed Android 12 GSI**, which the stock vendor already trusts through the Google GSI
keys baked into `/vendor/avb/`. The [docs](#documentation) explain the whole path.

Documentation: https://www.marco-starker.de/en/projects/lenovo-tab-m10-tb328fu-homeassistant-kiosk/docs
(Deutsch: https://www.marco-starker.de/de/projekte/lenovo-tab-m10-tb328fu-homeassistant-kiosk/doku)

> [!NOTE]
> This is my own device, done for study purposes. Unlocking the bootloader wipes the device and may
> void the warranty. Everything here is use-at-your-own-risk.

## Requirements

- Lenovo Tab M10 3rd Gen **TB328FU** (WiFi), stock Android 12 `TB328FU_S200162_250825_ROW`
- A computer with `adb`/`fastboot` (Android platform-tools) and `python3`
- The official **Android 12 GSI**, ARM64, from https://developer.android.com/about/versions/12/gsi-release-notes
- A Kite AOS build (ARM64) placed in `kiosk/apk/` for the kiosk step

## Quick start

1. Unlock the bootloader (BootROM exploit CVE-2022-38694) and flash the official signed A12 GSI with
   **stock `vbmeta`** — see [the GSI docs](https://www.marco-starker.de/en/projects/lenovo-tab-m10-tb328fu-homeassistant-kiosk/docs).
2. Set up the kiosk over ADB:

```bash
cp kiosk/kite.env.example kiosk/kite.env   # fill in your dashboard URL and MQTT broker
cd kiosk
./setup.sh
```

`setup.sh` installs Kite AOS as the only launcher, trims the AOSP demo apps, applies the kiosk
settings and ends with a reboot test. In Home Assistant the panel appears over MQTT discovery
(brightness, screen on/off, reload, sensors).

## Documentation

Full documentation (German and English) lives on the website and is built from `docs/`:

- **Overview** – what this is, the device, status
- **Flashing the GSI** – unlock, why `vbmeta` stays stock, the baked GSI keys, the userdata wipe
- **Kiosk setup** – Kite AOS, MQTT, Home Assistant
- **Troubleshooting** – the Unisoc boot-loop heuristic and how to read the logs without a UART

## License

[MIT](LICENSE)
