# 16 Mic Array · XMOS 固件

[English](README.md) · 简体中文

**16 Mic Array（XMOS XU316）** 使用 **v0.0.3** 固件后，可通过 USB Audio Class 2.0 将 16 个麦克风的信号分别录制为 32 位 PCM。搭配 reCamera Pro 上的[声学相机](https://github.com/respeaker/16micarray_acoustic_camera)时请选择 **96 kHz**。常规录音可选 **48 kHz** 固件。

![从进声面观察的 M01–M16 通道分布和 96 kHz 数字滤波器频响](docs/array-zh-CN.png)

*USB 通道 1–16 依次对应[通道表](channels.csv)中的 M01–M16。左图从进声面观察，右图为数字 FIR 频响。阵列的实际超声灵敏度需要通过声学校准确定。*

每版固件使用固定采样率。要切换采样率，请通过 USB 安装另一版固件。

| 采样率 | USB 设备名称 | VID:PID | 构建输出目录 |
| --- | --- | --- | --- |
| 96 kHz | `16 Mic Array(96K)` | `2886:0201` | `bin/96k/` |
| 48 kHz | `16 Mic Array(48K)` | `2886:0202` | `bin/48k/` |

## 使用条件

- **阵列** — 使用数据线将一块阵列连接到 USB 2.0 High Speed 端口。升级期间保持供电稳定。
- **构建** — 需要 XMOS XTC 15.3.1、CMake 3.21+、Make、Git、Bash、`shasum` 和 dfu-util 附带的 `dfu-suffix`。如果 XTC 安装在 macOS 默认路径以外，请将 `XTC_ENV` 设为 `SetEnv.sh` 的路径。
- **USB 升级** — 使用 `dfu-util` 0.11。阵列需从 Flash 启动并支持 USB 固件升级（DFU）。空板请参阅[使用 XTAG 首次安装](#使用-xtag-首次安装)。

## 快速开始

### 1. 构建固件

在仓库根目录选择一条命令执行。如果固件包中已有对应采样率的构建产物，可直接进入第 2 步。

```sh
SAMPLE_RATE=96000 ./build.sh
SAMPLE_RATE=48000 ./build.sh
```

[build.sh](build.sh) 默认构建 48 kHz 版。脚本按[锁定的版本](deps.lock)下载依赖，生成 XTAG 镜像（`.xe`）、Flash 镜像（`.bin`）、USB 升级包（`.dfu`）和校验文件，不会写入阵列。可选的 `test` 参数需要单独的本地测试套件。

### 2. 通过 USB 升级

关闭录音应用，运行 `dfu-util -l`，确认只检测到一块阵列，并记下设备**当前的 VID:PID**。请使用来源可信的固件。进入**目标采样率**对应的目录，写入前校验文件。

```sh
cd bin/96k   # 目标为 48 kHz 时使用 bin/48k
shasum -a 256 -c SHA256SUMS
```

确认所有文件均显示 `OK` 后，按下表选择文件。DFU 后缀中的设备标识必须与**升级前**的设备匹配。

| 当前 VID:PID | 目标 96 kHz | 目标 48 kHz |
| --- | --- | --- |
| `2886:0201`（96 kHz） | `16_Mic_Array_upgrade.dfu` | `16_Mic_Array_from_96k.dfu` |
| `2886:0202`（48 kHz） | `16_Mic_Array_from_48k.dfu` | `16_Mic_Array_upgrade.dfu` |

例如，**从 48 kHz 切换到 96 kHz** 时，在 `bin/96k/` 中运行以下命令。其他组合请将 `-d` 后的两组标识都替换为当前 VID:PID，并使用表中对应的文件名。升级和重启期间保持 USB 连接。

```sh
dfu-util -d 2886:0202,2886:0202 -a 0 -E 3 -D 16_Mic_Array_from_48k.dfu -R
dfu-util -l
```

确认输出中有 `ver=0003`，且 VID:PID 与目标版本一致。断电重启后再次检查。USB 升级只能使用 `.dfu` 文件。

### 3. 录制 16 通道音频

在多通道录音软件中选中阵列，并将采样率设为固件对应的值。Linux 可用 `arecord -l` 查看声卡和设备编号。以下示例从声卡 2、设备 0 录制 10 秒的 96 kHz 音频。请在可写目录下运行，按实际编号替换 `hw:2,0`。48 kHz 版请使用 `-r 48000`。

```sh
arecord -D hw:2,0 -f S32_LE -c 16 -r 96000 -d 10 -t wav sample.wav
```

## 使用 XTAG 首次安装

按第 1 步准备好镜像，在仓库根目录执行以下命令。将 XTAG 接到 J2 的 **1.8 V xSYS2** 调试接口，USB 接到 J1。在 XTC 终端中先用 `xrun -l` 确认能识别 XU316，再将固件加载到 RAM 试运行。48 kHz 版请将下方两处镜像路径中的 `bin/96k/` 改为 `bin/48k/`。

```sh
xrun -l
xrun bin/96k/16_Mic_Array.xe
```

**工厂烧录会覆盖现有固件。** 确认 USB 录音正常，且目标是本项目支持的 4 MiB Flash 阵列板后，再执行以下命令。烧录后断电重启，确认脱离 XTAG 也能启动，再使用 DFU。

```sh
xflash --boot-partition-size 0x400000 --factory bin/96k/16_Mic_Array.xe
```

## 工作原理

XU316 使用 3.072 MHz 的 PDM 时钟，通过 8 根数据线读取 16 个麦克风。M01–M08 在上升沿采样，M09–M16 在下降沿采样。4 个核心各负责 4 路[滤波与抽取](src/pdm.c)。固件去除直流分量后，通过 [USB 分通道传输](src/main.xc)，不混音，也不进行自动增益控制。

- **96 kHz** — 768 抽头线性相位 FIR 进行 32 倍抽取。按[定点系数](src/fir96.h)计算，0–40 kHz 的最大幅度偏差约为 0.0263 dB，56 kHz 至 1.536 MHz 的最小衰减约为 79.78 dB。
- **48 kHz** — 使用 XMOS `lib_mic_array` 的两级 FIR，先进行 32 倍抽取，再进行 2 倍抽取。

## 常见问题

- **只有两个通道** — USB Full Speed 模式只提供 M01 和 M02。请尝试直连 High Speed 端口，并检查线缆和集线器。
- **录音失败** — 关闭其他录音应用，核对设备编号和固定采样率。Linux 可检查 `/proc/asound/card*/stream0` 中的录音接口是否列出 16 通道和 `S32_LE`。
- **DFU 设备不匹配** — 用 `dfu-util -l` 核对当前 VID:PID，按表格从目标目录选择对应的文件。若标识不在表中，请先核实板卡和固件版本。
- **能识别 XTAG，找不到芯片** — 检查板卡供电、J2 方向、1.8 V 参考电压和 TP8 复位信号。

## 许可

本项目使用的 XMOS 软件许可条款见 [XMOS Public Licence, Version 1](XMOS-LICENSE.rst)。
