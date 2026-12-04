/*
 * Copyright (c) 2019 Samsung Electronics Co., Ltd.
 *      http://www.samsung.com
 *
 * Samsung TN debugging code
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License version 2 as
 * published by the Free Software Foundation.
 */

#include <linux/string.h>
#include <linux/init.h>
#include <linux/kernel.h>
#include <linux/uaccess.h>
#include <linux/slab.h>
#include <linux/proc_fs.h>
#include <linux/sec_debug.h>

static char *last_kmsg_buffer;
static size_t last_kmsg_size;

void secdbg_lkmg_store(unsigned char *head_ptr, unsigned char *curr_ptr, size_t buf_size)
{
	size_t size;
	unsigned char *magickey_addr;

	if (!head_ptr || !curr_ptr || head_ptr == curr_ptr) {
		pr_err("%s: no data\n", __func__);
		return;
	}

	if ((curr_ptr - head_ptr) <= 0) {
		pr_err("%s: invalid args\n", __func__);
		return;
	}
	size = (size_t)(curr_ptr - head_ptr);

	magickey_addr = head_ptr + buf_size - (size_t)0x08;

	/* provide previous log as last_kmsg */
	if (*((unsigned long long *)magickey_addr) == SEC_LKMSG_MAGICKEY) {
		pr_info("%s: sec_log buffer is full\n", __func__);

		last_kmsg_size = (size_t)SZ_2M;
		last_kmsg_buffer = kzalloc(last_kmsg_size, GFP_NOWAIT);

		if (last_kmsg_size && last_kmsg_buffer) {
			memcpy(last_kmsg_buffer, curr_ptr, last_kmsg_size - size);
			memcpy(last_kmsg_buffer + (last_kmsg_size - size), head_ptr, size);

			pr_info("%s: succeeded\n", __func__);
		} else {
			pr_err("%s: failed\n", __func__);
		}
	} else {
		pr_info("%s: sec_log buffer is not full\n", __func__);

		last_kmsg_size = size;
		last_kmsg_buffer = kzalloc(last_kmsg_size, GFP_NOWAIT);

		if (last_kmsg_size && last_kmsg_buffer) {
			memcpy(last_kmsg_buffer, head_ptr, last_kmsg_size);

			pr_info("%s: succeeded\n", __func__);
		} else {
			pr_err("%s: failed\n", __func__);
		}
	}
}

static ssize_t secdbg_lkmg_read(struct file *file, char __user *buf,
				  size_t len, loff_t *offset)
{
	loff_t pos = *offset;
	ssize_t count;

	if (pos >= last_kmsg_size)
		return 0;

	count = min(len, (size_t)(last_kmsg_size - pos));
	if (copy_to_user(buf, last_kmsg_buffer + pos, count))
		return -EFAULT;

	*offset += count;

	return count;
}

static const struct file_operations last_kmsg_file_ops = {
	.owner = THIS_MODULE,
	.read = secdbg_lkmg_read,
};

static int __init secdbg_lkmg_late_init(void)
{
	struct proc_dir_entry *entry;

	if (!last_kmsg_buffer)
		return 0;

	entry = proc_create("last_kmsg", S_IFREG | 0444,
			    NULL, &last_kmsg_file_ops);
	if (!entry) {
		pr_err("%s: failed to create proc entry\n", __func__);
		return 0;
	}

	pr_info("%s: success to create proc entry\n", __func__);

	proc_set_size(entry, last_kmsg_size);

	return 0;
}

late_initcall(secdbg_lkmg_late_init);

/*
 * HyOS990, 2026: cópias de depuração na partição CACHE antes do reboot.
 * SPDX-License-Identifier: GPL-2.0
 * Somente contexto que pode dormir; nunca chamado pelo caminho de panic.
 */
