#include <stddef.h>
#include <stdint.h>

// Linux enters with argc and argv on the stack. run() exits via syscall.
#ifdef __aarch64__
__asm__(".text\n.global _start\n_start:\nldr w0,[sp]\nadd x1,sp,#8\nbl run\n");
#else
__asm__(".text\n"
        ".global _start\n"
        "_start:\n"
        "mov (%rsp), %edi\n"
        "lea 8(%rsp), %rsi\n"
        "call run\n");
#endif

typedef uint64_t W;
typedef unsigned char Byte;
typedef W (*Native)(W, W, W, W, W, W);
typedef struct Node Node;
typedef struct Name Name;
typedef struct Bind Bind;
struct Node {
    // A syntax tag, a builtin number, or the address of an interned Name.
    W tag;
    union {
        W val;
        Native code;
    };
    Node *child, *next;
    unsigned line;
};
struct Name {
    Name *next;
    // The parameter list is the function record. Its next node starts
    // the body and its otherwise unused value holds a defasm entry.
    Node *fn;
    const char *text;
};
struct Bind {
    Bind *next;
    W id, val;
};
struct state {
    Byte *p, *end;
    Byte *heap, *limit;
    Name *names;
    Bind *env;
    unsigned line, checking, depth;
    W argc;
    char **argv;
};
// The compact GCC link has no writable globals. Keep g in a callee-saved
// register, which native functions must preserve. Clang's host build uses
// ordinary storage because it cannot reserve these registers globally.
#if defined(__clang__)
static struct state *g;
#elif defined(__aarch64__)
register struct state *g asm("x19");
#else
register struct state *g asm("rbx");
#endif

#ifdef __aarch64__
static inline long sys6(long nr, long a, long b, long c, long d, long e, long f) {
    register long x8 asm("x8") = nr, x0 asm("x0") = a, x1 asm("x1") = b,
                  x2 asm("x2") = c, x3 asm("x3") = d, x4 asm("x4") = e, x5 asm("x5") = f;
    asm volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory", "cc");
    return x0;
}
static inline long sys3(long nr, long a, long b, long c) {
    register long x8 asm("x8") = nr, x0 asm("x0") = a, x1 asm("x1") = b, x2 asm("x2") = c;
    asm volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory", "cc");
    return x0;
}
static inline long sys1(long nr, long a) {
    register long x8 asm("x8") = nr, x0 asm("x0") = a;
    asm volatile("svc #0" : "+r"(x0) : "r"(x8) : "memory", "cc");
    return x0;
}
// openat(AT_FDCWD, path, O_RDONLY) ignores the mode argument.
#define open_input(p) sys3(56, -100, (long)(p), 0)
enum { NR_exit = 93, NR_write = 64, NR_read = 63, NR_close = 57, NR_mprotect = 226 };
#else
#define open_input(p) sys3(2, (long)(p), 0, 0)
enum { NR_exit = 60, NR_write = 1, NR_read = 0, NR_close = 3, NR_mprotect = 10 };
static inline long sys3(long nr, long a, long b, long c) {
    asm volatile("syscall" : "+a"(nr) : "D"(a), "S"(b), "d"(c) : "rcx", "r11", "memory");
    return nr;
}
static inline long sys1(long nr, long a) {
    asm volatile("syscall" : "+a"(nr) : "D"(a) : "rcx", "r11", "memory");
    return nr;
}
#endif
enum {
    LIST,
    NUM,
    STR,
    ADD, SUB, EQ, LT,
    STORE, OFFSET, BYTE, STORE8, MUL, DIV, AND, OR, XOR, SHL, SHR, SAR,
    LOAD, ARGV, ARGC, IF,
    DEFUN, DEFASM, LET, DEFER, SET, WHILE, DO
};
// The first four spellings cannot name locals. Eager builtins are
// ordered by decreasing arity, followed by the special forms.
static const char names[] __attribute__((aligned(1))) =
    "+\0-\0=\0<\0store\0offset\0byte\0store8\0mul\0udiv\0and\0or\0xor\0shl\0shr\0sar\0"
    "load\0argv\0argc\0if\0defun\0defasm\0let\0defer\0set\0while\0do";
