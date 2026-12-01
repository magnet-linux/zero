# Independent seed rebuild and standalone Zero development with GNU binutils.
SEED_CC ?= gcc
LD ?= ld
SEED_CFLAGS := -m64 -std=gnu11 -Oz -ffreestanding -fPIC -fno-stack-protector \
               -fno-asynchronous-unwind-tables -fomit-frame-pointer -momit-leaf-frame-pointer \
               -fno-tree-forwprop -fno-guess-branch-probability -fno-inline-functions-called-once \
               -ffunction-sections -fdata-sections -fno-optimize-sibling-calls

LIB := lib/memory.zero lib/common.zero
.DELETE_ON_ERROR:
.PHONY: all check rebuild-seed clean
all: zeroc/zeroc

build:
	mkdir -p $@

build/interpreter.o: zero.c Makefile | build
	$(SEED_CC) $(SEED_CFLAGS) -c $< -o $@

build/seed: build/interpreter.o image.ld
	$(LD) -z nosectionheader -T image.ld -o $@ $<
	test "$$(wc -c < $@)" -le 4095

rebuild-seed: build/seed

build/zeroc.zero: $(LIB) zeroc/zeroc.zero | build
	cat $^ > $@

build/zeroc.s: seed build/zeroc.zero
	./seed build/zeroc.zero -o $@ build/zeroc.zero

build/zeroc.o: build/zeroc.s
	$(AS) -o $@ $<

zeroc/zeroc: build/zeroc.o
	$(LD) -o $@ $<

check: all
	sh tests/check.sh
	sh lib/tests/check.sh
	sh zeroc/tests/check.sh

clean:
	$(RM) -r build zeroc/zeroc