#include <linux/capability.h>
#include <linux/device.h>
#include <linux/fs.h>
#include <linux/genhd.h>
#include <linux/kdev_t.h>
#include <linux/kmsg_dump.h>
#include <linux/magic.h>
#include <linux/mount.h>
#include <linux/mutex.h>
#include <linux/namei.h>
#include <linux/random.h>
#include <linux/syscalls.h>
#include <linux/timekeeping.h>
#include <linux/vmalloc.h>
#include <linux/kthread.h>
#include <linux/delay.h>
#include <linux/fs_struct.h>
#include <linux/sched/task.h>
#include <linux/nsproxy.h>
#include <linux/wait.h>
#include <linux/security.h>
#include <linux/cred.h>
#include <linux/statfs.h>

#define HYOS_CACHE_MOUNT "/dev/.hyos990-cache-root"
#define HYOS_PSTORE_ROOT "/dev/.hyos990-pstore"
#define HYOS_LOG_ROOT HYOS_CACHE_MOUNT "/hyos990-logs"
#define HYOS_LOG_LIMIT (2 * 1024 * 1024)
#define HYOS_LOG_SLOTS 4
static DEFINE_MUTEX(hyos_cachelog_lock);
static int hyos_active_slot[2] = { -1, -1 };
static bool hyos_saved_once;
static DECLARE_WAIT_QUEUE_HEAD(hyos_requests);
static DECLARE_WAIT_QUEUE_HEAD(hyos_finished);
static DEFINE_SPINLOCK(hyos_request_lock);
static char hyos_request_reason[96];
static unsigned long hyos_requested, hyos_completed;
static bool hyos_worker_ready;

static int hyos_cache_sync_dir(const char *name)
{
	struct file *dir;
	int ret;

	dir = filp_open(name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW, 0);
	if (IS_ERR(dir))
		return PTR_ERR(dir);
	ret = vfs_fsync(dir, 0);
	filp_close(dir, NULL);
	return ret;
}

static int hyos_cache_partition(struct device *dev, const void *unused)
{
	struct hd_struct *part;

	if (dev->type != &part_type)
		return 0;
	part = dev_to_part(dev);
	return part->info && !strcasecmp(part->info->volname, "cache");
}

static int hyos_cache_mkdir(const char *name)
{
	mm_segment_t oldfs = get_fs();
	int ret;
	struct path path;

	set_fs(KERNEL_DS);
	ret = ksys_mkdir((const char __user *)name, 0700);
	set_fs(oldfs);
	if (ret && ret != -EEXIST)
		return ret;
	ret = kern_path(name, 0, &path);
	if (ret)
		return ret;
	ret = d_is_dir(path.dentry) ? 0 : -ENOTDIR;
	if (!ret && (!uid_eq(d_inode(path.dentry)->i_uid, GLOBAL_ROOT_UID) ||
	    (d_inode(path.dentry)->i_mode & 0777) != 0700))
		ret = -EACCES;
	path_put(&path);
	return ret;
}

/* A raiz já montada tem o modo do próprio filesystem, não o do diretório privado. */
static int hyos_cache_mountpoint_lookup(const char *name, struct path *path)
{
	int ret = kern_path(name, 0, path);

	if (ret != -ENOENT)
		return ret;
	ret = hyos_cache_mkdir(name);
	return ret ? ret : kern_path(name, 0, path);
}

