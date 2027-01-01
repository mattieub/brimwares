/* IRIX port of PF, user side: struct timeout as the module has it */
#ifndef _PF_IRIX_TIMEOUT_H_
#define _PF_IRIX_TIMEOUT_H_
#include <sys/queue.h>
struct timeout {
	TAILQ_ENTRY(timeout)	 to_list;
	struct timeout		*to_allnext;
	void			(*to_func)(void *);
	void			*to_arg;
	int			 to_id;
	volatile int		 to_flags;
	unsigned int		 to_gen;
};
#endif
