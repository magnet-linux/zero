# The Zero language

Zero programs consist of named functions. Every value is a 64-bit word.
Seed interpreters run on x86-64 and ARM64 Linux. The compiler targets x86-64 and
ARM64 Linux.

```lisp
(defun twice (x) (+ x x))
(defun main () (twice 21))
```

Execution starts at `main`, which takes no arguments. On normal completion,
the runtime prints the result as a signed decimal integer followed by a
newline, then exits with status zero. This program prints `42`.

## Reading source

Source is a sequence of bytes. Parentheses group forms. ASCII whitespace
separates tokens. Outside a literal, a semicolon starts a comment that runs to
the next newline or the end of the file. Names are case-sensitive. An
identifier starts with an ASCII letter or underscore and continues with
letters, underscores, or decimal digits.

| Literal | Value |
| --- | --- |
| `42`, `-7` | A decimal integer in the range −2⁶³ through 2⁶³−1. |
| `'A'` | The unsigned value of exactly one byte, here 65. |
| `"Zero"` | The address of read-only bytes followed by a zero byte. An empty string contains just the terminator. |

Both kinds of quoted literal accept `\\`, `\"`, `\n`, and `\t`. Character
literals also accept `\'`, `\r`, and `\0`. A raw tab is permitted inside
quotes. Other bytes below 32, including a raw newline, are invalid there.
A multibyte UTF-8 character fits in a string but exceeds the one-byte
character literal limit.

## Functions and calls

| Form | Meaning |
| --- | --- |
| `(defun name (params…) body…)` | Define a function with zero or more distinct parameters and a nonempty body. |
| `(defasm name (params…) bytes…)` | Define a native function with up to six distinct parameters and one or more literal bytes in the range 0–255. |
| `(name args…)` | Call the named function. Evaluate the arguments once, left to right, and pass their word values. The argument count must match the declaration. |

Only declarations appear at the top level. Function names are unique.
Builtins and special forms reserve their names for calls. All declarations
are visible throughout the program, so functions can call functions defined
later, including each other. Each call has its own local bindings. Function
bodies are checked for binding, form, and arity errors even in unused
functions and branches.

A `defasm` body contains machine-code bytes for the execution target. On
x86-64 its first six arguments arrive in `rdi`, `rsi`, `rdx`, `rcx`, `r8`,
and `r9`. It returns its word in `rax`. On ARM64 the arguments arrive in
`x0` through `x5`, and the result goes in `x0`. Each AArch64 instruction
occupies four little-endian bytes. Native code must preserve the target
ABI's callee-saved registers and restore the stack before returning.

## Bodies, bindings, and control flow

A function body, a `do` block, and each iteration of a `while` body establish
a scope. Forms in a body run in source order. A bare identifier reads its
current local value. Zero is false. Every other word is true.

| Form | Effect and result |
| --- | --- |
| `(let name value)` | Evaluate the initializer, then bind its result for the rest of this scope. The name must be fresh among visible bindings, including parameters. Yields the initial value. |
| `(set name value)` | Update an existing binding, including one in an enclosing scope. Yields the new value. |
| `(do body…)` | Run a nonempty body and yield its last result. Local bindings end with the block. |
| `(if condition yes no)` | Evaluate the condition, then evaluate and yield only the selected expression. |
| `(while condition body…)` | Test before each iteration. Run the nonempty body while the test is true. The loop yields zero. |
| `(defer expression)` | Register an expression to run when the current scope exits normally. A final defer gives the body a result of zero. |

`let` and `defer` occur directly in a body. To use them inside an `if` branch
or another expression, wrap them in `do`. At scope exit the runtime saves the
body result, then runs deferred expressions in reverse registration order.
They use the bindings visible when registered and read their values at
cleanup time. Fatal errors and direct process exits bypass pending cleanups.

```lisp
(defun main ()
  (let x 1)
  (let saved (do (defer (set x (+ x 1))) (set x 20)))
  (+ saved x))
```

The block yields 20, and its cleanup changes `x` to 21. The program prints 41.

## Builtins

Integer arithmetic wraps modulo 2⁶⁴. Signed operations interpret the word
as two’s complement. Builtin arguments are evaluated left to right.

| Call | Result |
| --- | --- |
| `(+ a b)`, `(- a b)`, `(mul a b)` | Sum, difference, or product. |
| `(udiv a b)` | Unsigned integer quotient, rounded down. A zero divisor is a fatal error. |
| `(= a b)`, `(< a b)` | Word equality or signed less-than. Each yields 0 or 1. |
| `(and a b)`, `(or a b)`, `(xor a b)` | Bitwise operations. Both operands are evaluated. |
| `(shl a n)`, `(shr a n)`, `(sar a n)` | Left shift, logical right shift, or sign-extending right shift. The low six bits of `n` determine the count. |
| `(offset p i)` | Address `p + 8*i`, for indexing words. |
| `(load p)`, `(store p v)` | Read or write eight consecutive bytes in little-endian order. A store yields `v`. |
| `(byte p i)` | Read the unsigned byte at address `p + i`. |
| `(store8 p v)` | Write the low byte of `v` at address `p` and yield that byte as a value from 0 to 255. |
| `(argc)`, `(argv i)` | Argument count and address of argument `i`. Valid indices are 0 through `argc − 1`. An out-of-range index is a fatal error. |

Memory operations use raw byte addresses. The caller must supply readable
or writable storage of sufficient size. Treat strings from `argv` as borrowed,
read-only, NUL-terminated bytes that live for the duration of the process.
With `zero file.zero arg`, argument zero is `file.zero` and argument one is
`arg`. When reading source from standard input, argument zero names the
interpreter. For a compiled program, argument zero names the executable.

The language provides raw memory access. The [memory library](lib/memory.zero)
defines `(alloc words)` and `(free p)` as ordinary functions. Include its
source to use them.

## Limits and errors

Both readers limit syntax nesting to 512. The interpreter allows 512 active
function calls, counting `main` and calls to `defun` and `defasm` functions.
Builtins and control forms execute within the current call. Compiled programs
use the same default. `zeroc --max-depth=N` selects a compiled call limit
from 512 through 65536. A language error reports a diagnostic on standard
error and exits unsuccessfully.
