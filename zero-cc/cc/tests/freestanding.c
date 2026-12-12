#define ELEMENTS(a) (sizeof(a) / sizeof((a)[0]))
struct point { int x, y; };
static const struct point points[] = {{2, 3}, {5, 7}};

long evaluate(int scale, const struct point *p)
{
    long total = 0;
    for (unsigned i = 0; i < ELEMENTS(points); ++i)
        total += (p[i].x + p[i].y) * scale;
    return total;
}

/* GAS uses ~0 as a case label when matching an unsigned opcode. */
static int opcode(unsigned direction)
{
    switch (direction) {
    case ~3U ... ~1U: return 4;
    case ~0: return 8;
    default: return 0;
    }
}

static int signed_range(int value)
{
    switch (value) {
    case -3 ... -1: return 1;
    default: return 0;
    }
}

struct operand {
    char tag;
    union {
        unsigned raw;
        struct { unsigned reg : 5, width : 3; };
    };
    int tail;
};

int answer(void)
{
    struct operand op = { .reg = 7, 3, .tail = 8 };
    if (op.reg != 7 || op.width != 3 || op.tail != 8 || op.raw != 103)
        return 1;
    if (opcode(~3U) != 4 || opcode(~2U) != 4 || opcode(~1U) != 4 || opcode(~4U)) return 2;
    if (signed_range(-4) || !signed_range(-3) || !signed_range(-2) ||
        !signed_range(-1) || signed_range(0)) return 3;
    unsigned n = 1;
    if ((unsigned long)-n != 0xffffffffUL || (unsigned long)~n != 0xfffffffeUL)
        return 4;
    double _Complex z = 2.0i;
    if (!(_Bool)z || (_Bool)-0.0 || !(n || ++n) || n != 1)
        return 5;
    return evaluate(2, points) + opcode(~0U);
}
