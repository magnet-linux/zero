struct pair { double x; long y; };
struct bits { unsigned a : 3, b : 5, c : 7; };
static int tentative;
static int tentative = 11;

long arguments(int tag, ...)
{
    __builtin_va_list a, b;
    __builtin_va_start(a, tag);
    __builtin_va_copy(b, a);
    long sum = 0;
    for (int i = 0; i < 8; i++) sum += __builtin_va_arg(a, int);
    for (int i = 0; i < 10; i++) sum += __builtin_va_arg(a, double);
    struct pair p = __builtin_va_arg(a, struct pair);
    sum += p.x + p.y + __builtin_va_arg(a, long double);
    sum += __builtin_va_arg(b, int);
    __builtin_va_end(a);
    __builtin_va_end(b);
    return sum;
}

int bitfields(void)
{
    struct bits v = {5, 27, 69};
    unsigned k = v.b++;
    v.b ^= 4;
    return k == 27 && v.a == 5 && v.b == 24 && v.c == 69 && tentative == 11;
}
