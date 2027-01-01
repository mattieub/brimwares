/*
 * IRIX port of PF: the parts of OpenBSD <net/if_var.h> PF uses.
 * IRIX's struct ifnet is in <net/if.h>; interface groups do not exist on
 * IRIX and are kept by the layer (pf_irix_if.c): "all", "lo" (loopback
 * interfaces) and "egress" (interfaces of the default routes).
 */
#ifndef _PF_IRIX_NET_IF_VAR_H_
#define _PF_IRIX_NET_IF_VAR_H_

#include <sys/queue.h>
#include <sys/refcnt.h>
#include <net/if.h>

#ifndef IFNAMSIZ
#define IFNAMSIZ	16
#endif
#define IFG_ALL		"all"
#define IFG_EGRESS	"egress"

struct ifg_member;
struct ifg_group {
	char			 ifg_group[IFNAMSIZ];
	u_int			 ifg_refcnt;
	caddr_t			 ifg_pf_kif;
	int			 ifg_carp_demoted;
	TAILQ_HEAD(, ifg_member) ifg_members;
	TAILQ_ENTRY(ifg_group)	 ifg_next;
	struct refcnt		 ifg_tmprefcnt;
	TAILQ_ENTRY(ifg_group)	 ifg_tmplist;
};
struct ifg_member {
	TAILQ_ENTRY(ifg_member)	 ifgm_next;
	struct ifnet		*ifgm_ifp;
};
struct ifg_list {
	struct ifg_group	*ifgl_group;
	TAILQ_ENTRY(ifg_list)	 ifgl_next;
};
TAILQ_HEAD(ifg_list_head, ifg_list);
TAILQ_HEAD(ifg_head, ifg_group);
extern struct ifg_head ifg_head;	/* the layer's groups */

TAILQ_HEAD(ifnet_head, ifnet);		/* for prototypes only */
TAILQ_HEAD(ifaddr_head, ifaddr);	/* per-interface lists, built by the layer */

struct ifnet	*pf_irix_if_get(unsigned int);
void		 pf_irix_if_put(struct ifnet *);
struct ifnet	*pf_irix_ifunit(const char *);
#define if_get(idx)			pf_irix_if_get(idx)
#define if_get_smr(idx)			pf_irix_if_get(idx)
#define if_put(ifp)			pf_irix_if_put(ifp)
#define if_unit(name)			pf_irix_ifunit(name)

/* address change hooks: the layer polls the addresses instead */
struct task;
#define if_addrhook_add(ifp, t)		((void)0)
#define if_addrhook_del(ifp, t)		((void)0)

/* output queues (pf "queue" rules): not on IRIX */
#define if_congested()			0
#define IFQ_SET_MAXLEN(ifq, len)	((void)0)

#endif
