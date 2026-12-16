/* dongho.h - dong ho: doc thang Global Timer cua Cortex-A9 (0xF8F0_0200, chay CPU/2).
 * Ly do (thu board 2026-11-18): XTime_GetTime cua xiltimer (Vitis 2026.1) tra ve thoi gian 0 ms khi nap qua JTAG,
 * va COUNTS_PER_SECOND cua BSP thieu ngoac (XPAR_CPU_CORE_CLOCK_FREQ_HZ/2). */
#ifndef DONGHO_H
#define DONGHO_H
#include <stdint.h>
#include "xparameters.h"
#include "xil_io.h"

#define DH_HZ ((uint64_t)XPAR_CPU_CORE_CLOCK_FREQ_HZ / 2u)

static inline uint64_t dh_now(void)
{
	uint32_t hi, lo;
	if (!(Xil_In32(0xF8F00208u) & 1u))        /* bat timer neu chua bat */
		Xil_Out32(0xF8F00208u, Xil_In32(0xF8F00208u) | 1u);
	do {
		hi = Xil_In32(0xF8F00204u);
		lo = Xil_In32(0xF8F00200u);
	} while (hi != Xil_In32(0xF8F00204u));
	return ((uint64_t)hi << 32) | lo;
}
#endif
