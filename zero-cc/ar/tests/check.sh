#!/bin/sh
set -eu
root=$(pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
cd "$t"
as -o long_archive_member_name.o "$root/ld/tests/answer.s"
as -o start.o "$root/ld/tests/start.s"
printf abc > odd
"$root/ar/ar" rcs lib.a long_archive_member_name.o odd
test "$(ar t lib.a)" = "$(printf 'long_archive_member_name.o\nodd')"
test "$(ar p lib.a odd)" = abc
ld -o example start.o lib.a
status=0
./example || status=$?
test "$status" = 42
ar rcs gnu.a odd long_archive_member_name.o
test "$("$root/ar/ar" t gnu.a)" = "$(ar t gnu.a)"
"$root/ar/ar" p gnu.a long_archive_member_name.o > copy.o
cmp copy.o long_archive_member_name.o
printf replacement > odd
"$root/ar/ar" rcs lib.a odd
test "$(ar p lib.a odd)" = replacement
"$root/ar/ar" d lib.a odd
test "$(ar t lib.a)" = long_archive_member_name.o
mkdir left right
printf first > left/same
printf second > right/same
"$root/ar/ar" cru dup.a left/same right/same
test "$(ar t dup.a)" = "$(printf 'same\nsame')"
"$root/ar/ar" q dup.a left/same
test "$(ar t dup.a | wc -l)" -eq 3
