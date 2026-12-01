.NOTPARALLEL:
.PHONY: all check check-bootstrap clean
all check check-bootstrap:
	$(MAKE) -C zero-cc $@

clean:
	$(MAKE) -C zero-cc clean
	$(MAKE) -C zeroc clean
	$(MAKE) -C zero clean
