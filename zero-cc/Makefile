# Build the native toolchain using only the sibling package's seed.
SEED := ../zero/zero
COMPILER := build/zeroc
LIB := ../zero/lib/memory.zero ../zero/lib/common.zero
ELF := lib/elf.zero
ARCHIVE := lib/archive.zero
TOOLS := as/as ld/ld ar/ar $(COMPILER) cc/cc cc/cc1
.DELETE_ON_ERROR:
.PHONY: all check check-bootstrap clean
all: $(TOOLS)

# The executable seed is a tracked input. Suppress Make's implicit C link rule.
$(SEED): ;

build:
	mkdir -p $@

build/zeroc.zero: $(LIB) ../zeroc/zeroc.zero
build/as.zero: $(LIB) $(ELF) as/as.zero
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
	$(MAKE) -C ../zero build/interpreter.o
	cd ../zero && sh tests/check.sh
	cd ../zero && ZEROC=../zero-cc/build/zeroc ZERO_AS=../zero-cc/as/as ZERO_LD=../zero-cc/ld/ld sh lib/tests/check.sh
	sh as/tests/check.sh
	sh ld/tests/check.sh
	sh ar/tests/check.sh
	cd ../zeroc && ZEROC=../zero-cc/build/zeroc ZERO_AS=../zero-cc/as/as ZERO_LD=../zero-cc/ld/ld sh tests/check.sh
	sh cc/tests/check.sh

check-bootstrap: all
	sh tests/bootstrap.sh

clean:
	$(RM) -r build $(TOOLS)

.SECONDARY:
