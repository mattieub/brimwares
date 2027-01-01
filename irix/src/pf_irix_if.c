/*
 * pf_irix_if.c: OpenBSD interface services for PF on IRIX.
 *
 * IRIX's struct ifnet has no name buffer (if_name + if_unit), no PF
 * pointer, no groups and no address list.  This file keeps, by
 * if_index: the name ("ef0"), PF's kif, the groups, and the original
 * if_output (pf_irix.c wraps it).  Groups are made up as on OpenBSD:
 * "all" (every interface), "lo" (loopback) and "egress" (interface of
 * the IPv4 default route), refreshed by a periodic scan.
 *
 * Addresses of an interface (dynamic addresses "(ef0)" in rules): IRIX
 * keeps the primary IPv4 address in ifp->in_ifaddr; aliases and IPv6
 * addresses live in hash tables and are not reported yet.
 */
#include <sys/types.h>
#include <sys/param.h>
#include <sys/systm.h>
#include <sys/errno.h>
#include <sys/mbuf.h>
#include <sys/socket.h>
#include <net/if.h>
#include <net/route.h>
#include <netinet/in.h>
#include <netinet/in_var.h>

#include <sys/mutex.h>
#include <sys/malloc.h>
#include <net/if_var.h>
#include <net/pfvar.h>
#include <net/pfvar_priv.h>
#include <pf_irix.h>

extern struct ifnet	**ifindex2ifnet;
extern int		if_index;

typedef int (*pf_irix_ifout_t)(struct ifnet *, struct mbuf *,
    struct sockaddr *, struct rtentry *);

#define PF_IRIX_NIF	64

struct pf_irix_ifx {
	struct ifnet		*ifx_ifp;	/* NULL: slot unused */
	char			 ifx_xname[IFNAMSIZ];
	caddr_t			 ifx_kif;	/* PF's pfi_kif */
	struct ifg_list_head	 ifx_groups;
	int			 ifx_attached;	/* pfi_attach_ifnet() done */
};

static struct pf_irix_ifx	pf_ifx[PF_IRIX_NIF];
struct ifg_head			ifg_head = TAILQ_HEAD_INITIALIZER(ifg_head);
static char			pf_irix_ifx_bad[IFNAMSIZ] = "?";
static caddr_t			pf_irix_kif_bad;
static struct ifg_list_head	pf_irix_groups_bad =
				    TAILQ_HEAD_INITIALIZER(pf_irix_groups_bad);
static struct pf_state_key	*pf_irix_sk_none;
static struct ifnet		*pf_irix_egress;

static struct pf_irix_ifx *
pf_irix_ifx(struct ifnet *ifp)
{
	if (ifp == NULL || ifp->if_index == 0 ||
	    ifp->if_index >= PF_IRIX_NIF)
		return (NULL);
	return (&pf_ifx[ifp->if_index]);
}

const char *
pf_irix_if_xname(struct ifnet *ifp)
{
	struct pf_irix_ifx *x = pf_irix_ifx(ifp);

	return (x != NULL && x->ifx_ifp == ifp ? x->ifx_xname : pf_irix_ifx_bad);
}

struct pfi_kif **
pf_irix_if_kifp(struct ifnet *ifp)
{
	struct pf_irix_ifx *x = pf_irix_ifx(ifp);

	if (x == NULL)
		return ((struct pfi_kif **)&pf_irix_kif_bad);
	return ((struct pfi_kif **)&x->ifx_kif);
}

struct ifg_list_head *
pf_irix_if_groups(struct ifnet *ifp)
{
	struct pf_irix_ifx *x = pf_irix_ifx(ifp);

	return (x != NULL ? &x->ifx_groups : &pf_irix_groups_bad);
}

struct ifnet *
pf_irix_if_get(unsigned int idx)
{
	if (idx == 0 || idx > (unsigned int)if_index || idx >= PF_IRIX_NIF)
		return (NULL);
	return (ifindex2ifnet[idx]);
}

void
pf_irix_if_put(struct ifnet *ifp)
{
}

