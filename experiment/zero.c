// Zero interpreter for x86-64 Linux. Build with cc -O2 experiment/zero.c -o zero-c.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

enum { MAX_DEPTH = 512 };
typedef uint64_t Word;
typedef Word (*Native)(Word, Word, Word, Word, Word, Word);

typedef enum {
    LIST, NAME, NUMBER, STRING, LOCAL, CALL,
    DEFUN, DEFASM, LET, DEFER, SET, IF, WHILE, DO,
    ADD, SUB, EQ, LT, LOAD, STORE, OFFSET, ARGC, ARGV, BYTE, STORE8,
    MUL, UDIV, AND, OR, XOR, SHL, SHR, SAR
} Op;

static const struct {
    const char *name;
    Op op;
    int arity;
} words[] = {
    {"defun", DEFUN, -1}, {"defasm", DEFASM, -1}, {"let", LET, 2},
    {"defer", DEFER, 1}, {"set", SET, 2}, {"if", IF, 3},
    {"while", WHILE, -1}, {"do", DO, -1},
    {"+", ADD, 2}, {"-", SUB, 2}, {"=", EQ, 2}, {"<", LT, 2},
    {"load", LOAD, 1}, {"store", STORE, 2}, {"offset", OFFSET, 2},
    {"argc", ARGC, 0}, {"argv", ARGV, 1}, {"byte", BYTE, 2},
    {"store8", STORE8, 2}, {"mul", MUL, 2}, {"udiv", UDIV, 2},
    {"and", AND, 2}, {"or", OR, 2}, {"xor", XOR, 2},
    {"shl", SHL, 2}, {"shr", SHR, 2}, {"sar", SAR, 2}
};

typedef struct Function Function;
typedef struct Node Node;
struct Node {
    Node *child, *next;
    Op op;
    int line;
    char *name;
    Word value;                   // Literal or resolved local slot.
    Function *callee;
};

struct Function {
    Function *next;
    char *name;
    Node *params, *body;
    size_t arity, slots;
    int is_native;
    Native code;
};

static Function *functions;
static unsigned char *cursor, *end;
static int line = 1, call_depth, program_argc;
static char **program_argv;

static void fail(int where, const char *message)
{
    fputs("zero: ", stderr);
    if (where) fprintf(stderr, "line %d: ", where);
    fprintf(stderr, "%s\n", message);
    exit(1);
}

static void *allocate(size_t n)
{
    void *p = calloc(1, n);
    if (!p) fail(0, "out of memory");
    return p;
}

// Syntax and names live for the entire program. Runtime call frames and
// deferred expressions are allocated separately and released on scope exit.
typedef struct SyntaxBlock SyntaxBlock;
struct SyntaxBlock {
    SyntaxBlock *previous;
    size_t remaining;
    unsigned char data[];
};
static SyntaxBlock *syntax;

static void *syntax_alloc(size_t n)
{
    n = (n + 7) & ~(size_t)7;
    if (!syntax || syntax->remaining < n) {
        size_t cap = n > 65536 ? n : 65536;
        SyntaxBlock *block = allocate(sizeof *block + cap);
        block->previous = syntax;
        block->remaining = cap;
        syntax = block;
    }
    syntax->remaining -= n;
    return syntax->data + syntax->remaining;
}

static void *map_bytes(size_t n)
{
    void *p = mmap(NULL, n, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED) fail(0, "out of memory");
    return p;
}

// Quoted strings are decoded in this mapping. Their addresses stay valid
// and become read-only once the entire source has been parsed.
static unsigned char *read_source(int fd, size_t *capacity)
{
    size_t cap = 4096, used = 0;
    unsigned char *source = map_bytes(cap);
    for (;;) {
        if (used == cap) {
            if (cap > SIZE_MAX / 2) fail(0, "out of memory");
            source = mremap(source, cap, cap * 2, MREMAP_MAYMOVE);
            if (source == MAP_FAILED) fail(0, "out of memory");
            cap *= 2;
        }
        ssize_t n = read(fd, source + used, cap - used);
        if (n < 0 && errno == EINTR) continue;
        if (n < 0) fail(0, "source I/O failed");
        if (n == 0) break;
        used += n;
    }
    cursor = source;
    end = source + used;
    *capacity = cap;
    return source;
}

