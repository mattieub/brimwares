/*
 * pf_irix_mbuf.c: OpenBSD mbuf services on IRIX mbufs.
 *
 * IRIX mbufs have no packet header (m_pkthdr) and no data pointer
 * (data at m_off from the mbuf); clusters may be shared between chains
 * (m_copy takes a reference), and "extended" mbufs (M_EXTENDED) must not
 * be handed to anything but m_free/m_freem: the hooks never give those to
 * PF.
 *
 * Packet header: PF_PKTHDR(m) finds the header kept aside for m in a
 * small table.  Entries belong to the thread that created them and are
 * released by the hook when pf_test() returns (pf_irix_pkthdr_release),
 * or when the packet is handed to pf_irix_ip_send() and friends.  The
 * length is recomputed from the chain on each access, so it is always
 * right even after m_adj()/m_cat(), which do not maintain any header on
 * IRIX.
 */
#include <sys/types.h>
#include <sys/param.h>
#include <sys/systm.h>
#include <sys/errno.h>
#include <sys/mbuf.h>
#include <sys/sema.h>
#include <sys/kthread.h>

#include <sys/mutex.h>
#include <sys/malloc.h>
#include <pf_irix_net.h>
#include <pf_irix.h>

/* ====================================================================== */
/* the packet headers kept aside */

#define PF_IRIX_NHDR	64		/* packets PF works on at once */

struct pf_irix_hdrslot {
	struct mbuf		*hs_m;		/* NULL: free */
	void			*hs_owner;	/* creating thread */
	struct m_tag		*hs_tags;
	struct pf_irix_pkthdr	 hs_h;
};

static struct pf_irix_hdrslot	pf_hdrs[PF_IRIX_NHDR];
static int			pf_hdr_hiwat;	/* slots [0, hiwat) may be used */
static lock_t			pf_hdr_lock;
static struct pf_irix_pkthdr	pf_hdr_scratch;	/* table full */
unsigned long			pf_irix_hdr_overflow;
unsigned long			pf_irix_ro_fail;	/* write into a shared head */

static void
pf_hdr_free_tags(struct pf_irix_hdrslot *hs)
{
	struct m_tag *t, *n;

	for (t = hs->hs_tags; t != NULL; t = n) {
		n = t->m_tag_next;
		pf_free(t, M_PF, 0);
	}
	hs->hs_tags = NULL;
}

/* pf_hdr_lock held */
static struct pf_irix_hdrslot *
pf_hdr_find(struct mbuf *m)
{
	int i;

	for (i = 0; i < pf_hdr_hiwat; i++)
		if (pf_hdrs[i].hs_m == m)
			return (&pf_hdrs[i]);
	return (NULL);
}

struct pf_irix_pkthdr *
pf_irix_pkthdr(struct mbuf *m)
{
	struct pf_irix_hdrslot *hs;
	struct pf_irix_pkthdr *h;
	int i, s;

	s = mutex_spinlock(&pf_hdr_lock);
	if ((hs = pf_hdr_find(m)) == NULL) {
		for (i = 0; i < PF_IRIX_NHDR; i++)
			if (pf_hdrs[i].hs_m == NULL)
				break;
		if (i == PF_IRIX_NHDR) {
			/* cannot happen with PF_IRIX_NHDR threads in PF */
			pf_irix_hdr_overflow++;
			mutex_spinunlock(&pf_hdr_lock, s);
			bzero(&pf_hdr_scratch, sizeof(pf_hdr_scratch));
			pf_hdr_scratch.len = m_length(m);
			return (&pf_hdr_scratch);
		}
		hs = &pf_hdrs[i];
		if (i >= pf_hdr_hiwat)
			pf_hdr_hiwat = i + 1;
		bzero(&hs->hs_h, sizeof(hs->hs_h));
		hs->hs_m = m;
		hs->hs_owner = curthreadp;
		hs->hs_tags = NULL;
	}
	h = &hs->hs_h;
	mutex_spinunlock(&pf_hdr_lock, s);
	h->len = m_length(m);
	return (h);
}

/*
 * The hook starts PF on m: a fresh header, with the checksum state of
 * the direction (in: M_CKSUMMED = verified; out: M_CKSUMMED = done by the
 * card, so PF must not fix sums up).
 */