struct ifnet *
pf_irix_ifunit(const char *name)
{
	int i;

	for (i = 1; i < PF_IRIX_NIF; i++)
		if (pf_ifx[i].ifx_ifp != NULL &&
		    strcmp(pf_ifx[i].ifx_xname, name) == 0)
			return (pf_ifx[i].ifx_ifp);
	return (NULL);
}

/* the socket <-> state link of OpenBSD: not kept on IRIX */
struct pf_state_key **
pf_irix_inp_skp(struct inpcb *inp)
{
	pf_irix_sk_none = NULL;
	return (&pf_irix_sk_none);
}

/*
 * Addresses of ifp, for PF_IF_ADDR_FOREACH: the primary IPv4 address
 * only (see the top of the file).
 */
struct ifaddr *
pf_irix_if_addr_next(struct ifnet *ifp, struct ifaddr *prev)
{
	struct in_ifaddr *ia;

	if (prev != NULL)
		return (NULL);
	ia = (struct in_ifaddr *)ifp->in_ifaddr;
	return (ia != NULL ? &ia->ia_ifa : NULL);
}

/* ====================================================================== */
/* groups */

static struct ifg_group *
pf_irix_group_find(const char *name)
{
	struct ifg_group *ifg;

	TAILQ_FOREACH(ifg, &ifg_head, ifg_next)
		if (strcmp(ifg->ifg_group, name) == 0)
			return (ifg);
	return (NULL);
}

static int
pf_irix_group_has(struct pf_irix_ifx *x, const char *name)
{
	struct ifg_list *ifgl;

	TAILQ_FOREACH(ifgl, &x->ifx_groups, ifgl_next)
		if (strcmp(ifgl->ifgl_group->ifg_group, name) == 0)
			return (1);
	return (0);
}

/* as OpenBSD if_addgroup(): sleeps (M_WAITOK), PF not locked */
static void
pf_irix_addgroup(struct pf_irix_ifx *x, const char *name)
{
	struct ifg_group *ifg;
	struct ifg_member *ifgm;
	struct ifg_list *ifgl;
	int created = 0;

	if (pf_irix_group_has(x, name))
		return;
	if ((ifg = pf_irix_group_find(name)) == NULL) {
		ifg = pf_malloc(sizeof(*ifg), M_IFGROUP, M_WAITOK | M_ZERO);
		strlcpy(ifg->ifg_group, name, sizeof(ifg->ifg_group));
		TAILQ_INIT(&ifg->ifg_members);
		TAILQ_INSERT_TAIL(&ifg_head, ifg, ifg_next);
		created = 1;
	}
	ifg->ifg_refcnt++;
	ifgm = pf_malloc(sizeof(*ifgm), M_IFGROUP, M_WAITOK | M_ZERO);
	ifgm->ifgm_ifp = x->ifx_ifp;
	TAILQ_INSERT_TAIL(&ifg->ifg_members, ifgm, ifgm_next);
	ifgl = pf_malloc(sizeof(*ifgl), M_IFGROUP, M_WAITOK | M_ZERO);
	ifgl->ifgl_group = ifg;
	TAILQ_INSERT_TAIL(&x->ifx_groups, ifgl, ifgl_next);
	if (created)
		pfi_attach_ifgroup(ifg);
	pfi_group_addmember(name);
}

static void
pf_irix_delgroup(struct pf_irix_ifx *x, const char *name, int detach)
{
	struct ifg_list *ifgl;
	struct ifg_member *ifgm;
	struct ifg_group *ifg;

	TAILQ_FOREACH(ifgl, &x->ifx_groups, ifgl_next)
		if (strcmp(ifgl->ifgl_group->ifg_group, name) == 0)
			break;
	if (ifgl == NULL)
		return;
	ifg = ifgl->ifgl_group;
	TAILQ_REMOVE(&x->ifx_groups, ifgl, ifgl_next);
	pf_free(ifgl, M_IFGROUP, sizeof(*ifgl));
	TAILQ_FOREACH(ifgm, &ifg->ifg_members, ifgm_next)
		if (ifgm->ifgm_ifp == x->ifx_ifp)
			break;
	if (ifgm != NULL) {
		TAILQ_REMOVE(&ifg->ifg_members, ifgm, ifgm_next);
		pf_free(ifgm, M_IFGROUP, sizeof(*ifgm));
	}
	if (detach)
		pfi_group_delmember(name);
	if (--ifg->ifg_refcnt == 0) {
		TAILQ_REMOVE(&ifg_head, ifg, ifg_next);
		if (detach)
			pfi_detach_ifgroup(ifg);
		pf_free(ifg, M_IFGROUP, sizeof(*ifg));
	}
}

