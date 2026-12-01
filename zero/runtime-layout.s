.equ SYS_read, 0
.equ SYS_write, 1
.equ SYS_open, 2
.equ SYS_close, 3
.equ SYS_mmap, 9
.equ SYS_mprotect, 10
.equ SYS_mremap, 25
.equ SYS_exit, 60
.equ SYS_openat, 257
.equ MAX_DEPTH, 512


# Runtime state is addressed relative to rbx.
.equ program_argc, -64
.equ program_argv, -56
.equ cursor, -48
.equ source_end, -40
.equ error_line, -32
.equ arena_cursor, -24
.equ arena_end, -16
.equ num_buffer, -8
.equ num_last, 23
.equ runtime_end, 24
