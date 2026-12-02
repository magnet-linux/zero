# Build the Zero compiler using the seed interpreter and GNU binutils.
SEED := ../zero/zero
LIB := ../zero/lib/memory.zero ../zero/lib/common.zero
.DELETE_ON_ERROR:
.PHONY: all check clean
all: zeroc

# The executable seed is a tracked input. Suppress Make's implicit C link rule.
$(SEED): ;

build:
	mkdir -p $@

build/zeroc.zero: $(LIB) zeroc.zero | build
	cat $^ > $@

build/zeroc.s: build/zeroc.zero $(SEED)
	$(SEED) $< -o $@ $<

build/zeroc.o: build/zeroc.s
	$(AS) -o $@ $<

zeroc: build/zeroc.o
	$(LD) -o $@ $<

check: all
	sh tests/check.sh
	cd ../zero && ZEROC=../zeroc/zeroc sh lib/tests/check.sh

clean:
	$(RM) -r build zeroc
