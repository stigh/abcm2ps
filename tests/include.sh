#!/bin/sh
# Check that no tune is lost after a file without an empty line at its end.
#
# usage: tests/include.sh <abcm2ps>

LC_ALL=C
export LC_ALL
unset CDPATH

bail() {
	echo "Bail out! $*"
	exit 1
}

[ $# -eq 1 ] || bail "usage: $0 <abcm2ps>"
[ -f "$1" ] && [ -x "$1" ] || bail "$1 is not a program"
prog=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")

tmp=$(mktemp -d) || bail "no temporary directory"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT PIPE TERM
cd "$tmp" || bail "cannot use $tmp"

count=0
failed=0

# check <test name> <ABC file>...
check() {
	name=$1
	shift
	count=$((count + 1))
	"$prog" -q -D . -O out.ps "$@" 2> log
	code=$?
	titles=$(sed -n 's/^% --- title //p' out.ps | tr '\n' ' ')
	rm -f out.ps
	if [ $code -eq 0 ] && [ "$titles" = "One Two " ]; then
		echo "ok $count - $name"
	else
		failed=$((failed + 1))
		echo "not ok $count - $name"
		echo "# exit code $code, titles: $titles"
		sed 's/^/# /' log
	fi
}

printf 'X:1\nT:One\nK:C\nCDEF|\n' > one.abc
printf 'X:2\nT:Two\nK:C\nGABc|\n' > two.abc

printf '%%%%abc-include one.abc\n\n%%%%abc-include two.abc\n' > include.abc
check "two included files" include.abc

printf '%%%%abcm2ps %%#\n%%%%abc-include one.abc\n\n%%#abc-include two.abc\n' \
	> prefix.abc
check "two included files with another prefix" prefix.abc

printf '\n%%%%abc-include two.abc\n' > second.abc
check "two files on the command line" one.abc second.abc

echo "1..$count"
[ $failed -eq 0 ]
