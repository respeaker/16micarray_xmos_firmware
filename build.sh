#!/usr/bin/env bash
set -eo pipefail
cd "$(dirname "$0")"
# The optional test suite is kept outside the public source tree.
if [[ "${1:-}" == test ]]; then
    for file in tests/check_image.py tests/simulator.xc tests/test_host.py tools/dfu.py; do
        if [[ ! -f "$file" ]]; then
            echo "Local tests require $file. Run ./build.sh without 'test' to build firmware." >&2
            exit 1
        fi
    done
fi

if [[ -z "$XMOS_CMAKE_PATH" ]]; then
    source "${XTC_ENV:-/Applications/XMOS_XTC_15.3.1/SetEnv.sh}"
fi
set -u
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
mkdir -p deps
while read -r name tag sha; do
    if [[ ! -d "deps/$name" ]]; then
        git -c advice.detachedHead=false clone --depth=1 --branch "$tag" \
            "https://github.com/xmos/$name.git" "deps/$name"
    fi
    if [[ "$(git -C "deps/$name" rev-parse HEAD)" != "$sha" ]]; then
        echo "Unexpected revision in deps/$name (expected $tag, $sha)" >&2
        exit 1
    fi
done < deps.lock

# xflash boot image sequence, separate from USB bcdDevice.
case "${SAMPLE_RATE:-48000}" in
    96000) profile=96k; rate=96000; pid=0201; other=48k; other_pid=0202 ;;
    48000) profile=48k; rate=48000; pid=0202; other=96k; other_pid=0201 ;;
    *) echo "SAMPLE_RATE must be 48000 or 96000" >&2; exit 1 ;;
esac
revision=${P12_REVISION:-4}
out="bin/$profile"
update="build_update$profile"
simdir="sim$profile"
mkdir -p "$out"
if [[ ! "$revision" =~ ^[1-9][0-9]?$ ]]; then
    echo "P12_REVISION must be 1..99" >&2
    exit 1
fi
command -v dfu-suffix >/dev/null || { echo "Install dfu-util (including dfu-suffix)" >&2; exit 1; }
xcc --version | grep -q 'XTC version: 15\.3\.' || { echo "Use XTC 15.3.x to match the factory loader" >&2; exit 1; }

cmake -S . -B "$update" -G "Unix Makefiles" -DP12_SIM=OFF -DSAMPLE_RATE="$rate"
cmake --build "$update" -j "${JOBS:-8}"
cp "$update/16_Mic_Array.xe" "$out/16_Mic_Array.xe"
xobjdump --resources "$out/16_Mic_Array.xe" > "$out/resources.txt"
xflash --noinq --boot-partition-size 0x400000 -o "$out/16_Mic_Array.bin" --factory "$out/16_Mic_Array.xe"
xflash --noinq --factory-version 15.3 --upgrade "$revision" "$out/16_Mic_Array.xe" -o "$out/16_Mic_Array_upgrade.bin"

# dfu-util matches the suffix against the device BEFORE download.
make_dfu_file() {
    cp "$out/16_Mic_Array_upgrade.bin" "$out/$1"
    dfu-suffix -v "$2" -p "$3" -a "$out/$1"
    dfu-suffix -c "$out/$1"
}
make_dfu_file 16_Mic_Array_upgrade.dfu 2886 "$pid"
make_dfu_file "16_Mic_Array_from_$other.dfu" 2886 "$other_pid"
make_dfu_file 16_Mic_Array_from_legacy.dfu 20b1 d012
bcd=$(awk '$1 == "#define" && $2 == "FIRMWARE_VERSION" {print $3}' src/xua_conf.h)
[[ "$bcd" =~ ^0x[0-9]{4}$ ]] || { echo "Invalid FIRMWARE_VERSION: $bcd" >&2; exit 1; }
printf '%s\n' "${bcd#0x}" > "$out/upgrade.bcd"
(cd "$out" && shasum -a 256 16_Mic_Array.xe 16_Mic_Array.bin 16_Mic_Array_upgrade.bin 16_Mic_Array_upgrade.dfu \
    16_Mic_Array_from_legacy.dfu "16_Mic_Array_from_$other.dfu" upgrade.bcd > SHA256SUMS)
if [[ "${1:-}" == test ]]; then
    python3 tests/check_image.py "$revision" "$rate"
    cmake -S . -B "$simdir" -DSAMPLE_RATE="$rate" -G "Unix Makefiles" -DP12_SIM=ON
    cmake --build "$simdir" -j "${JOBS:-8}"
    xsim --max-cycles 7600000 --plugin "$XMOS_TOOL_PATH/lib/LoopbackPort.so" '-port PORT_APP_MCLK 1 0 -port PORT_MCLK_IN 1 0 -port PORT_PDM_CLK 1 0 -port PORT_PDM_DATA 1 0 -port tile[1] XS1_PORT_1A 1 0 -port PORT_PDM_DATA 1 1 -port tile[1] XS1_PORT_1B 1 0 -port PORT_PDM_DATA 1 2 -port tile[1] XS1_PORT_1C 1 0 -port PORT_PDM_DATA 1 3 -port tile[1] XS1_PORT_4D 4 0 -port PORT_PDM_DATA 4 4' "$simdir/16_Mic_Array_sim.xe" | tee "$simdir/result.txt"
    grep -q '^PASS P12.*DFU' "$simdir/result.txt"
    if [[ "$rate" == 96000 ]] && ! grep -q '^32 kHz relative tone, peak-to-peak ' "$simdir/result.txt"; then
        echo "Missing 32 kHz tone check in the 96 kHz simulation" >&2
        exit 1
    fi
    cp "$simdir/result.txt" "$out/xsim.txt"
    python3 -m unittest discover -b -s tests -p test_host.py
fi
