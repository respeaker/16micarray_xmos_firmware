# 16 Mic Array · XMOS Firmware

English · [简体中文](README.zh-CN.md)

Firmware **v0.0.3** streams 16 separate channels of signed 32-bit PCM from the **16 Mic Array (XMOS XU316)** over USB Audio Class 2.0. Choose **48 kHz** for standard audio recording or **96 kHz** for the [Acoustic Camera](https://github.com/respeaker/16micarray_acoustic_camera) on reCamera Pro.

![Front view of microphones M01–M16 and the 96 kHz digital filter response](docs/array.png)

*USB channels 1–16 follow the [microphone map](channels.csv) viewed from the sound inlet side. The curve shows the digital FIR response. Measuring the array’s ultrasonic sensitivity requires acoustic calibration.*

Each image has a fixed sample rate. To switch rates, install the other image over USB.

| Sample rate | USB device name | VID:PID | Build output |
| --- | --- | --- | --- |
| 96 kHz | `16 Mic Array(96K)` | `2886:0201` | `bin/96k/` |
| 48 kHz | `16 Mic Array(48K)` | `2886:0202` | `bin/48k/` |

## Requirements

- **Array** — Connect one 16 Mic Array to a USB 2.0 High Speed port with a data cable. Keep power stable during updates.
- **Build** — XMOS XTC 15.3.1, CMake 3.21+, Make, Git, Bash, `shasum` and `dfu-suffix` from dfu-util. If XTC is outside its default macOS location, set `XTC_ENV` to the path of `SetEnv.sh`.
- **USB update** — Use `dfu-util` 0.11 with an array that boots from flash and supports USB Device Firmware Upgrade (DFU). For a blank board, see [First installation with XTAG](#first-installation-with-xtag).

## Quick start

### 1. Build the firmware

Run either command from the repository root. If you already have a firmware package with the matching output directory, skip to step 2.

```sh
SAMPLE_RATE=96000 ./build.sh
SAMPLE_RATE=48000 ./build.sh
```

[build.sh](build.sh) defaults to 48 kHz. It fetches [pinned dependencies](deps.lock) and generates the XTAG image (`.xe`), flash images (`.bin`), USB updates (`.dfu`) and checksums without writing to the board. The optional `test` argument requires a separate local test suite.

### 2. Update over USB

Close recording apps and run `dfu-util -l`. Confirm that exactly one array appears and note its **current** VID:PID. Use a trusted firmware package. Enter the **target** directory and verify its checksums before writing.

```sh
cd bin/96k   # Use bin/48k for a 48 kHz target
shasum -a 256 -c SHA256SUMS
```

If every file reports `OK`, choose the file for the current device. The suffix must match the device **before** the update.

| Current VID:PID | Target 96 kHz | Target 48 kHz |
| --- | --- | --- |
| `2886:0201` (96 kHz) | `16_Mic_Array_upgrade.dfu` | `16_Mic_Array_from_96k.dfu` |
| `2886:0202` (48 kHz) | `16_Mic_Array_from_48k.dfu` | `16_Mic_Array_upgrade.dfu` |

For example, to **switch from 48 to 96 kHz**, run this from `bin/96k/`. For other combinations, replace both IDs after `-d` with the current VID:PID and use the filename from the table. Keep USB connected while the array restarts.

```sh
dfu-util -d 2886:0202,2886:0202 -a 0 -E 3 -D 16_Mic_Array_from_48k.dfu -R
dfu-util -l
```

Check for `ver=0003` and the target VID:PID. Power-cycle the array and check again. Use only `.dfu` files for USB updates.

### 3. Record all 16 channels

Select the array in a multichannel recorder and use the firmware’s sample rate. On Linux, find the card and device numbers with `arecord -l`. For example, to record ten seconds from card 2, device 0 at 96 kHz, run the following in a writable directory. Adjust `hw:2,0` for your system and use `-r 48000` for the 48 kHz image.

```sh
arecord -D hw:2,0 -f S32_LE -c 16 -r 96000 -d 10 -t wav sample.wav
```

## First installation with XTAG

Start in the repository root with the image from step 1. Connect an XTAG adapter to the **1.8 V xSYS2** header (J2) and the USB cable to J1. In an XTC shell, confirm that `xrun -l` lists the XU316, then test the image in RAM. For 48 kHz, replace `bin/96k/` with `bin/48k/` in both image paths.

```sh
xrun -l
xrun bin/96k/16_Mic_Array.xe
```

**Factory flashing overwrites the existing firmware.** After verifying USB capture, use the following command only on the supported board with 4 MiB of flash. Power-cycle the board and verify that it boots without XTAG before using DFU.

```sh
xflash --boot-partition-size 0x400000 --factory bin/96k/16_Mic_Array.xe
```

## How it works

The XU316 uses a 3.072 MHz clock to read 16 microphones over eight PDM data lines. M01–M08 use the rising edge and M09–M16 use the falling edge. Each of four cores [filters and decimates](src/pdm.c) four channels. The firmware removes DC and [streams the channels over USB](src/main.xc) without mixing or automatic gain control.

- **96 kHz** — A 768-tap linear-phase FIR reduces the sample rate by 32. The [quantized FIR coefficients](src/fir96.h) give a maximum deviation of 0.0263 dB across 0–40 kHz and a minimum attenuation of about 79.78 dB from 56 kHz to 1.536 MHz.
- **48 kHz** — Two FIR stages from XMOS `lib_mic_array` reduce the sample rate by 32 and then by 2.

## Troubleshooting

- **Only two channels** — USB Full Speed exposes M01 and M02. Try a direct High Speed connection and check the cable and hub.
- **Recording fails** — Close other recording apps. Verify the device number and fixed sample rate. On Linux, check that the capture interface lists 16 channels and `S32_LE` in `/proc/asound/card*/stream0`.
- **DFU device mismatch** — Check the current VID:PID with `dfu-util -l` and select the matching file from the target directory. If the ID is missing from the table, stop and check the board and firmware version.
- **XTAG detected but no device** — Check board power, J2 orientation, the 1.8 V reference and reset at TP8.

## License

See the [XMOS Public Licence, Version 1](XMOS-LICENSE.rst) for the XMOS software used in this project.
