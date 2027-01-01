/*
 * IRIX port of PF, user side: libc functions pfctl needs and IRIX 6.5
 * lacks (those OpenBSD writes portably are compiled from upstream/).
 */
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/ioctl.h>
#include <sys/sockio.h>
#include <sys/sysmp.h>
#include <sys/sysctl.h>
#include <sys/times.h>
#include <net/if.h>
#include <net/if_dl.h>
#include <netinet/in.h>
#include <netinet/in6_var.h>
#include <errno.h>
#include <grp.h>
#include <pwd.h>
#include <fcntl.h>
#include <netdb.h>
#include <ifaddrs.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <pf_compat_user.h>
#include <pf_pfctl_const.h>
#include <time.h>

char *__progname = "pfctl";

/*
 * vasprintf: IRIX vsnprintf(NULL, 0) returns -1, and a truncated
 * vsnprintf returns the bytes written: grow until it fits.
 */
int
vasprintf(char **ret, const char *fmt, va_list ap)
{
	size_t size = 128;
	char *buf = NULL, *nbuf;
	va_list aq;
	int n;

	for (;;) {
		if ((nbuf = realloc(buf, size)) == NULL) {
			free(buf);
			*ret = NULL;
			return (-1);
		}
		buf = nbuf;
		va_copy(aq, ap);
		n = vsnprintf(buf, size, fmt, aq);
		va_end(aq);
		if (n >= 0 && (size_t)n < size - 1)
			break;
		if (size >= 64 * 1024 * 1024) {
			free(buf);
			*ret = NULL;
			errno = ENOMEM;
			return (-1);
		}
		size *= 2;
	}
	*ret = buf;
	return (n);
}

int
asprintf(char **ret, const char *fmt, ...)
{
	va_list ap;
	int n;

	va_start(ap, fmt);
	n = vasprintf(ret, fmt, ap);
	va_end(ap);
	return (n);
}

/* arc4random: /dev/urandom (IRIX has no getentropy) */
void
arc4random_buf(void *p, size_t n)
{
	static int fd = -1;
	char *cp = p;
	ssize_t r;

	if (fd == -1 && (fd = open("/dev/urandom", O_RDONLY)) == -1) {
		perror("pfctl: /dev/urandom");
		abort();
	}
	while (n > 0) {
		if ((r = read(fd, cp, n)) <= 0) {
			if (r == -1 && errno == EINTR)
				continue;
			perror("pfctl: /dev/urandom");
			abort();
		}
		cp += r;
		n -= r;
	}
}

u_int32_t
arc4random(void)
{
	u_int32_t v;

	arc4random_buf(&v, sizeof(v));
	return (v);
}

u_int32_t
arc4random_uniform(u_int32_t upper)
{
	u_int32_t r, min;

	if (upper < 2)
		return (0);
	min = -upper % upper;
	do
		r = arc4random();
	while (r < min);
	return (r % upper);
}

void
explicit_bzero(void *p, size_t n)
{
	volatile char *vp = p;

	while (n-- > 0)
		*vp++ = 0;
}

/* the two sysctls of pfctl_init_options() */
int
pf_irix_sysctl(const int *mib, u_int len, void *old, size_t *oldlen,
    void *new, size_t newlen)
{
	struct rminfo rmi;
	int mcl = 4096;		/* NMBCLUSTERS of the module */
	u_int64_t mem;

	/* lookup_rtable(): routing table 0 exists, no other */
	if (len == 6 && mib[0] == CTL_NET && mib[4] == NET_RT_TABLE &&
	    old != NULL && oldlen != NULL) {
		if (mib[5] != 0) {
			errno = ENOENT;
			return (-1);
		}
		memset(old, 0, *oldlen);
		return (0);
	}
	if (len != 2 || new != NULL || old == NULL || oldlen == NULL) {
		errno = EOPNOTSUPP;
		return (-1);
	}
	if (mib[0] == CTL_KERN && mib[1] == KERN_MAXCLUSTERS &&
	    *oldlen == sizeof(int)) {
		memcpy(old, &mcl, sizeof(mcl));
		return (0);
	}
	if (mib[0] == CTL_HW && mib[1] == HW_PHYSMEM64 &&
	    *oldlen == sizeof(u_int64_t)) {
		if (sysmp(MP_SAGET, MPSA_RMINFO, &rmi, sizeof(rmi)) == -1)
			return (-1);
		mem = (u_int64_t)rmi.physmem * getpagesize();
		memcpy(old, &mem, sizeof(mem));
		return (0);
	}
	errno = EOPNOTSUPP;
	return (-1);
}