struct pf_irix_pkthdr *
pf_irix_pkthdr_begin(struct mbuf *m, int dir, u_int ifidx)
{
	struct pf_irix_pkthdr *h = pf_irix_pkthdr(m);

	h->ph_ifidx = ifidx;
	h->csum_flags = 0;
	if (m->m_flags & M_CKSUMMED)
		h->csum_flags = dir == PF_IRIX_IN ?
		    (M_TCP_CSUM_IN_OK | M_UDP_CSUM_IN_OK) :
		    (M_TCP_CSUM_OUT | M_UDP_CSUM_OUT);
	return (h);
}

/* copy of the header of m, then forget it (NULL m: nothing) */
int
pf_irix_pkthdr_take(struct mbuf *m, struct pf_irix_pkthdr *out)
{
	struct pf_irix_hdrslot *hs;
	int s, found = 0;

	s = mutex_spinlock(&pf_hdr_lock);
	if (m != NULL && (hs = pf_hdr_find(m)) != NULL) {
		if (out != NULL)
			*out = hs->hs_h;
		pf_hdr_free_tags(hs);
		hs->hs_m = NULL;
		hs->hs_owner = NULL;
		found = 1;
	}
	mutex_spinunlock(&pf_hdr_lock, s);
	return (found);
}

/* the hook is done: forget every header the current thread created */
void
pf_irix_pkthdr_release(void)
{
	void *me = curthreadp;
	int i, s;

	s = mutex_spinlock(&pf_hdr_lock);
	for (i = 0; i < pf_hdr_hiwat; i++)
		if (pf_hdrs[i].hs_m != NULL && pf_hdrs[i].hs_owner == me) {
			pf_hdr_free_tags(&pf_hdrs[i]);
			pf_hdrs[i].hs_m = NULL;
			pf_hdrs[i].hs_owner = NULL;
		}
	while (pf_hdr_hiwat > 0 && pf_hdrs[pf_hdr_hiwat - 1].hs_m == NULL)
		pf_hdr_hiwat--;
	mutex_spinunlock(&pf_hdr_lock, s);
}

/* PF replaced the head of a chain: the header follows */
static void
pf_hdr_move(struct mbuf *from, struct mbuf *to)
{
	struct pf_irix_hdrslot *hs;
	int s;

	if (from == to || from == NULL || to == NULL)
		return;
	s = mutex_spinlock(&pf_hdr_lock);
	if ((hs = pf_hdr_find(from)) != NULL)
		hs->hs_m = to;
	mutex_spinunlock(&pf_hdr_lock, s);
}

/* mbuf tags: on the side header */
struct m_tag *
pf_m_tag_get(int type, int len, int wait)
{
	struct m_tag *t;

	t = pf_malloc(sizeof(*t) + len, M_PF,
	    (wait == M_WAITOK ? M_WAITOK : M_NOWAIT) | M_ZERO);
	if (t == NULL)
		return (NULL);
	t->m_tag_id = (u_int16_t)type;
	t->m_tag_len = (u_int16_t)len;
	return (t);
}

struct m_tag *
pf_m_tag_find(struct mbuf *m, int type, struct m_tag *prev)
{
	struct pf_irix_hdrslot *hs;
	struct m_tag *t = NULL;
	int s;

	s = mutex_spinlock(&pf_hdr_lock);
	if ((hs = pf_hdr_find(m)) != NULL) {
		t = prev != NULL ? prev->m_tag_next : hs->hs_tags;
		for (; t != NULL; t = t->m_tag_next)
			if (t->m_tag_id == type)
				break;
	}
	mutex_spinunlock(&pf_hdr_lock, s);
	return (t);
}

void
pf_m_tag_prepend(struct mbuf *m, struct m_tag *t)
{
	struct pf_irix_hdrslot *hs;
	int s;

	(void)pf_irix_pkthdr(m);	/* make sure m has a header */
	s = mutex_spinlock(&pf_hdr_lock);
	if ((hs = pf_hdr_find(m)) != NULL) {
		t->m_tag_next = hs->hs_tags;
		hs->hs_tags = t;
		t = NULL;
	}
	mutex_spinunlock(&pf_hdr_lock, s);
	if (t != NULL)			/* table full: drop the tag */
		pf_free(t, M_PF, 0);
}