static int hyos_cache_mount(void)
{
	struct device *dev;
	struct path cache, node;
	dev_t devno;
	mm_segment_t oldfs;
	int ret;

	dev = class_find_device(&block_class, NULL, NULL, hyos_cache_partition);
	if (!dev)
		return -ENODEV;
	devno = dev->devt;
	put_device(dev);
	/* Montagem privada: independe do link /cache presente na ROM. */
	ret = hyos_cache_mountpoint_lookup(HYOS_CACHE_MOUNT, &cache);
	if (ret)
		return ret;
	/* Não segue /cache -> /data/cache e não grava em outra partição. */
	if (!d_is_dir(cache.dentry)) {
		path_put(&cache);
		return -ENOTDIR;
	}
	if (cache.dentry->d_sb->s_dev == devno) {
		ret = cache.dentry->d_sb->s_magic == EXT4_SUPER_MAGIC ? 0 : -EINVAL;
		path_put(&cache);
		return ret;
	}
	if (cache.dentry == cache.mnt->mnt_root) {
		path_put(&cache);
		return -EBUSY;
	}
	path_put(&cache);
	/* Só o diretório anterior à montagem precisa ser root:0700. */
	ret = hyos_cache_mkdir(HYOS_CACHE_MOUNT);
	if (ret)
		return ret;
	/* O primeiro estágio pode ainda não ter criado o nó de CACHE. */
	oldfs = get_fs();
	set_fs(KERNEL_DS);
	ret = ksys_mknod((const char __user *)"/dev/.hyos990-cache",
			 S_IFBLK | 0600, new_encode_dev(devno));
	set_fs(oldfs);
	if (ret && ret != -EEXIST)
		return ret;
	ret = kern_path("/dev/.hyos990-cache", 0, &node);
	if (ret)
		return ret;
	ret = S_ISBLK(d_inode(node.dentry)->i_mode) &&
		d_inode(node.dentry)->i_rdev == devno ? 0 : -EINVAL;
	path_put(&node);
	if (ret)
		return ret;
	oldfs = get_fs();
	set_fs(KERNEL_DS);
	ret = ksys_mount((char __user *)"/dev/.hyos990-cache",
			(char __user *)HYOS_CACHE_MOUNT, (char __user *)"ext4",
			MS_NOSUID | MS_NODEV | MS_NOEXEC | MS_NOATIME, NULL);
	set_fs(oldfs);
	return ret;
}

/* Publica somente arquivo completo, sem truncar a última cópia válida. */
static int hyos_cache_publish(const char *name, const char *temporary)
{
	struct path parent;
	struct dentry *old, *new;
	char directory[160], *base;
	const char *tmpbase = strrchr(temporary, '/');
	int ret;

	if (strlcpy(directory, name, sizeof(directory)) >= sizeof(directory))
		return -ENAMETOOLONG;
	base = strrchr(directory, '/');
	if (!base || !tmpbase)
		return -EINVAL;
	*base++ = 0;
	tmpbase++;
	ret = kern_path(directory, LOOKUP_DIRECTORY | LOOKUP_FOLLOW, &parent);
	if (ret)
		return ret;
	ret = mnt_want_write(parent.mnt);
	if (ret)
		goto put_path;
	inode_lock_nested(d_inode(parent.dentry), I_MUTEX_PARENT);
	old = lookup_one_len(tmpbase, parent.dentry, strlen(tmpbase));
	if (IS_ERR(old)) {
		ret = PTR_ERR(old);
		goto unlock;
	}
	new = lookup_one_len(base, parent.dentry, strlen(base));
	if (IS_ERR(new)) {
		ret = PTR_ERR(new);
		goto put_old;
	}
	if (!d_is_reg(old)) {
		ret = -EINVAL;
	} else {
		ret = security_path_rename(&parent, old, &parent, new, 0);
		if (!ret)
			ret = vfs_rename(d_inode(parent.dentry), old,
				d_inode(parent.dentry), new, NULL, 0);
	}
	dput(new);
put_old:
	dput(old);
unlock:
	inode_unlock(d_inode(parent.dentry));
	mnt_drop_write(parent.mnt);
put_path:
	path_put(&parent);
	if (!ret)
		ret = hyos_cache_sync_dir(directory);
	return ret;
}

static int hyos_cache_write(const char *name, const void *buf, size_t len)
{
	struct file *file;
	char temporary[176];
	struct kstatfs space;
	loff_t pos = 0;
	ssize_t n;
	int ret = 0;

	if (snprintf(temporary, sizeof(temporary), "%s.tmp", name) >= sizeof(temporary))
		return -ENAMETOOLONG;
	file = filp_open(temporary, O_WRONLY | O_CREAT | O_NOFOLLOW | O_NONBLOCK, 0600);
	if (IS_ERR(file))
		return PTR_ERR(file);
	if (!S_ISREG(file_inode(file)->i_mode) ||
	    !uid_eq(file_inode(file)->i_uid, GLOBAL_ROOT_UID) ||
	    file_inode(file)->i_nlink != 1 ||
	    (file_inode(file)->i_mode & 0777) != 0600) {
		filp_close(file, NULL);
		return -EINVAL;
	}
	/* Reserva margem para o recovery e os metadados; não enche CACHE/DATA. */
	ret = vfs_statfs(&file->f_path, &space);
	if (!ret && (space.f_bsize <= 0 ||
	    space.f_bavail < (len + 4 * 1024 * 1024 + space.f_bsize - 1) / space.f_bsize))
		ret = -ENOSPC;
	if (ret) {
		filp_close(file, NULL);
		return ret;
	}
	ret = vfs_truncate(&file->f_path, 0);
	if (ret) {
		filp_close(file, NULL);
		return ret;
	}
	while (pos < len) {
		loff_t before = pos;

		n = kernel_write(file, (const char *)buf + pos, len - pos, &pos);
		if (n <= 0) {
			ret = n ? n : -EIO;
			break;
		}
		if (pos != before + n || pos > len) {
			ret = -EIO;
			break;
		}
	}
	if (!ret)
		ret = vfs_fsync(file, 0);
	filp_close(file, NULL);
	if (!ret)
		ret = hyos_cache_publish(name, temporary);
	return ret;
}

