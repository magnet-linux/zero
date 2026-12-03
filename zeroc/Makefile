# The x86-64 seed builds both host executables. Each emitter selects its target.
SEED := ../zero/zero-x86_64
LIB := ../zero/lib/memory.zero ../zero/lib/common.zero
X86_LIB := ../zero/lib/linux-x86_64.zero $(LIB)
ARM_LIB := ../zero/lib/linux-arm64.zero $(LIB)
.DELETE_ON_ERROR:
.PHONY: all check clean
all: zeroc zeroc-arm64

$(SEED): ;

build:
	mkdir -p $@

build/zeroc.zero: $(X86_LIB) zeroc.zero emit-x86_64.zero | build
	cat $^ > $@

build/cross-arm64.zero: $(X86_LIB) zeroc.zero emit-arm64.zero | build
	cat $^ > $@

build/native-arm64.zero: $(ARM_LIB) zeroc.zero emit-arm64.zero | build
	cat $^ > $@

build/zeroc.s: build/zeroc.zero $(SEED)
	$(SEED) $< -o $@ $<

build/cross-arm64.s: build/cross-arm64.zero zeroc-x86_64
	./zeroc-x86_64 -o $@ $<

build/%.o: build/%.s
	$(AS) -o $@ $<

zeroc-x86_64: build/zeroc.o
	$(LD) -o $@ $<

zeroc: zeroc-x86_64
	ln -sf zeroc-x86_64 $@

zeroc-arm64: build/cross-arm64.o
	$(LD) -o $@ $<

build/native-arm64.s: build/native-arm64.zero zeroc-arm64
	./zeroc-arm64 -o $@ $<

check: all
	sh tests/check.sh
	cd ../zero && ZEROC=../zeroc/zeroc sh lib/tests/check.sh

clean:
	$(RM) -r build zeroc zeroc-x86_64 zeroc-arm64