void
pf_m_tag_delete(struct mbuf *m, struct m_tag *t)
{
	struct pf_irix_hdrslot *hs;
	struct m_tag **pp;
	int s;

	s = mutex_spinlock(&pf_hdr_lock);
	if ((hs = pf_hdr_find(m)) != NULL)
		for (pp = &hs->hs_tags; *pp != NULL; pp = &(*pp)->m_tag_next)
			if (*pp == t) {
				*pp = t->m_tag_next;
				break;
			}
	mutex_spinunlock(&pf_hdr_lock, s);
	pf_free(t, M_PF, 0);
}

/* ====================================================================== */
/* IRIX mbuf helpers */

/* data area of a cluster mbuf may be shared with another chain */
static int
pf_m_readonly(struct mbuf *m)
{
	if (!M_HASCL(m))
		return (0);
	if (m->m_flags & (M_SHARED | M_LOANED | M_EXTENDED))
		return (1);
	return (m->m_u.m_us.mu_refp != NULL && *m->m_u.m_us.mu_refp > 1);
}

/* a private copy of one mbuf (cluster if needed), same data, no chain */
static struct mbuf *
pf_m_private(struct mbuf *m, int wait)
{
	struct mbuf *n;

	n = m->m_len > MLEN ? m_vget(wait, m->m_len, m->m_type) :
	    m_get(wait, m->m_type);
	if (n == NULL)
		return (NULL);
	if (!M_HASCL(n))
		n->m_off = MMINOFF;
	n->m_len = m->m_len;
	n->m_flags |= m->m_flags & (M_COPYFLAGS | PF_IRIX_M_GENERATED);
	bcopy(mtod(m, caddr_t), mtod(n, caddr_t), m->m_len);
	return (n);
}

/*
 * Make bytes [off, off + len) of the chain writable: shared clusters
 * there are replaced by private copies.  Returns 0 or ENOBUFS.
 */
int
pf_m_makewritable(struct mbuf **m0, int off, int len)
{
	struct mbuf **mp, *m, *n;
	struct mbuf *head = *m0;

	for (mp = m0; (m = *mp) != NULL && len > 0; mp = &m->m_next) {
		if (off >= m->m_len) {
			off -= m->m_len;
			continue;
		}
		if (pf_m_readonly(m)) {
			if ((n = pf_m_private(m, M_DONTWAIT)) == NULL)
				return (ENOBUFS);
			n->m_next = m->m_next;
			m->m_next = NULL;
			*mp = n;
			m_free(m);
			m = n;
		}
		len -= m->m_len - off;
		off = 0;
	}
	if (*m0 != head)
		pf_hdr_move(head, *m0);
	return (0);
}

/*
 * The hooks call this before pf_test(): a shared first mbuf (cluster
 * referenced by another chain, e.g. a socket buffer) is replaced by a
 * private copy, so that PF may write the headers in place.
 */
struct mbuf *
pf_irix_m_head_private(struct mbuf *m)
{
	struct mbuf *n;

	if (!pf_m_readonly(m))
		return (m);
	if ((n = pf_m_private(m, M_DONTWAIT)) == NULL)
		return (NULL);
	n->m_next = m->m_next;
	n->m_act = m->m_act;
	m->m_next = NULL;
	m_free(m);
	return (n);
}

/* OpenBSD m_copydata(): copy out, the chain must be long enough */
void
pf_m_copydata(struct mbuf *m, int off, int len, void *vp)
{
	caddr_t cp = vp;
	unsigned int count;

	while (off > 0 && m != NULL) {
		if (off < m->m_len)
			break;
		off -= m->m_len;
		m = m->m_next;
	}
	while (len > 0) {
		if (m == NULL)
			panic("pf: m_copydata: chain too short");
		count = m->m_len - off;
		if (count > (unsigned)len)
			count = len;
		bcopy(mtod(m, caddr_t) + off, cp, count);
		len -= count;
		cp += count;
		off = 0;
		m = m->m_next;
	}
}

/*
 * OpenBSD m_copyback(): copy in at off, extending the chain if needed.
 * Shared clusters are copied first.  Returns 0 or ENOBUFS.
 */
