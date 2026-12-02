# Independent rebuild of the committed interpreter seed.
SEED_CC ?= gcc
LD ?= ld
SEED_CFLAGS := -m64 -std=gnu11 -Oz -ffreestanding -fPIC -fno-stack-protector \
               -fno-asynchronous-unwind-tables -fomit-frame-pointer -momit-leaf-frame-pointer \
               -fno-tree-forwprop -fno-guess-branch-probability -fno-inline-functions-called-once \
               -ffunction-sections -fdata-sections -fno-optimize-sibling-calls

.DELETE_ON_ERROR:
.PHONY: all check rebuild-seed clean
all: rebuild-seed

build:
	mkdir -p $@

# Optional starting interpreter for the convergence test inside the bootstrap root.
build/host-zero: zero.c Makefile | build
	$(CC) -m64 -std=gnu11 -Os -ffreestanding -fno-stack-protector -nostdlib -static -no-pie $< -o $@

build/interpreter.o: zero.c Makefile | build
	$(SEED_CC) $(SEED_CFLAGS) -c $< -o $@

build/zero: build/interpreter.o image.ld
	$(LD) -z nosectionheader -T image.ld -o $@ $<
	test "$$(wc -c < $@)" -le 4095

rebuild-seed: build/zero

# The checked-in executable is an input. Rebuild it under build/.
zero: ;

check: zero
	sh tests/check.sh
	sh lib/tests/check.sh

clean:
	$(RM) -r build
