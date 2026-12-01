# zeroc

`zeroc` compiles Zero programs to x86-64 assembly. It is written in Zero, so
the seed interpreter can run the compiler to compile its own source. The
resulting executable builds the [C toolchain](../zero-cc/README.md).

With the [zero package](../zero/README.md) alongside this directory and GNU
binutils installed, run the following commands here.

```sh
make check
echo '(defun main () (+ 40 2))' | ./zeroc -o build/answer.s
as -o build/answer.o build/answer.s
ld -o build/answer build/answer.o
./build/answer
```

The program prints `42`, the value returned by `main`. Compiled programs
include their own entry point and runtime.

`zeroc` reads a file or standard input and writes GNU assembly in Intel syntax.
Use `-o` to write to a file. Both the seed and the compiler allow 512 active
function calls by default, counting `main`, `defun`, and `defasm`. Builtins
and `do` run in the current call. Use `zeroc --max-depth=N` to set the compiled
program’s limit (512–65536). The C front end uses 8192. Both readers limit
syntax nesting to 512.
