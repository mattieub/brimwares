/* IRIX port of PF: no divert sockets on IRIX (divert-to is refused). */
#ifndef _PF_IRIX_NETINET_IP_DIVERT_H_
#define _PF_IRIX_NETINET_IP_DIVERT_H_
struct mbuf;
void	pf_irix_divert_packet(struct mbuf *, int, u_int16_t);
#define divert_packet(m, dir, port)	pf_irix_divert_packet((m), (dir), (port))
#define divert6_packet(m, dir, port)	pf_irix_divert_packet((m), (dir), (port))
#endif