static int hyos_cache_copy(const char *src, const char *dst, char *buf)
{
	struct file *file;
	loff_t pos = 0;
	ssize_t n;
	int ret;
	size_t limit = !strncmp(src, HYOS_PSTORE_ROOT "/", sizeof(HYOS_PSTORE_ROOT)) ?
		65536 : HYOS_LOG_LIMIT;

	file = filp_open(src, O_RDONLY | O_NOFOLLOW, 0);
	if (IS_ERR(file)) {
		/* Ausência da fonte não deve deixar conteúdo de outro boot no slot. */
		ret = hyos_cache_write(dst, "", 0);
		if (ret)
			return ret;
		return PTR_ERR(file);
	}
	while (pos < limit) {
		loff_t before = pos;

		n = kernel_read(file, buf + pos, limit - pos, &pos);
		if (n <= 0)
			break;
		if (pos != before + n || pos > limit) {
			n = -EIO;
			break;
		}
	}
	filp_close(file, NULL);
	if (n < 0)
		return n;
	return hyos_cache_write(dst, buf, pos);
}

/* State of the boot timer, defined further down in this file. */
static atomic_t hyos_boot_state;

static void hyos_cachelog_destination(const char *reason, const char *root, int target)
{
	static const char * const sources[] = {
		"/proc/last_kmsg", "/proc/first_kmsg", "/proc/sec_log",
		"/proc/reset_reason", "/proc/cmdline",
		/* HyOS990 0019: the ShitBootloader finds the slot of the previous boot by its boot_id. */
		"/proc/sys/kernel/random/boot_id",
		HYOS_PSTORE_ROOT "/console-ramoops", HYOS_PSTORE_ROOT "/console-ramoops-0",
		HYOS_PSTORE_ROOT "/dmesg-ramoops-0", HYOS_PSTORE_ROOT "/dmesg-ramoops-1",
		HYOS_PSTORE_ROOT "/pmsg-ramoops-0",
	};
	struct kmsg_dumper dump = { .active = true };
	struct file *counter;
	char *buf, path[160], slotdir[96], text[256];
	loff_t pos = 0;
	size_t len = 0;
	unsigned int slot = 0;
	int i, ret, absent = 0, failed = 0;
	ssize_t n;

	mutex_lock(&hyos_cachelog_lock);
	if (!target) {
		ret = hyos_cache_mount();
	} else {
		struct path data;

		ret = kern_path("/data", 0, &data);
		if (!ret) {
			/* Só escreve em DATA montada, nunca no diretório vazio da raiz. */
			ret = d_is_dir(data.dentry) &&
			      data.dentry == data.mnt->mnt_root &&
			      (data.dentry->d_sb->s_magic == EXT4_SUPER_MAGIC ||
			       data.dentry->d_sb->s_magic == F2FS_SUPER_MAGIC) ? 0 : -ENODEV;
			path_put(&data);
		}
	}
	if (ret)
		goto out;
	ret = hyos_cache_mkdir(root);
	if (ret)
		goto out;
	snprintf(path, sizeof(path), "%s/next-slot", root);
	counter = filp_open(path, O_RDONLY | O_NOFOLLOW, 0);
	if (!IS_ERR(counter)) {
		n = kernel_read(counter, text, sizeof(text) - 1, &pos);
		filp_close(counter, NULL);
		if (n > 0) {
			text[n] = 0;
			if (kstrtouint(text, 10, &slot))
				slot = 0;
		}
	}
	slot = hyos_active_slot[target] < 0 ? slot % HYOS_LOG_SLOTS : hyos_active_slot[target];
	snprintf(slotdir, sizeof(slotdir), "%s/slot-%u", root, slot);
	ret = hyos_cache_mkdir(slotdir);
	if (ret)
		goto out;
	buf = vzalloc(HYOS_LOG_LIMIT);
	if (!buf) {
		ret = -ENOMEM;
		goto out;
	}
	kmsg_dump_rewind(&dump);
	if (kmsg_dump_get_buffer(&dump, true, buf, HYOS_LOG_LIMIT, &len)) {
		snprintf(path, sizeof(path), "%s/dmesg-current.txt", slotdir);
		ret = hyos_cache_write(path, buf, len);
	} else {
		ret = -ENODATA;
	}
	if (ret) {
		vfree(buf);
		goto out;
	}
	for (i = 0; i < ARRAY_SIZE(sources); i++) {
		const char *name = strrchr(sources[i], '/') + 1;

		snprintf(path, sizeof(path), "%s/%s", slotdir, name);
		ret = hyos_cache_copy(sources[i], path, buf);
		if (ret == -ENOENT)
			absent++;
		else if (ret)
			failed++;
		if (ret)
			pr_info("HyOS990 cachelog: fonte %s indisponível (%d)\n", sources[i], ret);
	}
	vfree(buf);
	snprintf(path, sizeof(path), "%s/snapshot.txt", slotdir);
	/*
	 * HyOS990 0019: boot= is the boot timer state at this copy (waiting, confirmed by Android,
	 * or timeout), read by the ShitBootloader on the next start to judge this boot.
	 */
	n = scnprintf(text, sizeof(text), "motivo=%.48s\nsegundos=%lld\nslot=%u\nausentes=%d\nfalhas=%d\n"
		      "boot=%s\nboot_seconds=%lld\n",
		      reason ? reason : "sem-comando", (long long)ktime_get_real_seconds(), slot,
		      absent, failed,
		      atomic_read(&hyos_boot_state) == 1 ? "confirmed" :
		      atomic_read(&hyos_boot_state) == 2 ? "timeout" : "waiting",
		      (long long)ktime_get_boottime_seconds());
	ret = hyos_cache_write(path, text, n);
	if (ret)
		goto out;
	n = scnprintf(text, sizeof(text), "%u\n", (slot + 1) % HYOS_LOG_SLOTS);
	snprintf(path, sizeof(path), "%s/next-slot", root);
	ret = hyos_cache_write(path, text, n);
	if (ret)
		goto out;
	/* Garante também os metadados dos diretórios antes de desligar o disco. */
	ret = hyos_cache_sync_dir(slotdir);
	if (!ret)
		ret = hyos_cache_sync_dir(root);
	if (!ret) {
		/* Persiste também a entrada hyos990-logs no diretório pai. */
		ret = hyos_cache_sync_dir(target ? "/data" : HYOS_CACHE_MOUNT);
	}
	if (ret)
		goto out;
	hyos_active_slot[target] = slot;
	WRITE_ONCE(hyos_saved_once, true);
	pr_info("HyOS990 cachelog: cópia em %s, ausentes=%d falhas=%d\n",
		slotdir, absent, failed);
out:
	if (ret)
		pr_warn_ratelimited("HyOS990 cachelog: destino %s indisponível (%d)\n", root, ret);
	mutex_unlock(&hyos_cachelog_lock);
}

