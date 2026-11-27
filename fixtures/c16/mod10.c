/* mod10.c: Fibonacci-mod64 spectral mix (bit-exact parity with fixtures/om16/mod10.om) */
#include <stdint.h>
#include <stdio.h>

static inline uint64_t rotl64(uint64_t x, unsigned r) {
    return (x << r) | (x >> (64u - r));
}

static inline uint64_t rotr64(uint64_t x, unsigned r) {
    return (x >> r) | (x << (64u - r));
}

static uint64_t compute_digest(void) {
    const uint64_t SEED   = 15566598209576043074ULL;
    const uint64_t MULT   = 1334009975649890238ULL;
    const uint64_t GOLDEN = 11400714819323198485ULL;
    const uint64_t FNV_P  = 1099511628211ULL;
    uint64_t st[16];
    for (uint64_t k = 0; k < 16; k++) {
        st[k] = SEED ^ ((k + 1ULL) * MULT);
    }
    uint64_t acc = SEED;
    for (uint64_t i = 0; i < 1024ULL; i++) {
        uint64_t idx = i & 15ULL;
        uint64_t nxt = (i + 5ULL) & 15ULL;
        uint64_t a = st[idx];
        uint64_t b = st[nxt];
        uint64_t t = b ^ (i * GOLDEN);
        uint64_t v = (a * MULT) + t;
        v = rotl64(v, 23u) ^ rotr64(a + i, 19u);
        st[idx] = v;
        acc = ((acc ^ v) * FNV_P) + (i + 1ULL);
    }
    for (uint64_t j = 0; j < 16; j++) {
        unsigned sh = (unsigned)((j % 13ULL) + 1ULL);
        acc ^= rotl64(st[j], sh);
    }
    return acc;
}

int main(void) {
    const uint64_t WANT = 4652499255180827630ULL;
    uint64_t got = compute_digest();
    printf("MOD10_OK=%llu\n", (unsigned long long)got);
    return (got == WANT) ? 0 : 1;
}
