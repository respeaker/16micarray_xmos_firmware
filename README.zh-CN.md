# 16 Mic Array · XMOS 固件

[English](README.md) · 简体中文

**16 Mic Array（XMOS XU316）** 使用 **v0.0.3** 固件后，可通过 USB Audio Class 2.0 将 16 个麦克风的信号分别录制为 32 位 PCM。搭配 reCamera Pro 上的[声学相机](https://github.com/respeaker/16micarray_acoustic_camera)时请选择 **96 kHz**。常规录音可选 **48 kHz** 固件。

![从进声面观察的 M01–M16 通道分布和 96 kHz 数字滤波器频响](docs/array-zh-CN.png)

*USB 通道 1–16 依次对应[通道表](channels.csv)中的 M01–M16。左图从进声面观察，右图为数字 FIR 频响。阵列的实际超声灵敏度需要通过声学校准确定。*

每版固件使用固定采样率。要切换采样率，请通过 USB 安装另一版固件。

| 采样率 | USB 设备名称 | VID:PID | 构建输出目录 | DFU 升级 BIN |
| --- | --- | --- | --- | --- |
| 96 kHz | `16 Mic Array(96K)` | `2886:0201` | `bin/96k/` | [v0.0.3 · 64 KiB](firmwares/16_Mic_Array_96k_v0.0.3_upgrade.bin) |
| 48 kHz | `16 Mic Array(48K)` | `2886:0202` | `bin/48k/` | [v0.0.3 · 64 KiB](firmwares/16_Mic_Array_48k_v0.0.3_upgrade.bin) |

可用 `dfu-util` 0.11 直接写入[预编译升级镜像](firmwares/)。按**目标采样率**选择文件。工厂镜像 `16_Mic_Array.bin` 用于首次烧录，请勿通过 USB DFU 写入。

## 硬件设计

[16 Mic Array v0.1](hardware/EasyEDA-Pro/16%20Mic%20Array%20v0.1) 包含嘉立创 EDA 专业版的 8 页原理图和四层 PCB 布局。下载完整工程目录，用专业版打开 `16 Mic Array v0.1.eprj3`。从同名总图进入各子页。原理图和 PCB 布局采用 [CERN-OHL-P-2.0](hardware/LICENSE.txt) 许可证。

![16 Mic Array v0.1 裸板正反面渲染图](docs/pcb-v0.1.png)

*左图为裸板进声面，右图为元件面。背面的 16 个金色圆环是声孔周围的麦克风接地焊盘。*

| 器件 | 型号 | 主要参数 |
| --- | --- | --- |
| 音频处理器 / DSP（U9） | [XMOS XU316-1024-QF60B-C24](https://datasheet.lcsc.com/datasheet/pdf/e0bab2936fdf2954518a1900c0748604.pdf?productCode=C6036851) | 2 个 xCORE Tile，共 16 个逻辑核心，主频 600 MHz，片上 SRAM 1 MB。将 16 路 PDM 信号转换为 PCM 并通过 USB 传输。 |
| 16 颗 MEMS 麦克风（M01–M16） | [敏芯微 MSM261DDB019](https://atta.szlcsc.com/upload/public/pdf/source/20250928/6C58538E2EEAA0003D9AE91B1B99DF1A.pdf#page=5) | 全向、底部进声、PDM 输出。20 kHz 带宽下的典型信噪比（SNR）为 **66 dB(A)**，在 1 kHz、94 dB SPL 下的灵敏度为 **−26 ± 1 dBFS**。 |
| PDM 时钟缓冲器（U11） | [TI CDCLVC1108PWR](https://www.ti.com/lit/ds/symlink/cdclvc1108.pdf) | 3.3 V LVCMOS，1 路输入、8 路输出，最高 250 MHz。各路负载相同时，输出间偏斜最大为 50 ps。板上每路输出为一对麦克风提供 **3.072 MHz** 时钟。 |

## 使用条件

- **阵列** — 使用数据线将一块阵列连接到 USB 2.0 High Speed 端口。阵列需从 Flash 启动并支持 USB 固件升级（DFU）。
- **USB 升级** — 需要 `dfu-util` 0.11 和 `shasum`。macOS 可用 `brew install dfu-util` 安装 DFU 工具。

## 快速开始

### 1. 检查阵列与固件

关闭录音应用，在仓库根目录列出设备，并使用 [SHA256SUMS](firmwares/SHA256SUMS) 校验两个升级文件。

```sh
dfu-util -l
(cd firmwares && shasum -a 256 -c SHA256SUMS)
```

两个文件均显示 `OK` 且只检测到一块阵列时，记下设备**当前的 VID:PID**。如果标识与上表两项均不匹配，请先核实板卡和固件版本。

### 2. 通过 USB 升级

例如，**从 48 kHz 切换到 96 kHz** 时，选择当前的 48 kHz 设备（`2886:0202`），写入 96 kHz 升级 BIN。升级和重启期间保持 USB 连接及供电稳定。

```sh
dfu-util -d 2886:0202,2886:0202 -a 0 -E 3 -D firmwares/16_Mic_Array_96k_v0.0.3_upgrade.bin -R
dfu-util -l
```

若阵列当前运行 96 kHz 版，请使用 `-d 2886:0201,2886:0201`。若目标为 48 kHz，请使用 `-D firmwares/16_Mic_Array_48k_v0.0.3_upgrade.bin`。重启后检查 `ver=0003` 和**目标版本**的 VID:PID。

**BIN 和 DFU 有什么区别？** 原始升级 BIN 没有 [DFU 后缀](https://dfu-util.sourceforge.net/dfu-suffix.1.html)。使用这两个文件时，`dfu-util` 0.11 可能提示后缀签名无效，随后继续传输。构建脚本还会生成带 16 字节后缀的 `.dfu` 文件，供主机匹配设备并校验 CRC。例如，`bin/96k/16_Mic_Array_from_48k.dfu` 包含 96 kHz 升级镜像和当前 48 kHz 设备的标识。主机发送固件时会去掉这段后缀。

### 3. 录制 16 通道音频

在多通道录音软件中选中阵列，并将采样率设为固件对应的值。Linux 可用 `arecord -l` 查看声卡和设备编号。以下示例从声卡 2、设备 0 录制 10 秒的 96 kHz 音频。请在可写目录下运行，按实际编号替换 `hw:2,0`。48 kHz 版请使用 `-r 48000`。

```sh
arecord -D hw:2,0 -f S32_LE -c 16 -r 96000 -d 10 -t wav sample.wav
```

## 从源码构建

使用预编译镜像时可跳过此步骤。构建需要 XMOS XTC 15.3.1、CMake 3.21+、Make、Git、Bash、`shasum` 和 dfu-util 附带的 `dfu-suffix`。如果 XTC 安装在 macOS 默认路径以外，请将 `XTC_ENV` 设为 `SetEnv.sh` 的路径。

在仓库根目录选择一条命令执行。

```sh
SAMPLE_RATE=96000 ./build.sh
SAMPLE_RATE=48000 ./build.sh
```

[build.sh](build.sh) 默认构建 48 kHz 版。脚本按[锁定的版本](deps.lock)下载依赖，将产物保存到 `bin/96k/` 或 `bin/48k/`，不会写入阵列。通过 USB 升级自行构建的固件时，请使用目标目录中的 `16_Mic_Array_upgrade.bin`。

## 工作原理

XU316 使用 3.072 MHz 的 PDM 时钟，通过 8 根数据线读取 16 个麦克风。M01–M08 在上升沿采样，M09–M16 在下降沿采样。4 个核心各负责 4 路[滤波与抽取](src/pdm.c)。固件去除直流分量后，通过 [USB 分通道传输](src/main.xc)，不混音，也不进行自动增益控制。

- **96 kHz** — 768 抽头线性相位 FIR 进行 32 倍抽取。按[定点系数](src/fir96.h)计算，0–40 kHz 的最大幅度偏差约为 0.0263 dB，56 kHz 至 1.536 MHz 的最小衰减约为 79.78 dB。
- **48 kHz** — 使用 XMOS `lib_mic_array` 的两级 FIR，先进行 32 倍抽取，再进行 2 倍抽取。

## 常见问题

- **只有两个通道** — USB Full Speed 模式只提供 M01 和 M02。请尝试直连 High Speed 端口，并检查线缆和集线器。
- **录音失败** — 关闭其他录音应用，核对设备编号和固定采样率。Linux 可检查 `/proc/asound/card*/stream0` 中的录音接口是否列出 16 通道和 `S32_LE`。
- **升级后找不到设备** — 检查 USB 供电，重新连接阵列并运行 `dfu-util -l`，确认设备状态后再决定是否重试。

## 许可

- 原创[原理图和 PCB 布局](hardware/)采用 [CERN 开放硬件许可证第 2 版（宽松型）](hardware/LICENSE.txt)。
- 原创固件代码和文档采用 [MIT 许可证](LICENSE)。第三方组件沿用各自的许可证。
- XMOS 软件及其衍生部分适用 [XMOS Public Licence, Version 1](XMOS-LICENSE.rst)。固件使用的 XMOS 源码版本见 [deps.lock](deps.lock)。[build.sh](build.sh) 会从 [XMOS 的 GitHub 仓库](https://github.com/xmos) 下载对应源码到 `deps/`。
