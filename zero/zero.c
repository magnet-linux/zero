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
typedef struct Fn Fn;
typedef struct Name Name;
typedef struct Bind Bind;
struct Node {
    W tag, val;
    Node *child, *next;
    int line;
};
struct Fn {
    Fn *next;
    W name;
    Node *params, *body;
    Native code;
};
struct Name {
    Name *next;
    char text[];
};
struct Bind {
    Bind *next;
    W id, val;
};
struct state {
    Byte *p, *end, *heap;
    size_t avail;
    Fn *fns;
    Name *names;
    int line, at, checking, depth, argc;
    char **argv;
};
// Native functions must preserve the register holding the interpreter state.
#ifdef __aarch64__
register struct state *g asm("x19");

// Freestanding GCC can lower structure initialization and variable-size
// copies to these routines, even when the source uses compiler builtins.
void *memcpy(void *dst, const void *src, size_t n) {
    Byte *d = dst;
    const Byte *s = src;
    while (n--)
        *d++ = *s++;
    return dst;
}
void *memset(void *dst, int value, size_t n) {
    Byte *d = dst;
    while (n--)
        *d++ = value;
    return dst;
}

static inline long sys6(long nr, long a, long b, long c, long d, long e, long f) {
    register long x8 asm("x8") = nr, x0 asm("x0") = a, x1 asm("x1") = b,
                  x2 asm("x2") = c, x3 asm("x3") = d, x4 asm("x4") = e, x5 asm("x5") = f;
    asm volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory", "cc");
    return x0;
}
#define sys3(n,a,b,c) sys6(n,a,b,c,0,0,0)
#define sys1(n,a) sys3(n,a,0,0)
#define open_input(p) sys6(56,-100,(long)(p),0,0,0,0)
enum { NR_exit = 93, NR_write = 64, NR_read = 63, NR_close = 57, NR_mprotect = 226 };
#else
#define open_input(p) sys3(2,(long)(p),0,0)
enum { NR_exit = 60, NR_write = 1, NR_read = 0, NR_close = 3, NR_mprotect = 10 };
register struct state *g asm("rbx");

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
    MAIN,
    DEFUN,
    DEFASM,
    LET,
    DEFER,
    SET,
    IF,
    WHILE,
    DO,
    ADD,
    SUB,
    EQ,
    LT,
    LOAD,
    STORE,
    OFFSET,
    ARGC,
    ARGV,
    BYTE,
    STORE8,
    MUL,
    DIV,
    AND,
    OR,
    XOR,
    SHL,
    SHR,
    SAR
};
static const char names[] __attribute__((aligned(1))) =
    "main\0defun\0defasm\0let\0defer\0set\0if\0while\0do\0"
    "+\0-\0=\0<"
    "\0load\0store\0offset\0argc\0argv\0byte\0store8\0mul\0udiv\0and\0or\0xor\0shl\0shr\0sar";
static const char arity[]
    __attribute__((aligned(1))) = {2, 2, 2, 2, 1, 2, 2, 0, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2};