/* interface of the IPv4 default route, or NULL */
static struct ifnet *
pf_irix_default_ifp(void)
{
	struct sockaddr_in sin;
	struct rtentry *rt;
	struct ifnet *ifp = NULL;

	bzero(&sin, sizeof(sin));
	sin.sin_family = AF_INET;
	ROUTE_RDLOCK();
	rt = rtalloc1((struct sockaddr *)&sin, 0);
	ROUTE_UNLOCK();
	if (rt != NULL) {
		if (rt->rt_flags & RTF_UP)
			ifp = rt->rt_ifp;
		rtfree(rt);
	}
	return (ifp);
}

/* ====================================================================== */
/* scan: new interfaces are named, grouped and attached to PF */

void
pf_irix_if_scan(void)
{
	struct pf_irix_ifx *x;
	struct ifnet *ifp, *egress;
	int i, n;

	for (i = 1; i <= if_index && i < PF_IRIX_NIF; i++) {
		if ((ifp = ifindex2ifnet[i]) == NULL)
			continue;
		x = &pf_ifx[i];
		if (x->ifx_ifp == ifp && x->ifx_attached)
			continue;
		x->ifx_ifp = ifp;
		n = strlen(ifp->if_name);
		if (n > IFNAMSIZ - 6)
			n = IFNAMSIZ - 6;
		bcopy(ifp->if_name, x->ifx_xname, n);
		pf_snprintf(x->ifx_xname + n, IFNAMSIZ - n, "%d",
		    (int)ifp->if_unit);
		TAILQ_INIT(&x->ifx_groups);
		pf_irix_addgroup(x, IFG_ALL);
		if (ifp->if_flags & IFF_LOOPBACK)
			pf_irix_addgroup(x, "lo");
		pfi_attach_ifnet(ifp);
		x->ifx_attached = 1;
	}
	/* egress follows the default route */
	egress = pf_irix_default_ifp();
	if (egress != pf_irix_egress) {
		if (pf_irix_egress != NULL &&
		    (x = pf_irix_ifx(pf_irix_egress)) != NULL && x->ifx_attached)
			pf_irix_delgroup(x, IFG_EGRESS, 1);
		if (egress != NULL &&
		    (x = pf_irix_ifx(egress)) != NULL && x->ifx_attached)
			pf_irix_addgroup(x, IFG_EGRESS);
		pf_irix_egress = egress;
	}
	pf_irix_wrap_outputs();
}

/* periodic rescan, run by pftask */
static struct timeout	pf_irix_scan_to;

static void
pf_irix_scan_tick(void *arg)
{
	pf_irix_if_scan();
	timeout_add_sec(&pf_irix_scan_to, 30);
}

int
pf_irix_if_init(void)
{
	bzero(pf_ifx, sizeof(pf_ifx));
	pf_irix_egress = NULL;
	pf_irix_if_scan();
	timeout_set(&pf_irix_scan_to, pf_irix_scan_tick, NULL);
	timeout_add_sec(&pf_irix_scan_to, 30);
	return (0);
}

/* unload: PF is detached from the hooks; give interfaces back */
void
pf_irix_if_fini(void)
{
	struct pf_irix_ifx *x;
	struct ifg_list *ifgl;
	int i;

	timeout_del(&pf_irix_scan_to);
	for (i = 1; i < PF_IRIX_NIF; i++) {
		x = &pf_ifx[i];
		if (x->ifx_ifp == NULL)
			continue;
		if (x->ifx_attached)
			pfi_detach_ifnet(x->ifx_ifp);
		while ((ifgl = TAILQ_FIRST(&x->ifx_groups)) != NULL)
			pf_irix_delgroup(x, ifgl->ifgl_group->ifg_group,
			    x->ifx_attached);
		x->ifx_attached = 0;
		x->ifx_ifp = NULL;
	}
	pf_irix_egress = NULL;
}
