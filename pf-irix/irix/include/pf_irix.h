/*
 * pf_irix.h: interfaces between the files of the IRIX layer
 * (pf_irix.c, pf_irix_kern.c, pf_irix_mbuf.c, pf_irix_if.c,
 * pf_irix_net.c).  Not seen by PF's own files.
 */
#ifndef _PF_IRIX_H_
#define _PF_IRIX_H_

#include <stdarg.h>

struct mbuf;
struct ifnet;
struct rtentry;
struct sockaddr;
struct pf_irix_pkthdr;

#define PF_IRIX_IN	0		/* = PF_IN */
#define PF_IRIX_OUT	1		/* = PF_OUT */

/*
 * m_flags bit 0x80 is unused by IRIX (sys/mbuf.h: 0x01-0x40) and not
 * copied by m_copy (M_COPYFLAGS): it marks packets PF itself sent
 * (PF_TAG_GENERATED), which the hooks let through once and clear.
 */
#define PF_IRIX_M_GENERATED	0x80

/* pf_irix_kern.c */
int	pf_irix_kern_init(void);
int	pf_irix_kern_fini(void);
void	pf_irix_tq_wakeup(void);
extern void (*pf_irix_sendq_run)(void);
extern volatile int pf_irix_sendq_pending;
int	pf_vsnprintf(char *, size_t, const char *, va_list);

/* pf_irix_mbuf.c */
void	pf_irix_mbuf_init(void);
void	pf_irix_mbuf_fini(void);
struct pf_irix_pkthdr *pf_irix_pkthdr_begin(struct mbuf *, int, u_int);
int	pf_irix_pkthdr_take(struct mbuf *, struct pf_irix_pkthdr *);
void	pf_irix_pkthdr_release(void);
struct mbuf *pf_irix_m_head_private(struct mbuf *);
int	pf_m_makewritable(struct mbuf **, int, int);
extern unsigned long pf_irix_hdr_overflow, pf_irix_ro_fail;

/* pf_irix_if.c */
int	pf_irix_if_init(void);
void	pf_irix_if_fini(void);
void	pf_irix_if_scan(void);		/* attach new interfaces to PF */
void	pf_irix_wrap_outputs(void);	/* pf_irix.c: hook new interfaces */
int	(*pf_irix_orig_output(struct ifnet *))(struct ifnet *, struct mbuf *,
	    struct sockaddr *, struct rtentry *);

/* pf_irix_net.c */
int	pf_irix_net_init(void);
void	pf_irix_net_fini(void);
void	pf_irix_out_cksum(struct mbuf *, int);	/* finish sums in software */
extern void *volatile pf_irix_sender;	/* pftask while it sends for PF */
extern unsigned long pf_irix_drop_v6send, pf_irix_drop_afto, pf_irix_drop_frag,
	pf_irix_drop_delay, pf_irix_drop_sendq, pf_irix_sent;

#endif
