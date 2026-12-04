/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Millet frozen framework (kernel side).
 *
 * Copyright (c) Xiaomi Technologies Co., Ltd. 2019-2020 (guchao1@xiaomi.com), GPL-2.0, from the
 * Xiaomi sm8250 kernel sources (include/linux/millet.h, drivers/mihw/millet/millet.h).
 * HyOS990 (At30c): built into the Exynos 990 LineageOS 4.19 kernel without the GKI vendor hooks:
 * binder.c, binder_alloc.c and signal.c call the hooks of <linux/millet_hooks.h> directly;
 * millet_task_frozen() also sees the cgroup v2 freezer that HyperOS GreezeManager uses.
 */
#ifndef _LINUX_MILLET_H
#define _LINUX_MILLET_H

#include <linux/millet_hooks.h>
#include <uapi/linux/millet.h>

#define RET_OK 0
#define RET_ERR -1

struct millet_sock;
typedef void (*recv_hook)(void *data, unsigned int len);
typedef int (*send_hook)(struct task_struct *tsk, struct millet_data *data,
			 struct millet_sock *sk);
typedef void (*init_hook)(struct millet_sock *sk);

struct millet_sock {
	atomic_t has_init;
	struct sock *sock;

	struct mod_info {
		int id;
		enum MILLET_TYPE monitor;
		atomic_t port;
		recv_hook recv_from;
		send_hook send_to;
		init_hook init;
		spinlock_t lock;
		struct {
			u64 send_suc;
			u64 send_fail;
			u64 runtime;
		} stat;
		char name[NAME_MAXLEN];
		void *priv;
	} mod[MILLET_TYPES_NUM];
};

#ifdef CONFIG_MILLET
int millet_sendmsg(enum MILLET_TYPE type, struct task_struct *t, struct millet_data *data);
int millet_sendto_user(struct task_struct *tsk, struct millet_data *data,
		       struct millet_sock *sk);
int register_millet_hook(int type, recv_hook recv_from, send_hook send_to, init_hook init);
int unregister_millet_hook(int type);
int init_millet_subsystem(int type);
extern int frozen_uid_min;
#endif

#endif /* _LINUX_MILLET_H */
