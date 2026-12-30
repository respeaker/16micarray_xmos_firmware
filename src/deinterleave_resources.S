// lib_mic_array 7.2.0 sets .threads and .chanends for these XS3 assembly
// routines. Supply the XTC 15.3.1 names as well. Both are leaf routines
// running on the caller's core, without channel allocations.
.globl deinterleave16.maxcores
.globl deinterleave16.maxchanends
.linkset deinterleave16.maxcores, 1
.linkset deinterleave16.maxchanends, 0
.globl fir_1x16_bit.maxcores
.globl fir_1x16_bit.maxchanends
.linkset fir_1x16_bit.maxcores, 1
.linkset fir_1x16_bit.maxchanends, 0
