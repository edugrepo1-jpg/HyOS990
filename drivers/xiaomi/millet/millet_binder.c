// SPDX-License-Identifier: GPL-2.0
/*
 * Millet frozen framework: binder events.
 *
 * Copyright (c) Xiaomi Technologies Co., Ltd. 2020. All rights reserved.
 * Author: guchao1@xiaomi.com (oem_binder.c, "millet-binder-driver", version 1.0, 2020/9/9),
 * from the Xiaomi sm8250 kernel sources (drivers/mihw/millet/millet_binder.c and binder_gki.c),
 * GPL-2.0.
 *
 * HyOS990 (At30c): the GKI vendor hooks are replaced by direct calls from binder.c and
 * binder_alloc.c (next to the Samsung FREECESS reports); the binder_proc walk of
 * query_binder_app_stat() lives in binder.c, which owns binder_procs. Senders hold a reference
 * on the tasks for the duration of the call; frozen means millet_task_frozen().
 */
#define pr_fmt(fmt) "millet-binder: " fmt

#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/sched/task.h>
#include <linux/cred.h>
#include <linux/millet.h>

static void binder_sendto(enum BINDER_EXTRA_MSG what, struct task_struct *dst,
			  struct task_struct *src, int caller_tid, bool oneway,
			  unsigned int code)
{
	struct millet_data data;

	memset(&data, 0, sizeof(data));
	data.pri[0] = what;
	data.mod.k_priv.binder.trans.src_task = src;
	data.mod.k_priv.binder.trans.dst_task = dst;
	data.mod.k_priv.binder.trans.caller_tid = caller_tid;
	data.mod.k_priv.binder.trans.tf_oneway = oneway;
	data.mod.k_priv.binder.trans.code = code;
	millet_sendmsg(BINDER_TYPE, dst, &data);
}

/* A system process replies to a frozen caller (uid <= frozen_uid_min is the original filter). */
void millet_binder_reply_hook(struct task_struct *dst, struct task_struct *src,
			      int caller_tid, bool oneway, unsigned int code)
{
	if (unlikely(!dst || !src) || task_uid(dst).val > frozen_uid_min)
		return;
	binder_sendto(BINDER_REPLY, dst, src, caller_tid, oneway, code);
}

/* Somebody calls into a (possibly frozen) app. */
void millet_binder_trans_hook(struct task_struct *dst, struct task_struct *src,
			      int caller_tid, bool oneway, unsigned int code)
{
	if (unlikely(!dst || !src) || task_uid(dst).val <= frozen_uid_min ||
	    dst->tgid == src->tgid)
		return;
	binder_sendto(BINDER_TRANS, dst, src, caller_tid, oneway, code);
}

/* A thread waits for a reply from a frozen system-side process. */
void millet_binder_wait4_hook(struct task_struct *dst, struct task_struct *src,
			      int caller_tid, bool oneway, unsigned int code)
{
	if (unlikely(!dst || !src) || task_uid(dst).val > frozen_uid_min ||
	    dst->tgid == src->tgid)
		return;
	binder_sendto(BINDER_THREAD_HAS_WORK, dst, src, caller_tid, oneway, code);
}

/* The async buffer of a frozen process is about to fill up. */
void millet_binder_overflow_hook(struct task_struct *dst, struct task_struct *src,
				 int caller_tid, bool oneway, unsigned int code)
{
	if (unlikely(!dst || !src))
		return;
	binder_sendto(BINDER_BUFF_WARN, dst, src, caller_tid, oneway, code);
}

void millet_binder_stat_hook(int uid, struct task_struct *tsk, int tid, int pid, int reason)
{
	struct millet_data data;

	memset(&data, 0, sizeof(data));
	data.uid = uid;
	data.mod.k_priv.binder.stat.task = tsk;
	data.mod.k_priv.binder.stat.tid = tid;
	data.mod.k_priv.binder.stat.pid = pid;
	data.mod.k_priv.binder.stat.reason = reason;
	millet_sendmsg(BINDER_ST_TYPE, tsk, &data);
}

static int binder_sendmsg(struct task_struct *tsk, struct millet_data *data,
			  struct millet_sock *sk)
{
	struct task_struct *src = data->mod.k_priv.binder.trans.src_task;
	struct task_struct *dst = data->mod.k_priv.binder.trans.dst_task;

	if (!sk || !tsk || !src || !dst)
		return RET_ERR;
	if (!millet_task_frozen(tsk))
		return RET_OK;

	data->msg_type = MSG_TO_USER;
	data->owner = BINDER_TYPE;
	data->mod.k_priv.binder.trans.caller_pid = task_tgid_nr(src);
	data->mod.k_priv.binder.trans.caller_uid = task_uid(src).val;
	data->mod.k_priv.binder.trans.dst_pid = task_tgid_nr(dst);
	data->uid = task_uid(dst).val;
	return millet_sendto_user(tsk, data, sk);
}

static void binder_init_millet(struct millet_sock *sk)
{
	sk->mod[BINDER_TYPE].monitor = BINDER_TYPE;
}

static int binder_st_sendmsg(struct task_struct *tsk, struct millet_data *data,
			     struct millet_sock *sk)
{
	if (!sk || !tsk)
		return RET_ERR;
	data->msg_type = MSG_TO_USER;
	data->owner = BINDER_ST_TYPE;
	return millet_sendto_user(tsk, data, sk);
}

static void binder_st_init_millet(struct millet_sock *sk)
{
	sk->mod[BINDER_ST_TYPE].monitor = BINDER_TYPE;
}

static void binder_recv_hook(void *data, unsigned int len)
{
	struct millet_userconf *payload = data;

	millet_query_binder_app_stat(payload->mod.u_priv.binder_st.uid);
}

static int __init init_millet_binder_drv(void)
{
	register_millet_hook(BINDER_TYPE, NULL, binder_sendmsg, binder_init_millet);
	register_millet_hook(BINDER_ST_TYPE, binder_recv_hook, binder_st_sendmsg,
			     binder_st_init_millet);
	init_millet_subsystem(BINDER_TYPE);
	init_millet_subsystem(BINDER_ST_TYPE);
	return 0;
}
device_initcall(init_millet_binder_drv);
