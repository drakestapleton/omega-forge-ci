.PHONY: all build gate bench clean

OMC ?= $(HOME)/canon/omega-mv/seed/out/omc
SHA256_OM ?= $(HOME)/canon/omega-mv/seed/ng/sha256.om

all: build

build:
	OMC="$(OMC)" SHA256_OM="$(SHA256_OM)" sh build.sh

gate: build
	taskset -c 8 ./bin/forge-ci-gate

bench: build
	taskset -c 8 sh tests/run_h2h_bench.sh

clean:
	rm -rf bin/ tmp/ fixtures/c16/out/ fixtures/om16/out/
