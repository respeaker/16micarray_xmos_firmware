#pragma once
#define EXCLUDE_USB_AUDIO_MAIN
#define XUA_XUD_TILE_NUM 1
#define XUA_AUDIO_IO_TILE_NUM 0
#define NUM_USB_CHAN_OUT 0
#define NUM_USB_CHAN_IN 16
#define I2S_CHANS_ADC 0
#define I2S_CHANS_DAC 0
#define MCLK_441 (512 * 44100)
#define MCLK_48 (512 * 48000)
#ifndef SAMPLE_RATE
#define SAMPLE_RATE 48000
#endif
#if SAMPLE_RATE != 48000 && SAMPLE_RATE != 96000
#error Unsupported P12 sample rate
#endif
#define MIN_FREQ SAMPLE_RATE
#define MAX_FREQ SAMPLE_RATE
#define DEFAULT_FREQ SAMPLE_RATE
#define AUDIO_CLASS 2
/* Product identity. The flash image sequence is independent of bcdDevice. */
#define USB_VID          0x2886
#define VENDOR_STR       "Seeed Studio"
#define FIRMWARE_VERSION 0x0003
#if SAMPLE_RATE == 96000
#define USB_PID          0x0201
#define PRODUCT_STR      "16 Mic Array(96K)"
#else
#define USB_PID          0x0202
#define PRODUCT_STR      "16 Mic Array(48K)"
#endif

/* lib_xua uses PRODUCT_STR for both audio classes. */
#define VENDOR_ID USB_VID
#define PID_AUDIO_2 USB_PID
#define PID_AUDIO_1 USB_PID
#define BCD_DEVICE_J ((FIRMWARE_VERSION >> 8) & 0xFF)
#define BCD_DEVICE_M ((FIRMWARE_VERSION >> 4) & 0x0F)
#define BCD_DEVICE_N (FIRMWARE_VERSION & 0x0F)
#define XUA_DFU_EN 1
#define DFU_PID USB_PID
#define XUA_QUAD_SPI_FLASH 1
#define FLASH_MAX_UPGRADE_SIZE (512 * 1024)
#define INPUT_VOLUME_CONTROL 0
#define STREAM_FORMAT_INPUT_1_RESOLUTION_BITS 32
#define HS_STREAM_FORMAT_INPUT_1_SUBSLOT_BYTES 4
#define XUA_POWERMODE XUA_POWERMODE_BUS
#define OUTPUT_VOLUME_CONTROL 0
#define XUA_AUDIO_CLASS_FS 2
#define NUM_USB_CHAN_IN_FS 2
/* APP PLL and the 100 MHz reference derive from the same Y1. */
#define XUA_FB_USE_REF_CLOCK 1
#define XUA_FB_REF_MUL_48 768
#define XUA_FB_REF_DIV_48 3125
#define XUA_FB_REF_MUL_44 3528
#define XUA_FB_REF_DIV_44 15625
