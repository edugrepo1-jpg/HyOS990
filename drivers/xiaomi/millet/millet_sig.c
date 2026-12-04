// SPDX-License-Identifier: GPL-2.0
/*
 * Millet frozen framework: fatal signals sent to frozen processes.
 *
 * Copyright (c) Xiaomi Technologies Co., Ltd. 2020, from the Xiaomi sm8250 kernel sources
 * (drivers/mihw/millet/millet_sig.c), GPL-2.0.
 *
 * HyOS990 (At30c): called directly from do_send_sig_info() (no GKI vendor hook); the data is
 * zeroed; the "last reported" pid is updated atomically.
 */
#define pr_fmt(fmt) "millet-sig: " fmt

#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/signal.h>
#include <linux/cred.h>
#include <linux/millet.h>

static atomic_t last_report_task = ATOMIC_INIT(0);

void millet_sig_hook(int sig, struct task_struct *killer, struct task_struct *dst)
{
	struct millet_data data;

	if (sig != SIGKILL && sig != SIGTERM && sig != SIGABRT && sig != SIGQUIT)
		return;
	if (!dst || !millet_task_frozen(dst))
		return;

	memset(&data, 0, sizeof(data));
	data.mod.k_priv.sig.caller_task = killer;
	data.mod.k_priv.sig.killed_task = dst;
	data.mod.k_priv.sig.reason = KILLED_BY_PRO;
	millet_sendmsg(SIG_TYPE, dst, &data);
}

static int signals_sendmsg(struct task_struct *tsk, struct millet_data *data,
			   struct millet_sock *sk)
{
	int pid;

	if (!sk || !tsk)
		return RET_ERR;

	pid = task_tgid_nr(tsk);
	data->mod.k_priv.sig.killed_pid = pid;
	data->uid = task_uid(tsk).val;
	data->msg_type = MSG_TO_USER;
	data->owner = SIG_TYPE;
	if (atomic_xchg(&last_report_task, pid) == pid)
		return RET_OK;
	return millet_sendto_user(tsk, data, sk);
}

static void signals_init_millet(struct millet_sock *sk)
{
	sk->mod[SIG_TYPE].monitor = SIG_TYPE;
}

static int __init sig_mod_init(void)
{
	register_millet_hook(SIG_TYPE, NULL, signals_sendmsg, signals_init_millet);
	init_millet_subsystem(SIG_TYPE);
	return 0;
}
device_initcall(sig_mod_init);
