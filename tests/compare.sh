#!/bin/sh
# Check that two builds of abcm2ps give the same output.
#
# usage: tests/compare.sh <reference abcm2ps> <new abcm2ps>
#
# The bundled ABC files are rendered to PS and SVG by both programs. The
# output, the messages and the exit codes must be the same. Both programs
# must be built with the same options, with or without pango.
# Files without tunes (bravura, free, glyphs) only give an error message.
#
# With an ASan build, set ASAN_OPTIONS=detect_leaks=0, as abcm2ps does not
# free all its memory at exit.
#
# The result is in TAP format, so this also works:
#	prove tests/compare.sh :: <reference abcm2ps> <new abcm2ps>

LC_ALL=C
export LC_ALL
unset CDPATH

bail() {
	echo "Bail out! $*"
	exit 1
}

# print the absolute path of a program
program() {
	[ -f "$1" ] && [ -x "$1" ] || return
	echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
}

[ $# -eq 2 ] || bail "usage: $0 <reference abcm2ps> <new abcm2ps>"
ref=$(program "$1") || bail "$1 is not a program"
new=$(program "$2") || bail "$2 is not a program"

ref_opt=$("$ref" -V | grep '^Options:') || bail "$ref does not run"
new_opt=$("$new" -V | grep '^Options:') || bail "$new does not run"
[ "$ref_opt" = "$new_opt" ] ||
	bail "different build options: '$ref_opt' and '$new_opt'"

cd "$(dirname "$0")/.." || bail "no source directory"
[ -f sample.abc ] || bail "no ABC files in $(pwd)"
tmp=$(mktemp -d) || bail "no temporary directory"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT PIPE TERM

# remove what changes with the version and the date
normalize() {
	sed -e 's/^\(%%Creator: abcm2ps\)-.*/\1/' \
	    -e 's/^\(\/creator \[(abcm2ps)\) .*\] def$/\1] def/' \
	    -e 's/^\(%%CreationDate:\).*/\1/' \
	    -e 's/^\(<!-- Creator: abcm2ps\)-.* -->$/\1 -->/' \
	    -e 's/^\(<!-- CreationDate:\).* -->$/\1 -->/'
}

# render <ref|new> <program> <ABC file> [option]...
# The exit code of the program is set in 'code'.
render() {
	out=$tmp/$1
	prog=$2
	abc=$3
	shift 3

	# '-D .' avoids a default.fmt from an installed version
	"$prog" -q -D . "$@" -O - "$abc" > "$tmp/raw" 2> "$out.log"
	code=$?
	echo "exit $code" >> "$out.log" || bail "cannot write to $tmp"
	normalize < "$tmp/raw" > "$out" || bail "cannot normalize the output"
}

count=0
failed=0

# check <test name> <ABC file> [option]...
check() {
	name=$1
	shift
	count=$((count + 1))
	render ref "$ref" "$@"
	[ $code -le 1 ] || bail "$ref fails on $name with exit code $code"
	render new "$new" "$@"

	if (
		cd "$tmp" || exit
		diff -u ref.log new.log
		same_log=$?
		diff -u ref new && exit $same_log
	) > "$tmp/diff" 2>&1; then
		echo "ok $count - $name"
	else
		failed=$((failed + 1))
		echo "not ok $count - $name"
		head -n 40 "$tmp/diff" | sed 's/^/# /'
	fi
}

for abc in *.abc; do
	check "${abc%.abc} ps" "$abc"
	check "${abc%.abc} svg" "$abc" -v
done

echo "1..$count"
[ $failed -eq 0 ]
