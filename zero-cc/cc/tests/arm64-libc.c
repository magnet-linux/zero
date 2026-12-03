#include <stdio.h>
#include <string.h>

int main(void)
{
    volatile long double x = 1.5L;
    FILE *f = tmpfile();
    if (!f) return 1;
    if (fprintf(f, "%.2Lf %lu\n", x * 2.5L, (unsigned long)(x + 10)) < 0 ||
        fseek(f, 0, SEEK_SET)) return 2;
    char buf[32];
    if (!fgets(buf, sizeof buf, f) || strcmp(buf, "3.75 11\n")) return 3;
    return fclose(f) != 0;
}
