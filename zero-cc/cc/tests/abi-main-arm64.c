typedef long (*operation)(long, long, long, long, long, long, long, long, long, long);
extern long weighted(long, long, long, long, long, long, long, long, long, long);
extern long through_pointer(operation);
extern int narrow(signed char, unsigned char, short, unsigned short);

extern double ratio(unsigned long, unsigned long);
extern float mixed(long, float, double, double, double, double, double, double, double, double, long);

struct pair { long a, b; };
struct large { long a, b, c; };
struct floats { float a, b, c; };
extern struct pair reverse(struct pair);
extern struct large rotate(struct large);
extern struct floats shift(struct floats);
extern double varargs(int, ...);
extern double var_hfa(int, ...);

extern long double quad_ratio(long double, unsigned long);
extern double _Complex complex_product(double _Complex, double _Complex);

int main(void)
{
    if (quad_ratio(1.0L, 2) != 0x1.0000000000000000000000000001p-1L ||
        complex_product(2.0 + 3.0i, -1.0 + 4.0i) != -14.0 + 5.0i) return 3;
    struct pair pair = {12, 42};
    struct large large = {1, 2, 3};
    struct floats floats = {2.5f, 1.f, 4.f};
    if (reverse(pair).a != 42 || rotate(large).c != 1 || large.c != 3 ||
        shift(floats).c != 4.5f || var_hfa(0, floats) != 7.5) return 1;
    if (varargs(9, 1L, 1., 2L, 2., 3L, 3., 4L, 4., 5L, 5.,
                6L, 6., 7L, 7., 8L, 8., 9L, 9., large) != 95.) return 2;
    return through_pointer(weighted) != 383 ||
           weighted(1,2,3,4,5,6,7,8,9,10) != 383 ||
           !narrow(-2,254,-300,65534) || ratio(3, 4) != 0.75 ||
           ratio(1UL << 63, 1UL << 62) != 2.0 || ratio(1, 0) ||
           mixed(1, 0.5f, 2, 3, 4, 5, 6, 7, 8, 9, 10) != 60.5f;
}
