typedef long (*operation)(long, long, long, long, long, long, long, long, long, long);

long weighted(long a, long b, long c, long d, long e, long f, long g, long h, long i, long j)
{
    return -a + 2*b + 3*c + 4*d + 5*e + 6*f + 7*g + 8*h + 9*i + 10*j;
}

long through_pointer(operation fn)
{
    return fn(1, 2, 3, 4, 5, 6, 7, 8, 9, 10);
}

int narrow(signed char a, unsigned char b, short c, unsigned short d)
{
    return a == -2 && b == 254 && c == -300 && d == 65534;
}

double ratio(unsigned long collisions, unsigned long searches)
{
    return searches ? (double)collisions / (double)searches : 0.0;
}

float mixed(long first, float a, double b, double c, double d, double e,
            double f, double g, double h, double i, long last)
{
    return (float)(first + a + b - c + d * e + f + g + h + i + last);
}

struct pair { long a, b; };
struct large { long a, b, c; };
struct floats { float a, b, c; };
struct pair reverse(struct pair p) { struct pair r = {p.b, p.a}; return r; }
struct large rotate(struct large p) { struct large r = {p.b, p.c, p.a}; return r; }
struct floats shift(struct floats x) { x.c += 0.5f; return x; }

double varargs(int n, ...)
{
    __builtin_va_list ap, copy;
    __builtin_va_start(ap, n);
    double result = 0;
    for (int i = 0; i < n; ++i) {
        result += __builtin_va_arg(ap, long);
        result += __builtin_va_arg(ap, double);
    }
    __builtin_va_copy(copy, ap);
    result += __builtin_va_arg(ap, struct large).b;
    result += __builtin_va_arg(copy, struct large).c;
    __builtin_va_end(ap);
    __builtin_va_end(copy);
    return result;
}

double var_hfa(int n, ...)
{
    __builtin_va_list ap;
    __builtin_va_start(ap, n);
    struct floats x = __builtin_va_arg(ap, struct floats);
    __builtin_va_end(ap);
    return x.a + x.b + x.c;
}

long double quad_ratio(long double x, unsigned long y)
{
    return (x + 0x1p-112L) / y;
}

double _Complex complex_product(double _Complex a, double _Complex b)
{
    return a*b;
}
