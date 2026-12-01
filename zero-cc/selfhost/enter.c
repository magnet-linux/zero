/* Enter a private build root. Bind only kernel interfaces and the named source
   directories, so upstream /bin/sh shebangs resolve to the bootstrapped ash. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <unistd.h>

static void fail(const char *what)
{
    perror(what);
    exit(1);
}

static void write_map(const char *path, const char *contents)
{
    int fd = open(path, O_WRONLY);
    if (fd < 0 || write(fd, contents, strlen(contents)) != (ssize_t)strlen(contents)
        || close(fd) < 0)
        fail(path);
}

static void bind_dir(const char *source, const char *target)
{
    if (mount(source, target, NULL, MS_BIND | MS_REC, NULL) < 0)
        fail(target);
}

int main(int argc, char **argv)
{
    if (argc < 4) return 2;
    char uid[64], gid[64];
    snprintf(uid, sizeof uid, "0 %u 1\n", (unsigned)getuid());
    snprintf(gid, sizeof gid, "0 %u 1\n", (unsigned)getgid());
    if (unshare(CLONE_NEWUSER | CLONE_NEWNS) < 0) fail("unshare");
    write_map("/proc/self/setgroups", "deny");
    write_map("/proc/self/uid_map", uid);
    write_map("/proc/self/gid_map", gid);
    if (mount(NULL, "/", NULL, MS_REC | MS_PRIVATE, NULL) < 0) fail("private mount");
    if (chdir(argv[1]) < 0) fail(argv[1]);
    bind_dir("/proc", "proc");
    bind_dir("/dev", "dev");
    int i = 2;
    while (i + 1 < argc && strcmp(argv[i], "--") != 0) {
        bind_dir(argv[i], argv[i+1]);
        i += 2;
    }
    if (i + 1 >= argc || strcmp(argv[i], "--") != 0) return 2;
    if (chroot(".") < 0 || chdir("/") < 0) fail("chroot");
    char *jobs = getenv("NIX_BUILD_CORES");
    char parallel[64];
    snprintf(parallel, sizeof parallel, "JOBS=%s", jobs && atoi(jobs) > 0 ? jobs : "1");
    char *env[] = { "PATH=/usr/bin:/bin", "SHELL=/bin/sh", "HOME=/tmp",
                    "LC_ALL=C", "TZ=UTC0", "SOURCE_DATE_EPOCH=0", parallel, NULL };
    execve(argv[i+1], argv+i+1, env);
    fail(argv[i+1]);
}