/*
 * getifaddrs.  IRIX SIOCGIFCONF gives one IPv4 address per interface
 * and SIOCGIFCONF6 one IPv6 address: every address comes from the alias
 * enumerations SIOCLIFADDR (IPv4) and SIOCLIFADDR6 (IPv6) instead.
 * The family must be set in ifra_addr; the cookie returned is the next
 * one to ask, -1 after the last.  Interfaces from if_nameindex(), one
 * AF_LINK entry each (sdl_index set: pfctl keys interfaces on it).
 * pfctl uses ifa_name, ifa_flags, ifa_addr, ifa_netmask, ifa_broadaddr.
 */
static struct sockaddr *
pf_sadup(const struct sockaddr *sa, int af)
{
	struct sockaddr_storage *ss;

	if ((ss = calloc(1, sizeof(*ss))) == NULL)
		return (NULL);
	memcpy(ss, sa, af == AF_INET6 ? sizeof(struct sockaddr_in6) :
	    sizeof(struct sockaddr_in));
	((struct sockaddr *)ss)->sa_family = af;
	return ((struct sockaddr *)ss);
}

static int
pf_ifa_add(struct ifaddrs ***tail, const char *name, u_int flags, int af,
    u_int idx, const struct sockaddr *addr, const struct sockaddr *mask,
    const struct sockaddr *dst)
{
	struct ifaddrs *ifa;

	if ((ifa = calloc(1, sizeof(*ifa))) == NULL)
		return (-1);
	**tail = ifa;
	*tail = &ifa->ifa_next;
	if ((ifa->ifa_name = strdup(name)) == NULL)
		return (-1);
	ifa->ifa_flags = flags;
	if (af == AF_LINK) {
		struct sockaddr_dl *sdl = calloc(1, sizeof(*sdl));

		if (sdl == NULL)
			return (-1);
		sdl->sdl_family = AF_LINK;
		sdl->sdl_index = idx;
		ifa->ifa_addr = (struct sockaddr *)sdl;
		return (0);
	}
	if ((ifa->ifa_addr = pf_sadup(addr, af)) == NULL ||
	    (mask != NULL && (ifa->ifa_netmask = pf_sadup(mask, af)) == NULL) ||
	    (dst != NULL && (ifa->ifa_dstaddr = pf_sadup(dst, af)) == NULL))
		return (-1);
	return (0);
}