static int space(int c) { return c == ' ' || (c >= '\t' && c <= '\r'); }
static int digit(int c) { return c >= '0' && c <= '9'; }
static int letter(int c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_'; }

static void skip_space(void)
{
    while (cursor < end) {
        if (*cursor == ';') {
            while (cursor < end && *cursor != '\n') cursor++;
        } else if (space(*cursor)) {
            if (*cursor++ == '\n') line++;
        } else break;
    }
}

static void quoted(Node *n)
{
    unsigned char *start = cursor, *dst = start;
    int quote = *cursor++;
    while (cursor < end && *cursor != quote) {
        int c = *cursor++;
        if (c < ' ' && c != '\t') fail(n->line, "invalid quoted literal");
        if (c == '\\') {
            if (cursor == end) fail(n->line, "invalid quoted literal");
            c = *cursor++;
            if (c == 't') c = '\t';
            else if (c == 'n') c = '\n';
            else if (quote == '\'' && c == 'r') c = '\r';
            else if (quote == '\'' && c == '0') c = 0;
            else if (c != quote && c != '"' && c != '\\') fail(n->line, "invalid quoted literal");
        }
        *dst++ = c;
    }
    if (cursor == end) fail(n->line, "invalid quoted literal");
    cursor++;
    *dst = 0;
    if (quote == '\'') {
        if (dst - start != 1) fail(n->line, "invalid quoted literal");
        n->op = NUMBER;
        n->value = *start;
    } else {
        n->op = STRING;
        n->value = (uintptr_t)start;
    }
}

static Node *parse(unsigned depth)
{
    Node *n = syntax_alloc(sizeof *n);
    n->line = line;
    if (depth > MAX_DEPTH) fail(line, "depth limit exceeded");
    if (*cursor == ')') fail(line, "unbalanced parentheses");
    if (*cursor == '(') {
        cursor++;
        Node **tail = &n->child;
        for (;;) {
            skip_space();
            if (cursor == end) fail(n->line, "unbalanced parentheses");
            if (*cursor == ')') { cursor++; break; }
            *tail = parse(depth + 1);
            tail = &(*tail)->next;
        }
    } else if (*cursor == '"' || *cursor == '\'') {
        quoted(n);
    } else {
        unsigned char *start = cursor;
        while (cursor < end && !space(*cursor) && !strchr("()\"';", *cursor)) cursor++;
        if (cursor < end && *cursor == 0) fail(line, "invalid identifier");
        size_t len = cursor - start;
        n->name = syntax_alloc(len + 1);
        memcpy(n->name, start, len);
        if (digit(*start) || (*start == '-' && len > 1)) {
            char *rest;
            errno = 0;
            n->value = strtoimax(n->name, &rest, 10);
            if (errno || *rest) fail(line, "invalid word literal");
            n->op = NUMBER;
        } else {
            if (len != 1 || !strchr("+-=<", *start)) {
                if (!letter(*start)) fail(line, "invalid identifier");
                for (size_t i = 1; i < len; i++)
                    if (!letter(start[i]) && !digit(start[i])) fail(line, "invalid identifier");
            }
            n->op = NAME;
        }
    }
    return n;
}

static int keyword(Node *n)
{
    if (n && n->op == NAME)
        for (size_t i = 0; i < sizeof words / sizeof words[0]; i++)
            if (!strcmp(n->name, words[i].name)) return (int)i;
    return -1;
}

static char *identifier(Node *n, int where)
{
    if (!n || n->op != NAME || !letter(n->name[0])) fail(where, "invalid identifier");
    return n->name;
}

static Function *find_function(const char *name)
{
    for (Function *f = functions; f; f = f->next)
        if (!strcmp(f->name, name)) return f;
    return NULL;
}

static void declare(Node *n)
{
    Node *head = n->child;
    int k = keyword(head);
    if (k < 0 || (words[k].op != DEFUN && words[k].op != DEFASM)) fail(n->line, "invalid declaration");
    Node *name = head->next;
    Function *f = syntax_alloc(sizeof *f);
    f->name = identifier(name, n->line);
    if (keyword(name) >= 0 || find_function(f->name)) fail(n->line, "duplicate or reserved name");
    Node *params = name->next;
    if (!params || params->op != LIST) fail(n->line, "invalid declaration");
    f->params = params->child;
    f->body = params->next;
    f->is_native = words[k].op == DEFASM;
    for (Node *p = f->params; p; p = p->next) {
        identifier(p, n->line);
        f->arity++;
        if (f->is_native && f->arity > 6) fail(n->line, "max six parameters");
    }
    if (!f->body) fail(n->line, f->is_native ? "expected literal bytes" : "invalid declaration");
    f->next = functions;
    functions = f;
}

// Resolve names once. Slots belonging to an inner block can be reused after
// it ends. Each function invocation supplies its own array of live values.
typedef struct {
    char **names;
    size_t used, cap, peak;
} Scope;

static size_t lookup(Scope *s, const char *name)
{
    for (size_t i = s->used; i > 0; i--)
        if (!strcmp(name, s->names[i-1])) return i-1;
    return SIZE_MAX;
}

static size_t bind(Scope *s, Node *n)
{
    if (lookup(s, n->name) != SIZE_MAX) fail(n->line, "duplicate binding");
    if (s->used == s->cap) {
        s->cap = s->cap ? 2 * s->cap : 8;
        s->names = realloc(s->names, s->cap * sizeof *s->names);
        if (!s->names) fail(0, "out of memory");
    }
    s->names[s->used++] = n->name;
    if (s->peak < s->used) s->peak = s->used;
    return s->used - 1;
}

static size_t local(Scope *s, Node *n)
{
    size_t slot = lookup(s, identifier(n, n->line));
    if (slot == SIZE_MAX) fail(n->line, "unbound name");
    return slot;
}

static size_t count(Node *n)
{
    size_t total = 0;
    for (; n; n = n->next) total++;
    return total;
}

static void check(Node *n, Scope *s, int statement);

static void check_body(Node *body, Scope *s)
{
    size_t outer = s->used;
    for (; body; body = body->next) check(body, s, 1);
    s->used = outer;
}

static void check(Node *n, Scope *s, int statement)
{
    if (n->op == NUMBER || n->op == STRING) return;
    if (n->op == NAME) {
        n->value = local(s, n);
        n->op = LOCAL;
        return;
    }
    Node *head = n->child;
    if (!head || head->op == LIST) fail(n->line, "expected operator name");
    Node *args = head->next;
    int k = keyword(head);
    n->child = args;
    if (k < 0) {
        n->callee = head->op == NAME ? find_function(head->name) : NULL;
        if (!n->callee) fail(n->line, "unknown function");
        n->op = CALL;
        if (count(args) != n->callee->arity) fail(n->line, "wrong number of arguments");
    } else {
        n->op = words[k].op;
        if (n->op == DEFUN || n->op == DEFASM || (!statement && (n->op == LET || n->op == DEFER)))
            fail(n->line, "unknown function");
        if (n->op == LET) identifier(args, n->line);
        if (words[k].arity >= 0 && count(args) != (size_t)words[k].arity)
            fail(n->line, n->op == LET ? "invalid let" : "wrong number of arguments");
    }
    switch (n->op) {
    case LET:
        check(args->next, s, 0);
        n->value = bind(s, args);
        break;
    case SET:
        n->value = local(s, args);
        check(args->next, s, 0);
        break;
    case WHILE:
        if (!args || !args->next) fail(n->line, "wrong number of arguments");
        check(args, s, 0);
        check_body(args->next, s);
        break;
    case DO:
        if (!args) fail(n->line, "wrong number of arguments");
        check_body(args, s);
        break;
    default:
        for (; args; args = args->next) check(args, s, 0);
    }
}

static void prepare(Function *f)
{
    Scope s = {0};
    for (Node *p = f->params; p; p = p->next) bind(&s, p);
    if (f->is_native) {
        size_t len = count(f->body), i = 0;
        unsigned char *code = map_bytes(len);
        for (Node *p = f->body; p; p = p->next) {
            if (p->op != NUMBER || p->value > 255) fail(p->line, "expected literal bytes");
            code[i++] = p->value;
        }
        if (mprotect(code, len, PROT_READ | PROT_EXEC)) fail(0, "mprotect failed");
        f->code = (Native)code;
    } else check_body(f->body, &s);
    f->slots = s.peak;
    free(s.names);
}

static Word eval(Node *n, Word *locals);

static Word body(Node *n, Word *locals)
{
    struct Cleanup { Node *expr; struct Cleanup *next; };
    struct Cleanup *pending = NULL;
    Word result = 0;
    for (; n; n = n->next) {
        if (n->op == DEFER) {
            struct Cleanup *d = allocate(sizeof *d);
            d->expr = n->child;
            d->next = pending;
            pending = d;
            result = 0;
        } else result = eval(n, locals);
    }
    while (pending) {
        struct Cleanup *d = pending;
        pending = d->next;
        eval(d->expr, locals);
        free(d);
    }
    return result;
}

static Word call(Function *f, Node *args, Word *caller, int where)
{
    Word registers[6] = {0};
    Word *locals = f->is_native ? registers : allocate((f->slots + 1) * sizeof(Word));
    size_t i = 0;
    for (; args; args = args->next) locals[i++] = eval(args, caller);
    if (++call_depth > MAX_DEPTH) fail(where, "depth limit exceeded");
    Word result;
    if (f->is_native)
        result = f->code(registers[0], registers[1], registers[2], registers[3], registers[4], registers[5]);
    else {
        result = body(f->body, locals);
        free(locals);
    }
    call_depth--;
    return result;
}

static Word eval(Node *n, Word *locals)
{
    Node *args = n->child;
    switch (n->op) {
    case NUMBER: case STRING: return n->value;
    case LOCAL: return locals[n->value];
    case LET: case SET: return locals[n->value] = eval(args->next, locals);
    case CALL: return call(n->callee, args, locals, n->line);
    case DO: return body(args, locals);
    case IF: return eval(eval(args, locals) ? args->next : args->next->next, locals);
    case WHILE:
        while (eval(args, locals)) body(args->next, locals);
        return 0;
    case ARGC: return program_argc;
    default: break;
    }

    Word a = eval(args, locals);
    Word b = args->next ? eval(args->next, locals) : 0;
    switch (n->op) {
    case ADD: return a + b;
    case SUB: return a - b;
    case MUL: return a * b;
    case UDIV:
        if (!b) fail(n->line, "division by zero");
        return a / b;
    case EQ: return a == b;
    case LT: return (int64_t)a < (int64_t)b;
    case AND: return a & b;
    case OR: return a | b;
    case XOR: return a ^ b;
    case SHL: return a << (b & 63);
    case SHR: return a >> (b & 63);
    case SAR: return (int64_t)a >> (b & 63);
    case OFFSET: return a + 8 * b;
    case LOAD: memcpy(&b, (void *)(uintptr_t)a, sizeof b); return b;
    case STORE: memcpy((void *)(uintptr_t)a, &b, sizeof b); return b;
    case BYTE: return *(unsigned char *)(uintptr_t)(a + b);
    case STORE8: return *(unsigned char *)(uintptr_t)a = (unsigned char)b;
    case ARGV:
        if (a >= (Word)program_argc) fail(n->line, "argument index out of bounds");
        return (uintptr_t)program_argv[a];
    default: abort();
    }
}

int main(int argc, char **argv)
{
    int fd = STDIN_FILENO;
    program_argc = argc;
    program_argv = argv;
    if (argc > 1) {
        program_argc--;
        program_argv++;
        fd = open(argv[1], O_RDONLY);
        if (fd < 0) fail(0, "source I/O failed");
    }
    size_t cap;
    unsigned char *source = read_source(fd, &cap);
    if (argc > 1) close(fd);
    skip_space();
    while (cursor < end) {
        declare(parse(1));
        skip_space();
    }
    if (mprotect(source, cap, PROT_READ)) fail(0, "mprotect failed");
    for (Function *f = functions; f; f = f->next) prepare(f);
    Function *entry = find_function("main");
    if (!entry || entry->arity) fail(0, "expected main function ()");
    Word result = call(entry, NULL, NULL, 0);
    return printf("%" PRId64 "\n", (int64_t)result) < 0 || fflush(stdout) != 0;
}
