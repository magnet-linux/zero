AS = as
LD = ld
OBJCOPY = objcopy
.DELETE_ON_ERROR:

.PHONY: all clean check-size
all: check-size

build:
	mkdir -p $@

build/interpreter.o: zero.s runtime.inc runtime-layout.s runtime-body.s | build
	$(AS) --64 -Os -o $@ $<

build/image.elf: build/interpreter.o image.ld
	$(LD) -T image.ld -o $@ $<

zero: build/image.elf
	$(OBJCOPY) --strip-section-headers $< $@
	@wc -c $@

check-size: zero
	@bytes=$$(wc -c < $<); \
	if [ "$$bytes" -ge 4096 ]; then \
	    echo "Interpreter exceeds the size budget: $$bytes bytes (maximum 4095)" >&2; exit 1; \
	fi

clean:
	$(RM) zero build/interpreter.o build/image.elf
	@if [ -d build ]; then rmdir --ignore-fail-on-non-empty build; fi