static int hyos_cachelog_pstore_mount(void)
{
	struct path path;
	mm_segment_t oldfs;
	int ret;

	ret = hyos_cache_mountpoint_lookup(HYOS_PSTORE_ROOT, &path);
	if (ret)
		return ret;
	if (path.dentry->d_sb->s_magic == PSTOREFS_MAGIC) {
		path_put(&path);
		return 0;
	}
	if (path.dentry == path.mnt->mnt_root) {
		path_put(&path);
		return -EBUSY;
	}
	path_put(&path);
	ret = hyos_cache_mkdir(HYOS_PSTORE_ROOT);
	if (ret)
		return ret;
	oldfs = get_fs();
	set_fs(KERNEL_DS);
	ret = ksys_mount((char __user *)"pstore", (char __user *)HYOS_PSTORE_ROOT,
		(char __user *)"pstore", MS_NOSUID | MS_NODEV | MS_NOEXEC, NULL);
	set_fs(oldfs);
	return ret;
}

static void hyos_cachelog_collect(const char *reason)
{
	int ret = hyos_cachelog_pstore_mount();

	/* A falta de pstore não impede salvar o printk atual e as fontes proc. */
	if (ret)
		pr_warn_ratelimited("HyOS990 cachelog: pstore indisponível (%d)\n", ret);
	hyos_cachelog_destination(reason, HYOS_LOG_ROOT, 0);
	/*
	 * No copy on DATA: writing /data/hyos990-logs caused kernel panics on reboot/shutdown
	 * (user report) and at boot with the CIP kernel. Logs stay on CACHE only.
	 */
}

