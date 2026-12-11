/* GNU ld 2.40 predates -z nosectionheader. Retain the ELF and program
   headers and the entire file-backed load image. */
#include <elf.h>
#include <fcntl.h>
#include <stdint.h>
#include <unistd.h>
/* A host trimming a cross build can supply the target's ELF machine ID. */
#ifndef SEED_MACHINE
#if defined(__aarch64__)
#define SEED_MACHINE EM_AARCH64
#elif defined(__x86_64__)
#define SEED_MACHINE EM_X86_64
#endif
#endif
int main(int argc, char **argv)
{
    if (argc != 2) return 1;
    int fd = open(argv[1], O_RDWR);
    Elf64_Ehdr h;
    if (fd < 0 || read(fd, &h, sizeof h) != sizeof h ||
        h.e_machine != SEED_MACHINE || h.e_type != ET_EXEC ||
        h.e_phentsize != sizeof(Elf64_Phdr)) return 1;
    off_t end = h.e_phoff + h.e_phnum * sizeof(Elf64_Phdr);
    for (unsigned i = 0; i < h.e_phnum; ++i) {
        Elf64_Phdr ph;
        if (pread(fd, &ph, sizeof ph, h.e_phoff + i * sizeof ph) != sizeof ph) return 1;
        if (ph.p_offset + ph.p_filesz > (uint64_t)end) end = ph.p_offset + ph.p_filesz;
    }
    h.e_shoff = h.e_shnum = h.e_shentsize = h.e_shstrndx = 0;
    return pwrite(fd, &h, sizeof h, 0) != sizeof h || ftruncate(fd, end) || close(fd);
}