int
pf_m_copyback(struct mbuf *m0, int off, int len, const void *vp, int wait)
{
	const char *cp = vp;
	struct mbuf *m = m0, *n;
	int mlen, totlen = 0, tlen;

	if (m0 == NULL)
		return (0);
	/*
	 * The head is never shared: the hooks make it private before
	 * pf_test() (pf_irix_m_head_private).  Shared clusters further down
	 * the chain are replaced by private copies.
	 */
	if (pf_m_readonly(m0) && off < m0->m_len) {
		pf_irix_ro_fail++;
		return (ENOBUFS);
	}
	if (m0->m_next != NULL && off + len > m0->m_len) {
		int e, skip = off > m0->m_len ? off - m0->m_len : 0;
		int in0 = off < m0->m_len ? m0->m_len - off : 0;

		e = pf_m_makewritable(&m0->m_next, skip, len - in0);
		if (e)
			return (e);
	}
	while (off > (mlen = m->m_len)) {
		off -= mlen;
		totlen += mlen;
		if (m->m_next == NULL) {
			/* extend with zeroes up to off */
			n = m_getclr(wait == M_WAITOK ? M_WAIT : M_DONTWAIT,
			    m->m_type);
			if (n == NULL)
				return (ENOBUFS);
			n->m_off = MMINOFF;
			n->m_len = MIN(MLEN, len + off);
			m->m_next = n;
		}
		m = m->m_next;
	}
	while (len > 0) {
		mlen = m->m_len - off;
		if (mlen < 0)
			mlen = 0;
		tlen = MIN(mlen, len);
		if (tlen > 0)
			bcopy(cp, mtod(m, caddr_t) + off, tlen);
		cp += tlen;
		len -= tlen;
		mlen = tlen + off;
		off = 0;
		totlen += mlen;
		if (len == 0)
			break;
		if (m->m_next == NULL) {
			/* room left in a plain mbuf? */
			if (!M_HASCL(m) && m->m_off + m->m_len < MMAXOFF) {
				tlen = MIN(MMAXOFF - (m->m_off + m->m_len), len);
				bcopy(cp, mtod(m, caddr_t) + m->m_len, tlen);
				m->m_len += tlen;
				cp += tlen;
				len -= tlen;
				continue;
			}
			n = m_get(wait == M_WAITOK ? M_WAIT : M_DONTWAIT,
			    m->m_type);
			if (n == NULL)
				return (ENOBUFS);
			n->m_off = MMINOFF;
			n->m_len = MIN(MLEN, len);
			m->m_next = n;
		}
		m = m->m_next;
	}
	return (0);
}

/* OpenBSD m_getptr(): mbuf and offset in it of byte loc */
struct mbuf *
pf_m_getptr(struct mbuf *m, int loc, int *off)
{
	while (loc >= 0) {
		if (m->m_len > loc) {
			*off = loc;
			return (m);
		}
		loc -= m->m_len;
		if (m->m_next == NULL) {
			if (loc == 0) {
				*off = m->m_len;	/* just past the end */
				return (m);
			}
			return (NULL);
		}
		m = m->m_next;
	}
	return (NULL);
}

/*
 * OpenBSD m_split(): cut the chain after len0 bytes, return the tail
 * (NULL and the chain untouched on failure).
 */
struct mbuf *
pf_m_split(struct mbuf *m0, int len0, int wait)
{
	struct mbuf *m, *n;
	int len = len0, remain;

	for (m = m0; m != NULL && len > m->m_len; m = m->m_next)
		len -= m->m_len;
	if (m == NULL)
		return (NULL);
	remain = m->m_len - len;
	if (remain == 0) {
		n = m->m_next;
		m->m_next = NULL;
		if (n == NULL)
			n = m_get(wait == M_WAITOK ? M_WAIT : M_DONTWAIT,
			    m0->m_type);	/* empty tail, as OpenBSD */
		if (n != NULL && n->m_len == 0)
			n->m_off = MMINOFF;
		return (n);
	}
	/* the tail of m goes into a new mbuf: shared cluster or copy */
	if (M_HASCL(m)) {
		n = m_copy(m, len, remain);
		if (n == NULL)
			return (NULL);
	} else {
		n = m_get(wait == M_WAITOK ? M_WAIT : M_DONTWAIT, m->m_type);
		if (n == NULL)
			return (NULL);
		n->m_off = MMINOFF;
		bcopy(mtod(m, caddr_t) + len, mtod(n, caddr_t), remain);
		n->m_len = remain;
	}
	/* n may be a chain of one: link the rest of the original chain */
	{
		struct mbuf *t = n;

		while (t->m_next != NULL)
			t = t->m_next;
		t->m_next = m->m_next;
	}
	m->m_len = len;
	m->m_next = NULL;
	return (n);
}

