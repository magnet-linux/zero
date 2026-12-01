# Only the seed interpreter uses the host compiler and linker.
SEED_CC ?= gcc
LD ?= ld
SEED_CFLAGS := -m64 -std=gnu11 -Oz -ffreestanding -fPIC -fno-stack-protector \
               -fno-asynchronous-unwind-tables -fomit-frame-pointer -momit-leaf-frame-pointer \
               -fno-tree-forwprop -fno-guess-branch-probability -fno-inline-functions-called-once \
               -ffunction-sections -fdata-sections -fno-optimize-sibling-calls
SEED := zero/zero
COMPILER := zeroc/zeroc
LIB := lib/memory.zero lib/common.zero
ELF := lib/elf.zero
ARCHIVE := lib/archive.zero
TOOLS := as/as ld/ld ar/ar $(COMPILER) cc/cc cc/cc1
.DELETE_ON_ERROR:
.PHONY: all check check-bootstrap clean
all: $(TOOLS)

build:
	mkdir -p $@

build/interpreter.o: zero/zero.c Makefile | build
	$(SEED_CC) $(SEED_CFLAGS) -c $< -o $@

$(SEED): build/interpreter.o zero/image.ld
	$(LD) -z nosectionheader -T zero/image.ld -o $@ $<
	@bytes=$$(wc -c < $@); if [ "$$bytes" -gt 4095 ]; then \
	    echo "Interpreter exceeds the size budget: $$bytes bytes (maximum 4095)" >&2; exit 1; \
	fi

build/zeroc.zero: $(LIB) zeroc/zeroc.zero
build/as.zero: $(LIB) $(ELF) as/as.zero as/x87.zero
build/ar.zero: $(LIB) $(ELF) $(ARCHIVE) ar/ar.zero
build/ld.zero: $(LIB) $(ELF) $(ARCHIVE) ld/ld.zero
build/cc.zero: $(LIB) cc/driver.zero
build/cc1.zero: $(LIB) cc/token.zero cc/preprocess.zero cc/types.zero cc/expr.zero \
                cc/float.zero cc/complex.zero cc/codegen.zero cc/abi.zero cc/init.zero cc/asm.zero cc/cc.zero
build/zeroc.zero build/as.zero build/ar.zero build/ld.zero build/cc.zero build/cc1.zero: | build
	cat $^ > $@

build/zeroc.s: $(SEED) build/zeroc.zero
	$(SEED) build/zeroc.zero -o $@ build/zeroc.zero

build/zeroc.o: $(SEED) build/as.zero build/zeroc.s
	$(SEED) build/as.zero -o $@ build/zeroc.s

$(COMPILER): $(SEED) build/ld.zero build/zeroc.o
	$(SEED) build/ld.zero -o $@ build/zeroc.o

build/%.s: build/%.zero $(COMPILER)
	$(COMPILER) -o $@ $<

build/as.o: build/as.s build/as.zero $(SEED)
	$(SEED) build/as.zero -o $@ $<

as/as: build/as.o build/ld.zero $(SEED)
	$(SEED) build/ld.zero -o $@ $<

build/ld.o build/ar.o: build/%.o: build/%.s as/as
	as/as -o $@ $<

ld/ld: build/ld.o build/ld.zero $(SEED)
	$(SEED) build/ld.zero -o $@ $<

ar/ar: build/ar.o ld/ld
	ld/ld -o $@ $<

build/cc1.s: build/cc1.zero $(COMPILER)
	$(COMPILER) --max-depth=8192 -o $@ $<

build/cc.o build/cc1.o: build/%.o: build/%.s as/as
	as/as -o $@ $<

cc/cc cc/cc1: cc/%: build/%.o ld/ld
	ld/ld -o $@.tmp $<
	mv $@.tmp $@

check: all
	sh zero/tests/check.sh
	sh lib/tests/check.sh
	sh as/tests/check.sh
	sh ld/tests/check.sh
	sh ar/tests/check.sh
	sh zeroc/tests/check.sh
	sh cc/tests/check.sh

check-bootstrap: all
	sh zeroc/tests/bootstrap.sh

clean:
	$(RM) -r build $(SEED) $(TOOLS)

.SECONDARY:
