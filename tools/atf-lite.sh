#!/usr/brimbelle/bin/bash
# atf-lite.sh: run atf-sh test scripts without ATF and kyua, which IRIX
# lacks. Only the subset that test suites such as pkgconf's use:
#   atf_test_case, atf_add_test_case, atf_init_test_cases, atf_get_srcdir,
#   atf_check [-s exit:N|eq:N|ignore] [-o empty|ignore|inline:S|match:RE]
#             [-e empty|ignore|inline:S|match:RE] command...,
#   atf_fail, atf_skip, atf_pass.
# As in ATF, atf_check expects exit status 0 and empty output and error
# when -s, -o or -e is not given; inline: strings get the escapes of
# ATF (atf_lite_decode).
# usage: atf-lite.sh script.sh...   (prints one line per test case and a
# summary; exit status 0 only if no test case failed)

atf_lite_dir=${TMPDIR:-$HOME}/atf-lite.$$
mkdir -m 700 "$atf_lite_dir" || exit 2
trap 'rm -rf "$atf_lite_dir"' 0

atf_get_srcdir() { echo "$atf_lite_srcdir"; }
atf_test_case() { :; }
atf_add_test_case() { atf_lite_cases="$atf_lite_cases $1"; }
atf_fail() { echo "atf_fail: $*" >&2; exit 1; }
atf_skip() { echo "atf_skip: $*" >&2; exit 77; }
atf_pass() { exit 0; }

# atf_lite_decode STRING: write STRING with the escapes of ATF inline:
# \a \b \e \f \n \r \t \v \\ and \0NNN; any other backslash stays as is
atf_lite_decode() {
	local s=$1 r= c n
	while [ -n "$s" ]; do
		c=${s:0:1}; s=${s:1}
		if [ "$c" != '\' ] || [ -z "$s" ]; then r=$r$c; continue; fi
		n=${s:0:1}; s=${s:1}
		case "$n" in
		a) r=$r$'\a' ;; b) r=$r$'\b' ;; e) r=$r$'\e' ;; f) r=$r$'\f' ;;
		n) r=$r$'\n' ;; r) r=$r$'\r' ;; t) r=$r$'\t' ;; v) r=$r$'\v' ;;
		'\') r=$r'\' ;;
		0)	local o=0
			while [ ${#o} -lt 4 ] && [[ ${s:0:1} == [0-7] ]]; do
				o=$o${s:0:1}; s=${s:1}
			done
			r=$r$(printf "\\$o") ;;
		*) r=$r'\'$n ;;
		esac
	done
	printf '%s' "$r"
}

# atf_lite_cmp WHAT SPEC FILE: check stdout or stderr FILE against SPEC
atf_lite_cmp() {
	case "$2" in
	ignore) return 0 ;;
	empty)
		if [ -s "$3" ]; then
			echo "$1 not empty:" >&2; cat "$3" >&2; return 1
		fi ;;
	inline:*)
		atf_lite_decode "${2#inline:}" > "$atf_lite_dir/expected"
		if ! cmp -s "$atf_lite_dir/expected" "$3"; then
			echo "$1 differs:" >&2
			diff "$atf_lite_dir/expected" "$3" >&2
			return 1
		fi ;;
	match:*)
		if ! grep -E -e "${2#match:}" "$3" > /dev/null; then
			echo "$1 does not match ${2#match:}:" >&2; cat "$3" >&2
			return 1
		fi ;;
	*) echo "atf-lite: unsupported $1 check: $2" >&2; return 1 ;;
	esac
	return 0
}

atf_check() {
	local s=exit:0 o=empty e=empty st
	while [ $# -gt 0 ]; do
		case "$1" in
		-s) s=$2; shift 2 ;;
		-o) o=$2; shift 2 ;;
		-e) e=$2; shift 2 ;;
		-x) shift; set -- /bin/sh -c "$*" ;;
		--) shift; break ;;
		*) break ;;
		esac
	done
	"$@" > "$atf_lite_dir/out" 2> "$atf_lite_dir/err"
	st=$?
	case "$s" in
	ignore) ;;
	exit:*|eq:*)
		if [ "$st" != "${s#*:}" ]; then
			echo "atf_check: $*: exit status $st, expected ${s#*:}" >&2
			cat "$atf_lite_dir/err" >&2
			exit 1
		fi ;;
	*) echo "atf-lite: unsupported status check: $s" >&2; exit 1 ;;
	esac
	atf_lite_cmp stdout "$o" "$atf_lite_dir/out" || { echo "  in: $*" >&2; exit 1; }
	atf_lite_cmp stderr "$e" "$atf_lite_dir/err" || { echo "  in: $*" >&2; exit 1; }
}

pass=0 fail=0 skip=0
for script; do
	atf_lite_srcdir=$(cd "$(dirname "$script")" && pwd)
	atf_lite_cases=
	. "$script"
	atf_init_test_cases
	for t in $atf_lite_cases; do
		( cd "$atf_lite_dir" && "${t}_body" ) > "$atf_lite_dir/log" 2>&1
		case $? in
		0) pass=$((pass + 1)); echo "PASS: $(basename "$script"):$t" ;;
		77) skip=$((skip + 1)); echo "SKIP: $(basename "$script"):$t" ;;
		*) fail=$((fail + 1)); echo "FAIL: $(basename "$script"):$t"
		   sed 's/^/    /' "$atf_lite_dir/log" ;;
		esac
	done
done
echo "# PASS: $pass  FAIL: $fail  SKIP: $skip"
[ $fail -eq 0 ]
