// SPDX-License-Identifier: GPL-2.0
/*
 * Millet frozen framework: netlink core.
 *
 * Copyright (c) Xiaomi Technologies Co., Ltd. 2019. All rights reserved.
 * Author: guchao1@xiaomi.com (millet.c, "smart frozen control", version 1.0, 2019/11/27), from
 * the Xiaomi sm8250 kernel sources (drivers/mihw/millet/millet_core.c), GPL-2.0.
 *
 * HyOS990 (At30c) changes for the Exynos 990 LineageOS kernel:
 * - protocol number from CONFIG_MILLET_NETLINK (29: 31, the nezha ro.millet.netlink, belongs to
 *   NETLINK_HDCP/BCM_NL_USER on this kernel); the product build.prop is changed to match;
 * - the task pointers of struct millet_data are zeroed before the message leaves the kernel;
 * - proc writes parsed with kstrtoint_from_user; printk formats fixed for unsigned long;
 * - struct sizes checked at build time against what libmillet_comm.so expects.
 */
#define pr_fmt(fmt) "millet: " fmt

#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/netlink.h>
#include <linux/skbuff.h>
#include <linux/millet.h>
#include <linux/freezer.h>
#include <net/sock.h>
#include <linux/ktime.h>
#include <linux/proc_fs.h>
#include <linux/seq_file.h>
#include <linux/uaccess.h>

static const char *const millet_names[MILLET_TYPES_NUM + 1] = {
	"NULL", "SIG", "BINDER", "BINDER_STAT", "MEM", "PKG", "HANDSHK", "invalid",
};

int frozen_uid_min = 10000;
static struct millet_sock millet_sk;
struct proc_dir_entry *millet_rootdir;
static unsigned int millet_debug;
static int millet_freeze_switch;
module_param(millet_debug, uint, 0644);
module_param(frozen_uid_min, int, 0644);
module_param(millet_freeze_switch, int, 0660);
static enum MILLET_VERSION millet_v = VERSION_1_0;

static void dump_send_msg(struct millet_data *msg)
{
	if (!millet_debug)
		return;
	pr_info("up msg %d type %d src 0x%lx dst 0x%lx uid %d\n", msg->msg_type, msg->owner,
		msg->src_port, msg->dst_port, msg->uid);
}

static void dump_recv_msg(struct millet_userconf *msg)
{
	if (!millet_debug)
		return;
	pr_info("down msg %d type %d src 0x%lx dst 0x%lx\n", msg->msg_type, msg->owner,
		msg->src_port, msg->dst_port);
}

bool judge_millet_freeze_switch(void)
{
	return millet_freeze_switch == 1;
}

/* Kernel addresses never go to user space. */
static void millet_scrub(struct millet_data *payload)
{
	switch (payload->owner) {
	case SIG_TYPE:
		payload->mod.k_priv.sig.caller_task = NULL;
		payload->mod.k_priv.sig.killed_task = NULL;
		break;
	case BINDER_TYPE:
		payload->mod.k_priv.binder.trans.src_task = NULL;
		payload->mod.k_priv.binder.trans.dst_task = NULL;
		break;
	case BINDER_ST_TYPE:
		payload->mod.k_priv.binder.stat.task = NULL;
		break;
	default:
		break;
	}
}

int millet_sendto_user(struct task_struct *tsk, struct millet_data *data,
		       struct millet_sock *sk)
{
	int ret, monitor, monitor_port;
	const int msg_len = sizeof(struct millet_data);
	struct sk_buff *skb;
	struct nlmsghdr *nlh;
	struct millet_data *payload;
	struct timespec64 ts;

	if (!atomic_read(&sk->has_init))
		return RET_ERR;
	if (!data || !MSG_VALID(data->msg_type) || !TYPE_VALID(data->owner))
		return RET_ERR;

	skb = nlmsg_new(msg_len, GFP_ATOMIC);
	if (!skb)
		return RET_ERR;
	nlh = nlmsg_put(skb, 0, 0, 0, msg_len, 0);
	if (!nlh) {
		kfree_skb(skb);
		return RET_ERR;
	}

	payload = nlmsg_data(nlh);
	memcpy(payload, data, msg_len);
	millet_scrub(payload);
	payload->src_port = MILLET_KERNEL_ID;
	payload->dst_port = MILLET_USER_ID;
	monitor = sk->mod[payload->owner].monitor;
	if (!TYPE_VALID(monitor))
		monitor = payload->owner;
	payload->monitor = monitor;
	ktime_get_ts64(&ts);
	payload->tm.sec = ts.tv_sec;
	payload->tm.nsec = ts.tv_nsec;
	monitor_port = atomic_read(&sk->mod[monitor].port);
	dump_send_msg(payload);

	if (!monitor_port) {
		kfree_skb(skb);
		return RET_ERR;
	}
	ret = nlmsg_unicast(sk->sock, skb, monitor_port);
	if (ret < 0) {
		if (millet_debug)
			pr_err("nlmsg_unicast to %d failed: %d\n", monitor_port, ret);
		return RET_ERR;
	}
	return 1;
}
EXPORT_SYMBOL_GPL(millet_sendto_user);

int millet_sendmsg(enum MILLET_TYPE type, struct task_struct *tsk, struct millet_data *data)
{
	u64 walltime;
	unsigned long flags;
	int ret;

	if (!TYPE_VALID(type) || !millet_sk.mod[type].send_to)
		return RET_ERR;

	walltime = ktime_to_us(ktime_get());
	ret = millet_sk.mod[type].send_to(tsk, data, &millet_sk);
	spin_lock_irqsave(&millet_sk.mod[type].lock, flags);
	if (ret < 0)
		millet_sk.mod[type].stat.send_fail++;
	else if (ret > 0)
		millet_sk.mod[type].stat.send_suc++;
	millet_sk.mod[type].stat.runtime += ktime_to_us(ktime_get()) - walltime;
	spin_unlock_irqrestore(&millet_sk.mod[type].lock, flags);
	return ret;
}
EXPORT_SYMBOL_GPL(millet_sendmsg);

static void recv_handler(struct sk_buff *skb)
{
	struct millet_userconf *payload;
	struct nlmsghdr *nlh;
	const unsigned int msglen = sizeof(struct millet_userconf);
	u32 from;

	if (!skb || skb->len < NLMSG_SPACE(0))
		return;
	if (NETLINK_CREDS(skb)->uid.val > 1000) {
		pr_err("uid %u: permission denied\n", NETLINK_CREDS(skb)->uid.val);
		return;
	}

	nlh = nlmsg_hdr(skb);
	if (nlh->nlmsg_len < NLMSG_SPACE(msglen) || skb->len < NLMSG_SPACE(msglen))
		return;

	from = nlh->nlmsg_pid;
	payload = (struct millet_userconf *)NLMSG_DATA(nlh);
	if (payload->src_port != MILLET_USER_ID || payload->dst_port != MILLET_KERNEL_ID ||
	    !TYPE_VALID(payload->owner)) {
		pr_err("invalid message from %u\n", from);
		return;
	}
	dump_recv_msg(payload);

	switch (payload->msg_type) {
	case LOOPBACK_MSG: {
		struct millet_data data;

		memset(&data, 0, sizeof(data));
		data.msg_type = LOOPBACK_MSG;
		data.owner = payload->owner;
		atomic_set(&millet_sk.mod[payload->owner].port, from);
		millet_sendto_user(current, &data, &millet_sk);
		break;
	}
	case MSG_TO_KERN:
		if (millet_sk.mod[payload->owner].recv_from)
			millet_sk.mod[payload->owner].recv_from(payload, msglen);
		break;
	default:
		pr_err("invalid message type %d\n", payload->msg_type);
		break;
	}
}

static int millet_sock_show(struct seq_file *m, void *v)
{
	int i;
	unsigned long flags;
	u64 suc, fail, run, total_suc = 0, total_fail = 0, total_run = 0;

	seq_puts(m, "-----------------------------\n\n");
	for (i = O_TYPE + 1; i < MILLET_TYPES_NUM; i++) {
		spin_lock_irqsave(&millet_sk.mod[i].lock, flags);
		suc = millet_sk.mod[i].stat.send_suc;
		fail = millet_sk.mod[i].stat.send_fail;
		run = millet_sk.mod[i].stat.runtime;
		spin_unlock_irqrestore(&millet_sk.mod[i].lock, flags);
		seq_printf(m, "name: %s mod id %d port %d:\n", millet_sk.mod[i].name, i,
			   atomic_read(&millet_sk.mod[i].port));
		seq_printf(m, "send suc: %llu\nsend fail: %llu\nruntime: %llu us\n\n",
			   suc, fail, run);
		total_suc += suc;
		total_fail += fail;
		total_run += run;
	}
	seq_puts(m, "---------total info--------------------\n");
	seq_printf(m, "send_suc: %llu\nsend_fail: %llu\nruntime: %llu us\n",
		   total_suc, total_fail, total_run);
	return 0;
}

static int millet_stat_open(struct inode *inode, struct file *file)
{
	return single_open(file, millet_sock_show, NULL);
}

static ssize_t millet_stat_write(struct file *filp, const char __user *buf, size_t count,
				 loff_t *f_ops)
{
	int i, value;
	unsigned long flags;

	if (kstrtoint_from_user(buf, count, 10, &value))
		return -EINVAL;
	if (value == 1) {
		for (i = O_TYPE + 1; i < MILLET_TYPES_NUM; i++) {
			spin_lock_irqsave(&millet_sk.mod[i].lock, flags);
			memset(&millet_sk.mod[i].stat, 0, sizeof(millet_sk.mod[i].stat));
			spin_unlock_irqrestore(&millet_sk.mod[i].lock, flags);
		}
	}
	return count;
}

static const struct file_operations millet_proc_fops = {
	.open = millet_stat_open,
	.read = seq_read,
	.write = millet_stat_write,
	.llseek = seq_lseek,
	.release = single_release,
};

static int millet_version_show(struct seq_file *m, void *v)
{
	seq_printf(m, "%d\n", millet_v);
	return 0;
}

static int millet_version_open(struct inode *inode, struct file *file)
{
	return single_open(file, millet_version_show, NULL);
}

static const struct file_operations millet_version_fops = {
	.open = millet_version_open,
	.read = seq_read,
	.llseek = seq_lseek,
	.release = single_release,
};

int register_millet_hook(int type, recv_hook recv_from, send_hook send_to, init_hook init)
{
	if (!TYPE_VALID(type))
		return RET_ERR;
	if (millet_sk.mod[type].init || millet_sk.mod[type].recv_from ||
	    millet_sk.mod[type].send_to) {
		pr_err("type %d registered twice\n", type);
		return RET_ERR;
	}
	millet_sk.mod[type].init = init;
	millet_sk.mod[type].recv_from = recv_from;
	millet_sk.mod[type].send_to = send_to;
	return RET_OK;
}
EXPORT_SYMBOL_GPL(register_millet_hook);

int unregister_millet_hook(int type)
{
	if (!TYPE_VALID(type))
		return RET_ERR;
	millet_sk.mod[type].recv_from = NULL;
	millet_sk.mod[type].send_to = NULL;
	millet_sk.mod[type].init = NULL;
	return RET_OK;
}
EXPORT_SYMBOL_GPL(unregister_millet_hook);

int init_millet_subsystem(int type)
{
	if (!TYPE_VALID(type))
		return RET_ERR;
	if (millet_sk.mod[type].init)
		millet_sk.mod[type].init(&millet_sk);
	return RET_OK;
}
EXPORT_SYMBOL_GPL(init_millet_subsystem);

/* After netlink (core_initcall) and before the subsystems (device_initcall) register their hooks. */
static int __init millet_init(void)
{
	int i;
	struct netlink_kernel_cfg cfg = {
		.input = recv_handler,
	};

	BUILD_BUG_ON(sizeof(struct millet_data) != 144);
	BUILD_BUG_ON(sizeof(struct millet_userconf) != 80);

	for (i = O_TYPE + 1; i < MILLET_TYPES_NUM; i++) {
		millet_sk.mod[i].id = i;
		atomic_set(&millet_sk.mod[i].port, 0);
		spin_lock_init(&millet_sk.mod[i].lock);
		strlcpy(millet_sk.mod[i].name, millet_names[i], NAME_MAXLEN);
	}

	millet_sk.sock = netlink_kernel_create(&init_net, CONFIG_MILLET_NETLINK, &cfg);
	if (!millet_sk.sock) {
		pr_err("netlink %d unavailable\n", CONFIG_MILLET_NETLINK);
		return -ENOMEM;
	}

	millet_rootdir = proc_mkdir("millet", NULL);
	if (millet_rootdir) {
		proc_create("millet_stat", 0640, millet_rootdir, &millet_proc_fops);
		proc_create("version", 0444, millet_rootdir, &millet_version_fops);
	}

	atomic_set(&millet_sk.has_init, 1);
	pr_info("netlink %d ready\n", CONFIG_MILLET_NETLINK);
	return 0;
}
subsys_initcall(millet_init);
