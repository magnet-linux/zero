# Zero

Zero is an interpreter for a small language. It fits in **less than 4 KiB**. Its companion C compiler,
**zero-cc**, is written in that language. Together they can build a modern
Linux software system from source, including GCC, the GNU C and C++ compiler.

## From seed to GCC

The seed runs on x86-64 Linux. It builds **zeroc**, a compiler that turns Zero
programs into assembly. We use zeroc to build **zero-cc**, which can then compile
C programs, including the first version of GCC in the chain.

```mermaid
flowchart TD
    seed["Zero interpreter · less than 4 KiB"] --> zeroc["zeroc · Zero compiler"]
    zeroc --> cc["zero-cc and build tools"]
    cc --> system["musl C library and BusyBox shell"]
    system --> first["GCC 4.7"]
    first --> next["GCC 9.5"]
    next --> modern["GCC 16.2"]
```

The final GCC rebuilds the interpreter from its C source. The build checks
that the rebuilt interpreter matches the original seed byte for byte.

## Try it

On x86-64 Linux, run the seed straight from the checkout. This prints `42`.

```sh
echo '(defun main () (+ 40 2))' | ./zero/zero
```

To build the whole system with Nix, run this from the same checkout.

```sh
nix-build ./zero-cc/selfhost
```

The [bootstrap guide](zero-cc/selfhost/README.md) shows how to run the GCC you
just built. Read the [Zero language specification](zero/spec.md) for the syntax,
builtins, and execution rules. You can also explore the [interpreter](zero/README.md), the
[Zero compiler](zeroc/README.md), the [C compiler](zero-cc/README.md), and the [release instructions](.github/RELEASING.md).
