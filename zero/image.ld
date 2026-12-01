/* The interpreter keeps mutable state on the stack and in anonymous mappings. */
ENTRY(_start)
PHDRS {
    image PT_LOAD FILEHDR PHDRS FLAGS(5);
    stack PT_GNU_STACK FLAGS(6);
}
SECTIONS {
    . = 0x410000 + SIZEOF_HEADERS;
    .text : { *(.text) } :image
    .rodata : { *(.rodata) } :image
    ASSERT(SIZEOF(.data) + SIZEOF(.bss) == 0, "unexpected writable globals")
    /DISCARD/ : { *(.note*) *(.comment) }
}
