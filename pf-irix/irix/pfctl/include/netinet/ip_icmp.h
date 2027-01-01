/*
 * IRIX port of PF, user side: IRIX <netinet/ip_icmp.h> has no include guard
 * and needs n_long/n_short (<netinet/in_systm.h>) declared first.
 */
#ifndef _PF_IRIX_USER_NETINET_ip_icmp_H_
#define _PF_IRIX_USER_NETINET_ip_icmp_H_
#include <sys/types.h>
#include <netinet/in_systm.h>
#include "/usr/include/netinet/ip_icmp.h"
#endif
