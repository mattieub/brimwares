/*
 * IRIX port of PF: OpenBSD's ioctl encoding, shared by the module and
 * pfctl.  IRIX <sys/ioccom.h> keeps 8 bits of argument size
 * (IOCPARM_MASK 0xff) and PF's structures are kilobytes long: the sizes
 * would be truncated and DIOC* numbers could collide.  OpenBSD keeps 13
 * bits; the direction bits are the same on both systems.  IRIX's header
 * is read first so that a later #include of it changes nothing.
 * Commands are unsigned long as on OpenBSD: a driver gets an int and
 * must widen it with (u_long)(u_int)cmd.
 */
#ifndef _PF_IOCCOM_H_
#define _PF_IOCCOM_H_
#include <sys/ioccom.h>

#undef IOCPARM_MASK
#undef IOC_VOID
#undef IOC_OUT
#undef IOC_IN
#undef IOC_INOUT
#undef _IOC
#undef _IO
#undef _IOR
#undef _IOW
#undef _IOWR
#undef _IORN
#undef _IOWN

#define IOCPARM_MASK	0x1fff
#define IOCPARM_LEN(x)	(((x) >> 16) & IOCPARM_MASK)
#define IOCBASECMD(x)	((x) & ~(IOCPARM_MASK << 16))
#define IOCGROUP(x)	(((x) >> 8) & 0xff)
#define IOC_VOID	0x20000000UL
#define IOC_OUT		0x40000000UL
#define IOC_IN		0x80000000UL
#define IOC_INOUT	(IOC_IN | IOC_OUT)
#define IOC_DIRMASK	0xe0000000UL
#define _IOC(inout, group, num, len) ((unsigned long) \
	((inout) | (((len) & IOCPARM_MASK) << 16) | ((group) << 8) | (num)))
#define _IO(g, n)	_IOC(IOC_VOID, (g), (n), 0)
#define _IOR(g, n, t)	_IOC(IOC_OUT, (g), (n), sizeof(t))
#define _IOW(g, n, t)	_IOC(IOC_IN, (g), (n), sizeof(t))
#define _IOWR(g, n, t)	_IOC(IOC_INOUT, (g), (n), sizeof(t))
#endif /* _PF_IOCCOM_H_ */