static __attribute__((noreturn)) void quit(int status) {
    sys1(NR_exit, status);
    __builtin_unreachable();
}
static __attribute__((noinline)) int len(const char *s) {
    const char *p = s;
    while (*p)
        ++p;
    return p - s;
}
static __attribute__((noinline)) int equal(const char *a, const char *b) {
    while (*a && *a == *b)
        ++a, ++b;
    return *a == *b;
}
static __attribute__((noinline)) void out(int fd, const char *s, int n) {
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
static void text(int fd, const char *s) { out(fd, s, len(s)); }
static void dec(int fd, int64_t v) {
    char buf[21], *end = buf + sizeof buf, *p = end;
    W n = v < 0 ? 0 - (W)v : (W)v;
    do {
        *--p = '0' + n % 10;
        n /= 10;
    } while (n);
    if (v < 0)
        *--p = '-';
    out(fd, p, end - p);
}
enum Error {
    ERR_OUT_OF_MEMORY,
    ERR_MPROTECT_FAILED,
    ERR_INVALID_IDENTIFIER,
    ERR_INVALID_WORD_LITERAL,
    ERR_INVALID_QUOTED_LITERAL,
    ERR_DEPTH_LIMIT_EXCEEDED,
    ERR_UNBALANCED_PARENTHESES,
    ERR_INVALID_DECLARATION,
    ERR_DUPLICATE_OR_RESERVED_NAME,
    ERR_MAX_SIX_PARAMETERS,
    ERR_EXPECTED_LITERAL_BYTES,
    ERR_UNBOUND_NAME,
    ERR_DUPLICATE_BINDING,
    ERR_WRONG_NUMBER_OF_ARGUMENTS,
    ERR_INVALID_LET,
    ERR_EXPECTED_OPERATOR_NAME,
    ERR_UNKNOWN_FUNCTION,
    ERR_ARGUMENT_INDEX_OUT_OF_BOUNDS,
    ERR_DIVISION_BY_ZERO,
    ERR_SOURCE_I_O_FAILED,
    ERR_EXPECTED_MAIN_FUNCTION
};

// Three five-bit alphabet indices per word. Index zero terminates a message.
static __attribute__((noreturn)) void fail(enum Error index) {
    static const unsigned short messages[] = {
        0x6754, 0x3281, 0x2e41, 0x5e92, 0x481e, 0x52f5, 0x2579, 0x3039, 0x45e7, 0x14b,  0x6e6f,
        0x3e27, 0x3c2a, 0x4d6a, 0x31f9, 0x5d6f, 0x4de0, 0x44fb, 0x54f,  0x5e9c, 0x442a, 0x2f2f,
        0x44f7, 0x4de0, 0x44fb, 0x54f,  0x5356, 0x2979, 0x3e21, 0x5d79, 0x227,  0x556a, 0x5d9,
        0x49f1, 0x72f,  0x27ab, 0x296b, 0x14b,  0x227a, 0x1e27, 0x2d33, 0x542a, 0x2ee7, 0x3b33,
        0x2f0b, 0x3c18, 0x1f73, 0x29f1, 0x2d41, 0x1e29, 0x64f7, 0x4e8f, 0x6940, 0x3e35, 0x64e9,
        0x502b, 0x5c37, 0x2f0b, 0x2f77, 0x4c2a, 0x2e47, 0x1e40, 0x603d, 0x7af,  0x5cf5, 0x2e47,
        0x5d79, 0x2c18, 0x2ebd, 0x2f29, 0x442a, 0x2f2f, 0x44f7, 0x7901, 0x6179, 0x4f40, 0x6a88,
        0x553,  0x48f3, 0x280b, 0x46ba, 0x1d2f, 0x579,  0x4de8, 0x4dea, 0x700d, 0x4e97, 0x4c2d,
        0x225a, 0x6eb,  0x594,  0x36e7, 0x2e5a, 0x6333, 0x4de0, 0x44fb, 0x54f,  0x6571, 0x7560,
        0x2575, 0x2979, 0x5681, 0x1eeb, 0x5e99, 0x1e61, 0x172,  0x427a, 0x7293, 0x3033, 0x267a,
        0x51f9, 0x1c13, 0x69b7, 0x4d72, 0x3c39, 0x2d53, 0x503d, 0x73a,  0x594,  0x6a88, 0x6153,
        0x3d40, 0x61fb, 0x4e8f, 0x7901, 0x2fe1, 0x297,  0x6a98, 0x2d37, 0x10a1, 0x3026, 0x45e7,
        0x14b,  0x57ab, 0x652b, 0x54b,  0x3cf2, 0x3033, 0x267a, 0x51f9, 0x833,  0x3,
    };
    text(2, "zero: ");
    if (g->at) {
        text(2, "line ");
        dec(2, g->at);
        text(2, ": ");
    }
    const unsigned short *p = messages;
    for (;;) {
        unsigned w = *p++;
        for (int i = 3; i; --i, w >>= 5) {
            unsigned k = w & 31;
            if (!k) {
                if (!index)
                    goto done;
                --index;
            } else if (!index)
                out(2, "\0 ()/IOabcdefghiklmnopqrstuvwxyz" + k, 1);
        }
    }
done:
    text(2, "\n");
    quit(1);
}
static void *mapped(long r) {
    if (r < 0)
        fail(ERR_OUT_OF_MEMORY);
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
static __attribute__((noinline)) void protect(void *p, size_t n, int prot) {
    if (sys3(NR_mprotect, (long)p, n, prot) < 0)
        fail(ERR_MPROTECT_FAILED);
}
static void *take(size_t n) {
    n = (n + 7) & ~7UL;
    if (n > g->avail) {
        g->avail = n > 65536 ? n : 65536;
        g->heap = map(g->avail);
    }
    void *p = g->heap;
    g->heap += n;
    g->avail -= n;
    return p;
}
static int space(unsigned c) { return c == ' ' || c - 9 < 5; }
static int digit(unsigned c) { return c - '0' < 10; }
static int letter(unsigned c) { return (c | 32) - 'a' < 26 || c == '_'; }
static int delim(unsigned c) { return !c || c == '"' || c - '\'' <= 2 || c == ';' || space(c); }
static int peek(void) {
    Byte *p = g->p;
    for (;;) {
        int c = *p;
        if (c == ';') {
            while (p < g->end && *p != '\n')
                ++p;
        } else if (space(c)) {
            ++p;
            g->line += c == '\n';
        } else {
            if (!c && p != g->end)
                fail(ERR_INVALID_IDENTIFIER);
            g->p = p;
            return c;
        }
    }
}
static W symbol(char *s) {
    int k = MAIN;
    for (const char *p = names; *p; p += len(p) + 1, ++k)
        if (equal(p, s))
            return k;
    if (!letter(*s))
        fail(ERR_INVALID_IDENTIFIER);
    for (char *p = s + 1; *p; ++p)
        if (!digit(*p) && !letter(*p))
            fail(ERR_INVALID_IDENTIFIER);
    for (Name *i = g->names; i; i = i->next)
        if (equal(i->text, s))
            return (W)i;
    int n = len(s) + 1;
    Name *i = take(sizeof *i + n);
    i->next = g->names;
    g->names = i;
    __builtin_memcpy(i->text, s, n);
    return (W)i;
}
static void atom(Node *n) {
    char *s = (char *)g->p;
    while (!delim(*g->p))
        g->p++;
    int end = *g->p;
    *g->p = 0;
    if (digit(*s) || (*s == '-' && s[1])) {
        int neg = *s == '-';
        s += neg;
        int64_t v = 0;
        do {
            unsigned d = *s - '0';
            if (d >= 10 || __builtin_mul_overflow(v, 10, &v) ||
                __builtin_sub_overflow(v, (int64_t)d, &v))
                fail(ERR_INVALID_WORD_LITERAL);
        } while (*++s);
        if (!neg && __builtin_sub_overflow((int64_t)0, v, &v))
            fail(ERR_INVALID_WORD_LITERAL);
        n->tag = NUM;
        n->val = v;
    } else
        n->tag = symbol(s);
    *g->p = end;
}
static void quote(Node *n, int q) {
    Byte *start = g->p++, *dst = start;
    int c;
    while ((c = *g->p++) != q) {
        if (c < 32 && c != 9)
            fail(ERR_INVALID_QUOTED_LITERAL);
        if (c == '\\') {
            c = *g->p++;
            if (c == 't')
                c = 9;
            else if (c == 'n')
                c = 10;
            else if (c == 'r' && q == '\'')
                c = 13;
            else if (c == '0' && q == '\'')
                c = 0;
            else if (c != q && c != '"' && c != '\\')
                fail(ERR_INVALID_QUOTED_LITERAL);
        }
        *dst++ = c;
    }
    *dst = 0;
    n->tag = STR;
    n->val = (W)start;
    if (q == '\'') {
        if (dst != start + 1)
            fail(ERR_INVALID_QUOTED_LITERAL);
        n->tag = NUM;
        n->val = *start;
    }
}
static Node *parse(int c, int depth) {
    Node *n = take(sizeof *n);
    g->at = n->line = g->line;
    if (depth > 512)
        fail(ERR_DEPTH_LIMIT_EXCEEDED);
    if (c == '(') {
        g->p++;
        Node **tail = &n->child;
        while ((c = peek()) && c != ')') {
            *tail = parse(c, depth + 1);
            tail = &(*tail)->next;
        }
        g->at = n->line;
        if (!c)
            fail(ERR_UNBALANCED_PARENTHESES);
        g->p++;
    } else if (c == ')')
        fail(ERR_UNBALANCED_PARENTHESES);
    else if (c == '\'' || c == '"')
        quote(n, c);
    else
        atom(n);
    return n;
}
static W ident(Node *n) {
    if (!n || n->tag < MAIN || (n->tag >= ADD && n->tag <= LT))
        fail(ERR_INVALID_IDENTIFIER);
    return n->tag;
}
static Fn *find(W name) {
    for (Fn *f = g->fns; f; f = f->next)
        if (f->name == name)
            return f;
    return 0;
}
static __attribute__((noinline)) int count(Node *n) {
    int i = 0;
    for (; n; n = n->next)
        i++;
    return i;
}
static void declare(Node *n) {
    g->at = n->line;
    Node *h = n->child;
    if (!h || (h->tag != DEFUN && h->tag != DEFASM))
        fail(ERR_INVALID_DECLARATION);
    W name = ident(h->next);
    if ((name > MAIN && name <= SAR) || find(name))
        fail(ERR_DUPLICATE_OR_RESERVED_NAME);
    Node *p = h->next->next;
    if (!p || p->tag != LIST)
        fail(ERR_INVALID_DECLARATION);
    Fn *f = take(sizeof *f);
    f->next = g->fns;
    g->fns = f;
    f->name = name;
    f->params = p->child;
    f->body = p->next;
    if (h->tag == DEFASM) {
        if (count(f->params) > 6)
            fail(ERR_MAX_SIX_PARAMETERS);
        int len = count(f->body);
        if (!len)
            fail(ERR_EXPECTED_LITERAL_BYTES);
#ifdef __aarch64__
        if (len % 4)
            fail(ERR_EXPECTED_LITERAL_BYTES);
#endif
        Byte *code = map(len), *dst = code;
        for (Node *q = f->body; q; q = q->next) {
            g->at = q->line;
            if (q->tag != NUM || q->val > 255)
                fail(ERR_EXPECTED_LITERAL_BYTES);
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
        f->code = (Native)code;
    } else if (!f->body)
        fail(ERR_INVALID_DECLARATION);
}
static Bind *lookup(Bind *b, W id) {
    for (; b; b = b->next)
        if (b->id == id)
            break;
    return b;
}
static Bind *local(Bind *b, Node *n) {
    b = lookup(b, ident(n));
    if (!b)
        fail(ERR_UNBOUND_NAME);
    return b;
}
static __attribute__((noinline)) Bind *bind(Bind *p, Bind *outer, Node *n, W val) {
    W id = ident(n);
    if (lookup(outer, id))
        fail(ERR_DUPLICATE_BINDING);
    p->next = outer;
    p->id = id;
    p->val = val;
    return p;
}
static W eval(Node *n, Bind *env);
static void need(Node *n, int k) {
    if (count(n) != k)
        fail(ERR_WRONG_NUMBER_OF_ARGUMENTS);
}
static W body(Node *n, Bind *env) {
    W v = 0;
    for (; n; n = n->next) {
        g->at = n->line;
        Node *head = n->child;
        if (head && head->tag == LET) {
            Node *a = head->next;
            ident(a);
            if (count(a) != 2)
                fail(ERR_INVALID_LET);
            v = eval(a->next, env);
            env = bind(__builtin_alloca(sizeof(Bind)), env, a, v);
        } else if (head && head->tag == DEFER) {
            Node *a = head->next;
            need(a, 1);
            // Run the rest of the body before evaluating the cleanup with its original
            // bindings.
            v = body(n->next, env);
            eval(a, env);
            break;
        } else
            v = eval(n, env);
    }
    return v;
}
static W call(Fn *f, Node *args, Bind *caller, int declaration) {
    Bind *env = 0;
    W regs[6] = {0};
    int i = 0;
    for (Node *p = f->params; p; p = p->next) {
        W v = 0;
        if (!declaration) {
            if (!args)
                fail(ERR_WRONG_NUMBER_OF_ARGUMENTS);
            v = eval(args, caller);
            args = args->next;
        }
        if (!g->checking || declaration)
            env = bind(__builtin_alloca(sizeof(Bind)), env, p, v);
        if (f->code)
            regs[i++] = v;
    }
    if (args)
        fail(ERR_WRONG_NUMBER_OF_ARGUMENTS);
    // A validation-time call checks its arguments. Its declaration is checked separately.
    if (g->checking && !declaration)
        return 0;
    if (++g->depth > 512)
        fail(ERR_DEPTH_LIMIT_EXCEEDED);
    W v = 0;
    if (!f->code)
        v = body(f->body, env);
    else if (!g->checking)
        v = f->code(regs[0], regs[1], regs[2], regs[3], regs[4], regs[5]);
    --g->depth;
    return v;
}
static W eval(Node *n, Bind *env) {
    g->at = n->line;
    if (n->tag == NUM || n->tag == STR)
        return n->val;
    if (n->tag)
        return local(env, n)->val;
    Node *h = n->child;
    if (!h || !h->tag)
        fail(ERR_EXPECTED_OPERATOR_NAME);
    W op = h->tag;
    Node *a = h->next;
    if (op == SET) {
        need(a, 2);
        Bind *b = local(env, a);
        return b->val = eval(a->next, env);
    }
    if (op == DO) {
        if (!a)
            fail(ERR_WRONG_NUMBER_OF_ARGUMENTS);
        return body(a, env);
    }
    if (op == WHILE) {
        if (!a || !a->next)
            fail(ERR_WRONG_NUMBER_OF_ARGUMENTS);
        while (eval(a, env) || g->checking) {
            body(a->next, env);
            if (g->checking)
                break;
        }
        return 0;
    }
    if (op == IF) {
        need(a, 3);
        W cond = eval(a, env);
        a = a->next;
        if (g->checking) {
            eval(a, env);
            cond = 0;
        }
        return eval(cond ? a : a->next, env);
    }
    if (op < ADD || op > SAR) {
        Fn *f = (Fn *)n->val;
        if (!f) {
            f = find(op);
            if (!f)
                fail(ERR_UNKNOWN_FUNCTION);
            n->val = (W)f;
        }
        return call(f, a, env, 0);
    }
    need(a, arity[op - ADD]);
    W x = a ? eval(a, env) : 0, y = a && a->next ? eval(a->next, env) : 0;
    if (g->checking)
        return 0;
    g->at = n->line;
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
    case ARGC:
        return g->argc;
    case ARGV:
        if (x >= (W)g->argc)
            fail(ERR_ARGUMENT_INDEX_OUT_OF_BOUNDS);
        return (W)g->argv[x];
    case BYTE:
        return *(Byte *)(x + y);
    case STORE8:
        return *(Byte *)x = y;
    case MUL:
        return x * y;
    case DIV:
        if (!y)
            fail(ERR_DIVISION_BY_ZERO);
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
void run(int argc, char **argv) {
    struct state st = {0};
    g = &st;
    g->line = 1;
    char **original_argv = argv;
    int fd = 0;
    if (argc > 1) {
        ++argv;
        --argc;
        fd = open_input(*argv);
        if (fd < 0)
            fail(ERR_SOURCE_I_O_FAILED);
    }
    g->argc = argc;
    g->argv = argv;
    size_t n = 0, cap = 4096;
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
            fail(ERR_SOURCE_I_O_FAILED);
        if (!k)
            break;
        n += k;
    }
    if (argv != original_argv)
        sys1(NR_close, fd);
    g->p = src;
    g->end = src + n;
    int c;
    while ((c = peek()))
        declare(parse(c, 1));
    protect(src, cap, 1);
    g->checking = 1;
    for (Fn *f = g->fns; f; f = f->next)
        call(f, 0, 0, 1);
    g->at = 0;
    g->checking = 0;
    Fn *f = find(MAIN);
    if (!f || f->params)
        fail(ERR_EXPECTED_MAIN_FUNCTION);
    dec(1, call(f, 0, 0, 0));
    text(1, "\n");
    quit(0);
}
