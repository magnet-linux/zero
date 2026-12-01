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
    case ~0: return 8;
    default: return 0;
    }
}

int answer(void) { return evaluate(2, points) + opcode(~0U); }