/* HyOS990 0019: queues a copy without waiting for it; returns the request number. */
static unsigned long hyos_cachelog_request(const char *reason)
{
	unsigned long flags, request;

	spin_lock_irqsave(&hyos_request_lock, flags);
	strlcpy(hyos_request_reason, reason ? reason : "sem-comando",
		sizeof(hyos_request_reason));
	request = ++hyos_requested;
	spin_unlock_irqrestore(&hyos_request_lock, flags);
	wake_up(&hyos_requests);
	return request;
}

/* O chamador do reboot nunca executa I/O nem espera indefinidamente pelo mutex. */
void hyos_cachelog_save(const char *reason)
{
	unsigned long request;

	if (!READ_ONCE(hyos_worker_ready)) {
		pr_warn("HyOS990 cachelog: reboot antes do coletor ficar disponível\n");
		return;
	}
	request = hyos_cachelog_request(reason);
	if (!wait_event_timeout(hyos_finished,
		    (long)(READ_ONCE(hyos_completed) - request) >= 0,
		    msecs_to_jiffies(3000)))
		pr_warn("HyOS990 cachelog: prazo de 3 segundos esgotado; reboot continua\n");
}

/* Estado do temporizador de boot, definido mais abaixo neste arquivo. */
static atomic_t hyos_boot_state;

/*
 * Cópias periódicas só até o boot ser confirmado. Depois disso, o coletor atende
 * apenas pedidos explícitos (reboot e desligamento): a cópia de 2 MiB do printk
 * segura o logbuf_lock com interrupções desligadas e, a cada 30 segundos,
 * atrasava threads de tempo real (cortes no áudio Bluetooth).
 */
static bool hyos_cachelog_periodic(void)
{
	return atomic_read(&hyos_boot_state) != 1;
}

