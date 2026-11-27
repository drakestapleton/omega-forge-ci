# Equivalent 16-module ISO C11 baseline (gcc -O2 + make)
# Note: zero hermetic sandbox, zero BFT compiler consensus, mtime-only incremental cache, zero attestation chain.
CC ?= gcc
CFLAGS ?= -O2 -std=c11 -Wall -Wextra
OUT_DIR ?= out
MODS = mod00 mod01 mod02 mod03 mod04 mod05 mod06 mod07 mod08 mod09 mod10 mod11 mod12 mod13 mod14 mod15
BINS = $(addprefix $(OUT_DIR)/,$(MODS))

.PHONY: all test clean

all: $(BINS)

$(OUT_DIR):
	mkdir -p $(OUT_DIR)

$(OUT_DIR)/%: %.c | $(OUT_DIR)
	$(CC) $(CFLAGS) $< -o $@

test: all
	@for b in $(BINS); do ./$$b >/dev/null || exit 1; done

clean:
	rm -rf $(OUT_DIR)
