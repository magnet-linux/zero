extern int zero_slots(int tag, ...);

int answer(void)
{
    struct entry { long words[3]; } entries[4];
    struct entry *first = &entries[0], *last = &entries[3];
    if (first - last != -3 || last - first != 3)
        return 1;
    return zero_slots(1, 0, 3, 4, 5, 6, 0);
}
