/* GCC's soft-fp uses these builtins for optional fast paths and normalization. */
#define __builtin_constant_p(x) 0
static inline int zero_clz(unsigned x)
{
    unsigned n;
    __asm__("clz %w0,%w1" : "=r"(n) : "r"(x));
    return n;
}
static inline int zero_clz64(unsigned long x)
{
    unsigned long n;
    __asm__("clz %0,%1" : "=r"(n) : "r"(x));
    return n;
}
#define __builtin_clz(x) zero_clz(x)
#define __builtin_clzl(x) zero_clz64(x)
#define __builtin_clzll(x) zero_clz64(x)
#define __builtin_expect(x, expected) (x)
#define __FLT_MAX__ 0x1.fffffep127f
#define __FLT_MIN__ 0x1p-126f
