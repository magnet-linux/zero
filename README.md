# Zero

Zero is a **4 KiB interpreter** for a small language. Its companion C compiler,
**zero-cc**, is written in that language. Together they can build a modern
Linux software system from source, including GCC, the GNU C and C++ compiler.

## From seed to GCC

The seed is a single 4,075-byte program that runs on x86-64 Linux. It runs the
Zero code that builds the first compilers. Each stage then builds the next one.

```mermaid
flowchart TD
    seed["Zero interpreter · 4,075 bytes"] --> cc["zero-cc and build tools"]
    cc --> system["musl C library and BusyBox shell"]
    system --> first["GCC 4.7"]
    first --> next["GCC 9.5"]
    next --> modern["GCC 16.2"]
```

The final GCC rebuilds the interpreter from its C source. The build checks
that all 4,075 bytes match the original seed.

## Try it

On x86-64 Linux, run the seed straight from the checkout. This prints `42`.

```sh
echo '(defun main () (+ 40 2))' | ./zero/seed
```

To build the whole system with Nix, run this from the same checkout.

```sh
nix-build ./zero-cc/selfhost
```

The [bootstrap guide](zero-cc/selfhost/README.md) shows how to run the GCC you
just built. You can also explore the [interpreter](zero/README.md), the
[C compiler](zero-cc/README.md), and the [release instructions](.github/RELEASING.md).
