#include <platform.h>
#include <xs1.h>
#include "xua.h"
#include "xua_commands.h"
#include "dfu_usb_server.h"

void capture(streaming chanend raw, chanend ready);
void dispatch(streaming chanend raw, streaming chanend a, streaming chanend b,
              streaming chanend c, streaming chanend d);
void filter_group(streaming chanend input, streaming chanend output);

static void collect(streaming chanend groups[4], streaming chanend frames)
{
    while (1) {
        int pcm[16];
        #pragma loop unroll
        for (int g = 0; g < 4; ++g) {
            #pragma loop unroll
            for (int i = 0; i < 4; ++i)
                groups[g] :> pcm[4*g+i];
        }
        #pragma loop unroll
        for (int i = 0; i < 16; ++i)
            frames <: pcm[i];
    }
}

static void microphones(streaming chanend frames, chanend ready)
{
    streaming chan raw, pdm[4], pcm[4];
    par {
        capture(raw, ready);
        dispatch(raw, pdm[0], pdm[1], pdm[2], pdm[3]);
        par (int g = 0; g < 4; ++g) filter_group(pdm[g], pcm[g]);
        collect(pcm, frames);
    }
}

/* Never backpressure PDM while USB is suspended or processing a control request.
 * Overwrite only whole frames. Keep the latest 8 frames (167 us at 48 kHz, 83 us at 96 kHz) at most. */
static void fifo(streaming chanend frames, streaming chanend pull)
{
    int queue[8][16];
    unsigned rd = 0, count = 0, waiting = 0;
    while (1) {
        int first;
        select {
            case frames :> first: {
                unsigned w = (rd + count) & 7;
                queue[w][0] = first;
                for (int i = 1; i < 16; ++i) frames :> queue[w][i];
                if (count == 8) rd = (rd + 1) & 7;
                else ++count;
                break;
            }
            case pull :> int request:
                waiting = 1;
                break;
        }
        if (waiting && count) {
            for (int i = 0; i < 16; ++i) pull <: queue[rd][i];
            rd = (rd + 1) & 7;
            --count;
            waiting = 0;
        }
    }
}

#ifdef P12_SIM
void simulate_host(chanend usb, client interface i_dfu dfu);
#else
#include "xud_device.h"
#include "sw_pll.h"

XUD_EpType ep_out[] = {XUD_EPTYPE_CTL | XUD_STATUS_ENABLE};
XUD_EpType ep_in[] = {XUD_EPTYPE_CTL | XUD_STATUS_ENABLE, XUD_EPTYPE_ISO};
#endif

/* XUA_Buffer_Decouple uses an audio request word, then either a control
 * token with arguments or one dummy playback word followed by capture. */
static void audio(streaming chanend pull, chanend usb, chanend ready)
{
#ifndef P12_SIM
    sw_pll_fixed_clock(MCLK_48);
    unsigned warmup = DEFAULT_FREQ / 20;
#else
    unsigned warmup = 4;
#endif
    unsigned dfu_mute = 0;
    ready <: 1;
    while (1) {
        int pcm[16];
        pull <: 1;
        for (int i = 0; i < 16; ++i) pull :> pcm[i];
        outuint(usb, 0);
        if (testct(usb)) {
            unsigned cmd = inct(usb);
            if (cmd == XUA_AUDCTL_SET_SAMPLE_FREQ) {
                // Keep the capture pipeline draining while EP0 switches modes.
                // A DFU class query may be followed by a normal stream start.
                dfu_mute = (inuint(usb) == AUDIO_STOP_FOR_DFU);
            } else if (cmd == XUA_AUD_SET_AUDIO_START) {
                dfu_mute = 0;
                inuint(usb);
                inuint(usb);
            }
            outct(usb, XS1_CT_END);
        } else {
            inuint(usb);
            for (int i = 0; i < 16; ++i)
                outuint(usb, (warmup || dfu_mute) ? 0 : pcm[i]);
        }
        if (warmup) --warmup;
    }
}

int main()
{
    streaming chan frames, pull;
    chan ready, samples;
    interface i_dfu dfu;
#ifndef P12_SIM
    chan outs[1], ins[2], sof, control;
#endif
    par {
        on tile[0]: microphones(frames, ready);
        // QSPI is on tile 0. The eighth core sleeps between EP0 requests.
        on tile[0]: dfu_usb_server(dfu);
        on tile[1]: fifo(frames, pull);
        on tile[1]: audio(pull, samples, ready);
#ifdef P12_SIM
        on tile[1]: simulate_host(samples, dfu);
#else
        on tile[1]: XUD_Main(outs, 1, ins, 2, sof, ep_out, ep_in, XUD_SPEED_HS, XUD_PWR_BUS);
        on tile[1]: XUA_Endpoint0(outs[0], ins[0], control, null, null, dfu);
        on tile[1]: XUA_Buffer(ins[1], sof, control, null, samples);
#endif
    }
    return 0;
}