static __attribute__((noreturn)) void quit(int status) {
    sys1(NR_exit, status);
    __builtin_unreachable();
}
static __attribute__((noinline)) const char *strend(const char *s) {
    while (*s)
        ++s;
    return s;
}
static __attribute__((noinline)) int equal(const char *a, const char *b) {
    while (*a && *a == *b)
        ++a, ++b;
    return *a == *b;
}
static __attribute__((noinline)) void out(long fd, const char *s, size_t n) {
    while (n) {
        long k = sys3(NR_write, fd, (long)s, n);
        if (k == -4)
            continue;
        if (k < 1)
            quit(1);
        s += k;
        n -= k;
    }
}
// The result on stdout ends with a newline. A diagnostic continues after its line number.
static void dec(long fd, int64_t v) {
    char buf[21], *end = buf + sizeof buf, *p = end;
    if (fd == 1)
        *--p = '\n';
    W n = v < 0 ? 0 - (W)v : (W)v;
    do {
        *--p = '0' + n % 10;
        n /= 10;
    } while (n);
    if (v < 0)
        *--p = '-';
    out(fd, p, end - p);
}
// Keep runtime errors distinct. All malformed programs share one diagnostic.
static __attribute__((noreturn)) void die(const char *s) {
    out(2, s, strend(s) - s);
    quit(1);
}
static __attribute__((noreturn)) void fail(const char *message) {
    out(2, "zero: line ", sizeof("zero: line ") - 1);
    dec(2, g->line);
    die(message);
}
static __attribute__((noreturn)) void invalid(void) { fail(": invalid program\n"); }
static void *mapped(long r) {
    if (r < 0)
        die("zero: system error\n");
    return (void *)r;
}
static void *map(size_t n) {
#ifdef __aarch64__
    return mapped(sys6(222, 0, n, 3, 34, -1, 0));
#else
    register long r10 asm("r10") = 34, r8 asm("r8") = -1, r9 asm("r9") = 0;
    long nr = 9;
    asm volatile("syscall"
                 : "+a"(nr)
                 : "D"(0L), "S"(n), "d"(3L), "r"(r10), "r"(r8), "r"(r9)
                 : "rcx", "r11", "memory");
    return mapped(nr);
#endif
}
static void *grow(Byte *src, size_t cap) {
#ifdef __aarch64__
    return mapped(sys6(216, (long)src, cap, 2 * cap, 1, 0, 0));
#else
    register long flag asm("r10") = 1;
    long nr = 25;
    asm volatile("syscall"
                 : "+a"(nr)
                 : "D"(src), "S"(cap), "d"(2 * cap), "r"(flag)
                 : "rcx", "r11", "memory");
    return mapped(nr);
#endif
}
static __attribute__((noinline)) void protect(void *p, size_t n, long prot) {
    if (sys3(NR_mprotect, (long)p, n, prot) < 0)
        die("zero: system error\n");
}
// A fresh mapping is already zeroed. Both record types fit a single slot.
static void *take(void) {
    _Static_assert(sizeof(Name) <= sizeof(Node), "name must fit in a node");
    Byte *p = g->heap;
    if (p == g->limit) {
        p = map(2048 * sizeof(Node));
        g->limit = p + 2048 * sizeof(Node);
    }
    g->heap = p + sizeof(Node);
    return p;
}
static int space(unsigned c) { return c == ' ' || c - 9 < 5; }
static int digit(unsigned c) { return c - '0' < 10; }
static int letter(unsigned c) { return (c | 32) - 'a' < 26 || c == '_'; }
static int delim(unsigned c) { return c <= 32 || c == '"' || c - '\'' <= 2 || c == ';'; }
// Skip whitespace and comments, then consume the first byte of the next token.
static int token(void) {
    Byte *p = g->p;
    for (;;) {
        int c = *p++;
        if (c == ';') {
            while (p < g->end && *p != '\n')
                ++p;
        } else if (space(c)) {
            g->line += c == '\n';
        } else {
            if (!c && p - 1 != g->end)
                invalid();
            g->p = p;
            return c;
        }
    }
}
static W symbol(const char *s) {
    int k = ADD;
    for (const char *p = names; k <= DO; p = strend(p) + 1, ++k)
        if (equal(p, s))
            return k;
    // atom has already routed all initial digits to the number reader.
    for (const char *p = s; *p; ++p)
        if (!digit(*p) && !letter(*p))
            invalid();
    for (Name *i = g->names; i; i = i->next)
        if (equal(i->text, s))
            return (W)i;
    Name *i = take();
    i->next = g->names;
    g->names = i;
    i->text = s;
    return (W)i;
}
static void atom(Node *n, int c) {
    // Slide a word left one byte into the preceding separator. This
    // leaves space for NUL without consuming the next token. A quoted
    // literal also leaves its closing quote free, even with no escapes.
    Byte *p = g->p - 1;
    char *s = (char *)p - 1;
    do {
        p[-1] = *p;
        ++p;
    } while (!delim(*p));
    p[-1] = 0;
    g->p = p;
    if (digit(c) || (c == '-' && s[1])) {
        if (c == '-')
            ++s;
        int64_t v = 0;
        do {
            unsigned d = *s - '0';
            if (d >= 10 || __builtin_mul_overflow(v, 10, &v) ||
                __builtin_sub_overflow(v, (int64_t)d, &v))
                invalid();
        } while (*++s);
        if (c != '-' && __builtin_sub_overflow((int64_t)0, v, &v))
            invalid();
        n->tag = NUM;
        n->val = v;
    } else
        n->tag = symbol(s);
}
static void quote(Node *n, int q) {
    Byte *start = g->p - 1, *dst = start, *src = g->p;
    int c;
    while ((c = *src++) != q) {
        if (c < 32 && c != 9)
            invalid();
        if (c == '\\') {
            // The first four escapes are common to both literal kinds.
            static const Byte escapes[][2] = {
                {'\\', '\\'}, {'"', '"'}, {'n', '\n'}, {'t', '\t'},
                {'\'', '\''}, {'r', '\r'}, {'0', '\0'}
            };
            int i = 0;
            c = *src++;
            while (escapes[i][0] != c) {
                if (++i == (q == '"' ? 4 : 7))
                    invalid();
            }
            c = escapes[i][1];
        }
        *dst++ = c;
    }
    g->p = src;
    *dst = 0;
    n->tag = STR;
    n->val = (W)start;
    if (q == '\'') {
        if (dst != start + 1)
            invalid();
        n->tag = NUM;
        n->val = *start;
    }
}
static Node *parse(unsigned depth) {
    int c = token();
    if (!c) {
        if (depth)
            invalid();
        return 0;
    }
    if (c == ')') {
        if (!depth)
            invalid();
        return 0;
    }
    if (depth == 512)
        fail(": depth limit exceeded\n");
    Node *n = take();
    n->line = g->line;
    if (c == '(') {
        Node **tail = &n->child;
        while ((*tail = parse(depth + 1)))
            tail = &(*tail)->next;
    } else if (c == '\'' || c == '"')
        quote(n, c);
    else
        atom(n, c);
    return n;
}
static __attribute__((noinline)) size_t count(Node *n) {
    size_t i = 0;
    for (; n; n = n->next)
        i++;
    return i;
}
static void declare(Node *n) {
    Node *h = n->child;
    if (!h || (h->tag != DEFUN && h->tag != DEFASM) || !h->next || h->next->tag <= DO)
        invalid();
    Name *name = (Name *)h->next->tag;
    Node *p = h->next->next;
    if (name->fn || !p || p->tag != LIST || !p->next)
        invalid();
    name->fn = p;
    if (h->tag == DEFASM) {
        if (count(p->child) > 6)
            invalid();
        size_t len = count(p->next);
#ifdef __aarch64__
        if (len % 4)
            invalid();
#endif
        Byte *code = map(len), *dst = code;
        for (Node *q = p->next; q; q = q->next) {
            if (q->tag != NUM || q->val > 255)
                invalid();
            *dst++ = q->val;
        }
#ifdef __aarch64__
        // Synchronize each instruction before executing freshly written code.
        for (Byte *p = code; p < dst; p += 4)
            asm volatile("dc cvau,%0" :: "r"(p) : "memory");
        asm volatile("dsb ish" ::: "memory");
        for (Byte *p = code; p < dst; p += 4)
            asm volatile("ic ivau,%0" :: "r"(p) : "memory");
        asm volatile("dsb ish\nisb" ::: "memory");
#endif
        protect(code, len, 5);
        p->code = (Native)code;
    }
}
// Look up a visible binding, or add a fresh one to the current scope.
static Bind *binding(Bind *env, Node *n, Bind *fresh) {
    W id = n->tag;
    for (Bind *b = env; b; b = b->next)
        if (b->id == id) {
            if (fresh)
                invalid();
            return b;
        }
    if (!fresh || id <= LT)
        invalid();
    fresh->next = env;
    fresh->id = id;
    return fresh;
}
static __attribute__((noinline)) W builtin(unsigned op, W x, W y) {
    switch (op) {
    case ADD:
        return x + y;
    case SUB:
        return x - y;
    case EQ:
        return x == y;
    case LT:
        return (int64_t)x < (int64_t)y;
    case LOAD:
        __builtin_memcpy(&y, (void *)x, 8);
        return y;
    case STORE:
        __builtin_memcpy((void *)x, &y, 8);
        return y;
    case OFFSET:
        return x + 8 * y;
    case ARGV:
        if (x >= g->argc)
            fail(": argument index out of bounds\n");
        return (W)g->argv[x];
    case BYTE:
        return *(Byte *)(x + y);
    case STORE8:
        return *(Byte *)x = y;
    case MUL:
        return x * y;
    case DIV:
        if (!y)
            fail(": division by zero\n");
        return x / y;
    case AND:
        return x & y;
    case OR:
        return x | y;
    case XOR:
        return x ^ y;
    case SHL:
        return x << (y & 63);
    case SHR:
        return x >> (y & 63);
    default:
        return (int64_t)x >> (y & 63);
    }
}
static W eval(Node *n);
static void need(Node *n, size_t k) {
    if (count(n) != k)
        invalid();
}
static W body(Node *n) {
    Bind *saved = g->env;
    W v = 0;
    for (; n; n = n->next) {
        g->line = n->line;
        Node *head = n->child;
        if (head && head->tag == LET) {
            Node *a = head->next;
            need(a, 2);
            v = eval(a->next);
            g->env = binding(g->env, a, __builtin_alloca(sizeof(Bind)));
            g->env->val = v;
        } else if (head && head->tag == DEFER) {
            Node *a = head->next;
            need(a, 1);
            // The suffix has its own scope. Cleanup sees the original bindings.
            v = body(n->next);
            eval(a);
            break;
        } else
            v = eval(n);
    }
    g->env = saved;
    return v;
}
static W call(Node *f, Node *args) {
    // Build a new scope while arguments still evaluate in the caller.
    // Checking a declaration supplies no arguments and never runs native code.
    Bind *env = 0;
    W regs[6] = {0};
    int i = 0;
    for (Node *p = f->child; p; p = p->next) {
        env = binding(env, p, __builtin_alloca(sizeof(Bind)));
        W v = 0;
        if (args) {
            v = eval(args);
            args = args->next;
        }
        env->val = v;
        if (f->code)
            regs[i++] = v;
    }
    if (++g->depth > 512)
        fail(": depth limit exceeded\n");
    W v = 0;
    if (!f->code) {
        Bind *saved = g->env;
        g->env = env;
        v = body(f->next);
        g->env = saved;
    } else if (!g->checking)
        v = f->code(regs[0], regs[1], regs[2], regs[3], regs[4], regs[5]);
    --g->depth;
    return v;
}
static W eval(Node *n) {
    g->line = n->line;
    if (n->tag == NUM || n->tag == STR)
        return n->val;
    if (n->tag)
        return binding(g->env, n, 0)->val;
    Node *h = n->child;
    if (!h || h->tag < ADD)
        invalid();
    W op = h->tag;
    Node *a = h->next;
    if (op == SET) {
        need(a, 2);
        Bind *b = binding(g->env, a, 0);
        return b->val = eval(a->next);
    }
    if (op == DO) {
        if (!a)
            invalid();
        return body(a);
    }
    if (op == WHILE) {
        if (!a || !a->next)
            invalid();
        while (eval(a) || g->checking) {
            body(a->next);
            if (g->checking)
                break;
        }
        return 0;
    }
    // Check each declaration separately. At a call site, check every argument
    // (including both arms of an if) without following a recursive call.
    if (op > IF) {
        if (op <= DO || !((Name *)op)->fn)
            invalid();
        Node *f = ((Name *)op)->fn;
        if (!g->checking)
            return call(f, a);
        need(a, count(f->child));
    } else {
        // Two arguments through SAR, then load/argv, argc and if.
        need(a, op < LOAD ? 2 : op == IF ? 3 : op != ARGC);
    }
    if (g->checking) {
        for (; a; a = a->next)
            eval(a);
        return 0;
    }
    if (op == ARGC)
        return g->argc;
    W x = eval(a);
    a = a->next;
    if (op == IF)
        return eval(x ? a : a->next);
    W y = a ? eval(a) : 0;
    g->line = n->line;
    return builtin(op, x, y);
}
void run(int argc, char **argv) {
    g = map(sizeof *g);
    g->line = 1;
    int file = argc > 1;
    long fd = 0;
    if (file) {
        ++argv;
        --argc;
        fd = open_input(*argv);
        if (fd < 0)
            die("zero: I/O error\n");
    }
    g->argc = argc;
    g->argv = argv;
    size_t n = 1, cap = 4096; // reserve a separator before the first token
    Byte *src = map(cap);
    for (;;) {
        if (n == cap) {
            src = grow(src, cap);
            cap *= 2;
        }
        long k = sys3(NR_read, fd, (long)(src + n), cap - n);
        if (k == -4)
            continue;
        if (k < 0)
            die("zero: I/O error\n");
        if (!k)
            break;
        n += k;
    }
    if (file)
        sys1(NR_close, fd);
    g->p = src + 1;
    g->end = src + n;
    Node *node;
    while ((node = parse(0)))
        declare(node);
    protect(src, cap, 1);
    Node *f = ((Name *)symbol("main"))->fn;
    if (!f || f->child)
        invalid();
    g->checking = 1;
    for (Name *s = g->names; s; s = s->next)
        if (s->fn) {
            g->line = s->fn->line;
            call(s->fn, 0);
        }
    g->checking = 0;
    dec(1, call(f, 0));
    quit(0);
}
