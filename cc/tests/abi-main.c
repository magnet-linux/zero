struct pair { double x; long y; };
long arguments(int, ...);
int bitfields(void);

int main(void)
{
    long sum = arguments(1, 1, 2, 3, 4, 5, 6, 7, 8,
                         1., 2., 3., 4., 5., 6., 7., 8., 9., 10.,
                         (struct pair){2., 3}, 4.L);
    return sum != 101 || !bitfields();
}
