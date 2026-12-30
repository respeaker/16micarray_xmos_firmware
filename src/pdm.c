#include <platform.h>
#include <xcore/channel.h>
#include <xcore/channel_streaming.h>
#include <xcore/port.h>
#include "mic_array.h"
#include "mic_array/util.h"
#include "mic_array/etc/fir_1x16_bit.h"
#include "xua_conf.h"

#define PDM_HZ 3072000  // Fixed 24.576 MHz / 8 for both rates
#ifndef LOW_BANK
#define LOW_BANK 0
#endif
#if LOW_BANK != 0 && LOW_BANK != 8
#error LOW_BANK must be 0 or 8
#endif

void capture(chanend_t raw, chanend_t ready)
{
    pdm_rx_resources_t io = PDM_RX_RESOURCES_DDR(PORT_MCLK_IN, PORT_PDM_CLK,
        PORT_PDM_DATA, MCLK_48, PDM_HZ, XS1_CLKBLK_1, XS1_CLKBLK_2);
    chan_in_word(ready);
    mic_array_resources_configure(&io, MCLK_48 / PDM_HZ);
    mic_array_pdm_clock_start(&io);
    /* One 32-bit port word per four DDR samples. deinterleave16 expects
       the oldest word at the highest address, oldest bits at the LSB. */
    uint32_t blocks[4][16] __attribute__((aligned(8)));
    for (unsigned n = 0; ; ++n) {
        uint32_t *block = blocks[n & 3];
        #pragma unroll
        for (int i = 15; i >= 0; --i)
            block[i] = port_in(PORT_PDM_DATA);
        s_chan_out_word(raw, (unsigned)block);
    }
}

static inline void send_group(chanend_t c, const uint32_t *p)
{
    #pragma unroll
    for (int i = 0; i < 4; ++i) s_chan_out_word(c, p[i]);
}

void dispatch(chanend_t raw, chanend_t a, chanend_t b, chanend_t c, chanend_t d)
{
    while (1) {
        uint32_t *p = (uint32_t *)s_chan_in_word(raw);
        deinterleave16(p);
        send_group(a, p + LOW_BANK);
        send_group(b, p + LOW_BANK + 4);
        send_group(c, p + (8 - LOW_BANK));
        send_group(d, p + (8 - LOW_BANK) + 4);
    }
}

#if SAMPLE_RATE == 96000
#include "fir96.h"

/* 32 fresh PDM bits per sample. Wrap the newest word downwards and mirror
 * each write so all three 256-bit FIR windows are contiguous across the wrap. */
void filter_group(chanend_t input, chanend_t output)
{
    enum { HISTORY_WORDS = 768 / 32 };
    uint32_t hist[4][2 * HISTORY_WORDS] __attribute__((aligned(8)));
    int64_t dc[4] = {0};
    for (int i = 0; i < 4; ++i)
        for (int j = 0; j < 2 * HISTORY_WORDS; ++j) hist[i][j] = 0x55555555;
    for (unsigned head = HISTORY_WORDS - 1; ; head = head ? head - 1 : HISTORY_WORDS - 1) {
        int32_t pcm[4];
        uint32_t bits[4];
        #pragma unroll
        for (int i = 0; i < 4; ++i) bits[i] = s_chan_in_word(input);
        for (int i = 0; i < 4; ++i) {
            uint32_t *h = hist[i] + head;
            h[0] = h[HISTORY_WORDS] = bits[i];
            int32_t recent = fir_1x16_bit(h, p12_fir96);
            int32_t middle = fir_1x16_bit(h + 8, p12_fir96 + 128);
            int32_t oldest = fir_1x16_bit(h + 16, p12_fir96 + 256);
            // Doubling the DC estimator time constant in samples keeps the
            // high-pass corner close to the original 48 kHz implementation.
            int32_t x = 2 * (recent + middle + oldest);
            pcm[i] = x - (int32_t)(dc[i] >> 7);
            dc[i] += pcm[i];
        }
        #pragma unroll
        for (int i = 0; i < 4; ++i) s_chan_out_word(output, pcm[i]);
    }
}
#else
/* Each of four workers processes 4 microphones. Pipeline the first FIR
   across both halves of the frame to avoid a burst at the 48 kHz boundary. */
void filter_group(chanend_t input, chanend_t output)
{
    uint32_t hist[4][8] __attribute__((aligned(8)));
    int32_t state[4][MIC_ARRAY_48K_STAGE_2_TAP_COUNT] __attribute__((aligned(8))) = {{0}};
    filter_fir_s32_t fir[4];
    dcoe_chan_state_t dc[4];
    dcoe_state_init(dc, 4);
    for (int i = 0; i < 4; ++i) {
        for (int j = 0; j < 8; ++j) hist[i][j] = 0x55555555;
        filter_fir_s32_init(&fir[i], state[i], MIC_ARRAY_48K_STAGE_2_TAP_COUNT,
                            stage2_48k_coefs, stage2_48k_shift);
    }
    while (1) {
        int32_t pcm[4];
        for (unsigned half = 0; half < 2; ++half) {
            uint32_t bits[4];
            #pragma unroll
            for (int i = 0; i < 4; ++i) bits[i] = s_chan_in_word(input);
            for (int i = 0; i < 4; ++i) {
                uint32_t *h = hist[i];
                h[0] = bits[i];
                int32_t x = fir_1x16_bit(h, stage1_48k_coefs);
                #pragma unroll
                for (int j = 7; j > 0; --j) h[j] = h[j-1];
                if (!half) filter_fir_s32_add_sample(&fir[i], x);
                else pcm[i] = filter_fir_s32(&fir[i], x);
            }
        }
        dcoe_filter(pcm, dc, pcm, 4);
        #pragma unroll
        for (int i = 0; i < 4; ++i) s_chan_out_word(output, pcm[i]);
    }
}
#endif
