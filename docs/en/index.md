---
title: Overview
description: How I turned a Lenovo Tab M10 3rd Gen (TB328FU) into a Home Assistant wall panel running a pure Android 12 GSI, with Kite AOS as the only launcher.
order: 0
---

The Lenovo Tab M10 3rd Gen (TB328FU) joined a small fleet of Home Assistant wall panels next to four
Blackview Tab90 and a few Weelikeit F83W. The goal was the same as always: a cheap tablet showing an
HA dashboard around the clock, controlled over MQTT. This one runs **pure Android 12 GSI** — no Google
services, Kite AOS as the only launcher.

## The device

- **Hardware**: Lenovo Tab M10 3rd Gen, model **TB328FU** (Wi-Fi), Unisoc T610 / UMS512, 10.1" landscape panel
- **Stock firmware**: Android 12, `TB328FU_S200162_250825_ROW`, A/B with virtual A/B, dynamic partitions
- **Bootloader**: locked; `fastboot flashing unlock` returns `unknown command`

## What makes it tricky

Lenovo's bootloader enforces its own AVB key. The usual GSI advice — disable verity by patching
`vbmeta` — only produces boot loops here, because the bootloader rejects any modified `vbmeta`. The
way that works is the opposite: leave `vbmeta` completely stock and flash the **official, signed
Android 12 GSI**. Lenovo baked Google's GSI keys (`q`/`r`/`s-gsi`) into `/vendor/avb/`, so the stock
vendor trusts an official A12 GSI through verified boot — exactly as Google intends.

> [!IMPORTANT]
> The ceiling is Android 12. Only the `q`/`r`/`s-gsi` keys (Android 10/11/12) are baked in. An A13/A14/A15
> GSI is signed with a key the vendor does not know and fails verity, so it will not boot.

## Status

Working. One TB328FU converted and running as a wall panel. This is my own device, done for study
purposes; unlocking wipes the device and may void the warranty.

## Where to go next

- [Flashing the GSI](gsi.md) — the full path: unlock, stock `vbmeta`, official A12 GSI, userdata wipe
- [Kiosk setup](kiosk.md) — Kite AOS, MQTT, Home Assistant
- [Troubleshooting](troubleshooting.md) — the Unisoc boot-loop heuristic and reading the logs
