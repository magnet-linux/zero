# Independent rebuild of the committed interpreter seed. Keep the GCC
# options in sync with ../bootstrap/chroot/rebuild.sh.
SEED_CC ?= gcc
SEED_OPT ?= -Oz
LD ?= ld
STRIP_SOURCE := ../bootstrap/chroot/strip-sections.c
SEED_ARCH ?= $(subst aarch64,arm64,$(shell uname -m))
SEED ?= ./zero-$(SEED_ARCH)
ifeq ($(SEED_ARCH),arm64)
SEED_MACHINE := EM_AARCH64
TARGET_FLAGS := -mgeneral-regs-only
SIZE_FLAGS := -mcmodel=tiny -fno-guess-branch-probability -fno-shrink-wrap -fno-thread-jumps
else
SEED_MACHINE := EM_X86_64
TARGET_FLAGS := -m64
SIZE_FLAGS := -fno-jump-tables
endif
SEED_CFLAGS := $(TARGET_FLAGS) $(SIZE_FLAGS) -std=gnu11 $(SEED_OPT) -ffreestanding -fno-pie \
               -fno-stack-protector -fno-asynchronous-unwind-tables -fno-unwind-tables \
               -fomit-frame-pointer -fno-tree-forwprop -fno-tree-dominator-opts \
               -fno-optimize-sibling-calls

.DELETE_ON_ERROR:
.PHONY: all check check-rebuild rebuild-seed clean
all: rebuild-seed

build:
	mkdir -p $@

# Optional starting interpreter for the convergence test inside the bootstrap root.
build/host-zero: zero.c Makefile | build
	$(CC) $(TARGET_FLAGS) -std=gnu11 -Os -ffreestanding -fno-pie -fno-stack-protector -nostdlib -static $< -o $@

build/interpreter.o: zero.c Makefile | build
	$(SEED_CC) $(SEED_CFLAGS) -c $< -o $@

# GNU ld 2.40 in the bootstrap ignores -z nosectionheader. On older linkers
# run the same host-side ELF trimming step as the bootstrap.
build/zero: build/interpreter.o image.ld $(wildcard $(STRIP_SOURCE))
	@set -e; if $(LD) --help | grep -q nosectionheader; then \
		$(LD) -z nosectionheader -T image.ld -o $@ $<; \
	else \
		$(LD) -T image.ld -o $@ $<; \
		$(CC) -DSEED_MACHINE=$(SEED_MACHINE) $(STRIP_SOURCE) -o build/strip-sections; \
		build/strip-sections $@; \
	fi
	wc -c $@
	test "$$(wc -c < $@)" -lt 4096

rebuild-seed: build/zero

# The checked-in executables are inputs. Rebuild under build/.
zero zero-x86_64 zero-arm64: ;

check: $(SEED)
check-rebuild: build/zero
check check-rebuild:
	sh tests/seed.sh "$(abspath $<)" $(SEED_ARCH)
	sh lib/tests/check.sh "$(abspath $<)" $(SEED_ARCH)

clean:
	$(RM) -r build
