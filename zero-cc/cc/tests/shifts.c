static int folded = -2 >> 1U;
static unsigned folded_unsigned = 0x80000000U >> 1LL;

int answer(void)
{
    int negative = -2;
    unsigned count = 1;
    unsigned char narrow = 128;
    unsigned high = 0x80000000U;
    struct { unsigned value : 3; unsigned long word : 32; } bits = {7, 0x80000000U};

    if (sizeof(1 << 1LL) != sizeof(int) ||
        sizeof(narrow << 1LL) != sizeof(int) ||
        sizeof(1ULL >> count) != sizeof(unsigned long long) ||
        sizeof(bits.word >> count) != sizeof(unsigned int))
        return 1;
    if (folded != -1 || (negative >> count) != -1)
        return 2;
    if (folded_unsigned != 0x40000000U || (high >> 1LL) != folded_unsigned ||
        (bits.word >> count) != folded_unsigned)
        return 3;
    negative >>= count;
    narrow <<= count;
    if (negative != -1 || narrow != 0 || (bits.value << 0U) - 8 >= 0)
        return 4;
    return 42;
}
