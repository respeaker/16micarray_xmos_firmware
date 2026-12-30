# 16 Mic Array · XMOS Firmware

English · [简体中文](README.zh-CN.md)

Firmware **v0.0.3** streams 16 separate channels of signed 32-bit PCM from the **16 Mic Array (XMOS XU316)** over USB Audio Class 2.0. Choose **48 kHz** for standard audio recording or **96 kHz** for the [Acoustic Camera](https://github.com/respeaker/16micarray_acoustic_camera) on reCamera Pro.

![Front view of microphones M01–M16 and the 96 kHz digital filter response](docs/array.png)

*USB channels 1–16 follow the [microphone map](channels.csv) viewed from the sound inlet side. The curve shows the digital FIR response. Measuring the array’s ultrasonic sensitivity requires acoustic calibration.*

Each image has a fixed sample rate. To switch rates, install the other image over USB.

| Sample rate | USB device name | VID:PID | Build output | DFU upgrade BIN |
| --- | --- | --- | --- | --- |
| 96 kHz | `16 Mic Array(96K)` | `2886:0201` | `bin/96k/` | [v0.0.3 · 64 KiB](firmwares/16_Mic_Array_96k_v0.0.3_upgrade.bin) |
| 48 kHz | `16 Mic Array(48K)` | `2886:0202` | `bin/48k/` | [v0.0.3 · 64 KiB](firmwares/16_Mic_Array_48k_v0.0.3_upgrade.bin) |

The [prebuilt upgrade images](firmwares/) work with `dfu-util` 0.11. Use the **target** sample rate to choose the file. The factory image `16_Mic_Array.bin` is for initial programming. Never send it over USB DFU.

## Hardware design

[16 Mic Array v0.1](hardware/EasyEDA-Pro/16%20Mic%20Array%20v0.1) includes an eight-sheet schematic and a four-layer PCB layout for EasyEDA Pro. Download the entire project folder and open `16 Mic Array v0.1.eprj3`. Start with the top-level schematic of the same name. The schematic and PCB layout are available under [CERN-OHL-P-2.0](hardware/LICENSE.txt).

![16 Mic Array v0.1 bare PCB, front and back](docs/pcb-v0.1.png)

*The bare PCB is shown from the sound inlet side (left) and the component side (right). The 16 gold rings on the back are the microphone ground pads around the sound ports.*

| Component | Part number | Specifications |
| --- | --- | --- |
| Audio processor / DSP (U9) | [XMOS XU316-1024-QF60B-C24](https://datasheet.lcsc.com/datasheet/pdf/e0bab2936fdf2954518a1900c0748604.pdf?productCode=C6036851) | 16 logical cores across two xCORE tiles, 600 MHz, 1 MB SRAM. Converts 16 PDM channels to PCM and streams them over USB. |
| 16 MEMS microphones (M01–M16) | [MEMSensing MSM261DDB019](https://atta.szlcsc.com/upload/public/pdf/source/20250928/6C58538E2EEAA0003D9AE91B1B99DF1A.pdf#page=5) | Omnidirectional, bottom-port PDM. Typical SNR **66 dB(A)** over a 20 kHz bandwidth. Sensitivity **−26 ± 1 dBFS** at 1 kHz and 94 dB SPL. |
| PDM clock buffer (U11) | [TI CDCLVC1108PWR](https://www.ti.com/lit/ds/symlink/cdclvc1108.pdf) | 3.3 V LVCMOS, 1 input and 8 outputs, up to 250 MHz. Maximum output skew is 50 ps with equal loads. Each output clocks one microphone pair at **3.072 MHz**. |


## Requirements

- **Array** — Connect one array to a USB 2.0 High Speed port with a data cable. The array must boot from flash with USB Device Firmware Upgrade (DFU) support.
- **USB update** — Install `dfu-util` 0.11 and `shasum`. On macOS, run `brew install dfu-util` to install the DFU tools.

## Quick start

### 1. Check the array and firmware

Close recording apps. From the repository root, list the devices and verify both downloads against [SHA256SUMS](firmwares/SHA256SUMS).

```sh
dfu-util -l
(cd firmwares && shasum -a 256 -c SHA256SUMS)
```

Continue when both files report `OK` and exactly one array appears. Note its **current** VID:PID. If it differs from both entries above, check the board and firmware version before proceeding.

### 2. Update over USB

For example, to **switch from 48 to 96 kHz**, select the current 48 kHz device (`2886:0202`) and send the 96 kHz upgrade BIN. Keep USB and power connected until the array restarts.

```sh
dfu-util -d 2886:0202,2886:0202 -a 0 -E 3 -D firmwares/16_Mic_Array_96k_v0.0.3_upgrade.bin -R
dfu-util -l
```

For an array currently running at 96 kHz, use `-d 2886:0201,2886:0201`. To install 48 kHz, use `-D firmwares/16_Mic_Array_48k_v0.0.3_upgrade.bin`. After the restart, check for `ver=0003` and the **target** VID:PID.

**BIN or DFU?** A raw upgrade BIN has no [DFU suffix](https://dfu-util.sourceforge.net/dfu-suffix.1.html). With these files, `dfu-util` 0.11 may warn about an invalid suffix signature and continue. The build also produces `.dfu` files with a 16-byte suffix for device matching and CRC verification. For example, `bin/96k/16_Mic_Array_from_48k.dfu` contains the 96 kHz upgrade payload and the ID of the current 48 kHz device. The host removes the suffix before transfer.

### 3. Record all 16 channels

Select the array in a multichannel recorder and use the firmware’s sample rate. On Linux, find the card and device numbers with `arecord -l`. For example, to record ten seconds from card 2, device 0 at 96 kHz, run the following in a writable directory. Adjust `hw:2,0` for your system and use `-r 48000` for the 48 kHz image.

```sh
arecord -D hw:2,0 -f S32_LE -c 16 -r 96000 -d 10 -t wav sample.wav
```

## Build from source

Skip this step if you use the prebuilt images. Install XMOS XTC 15.3.1, CMake 3.21+, Make, Git, Bash, `shasum` and `dfu-suffix` from dfu-util. If XTC is outside its default macOS location, set `XTC_ENV` to the path of `SetEnv.sh`.

Run either command from the repository root.

```sh
SAMPLE_RATE=96000 ./build.sh
SAMPLE_RATE=48000 ./build.sh
```

[build.sh](build.sh) defaults to 48 kHz, fetches [pinned dependencies](deps.lock) and writes files to `bin/96k/` or `bin/48k/` without flashing the board. For USB updates from a local build, use `16_Mic_Array_upgrade.bin` from the target directory.

## How it works

The XU316 uses a 3.072 MHz clock to read 16 microphones over eight PDM data lines. M01–M08 use the rising edge and M09–M16 use the falling edge. Each of four cores [filters and decimates](src/pdm.c) four channels. The firmware removes DC and [streams the channels over USB](src/main.xc) without mixing or automatic gain control.

- **96 kHz** — A 768-tap linear-phase FIR reduces the sample rate by 32. The [quantized FIR coefficients](src/fir96.h) give a maximum deviation of 0.0263 dB across 0–40 kHz and a minimum attenuation of about 79.78 dB from 56 kHz to 1.536 MHz.
- **48 kHz** — Two FIR stages from XMOS `lib_mic_array` reduce the sample rate by 32 and then by 2.

## Troubleshooting

- **Only two channels** — USB Full Speed exposes M01 and M02. Try a direct High Speed connection and check the cable and hub.
- **Recording fails** — Close other recording apps. Verify the device number and fixed sample rate. On Linux, check that the capture interface lists 16 channels and `S32_LE` in `/proc/asound/card*/stream0`.
- **Device missing after an update** — Check USB power, reconnect the array and run `dfu-util -l` again before retrying.

## License

- The original [schematic and PCB layout](hardware/) are licensed under the [CERN Open Hardware Licence Version 2 – Permissive](hardware/LICENSE.txt).
- Original firmware code and documentation are licensed under the [MIT License](LICENSE). Third-party components retain their own licenses.
- XMOS software and its derivatives are subject to the [XMOS Public Licence, Version 1](XMOS-LICENSE.rst). The XMOS source revisions used by the firmware are listed in [deps.lock](deps.lock). [build.sh](build.sh) retrieves them from [XMOS on GitHub](https://github.com/xmos) into `deps/`.
