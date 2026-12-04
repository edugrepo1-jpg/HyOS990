/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Millet frozen framework: the hooks called from binder.c, binder_alloc.c and signal.c.
 *
 * HyOS990 (At30c): kept apart from <linux/millet.h> because those files also include the
 * Samsung <linux/freecess.h>, whose LOOPBACK_MSG/MSG_TO_USER/MSG_TO_KERN macros and
 * ADD_UID/DEL_UID/CLEAR_ALL_UID enumerators clash (with other values) with the Millet protocol
 * names of <uapi/linux/millet.h>.
 */
#ifndef _LINUX_MILLET_HOOKS_H
#define _LINUX_MILLET_HOOKS_H

#include <linux/cgroup.h>
#include <linux/freezer.h>
#include <linux/sched.h>
#include <linux/sched/jobctl.h>

/* enum BINDER_STAT of the protocol. */
#define MILLET_BINDER_IN_IDLE		0
#define MILLET_BINDER_IN_BUSY		1
#define MILLET_BINDER_THREAD_IN_BUSY	2
#define MILLET_BINDER_PROC_IN_BUSY	3
#define MILLET_BINDER_IN_TRANSACTION	4

/* Async buffer warning: fewer than 3 messages or 128 KiB left. */
#define MILLET_WARN_AHEAD_MSGS		3
#define MILLET_WARN_AHEAD_SPACE		(1 << 17)

/* Frozen by the legacy freezer, by the cgroup v2 freezer, or on the way into it. */
static inline bool millet_task_frozen(struct task_struct *task)
{
	return freezing(task) || frozen(task) || cgroup_task_frozen(task) ||
	       (READ_ONCE(task->jobctl) & JOBCTL_TRAP_FREEZE);
}

#ifdef CONFIG_MILLET
void millet_binder_trans_hook(struct task_struct *dst, struct task_struct *src,
			      int caller_tid, bool oneway, unsigned int code);
void millet_binder_reply_hook(struct task_struct *dst, struct task_struct *src,
			      int caller_tid, bool oneway, unsigned int code);
void millet_binder_wait4_hook(struct task_struct *dst, struct task_struct *src,
			      int caller_tid, bool oneway, unsigned int code);
void millet_binder_overflow_hook(struct task_struct *dst, struct task_struct *src,
				 int caller_tid, bool oneway, unsigned int code);
void millet_binder_stat_hook(int uid, struct task_struct *tsk, int tid, int pid, int reason);
/* Implemented in binder.c (it owns binder_procs): reports one BINDER_ST message for @uid. */
void millet_query_binder_app_stat(int uid);
void millet_sig_hook(int sig, struct task_struct *killer, struct task_struct *dst);
#else
static inline void millet_binder_trans_hook(struct task_struct *dst, struct task_struct *src,
		int caller_tid, bool oneway, unsigned int code) { }
static inline void millet_binder_reply_hook(struct task_struct *dst, struct task_struct *src,
		int caller_tid, bool oneway, unsigned int code) { }
static inline void millet_binder_wait4_hook(struct task_struct *dst, struct task_struct *src,
		int caller_tid, bool oneway, unsigned int code) { }
static inline void millet_binder_overflow_hook(struct task_struct *dst, struct task_struct *src,
		int caller_tid, bool oneway, unsigned int code) { }
static inline void millet_sig_hook(int sig, struct task_struct *killer,
		struct task_struct *dst) { }
#endif

#endif /* _LINUX_MILLET_HOOKS_H */
