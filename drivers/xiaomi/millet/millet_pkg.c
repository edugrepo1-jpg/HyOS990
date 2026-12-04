// SPDX-License-Identifier: GPL-2.0
/*
 * Millet frozen framework: incoming TCP traffic for frozen apps.
 *
 * Copyright (c) Xiaomi Technologies Co., Ltd. 2020, from the Xiaomi sm8250 kernel sources
 * (drivers/mihw/millet/millet_pkg.c), GPL-2.0.
 *
 * GreezeManager registers the uids it froze (ADD_UID/DEL_UID/CLEAR_ALL_UID); the first TCP
 * packet delivered locally to a socket of one of them is reported once (the uid is cleared).
 * HyOS990 (At30c): unchanged logic; the no-op LOCAL_OUT hooks are dropped and the message is
 * zeroed.
 */
#define pr_fmt(fmt) "millet-pkg: " fmt

#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/skbuff.h>
#include <linux/netfilter.h>
#include <linux/netfilter_ipv4.h>
#include <linux/netfilter_ipv6.h>
#include <linux/millet.h>
#include <net/sock.h>
#include <net/ip.h>
#include <net/ipv6.h>

#define MAX_REC_UID 64
static atomic_t uid_rec[MAX_REC_UID];

static void pkg_add_uid(uid_t uid)
{
	int i, j;
	uid_t inner_uid;

	for (i = 0, j = MAX_REC_UID; i < MAX_REC_UID; i++) {
		inner_uid = atomic_read(&uid_rec[i]);
		if (inner_uid == 0 && j == MAX_REC_UID)
			j = i;
		else if (inner_uid == uid)
			return;
	}
	if (j < MAX_REC_UID)
		atomic_set(&uid_rec[j], uid);
	else
		pr_err("add uid %u failed (full)\n", uid);
}

static void pkg_del_uid(uid_t uid)
{
	int i;

	for (i = 0; i < MAX_REC_UID; i++) {
		if ((uid_t)atomic_read(&uid_rec[i]) == uid) {
			atomic_set(&uid_rec[i], 0);
			break;
		}
	}
}

static void pkg_clear_all(void)
{
	int i;

	for (i = 0; i < MAX_REC_UID; i++)
		atomic_set(&uid_rec[i], 0);
}

static int find_and_clear_uid(uid_t uid)
{
	int i;

	for (i = 0; i < MAX_REC_UID; i++) {
		if (unlikely((uid_t)atomic_read(&uid_rec[i]) == uid))
			return atomic_cmpxchg(&uid_rec[i], uid, 0) == uid;
	}
	return 0;
}

static int pkg_sendmsg(struct task_struct *tsk, struct millet_data *data, struct millet_sock *sk)
{
	if (!sk || !data || !tsk)
		return RET_ERR;
	data->msg_type = MSG_TO_USER;
	data->owner = PKG_TYPE;
	data->uid = data->mod.k_priv.pkg.pkg_owner;
	return millet_sendto_user(tsk, data, sk);
}

static void pkg_recv_hook(void *data, unsigned int len)
{
	struct millet_userconf *payload = data;

	switch (payload->mod.u_priv.pkg.cmd) {
	case ADD_UID:
		pkg_add_uid(payload->mod.u_priv.pkg.uid);
		break;
	case DEL_UID:
		pkg_del_uid(payload->mod.u_priv.pkg.uid);
		break;
	case CLEAR_ALL_UID:
		pkg_clear_all();
		break;
	default:
		break;
	}
}

static void pkg_init_millet(struct millet_sock *sk)
{
	sk->mod[PKG_TYPE].monitor = PKG_TYPE;
}

static void pkg_report(struct sk_buff *skb)
{
	struct sock *sk = skb_to_full_sk(skb);
	struct millet_data data;
	uid_t uid;

	if (!sk || !sk_fullsock(sk) || !sk->sk_socket)
		return;
	uid = SOCK_INODE(sk->sk_socket)->i_uid.val;
	if (uid < UID_MIN_VALUE || !find_and_clear_uid(uid))
		return;

	memset(&data, 0, sizeof(data));
	data.mod.k_priv.pkg.pkg_owner = (int)uid;
	if (millet_sendmsg(PKG_TYPE, current, &data) < 0)
		pr_err("report for uid %u failed\n", uid);
}

static unsigned int pkg_ip4_in(void *priv, struct sk_buff *skb,
			       const struct nf_hook_state *state)
{
	if (ip_hdr(skb)->protocol == IPPROTO_TCP)
		pkg_report(skb);
	return NF_ACCEPT;
}

static unsigned int pkg_ip6_in(void *priv, struct sk_buff *skb,
			       const struct nf_hook_state *state)
{
	unsigned int thoff = 0;
	unsigned short frag_off = 0;

	if (ipv6_find_hdr(skb, &thoff, -1, &frag_off, NULL) == IPPROTO_TCP)
		pkg_report(skb);
	return NF_ACCEPT;
}

static struct nf_hook_ops pkg_nf_ops[] = {
	{
		.hook = pkg_ip4_in,
		.pf = NFPROTO_IPV4,
		.hooknum = NF_INET_LOCAL_IN,
		.priority = NF_IP_PRI_SELINUX_LAST + 1,
	},
	{
		.hook = pkg_ip6_in,
		.pf = NFPROTO_IPV6,
		.hooknum = NF_INET_LOCAL_IN,
		.priority = NF_IP6_PRI_SELINUX_LAST + 1,
	},
};

static int __init millet_pkg_init(void)
{
	int ret;

	pkg_clear_all();
	ret = nf_register_net_hooks(&init_net, pkg_nf_ops, ARRAY_SIZE(pkg_nf_ops));
	if (ret < 0) {
		pr_err("nf_register_net_hooks failed: %d\n", ret);
		return ret;
	}
	register_millet_hook(PKG_TYPE, pkg_recv_hook, pkg_sendmsg, pkg_init_millet);
	init_millet_subsystem(PKG_TYPE);
	return 0;
}
late_initcall(millet_pkg_init);
