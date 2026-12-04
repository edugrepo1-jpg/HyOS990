// SPDX-License-Identifier: GPL-2.0
/*
 * Millet frozen framework: handshake.
 *
 * Copyright (c) Xiaomi Technologies Co., Ltd. 2020, from the Xiaomi sm8250 kernel sources
 * (drivers/mihw/millet/millet_hs.c), GPL-2.0. HyOS990 (At30c): the reply is zeroed.
 */
#define pr_fmt(fmt) "millet-hs: " fmt

#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/millet.h>

static int hs_sendmsg(struct task_struct *tsk, struct millet_data *data, struct millet_sock *sk)
{
	if (!sk || !data)
		return RET_ERR;
	data->msg_type = MSG_TO_USER;
	data->owner = HANDSHK_TYPE;
	return millet_sendto_user(tsk, data, sk);
}

static void hs_recv_hook(void *nouse, unsigned int len)
{
	struct millet_data data;

	memset(&data, 0, sizeof(data));
	millet_sendmsg(HANDSHK_TYPE, current, &data);
}

/* The original answers the handshake on the SIG monitor port. */
static void hs_init_millet(struct millet_sock *sk)
{
	sk->mod[HANDSHK_TYPE].monitor = SIG_TYPE;
}

static int __init millet_hs_init(void)
{
	register_millet_hook(HANDSHK_TYPE, hs_recv_hook, hs_sendmsg, hs_init_millet);
	init_millet_subsystem(HANDSHK_TYPE);
	return 0;
}
device_initcall(millet_hs_init);
