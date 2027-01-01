/*
 * IRIX port of PF: include guard for IRIX <netinet/tcp_seq.h>, which
 * *defines* "tcp_seq tcp_iss;" (no extern): each PF file would get its
 * own copy instead of the kernel's variable, which pf_tcp_iss() reads.
 * The header's definition gets a private name, the real one is extern.
 */
#ifndef _PF_IRIX_GUARD_netinet_tcp_seq_h
#define _PF_IRIX_GUARD_netinet_tcp_seq_h
#define tcp_iss		pf_irix_unused_tcp_iss
#include "/usr/include/netinet/tcp_seq.h"
#undef tcp_iss
extern tcp_seq	tcp_iss;
#endif