/*
 * OpenBSD's m_copym() from offset 0 copies the packet header: the copy
 * keeps the interface of m (ph_ifidx). Its only user in PF is
 * pf_send_icmp(), which gives the copy to icmp_error()/icmp6_error(): on
 * IRIX they need that interface (pf_irix_icmp_error).
 */
struct mbuf *
pf_m_copym(struct mbuf *m, int off, int len, int wait)
{
	struct pf_irix_hdrslot *hs;
	struct mbuf *n;
	u_int ifidx = 0;
	int s;

	n = m_copy(m, off, len == M_COPYALL ? M_COPYALL : len);
	if (n == NULL || off != 0)
		return (n);
	s = mutex_spinlock(&pf_hdr_lock);
	if ((hs = pf_hdr_find(m)) != NULL)
		ifidx = hs->hs_h.ph_ifidx;
	mutex_spinunlock(&pf_hdr_lock, s);
	if (ifidx != 0)
		pf_irix_pkthdr(n)->ph_ifidx = ifidx;
	return (n);
}

/* dup-to and route-to copies: only read afterwards */
struct mbuf *
pf_m_dup_pkt(struct mbuf *m, unsigned int adj, int wait)
{
	return (m_copy(m, 0, M_COPYALL));
}

struct mbuf *
pf_m_gethdr(int wait, int type)
{
	struct mbuf *m;

	m = m_get(wait == M_WAITOK ? M_WAIT : M_DONTWAIT, type);
	if (m != NULL) {
		m->m_off = MMINOFF;
		m->m_len = 0;
	}
	return (m);
}

/* OpenBSD M_PREPEND(): room for plen bytes in front (NULL: freed) */
struct mbuf *
pf_m_prepend(struct mbuf *m, int plen, int how)
{
	struct mbuf *n;

	if (!M_HASCL(m) && m->m_off - MMINOFF >= plen) {
		m->m_off -= plen;
		m->m_len += plen;
		return (m);
	}
	if (plen > MLEN || (n = m_get(how == M_WAITOK ? M_WAIT : M_DONTWAIT,
	    m->m_type)) == NULL) {
		m_freem(m);
		return (NULL);
	}
	n->m_off = MMAXOFF - plen;
	n->m_off &= ~(sizeof(long) - 1);
	if (n->m_off < MMINOFF)
		n->m_off = MMINOFF;
	n->m_len = plen;
	n->m_flags |= m->m_flags & (M_COPYFLAGS | PF_IRIX_M_GENERATED);
	n->m_next = m;
	pf_hdr_move(m, n);
	return (n);
}

void
pf_m_calchdrlen(struct mbuf *m)
{
	/* the side header computes its length on each access */
}

struct mbuf *
pf_m_removehdr(struct mbuf *m)
{
	/* m is no longer a packet head: forget its side header */
	(void)pf_irix_pkthdr_take(m, NULL);
	return (m);
}

/* ====================================================================== */
/* mbuf lists, through m_act */

void
pf_ml_enqueue(struct mbuf_list *ml, struct mbuf *m)
{
	m->m_act = NULL;
	if (ml->ml_tail == NULL)
		ml->ml_head = m;
	else
		ml->ml_tail->m_act = m;
	ml->ml_tail = m;
	ml->ml_len++;
}

struct mbuf *
pf_ml_dequeue(struct mbuf_list *ml)
{
	struct mbuf *m = ml->ml_head;

	if (m != NULL) {
		ml->ml_head = m->m_act;
		if (ml->ml_head == NULL)
			ml->ml_tail = NULL;
		m->m_act = NULL;
		ml->ml_len--;
	}
	return (m);
}

unsigned int
pf_ml_purge(struct mbuf_list *ml)
{
	struct mbuf *m;
	unsigned int n = 0;

	while ((m = pf_ml_dequeue(ml)) != NULL) {
		(void)pf_irix_pkthdr_take(m, NULL);
		m_freem(m);
		n++;
	}
	return (n);
}

/* ====================================================================== */

void
pf_irix_mbuf_init(void)
{
	spinlock_init(&pf_hdr_lock, "pfhdr");
	bzero(pf_hdrs, sizeof(pf_hdrs));
	pf_hdr_hiwat = 0;
}

void
pf_irix_mbuf_fini(void)
{
	int i;

	for (i = 0; i < PF_IRIX_NHDR; i++)
		if (pf_hdrs[i].hs_m != NULL)
			pf_hdr_free_tags(&pf_hdrs[i]);
	spinlock_destroy(&pf_hdr_lock);
}