static int
pf_ifa_inet(int s, struct ifaddrs ***tail, const char *name, u_int flags)
{
	struct ifaliasreq q;
	struct ifreq r, m, b;
	int cookie = 0, n = 0;

	while (cookie != -1 && n < 256) {
		memset(&q, 0, sizeof(q));
		strncpy(q.ifra_name, name, IFNAMSIZ);
		q.ifra_addr.sa_family = AF_INET;
		q.cookie = cookie;
		/* the answer ending the list (cookie -1) is empty */
		if (ioctl(s, SIOCLIFADDR, &q) == -1 ||
		    q.ifra_addr.sa_family != AF_INET || q.cookie == -1)
			break;
		if (pf_ifa_add(tail, name, flags, AF_INET, 0, &q.ifra_addr,
		    &q.ifra_mask, (flags & (IFF_BROADCAST | IFF_POINTOPOINT)) ?
		    &q.ifra_broadaddr : NULL) == -1)
			return (-1);
		n++;
		cookie = q.cookie;
	}
	if (n > 0)
		return (0);
	/* no alias enumeration: the primary address */
	memset(&r, 0, sizeof(r));
	strncpy(r.ifr_name, name, IFNAMSIZ);
	if (ioctl(s, SIOCGIFADDR, &r) == -1 || r.ifr_addr.sa_family != AF_INET)
		return (0);
	m = b = r;
	if (ioctl(s, SIOCGIFNETMASK, &m) == -1)
		memset(&m.ifr_addr, 0, sizeof(m.ifr_addr));
	if (!(flags & IFF_BROADCAST) || ioctl(s, SIOCGIFBRDADDR, &b) == -1)
		memset(&b.ifr_addr, 0, sizeof(b.ifr_addr));
	return (pf_ifa_add(tail, name, flags, AF_INET, 0, &r.ifr_addr,
	    &m.ifr_addr, (flags & IFF_BROADCAST) ? &b.ifr_addr : NULL));
}

static int
pf_ifa_inet6(int s6, struct ifaddrs ***tail, const char *name, u_int flags,
    u_int idx)
{
	struct in6_aliasreq q;
	struct sockaddr_in6 a, m;
	int cookie = 0, n = 0;

	while (s6 != -1 && cookie != -1 && n < 256) {
		memset(&q, 0, sizeof(q));
		strncpy(q.ifra_name, name, IFNAMSIZ);
		q.ifra_addr.sin6_family = AF_INET6;
		q.ifra_cookie = cookie;
		/* the answer ending the list (cookie -1) is empty */
		if (ioctl(s6, SIOCLIFADDR6, &q) == -1 ||
		    q.ifra_addr.sin6_family != AF_INET6 || q.ifra_cookie == -1)
			break;
		a = q.ifra_addr;
		if (IN6_IS_ADDR_LINKLOCAL(&a.sin6_addr) && a.sin6_scope_id == 0)
			a.sin6_scope_id = idx;
		/* ifra_mask is a sockaddr_in6_new: same place for the address */
		memset(&m, 0, sizeof(m));
		m.sin6_family = AF_INET6;
		memcpy(&m.sin6_addr, &q.ifra_mask.sin6_addr, sizeof(m.sin6_addr));
		if (pf_ifa_add(tail, name, flags, AF_INET6, 0,
		    (struct sockaddr *)&a, (struct sockaddr *)&m, NULL) == -1)
			return (-1);
		n++;
		cookie = q.ifra_cookie;
	}
	return (0);
}

int
getifaddrs(struct ifaddrs **res)
{
	struct if_nameindex *ni, *p;
	struct ifaddrs *head = NULL, **tail = &head;
	struct ifreq fr;
	u_int flags;
	int s, s6;

	if ((ni = if_nameindex()) == NULL)
		return (-1);
	if ((s = socket(AF_INET, SOCK_DGRAM, 0)) == -1) {
		if_freenameindex(ni);
		return (-1);
	}
	s6 = socket(AF_INET6, SOCK_DGRAM, 0);
	for (p = ni; p->if_index != 0 && p->if_name != NULL; p++) {
		memset(&fr, 0, sizeof(fr));
		strncpy(fr.ifr_name, p->if_name, IFNAMSIZ);
		flags = ioctl(s, SIOCGIFFLAGS, &fr) == 0 ?
		    (fr.ifr_flags & 0xffff) : 0;
		if (pf_ifa_add(&tail, p->if_name, flags, AF_LINK, p->if_index,
		    NULL, NULL, NULL) == -1 ||
		    pf_ifa_inet(s, &tail, p->if_name, flags) == -1 ||
		    pf_ifa_inet6(s6, &tail, p->if_name, flags,
		    p->if_index) == -1) {
			if_freenameindex(ni);
			close(s);
			if (s6 != -1)
				close(s6);
			freeifaddrs(head);
			return (-1);
		}
	}
	if_freenameindex(ni);
	close(s);
	if (s6 != -1)
		close(s6);
	*res = head;
	return (0);
}

