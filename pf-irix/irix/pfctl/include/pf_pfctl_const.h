/*
 * IRIX port of PF, user side: what pfctl uses from OpenBSD headers and
 * IRIX lacks.  Values taken from OpenBSD 8.0 netinet/ip.h, ip_icmp.h,
 * icmp6.h, net/if.h, sys/socket.h.
 */
#ifndef _PF_PFCTL_CONST_H_
#define _PF_PFCTL_CONST_H_
#include <time.h>

#ifndef ICMP_ALTHOSTADDR
#define ICMP_ALTHOSTADDR	6
#endif
#ifndef ICMP_ROUTERADVERT_NORMAL
#define ICMP_ROUTERADVERT_NORMAL	0
#endif
#ifndef ICMP_ROUTERADVERT_NOROUTE_COMMON
#define ICMP_ROUTERADVERT_NOROUTE_COMMON	16
#endif
#ifndef ICMP_PHOTURIS_UNKNOWN_INDEX
#define ICMP_PHOTURIS_UNKNOWN_INDEX	1
#endif
#ifndef ICMP_PHOTURIS_AUTH_FAILED
#define ICMP_PHOTURIS_AUTH_FAILED	2
#endif
#ifndef ICMP_PHOTURIS_DECRYPT_FAILED
#define ICMP_PHOTURIS_DECRYPT_FAILED	3
#endif
#ifndef ND_REDIRECT_ONLINK
#define ND_REDIRECT_ONLINK	0
#endif
#ifndef ND_REDIRECT_ROUTER
#define ND_REDIRECT_ROUTER	1
#endif
#ifndef ICMP6_ROUTER_RENUMBERING
#define ICMP6_ROUTER_RENUMBERING	138
#endif
#ifndef ICMP6_FQDN_QUERY
#define ICMP6_FQDN_QUERY	139
#endif
#ifndef ICMP6_FQDN_REPLY
#define ICMP6_FQDN_REPLY	140
#endif
#ifndef ICMP6_NI_QUERY
#define ICMP6_NI_QUERY	139
#endif
#ifndef ICMP6_NI_REPLY
#define ICMP6_NI_REPLY	140
#endif
#ifndef IPTOS_DSCP_CS0
#define IPTOS_DSCP_CS0	0x00
#endif
#ifndef IPTOS_DSCP_CS1
#define IPTOS_DSCP_CS1	0x20
#endif
#ifndef IPTOS_DSCP_AF11
#define IPTOS_DSCP_AF11	0x28
#endif
#ifndef IPTOS_DSCP_AF12
#define IPTOS_DSCP_AF12	0x30
#endif
#ifndef IPTOS_DSCP_AF13
#define IPTOS_DSCP_AF13	0x38
#endif
#ifndef IPTOS_DSCP_CS2
#define IPTOS_DSCP_CS2	0x40
#endif
#ifndef IPTOS_DSCP_AF21
#define IPTOS_DSCP_AF21	0x48
#endif
#ifndef IPTOS_DSCP_AF22
#define IPTOS_DSCP_AF22	0x50
#endif
#ifndef IPTOS_DSCP_AF23
#define IPTOS_DSCP_AF23	0x58
#endif
#ifndef IPTOS_DSCP_CS3
#define IPTOS_DSCP_CS3	0x60
#endif
#ifndef IPTOS_DSCP_AF31
#define IPTOS_DSCP_AF31	0x68
#endif
#ifndef IPTOS_DSCP_AF32
#define IPTOS_DSCP_AF32	0x70
#endif
#ifndef IPTOS_DSCP_AF33
#define IPTOS_DSCP_AF33	0x78
#endif
#ifndef IPTOS_DSCP_CS4
#define IPTOS_DSCP_CS4	0x80
#endif
#ifndef IPTOS_DSCP_AF41
#define IPTOS_DSCP_AF41	0x88
#endif
#ifndef IPTOS_DSCP_AF42
#define IPTOS_DSCP_AF42	0x90
#endif
#ifndef IPTOS_DSCP_AF43
#define IPTOS_DSCP_AF43	0x98
#endif
#ifndef IPTOS_DSCP_CS5
#define IPTOS_DSCP_CS5	0xa0
#endif
#ifndef IPTOS_DSCP_EF
#define IPTOS_DSCP_EF	0xb8
#endif
#ifndef IPTOS_DSCP_VA
#define IPTOS_DSCP_VA	0xb0
#endif
#ifndef IPTOS_DSCP_CS6
#define IPTOS_DSCP_CS6	0xc0
#endif
#ifndef IPTOS_DSCP_CS7
#define IPTOS_DSCP_CS7	0xe0
#endif

/* interface groups (net/if.h): none on IRIX, pf_irix_ifgmemb() fails */
struct ifg_req {
	union {
		char	ifgrqu_group[IFNAMSIZ];
		char	ifgrqu_member[IFNAMSIZ];
	} ifgrq_ifgrqu;
#define ifgrq_group	ifgrq_ifgrqu.ifgrqu_group
#define ifgrq_member	ifgrq_ifgrqu.ifgrqu_member
};
struct ifgroupreq {
	char	ifgr_name[IFNAMSIZ];
	u_int	ifgr_len;
	union {
		char		 ifgru_group[IFNAMSIZ];
		struct ifg_req	*ifgru_groups;
	} ifgr_ifgru;
#define ifgr_group	ifgr_ifgru.ifgru_group
#define ifgr_groups	ifgr_ifgru.ifgru_groups
};
#define SIOCGIFGMEMB	0
int	pf_irix_ifgmemb(int, int, void *);

/* routing tables (lookup_rtable): table 0 only, see compat.c */
struct rt_tableinfo {
	u_short	rti_tableid;
	u_short	rti_domainid;
};

/* seconds since boot: times(), the kernel's lbolt (compat.c) */
#define CLOCK_BOOTTIME	1000
int	pf_irix_clock_gettime(clockid_t, struct timespec *);
#define clock_gettime	pf_irix_clock_gettime

#endif /* _PF_PFCTL_CONST_H_ */
