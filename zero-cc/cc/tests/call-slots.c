extern int zero_slots(int tag, ...);

static int sum(int a, int b)
{
    return a + b;
}

static int scopes(unsigned long caller)
{
    int n;
    { int a[256]; a[0] = 20; n = a[0]; }
    { int b[256]; b[0] = 22; n += b[0]; }

    /* Both targets grow the stack down. Only one array is live at a time. */
    if (!caller)
        return scopes((unsigned long)&n);
    if (caller - (unsigned long)&n >= 2048 || n != 42)
        return 1;

    /* Deferred code for the second argument must not overwrite the first. */
    return sum(n, ({ { int tmp = 7; tmp++; } 0; })) != 42;
}

int answer(void)
{
    struct entry { long words[3]; } entries[4];
    struct entry *first = &entries[0], *last = &entries[3];
    if (first - last != -3 || last - first != 3)
        return 1;
    if (zero_slots(1, 0, 3, 4, 5, 6, 0, 8, 0))
        return 2;
    return scopes(0);
}
