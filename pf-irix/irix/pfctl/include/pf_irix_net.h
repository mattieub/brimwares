/*
 * IRIX port of PF, user side: what the transformed <net/pfvar.h> expects
 * before anything else (it #includes <pf_irix_net.h> first).  The module
 * gets irix/include/pf_irix_net.h instead; both must give the structures
 * shared through ioctl the same layout: irix/pfctl/layout.sh checks it.
 */
#ifndef _PF_IRIX_NET_USER_H_
#define _PF_IRIX_NET_USER_H_

#include <sys/types.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/in_systm.h>
#include <netinet/ip.h>
#include <netinet/ip_icmp.h>
#include <netinet/tcp.h>
#include <netinet/ip6.h>
#include <netinet/icmp6.h>
#include <net/if.h>
#include <stdio.h>
#include "../../include/pf_netconst.h"

/* the kernel side's pfsockaddr_union uses these; pfctl's own code too */
union sockaddr_union {
	struct sockaddr_new	sa;
	struct sockaddr_in_new	sin;
	struct sockaddr_in6_new	sin6;
};

char	*fgetln(FILE *, size_t *);
#include <pf_pfctl_const.h>

#endif /* _PF_IRIX_NET_USER_H_ */