/* Thread próprio: não altera o fs_struct compartilhado pelos demais kthreads. */
static int hyos_cachelog_thread(void *unused)
{
	if (unshare_fs_struct()) {
		pr_err("HyOS990 cachelog: falha ao criar fs_struct privado\n");
		return -ENOMEM;
	}
	WRITE_ONCE(hyos_worker_ready, true);
	pr_info("HyOS990 cachelog: coletor iniciado, aguardando montagens\n");
	while (!kthread_should_stop()) {
		struct task_struct *init;
		const struct cred *creds = NULL, *previous;
		struct nsproxy *ns = NULL;
		struct path root;
		bool found = false;
		unsigned long flags, request;
		char reason[sizeof(hyos_request_reason)];

		wait_event_interruptible_timeout(hyos_requests,
			READ_ONCE(hyos_requested) != READ_ONCE(hyos_completed) ||
			kthread_should_stop(),
			hyos_cachelog_periodic() ?
			msecs_to_jiffies(READ_ONCE(hyos_saved_once) ? 30000 : 1000) :
			MAX_SCHEDULE_TIMEOUT);
		if (kthread_should_stop())
			break;
		if (READ_ONCE(hyos_requested) == READ_ONCE(hyos_completed) &&
		    !hyos_cachelog_periodic())
			continue;
		spin_lock_irqsave(&hyos_request_lock, flags);
		request = hyos_requested;
		strlcpy(reason, request != hyos_completed ? hyos_request_reason :
			"periodico-kernel", sizeof(reason));
		spin_unlock_irqrestore(&hyos_request_lock, flags);
		init = find_get_task_by_vpid(1);
		if (init) {
			task_lock(init);
			if (init->fs && init->nsproxy) {
				get_fs_root(init->fs, &root);
				ns = init->nsproxy;
				get_nsproxy(ns);
				found = true;
			}
			task_unlock(init);
			if (found)
				creds = get_task_cred(init);
			put_task_struct(init);
		}
		if (found) {
			/* A raiz sozinha não revela montagens feitas em outro namespace. */
			switch_task_namespaces(current, ns);
			/* Acompanha a troca da raiz feita durante o primeiro estágio. */
			set_fs_root(current->fs, &root);
			set_fs_pwd(current->fs, &root);
			path_put(&root);
			/* Usa permissões do init, mantendo todas as verificações LSM. */
			previous = override_creds(creds);
			if (system_state == SYSTEM_RUNNING)
				hyos_cachelog_collect(reason);
			revert_creds(previous);
			put_cred(creds);
		}
		WRITE_ONCE(hyos_completed, request);
		wake_up_all(&hyos_finished);
	}
	WRITE_ONCE(hyos_worker_ready, false);
	return 0;
}

static int __init hyos_cachelog_init(void)
{
	struct task_struct *thread;

	/* The loader kernel only kexecs: its boot is not the one to record. */
	if (IS_ENABLED(CONFIG_HYOS_LOADER))
		return 0;

	thread = kthread_run(hyos_cachelog_thread, NULL, "hyos-cachelog");
	if (IS_ERR(thread))
		pr_err("HyOS990 cachelog: não foi possível criar thread (%ld)\n",
			PTR_ERR(thread));
	return IS_ERR(thread) ? PTR_ERR(thread) : 0;
}
late_initcall(hyos_cachelog_init);

/* HyOS990: prazo de boot contado pelo kernel, antes de executar o /init. */
#include <linux/reboot.h>
#include <linux/seq_file.h>

static unsigned int hyos_boot_timeout = 300;
/* 0: aguardando confirmação; 1: boot concluído; 2: prazo vencido. */
static atomic_t hyos_boot_state = ATOMIC_INIT(0);
static DECLARE_WAIT_QUEUE_HEAD(hyos_boot_events);

static int __init hyos_boot_timeout_setup(char *value)
{
	unsigned int seconds;

	if (!value || kstrtouint(value, 10, &seconds) || seconds > 3600) {
		pr_warn("HyOS990 boot timer: parâmetro inválido, mantendo %u segundos\n",
			hyos_boot_timeout);
		return 1;
	}
	hyos_boot_timeout = seconds;
	return 1;
}
__setup("hyos.boot_timeout=", hyos_boot_timeout_setup);

static bool hyos_boot_arg_eq(const char *line, const char *arg)
{
	const char *p = line;
	size_t len = strlen(arg);

	while ((p = strstr(p, arg))) {
		if ((p == line || p[-1] == ' ') && (!p[len] || p[len] == ' '))
			return true;
		p++;
	}
	return false;
}

static bool hyos_boot_skip(const char *line)
{
	return hyos_boot_arg_eq(line, "bootmode=2") ||
		hyos_boot_arg_eq(line, "androidboot.mode=recovery") ||
		hyos_boot_arg_eq(line, "androidboot.mode=charger") ||
		hyos_boot_arg_eq(line, "androidboot.mode=charger-only") ||
		hyos_boot_arg_eq(line, "androidboot.mode=download") ||
		hyos_boot_arg_eq(line, "androidboot.fastbootd=true");
}

static bool hyos_boot_expired(time64_t elapsed)
{
	return hyos_boot_timeout && elapsed >= hyos_boot_timeout &&
		atomic_read(&hyos_boot_state) == 0;
}

