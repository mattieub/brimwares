/*
 * IRIX port of PF: OpenBSD network constants IRIX lacks, the same for
 * the module (pf_irix_net.h) and pfctl (pfctl/include/pf_irix_net.h).
 * Include after <netinet/ip_icmp.h>, <netinet/tcp.h>, <netinet/icmp6.h>.
 */
#ifndef _PF_NETCONST_H_
#define _PF_NETCONST_H_
#ifndef TH_ECE
#define TH_ECE			0x40
#endif
#ifndef TH_CWR
#define TH_CWR			0x80
#endif
#ifndef TCPOLEN_MAXSEG
#define TCPOLEN_MAXSEG		4
#endif
#define TCPOPT_SACK_PERMITTED	4
#define TCPOLEN_SACK_PERMITTED	2
#ifndef TCPOPT_SACK
#define TCPOPT_SACK		5
#endif
#define TCPOLEN_SACK		8
#define MAX_TCPOPTLEN		40
#ifndef IPTOS_ECN_MASK
#define IPTOS_ECN_MASK		0x03
#endif
#ifndef ICMP_UNREACH_FILTER_PROHIB
#define ICMP_UNREACH_FILTER_PROHIB	13
#endif
#ifndef ICMP_UNREACH_HOST_PRECEDENCE
#define ICMP_UNREACH_HOST_PRECEDENCE	14
#endif
#ifndef ICMP_UNREACH_PRECEDENCE_CUTOFF
#define ICMP_UNREACH_PRECEDENCE_CUTOFF	15
#endif
#ifndef ICMP_PARAMPROB_ERRATPTR
#define ICMP_PARAMPROB_ERRATPTR		0
#endif
#ifndef ICMP_PARAMPROB_LENGTH
#define ICMP_PARAMPROB_LENGTH		2
#endif
#define ICMP_IPV6_WHEREAREYOU		33
#define ICMP_IPV6_IAMHERE		34
#define ICMP_MOBILE_REGREQUEST		35
#define ICMP_MOBILE_REGREPLY		36
#ifndef MLD_LISTENER_QUERY
#define MLD_LISTENER_QUERY		130
#define MLD_LISTENER_REPORT		131
#define MLD_LISTENER_DONE		132
#endif
#ifndef ICMP6_WRUREQUEST
#define ICMP6_WRUREQUEST		139
#define ICMP6_WRUREPLY			140
#endif
#ifndef MLD_MTRACE
#define MLD_MTRACE_RESP			200
#define MLD_MTRACE			201
#endif
#ifndef ICMP6_DST_UNREACH_BEYONDSCOPE
#define ICMP6_DST_UNREACH_BEYONDSCOPE	2
#endif
#ifndef IFT_ENC
#define IFT_ENC				0xf4	/* never matches on IRIX */
#endif
#ifndef ICMP_TRACEROUTE
#define ICMP_TRACEROUTE			30
#endif
#ifndef ICMP_DATACONVERR
#define ICMP_DATACONVERR		31
#endif
#ifndef ICMP_MOBILE_REDIRECT
#define ICMP_MOBILE_REDIRECT		32
#endif
#ifndef ICMP_SKIP
#define ICMP_SKIP			39
#endif
#ifndef ICMP_PHOTURIS
#define ICMP_PHOTURIS			40
#endif
#ifndef IPOPT_RA
#define IPOPT_RA		148
#endif
#ifndef MLDV2_LISTENER_REPORT
#define MLDV2_LISTENER_REPORT	143
#endif
#define IFQ_MAXPRIO		7
#define RT_TABLEID_MAX		0	/* no routing domains on IRIX */
#endif /* _PF_NETCONST_H_ */
