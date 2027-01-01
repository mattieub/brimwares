/*
 * IRIX port of PF: the Toeplitz hash is only used by PF to spread state
 * keys (pf_pkt_hash): a simple 32-bit mix gives the same distribution
 * property on one CPU.
 */
#ifndef _PF_IRIX_NET_TOEPLITZ_H_
#define _PF_IRIX_NET_TOEPLITZ_H_
#include <sys/types.h>
static __inline u_int16_t
stoeplitz_n32(u_int32_t h)
{
	h ^= h >> 16;
	h *= 0x45d9f3bU;
	h ^= h >> 16;
	return (u_int16_t)(h ^ (h >> 16));
}
#endif