static int hyos_boot_status(struct seq_file *seq, void *unused)
{
	seq_printf(seq, "prazo=%u\nsegundos=%lld\nestado=%d\n",
		hyos_boot_timeout, (long long)ktime_get_boottime_seconds(),
		atomic_read(&hyos_boot_state));
	return 0;
}

static int hyos_boot_open(struct inode *inode, struct file *file)
{
	return single_open(file, hyos_boot_status, NULL);
}

static ssize_t hyos_boot_confirm(struct file *file, const char __user *buffer,
				size_t count, loff_t *pos)
{
	bool completed;
	int ret, old;

	if (!capable(CAP_SYS_BOOT))
		return -EPERM;
	ret = kstrtobool_from_user(buffer, count, &completed);
	if (ret)
		return ret;
	if (!completed)
		return -EINVAL;
	old = atomic_cmpxchg(&hyos_boot_state, 0, 1);
	if (old == 2)
		return -ETIMEDOUT;
	if (!old) {
		pr_info("HyOS990 boot timer: boot confirmado, temporizador cancelado\n");
		/*
		 * HyOS990 0019: one last copy with boot=confirmed, so the ShitBootloader sees the
		 * confirmation even after a later reset; not waited for (the writer is init).
		 */
		if (READ_ONCE(hyos_worker_ready))
			hyos_cachelog_request("boot-confirmed");
	}
	wake_up_all(&hyos_boot_events);
	return count;
}

static const struct file_operations hyos_boot_ops = {
	.owner = THIS_MODULE,
	.open = hyos_boot_open,
	.read = seq_read,
	.write = hyos_boot_confirm,
	.llseek = seq_lseek,
	.release = single_release,
};

static int hyos_boot_timer_thread(void *unused)
{
	while (!kthread_should_stop() && atomic_read(&hyos_boot_state) == 0) {
		if (system_state >= SYSTEM_HALT)
			return 0;
		if (hyos_boot_expired(ktime_get_boottime_seconds())) {
			if (atomic_cmpxchg(&hyos_boot_state, 0, 2) != 0)
				return 0;
			pr_emerg("HyOS990 boot timer: prazo de %u segundos vencido; %s\n",
				hyos_boot_timeout, strstr(saved_command_line, "sbl.kexec=1") ?
				"normal restart (ShitBootloader)" : "recovery");
			/*
			 * kernel_restart solicita a cópia dos logs, com espera limitada.
			 * HyOS990 (02/12/2026): with the ShitBootloader loader (sbl.kexec=1) the
			 * restart is normal, so the loader counts the failed boot and rolls back.
			 */
			kernel_restart(strstr(saved_command_line, "sbl.kexec=1") ? NULL : "recovery");
			return 0;
		}
		wait_event_timeout(hyos_boot_events,
			atomic_read(&hyos_boot_state) != 0 || kthread_should_stop(), HZ);
	}
	return 0;
}

void __init hyos_boot_watchdog_start(void)
{
	struct task_struct *thread;
	struct proc_dir_entry *entry;

	if (IS_ENABLED(CONFIG_HYOS_LOADER)) {
		pr_info("HyOS990 boot timer: loader kernel, not armed\n");
		return;
	}
	if (!hyos_boot_timeout || hyos_boot_skip(saved_command_line)) {
		pr_info("HyOS990 boot timer: desativado neste boot\n");
		return;
	}
	entry = proc_create("hyos_boot_watchdog", 0600, NULL, &hyos_boot_ops);
	if (!entry) {
		pr_err("HyOS990 boot timer: interface indisponível, não será armado\n");
		return;
	}
	thread = kthread_run(hyos_boot_timer_thread, NULL, "hyos-boot-timer");
	if (IS_ERR(thread)) {
		proc_remove(entry);
		pr_err("HyOS990 boot timer: falha ao criar tarefa (%ld)\n", PTR_ERR(thread));
		return;
	}
	pr_info("HyOS990 boot timer: armado antes do init, prazo %u segundos desde o kernel\n",
		hyos_boot_timeout);
}