void
freeifaddrs(struct ifaddrs *ifa)
{
	struct ifaddrs *n;

	for (; ifa != NULL; ifa = n) {
		n = ifa->ifa_next;
		free(ifa->ifa_name);
		free(ifa->ifa_addr);
		free(ifa->ifa_netmask);
		free(ifa->ifa_dstaddr);
		free(ifa);
	}
}

/* fgetln: the line stays valid until the next call (pfctl_osfp.c) */
char *
fgetln(FILE *fp, size_t *len)
{
	static char *buf;
	static size_t size;
	size_t n = 0;
	int c;

	while ((c = getc(fp)) != EOF) {
		if (n + 1 >= size) {
			size_t ns = size ? size * 2 : 256;
			char *nb = realloc(buf, ns);

			if (nb == NULL)
				return (NULL);
			buf = nb;
			size = ns;
		}
		buf[n++] = c;
		if (c == '\n')
			break;
	}
	if (n == 0)
		return (NULL);
	*len = n;
	return (buf);
}

int
pf_irix_ifgmemb(int s, int cmd, void *arg)
{
	errno = ENOTTY;		/* IRIX has no interface groups */
	return (-1);
}

/* CLOCK_BOOTTIME: times() counts ticks since boot (32 bits: unsigned) */
#undef clock_gettime
int
pf_irix_clock_gettime(clockid_t id, struct timespec *ts)
{
	struct tms t;
	unsigned long ticks, hz;

	if (id != CLOCK_BOOTTIME)
		return (clock_gettime(id, ts));
	ticks = (u_int32_t)times(&t);
	hz = sysconf(_SC_CLK_TCK);
	ts->tv_sec = ticks / hz;
	ts->tv_nsec = (ticks % hz) * (1000000000 / hz);
	return (0);
}

void
freezero(void *p, size_t n)
{
	if (p == NULL)
		return;
	explicit_bzero(p, n);
	free(p);
}

/* OpenBSD pwcache(3): 0 on success, -1 if the name is unknown */
int
uid_from_user(const char *name, uid_t *uid)
{
	struct passwd *pw;

	if ((pw = getpwnam(name)) == NULL)
		return (-1);
	*uid = pw->pw_uid;
	return (0);
}

int
gid_from_group(const char *name, gid_t *gid)
{
	struct group *gr;

	if ((gr = getgrnam(name)) == NULL)
		return (-1);
	*gid = gr->gr_gid;
	return (0);
}

/*
 * getprotobyname() with OpenBSD's names as a fallback: the IRIX
 * /etc/protocols calls 58 "ipv6-icmp" with the alias "ICMP6" (case
 * matters), so "proto icmp6", the usual spelling of pf.conf, was unknown.
 * Only names IRIX does not know are looked up here.
 */
struct protoent *
pf_irix_getprotobyname(const char *name)
{
	static const struct { const char *n; int p; } obsd[] = {
		{ "icmp6", 58 }, { "ipv6-icmp", 58 }, { "ipv6", 41 },
		{ "gre", 47 }, { "esp", 50 }, { "ah", 51 }, { "ospf", 89 },
		{ "pim", 103 }, { "carp", 112 }, { "vrrp", 112 },
		{ "sctp", 132 }, { "pfsync", 240 }
	};
	static struct protoent pe;
	static char *noalias[] = { NULL };
	struct protoent *p;
	size_t i;

	if ((p = getprotobyname(name)) != NULL)
		return (p);
	for (i = 0; i < sizeof(obsd) / sizeof(obsd[0]); i++)
		if (strcmp(name, obsd[i].n) == 0) {
			pe.p_name = (char *)obsd[i].n;
			pe.p_aliases = noalias;
			pe.p_proto = obsd[i].p;
			return (&pe);
		}
	return (NULL);
}
