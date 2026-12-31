#!/bin/sh
# sstest.sh [SSCONVERT]: a test of ssconvert (brim_gnumeric), by default
# the installed one; given the ssconvert of a stage (DIR/usr/brimbelle/
# bin/ssconvert), the libraries, plugins and settings schemas of that
# stage (and of the overlay, build/overlay or OVROOT) are used.
# A sheet in CSV (UTF-8, accents, formulas: arithmetic, SUM, AVERAGE,
# ROUND, SQRT, NORMSDIST, STDEV, LN, MOD, FV, TEXT of a DATE) is
# recalculated and written as Gnumeric, then each format is written from
# the one before (Gnumeric -> ODS -> XLSX -> XLS), and each file is read
# back to CSV: the values must be those computed. Exits 1 on a failure.
# No set -e: the sh of IRIX would quit on the first check that fails
# inside backquotes; each failure is counted.
D=${BRIM:-$HOME/brimbelle}
B=/usr/brimbelle
SSC=${1:-$B/bin/ssconvert}
T=$D/build/gnumeric/sstest
rm -rf $T
mkdir -p $T
cd $T || exit 1
fail=0
# the stage of the ssconvert tested, if it is in one
case $SSC in
*/usr/brimbelle/bin/ssconvert)
	R=`echo $SSC | sed 's,/usr/brimbelle/bin/ssconvert$,,'` ;;
*)	R= ;;
esac
if [ -n "$R" ]; then
	O=${OVROOT:-$D/build/overlay}
	_RLDN32_ROOT=$R:$O:/
	export _RLDN32_ROOT
	GNUMERIC_PLUGIN_PATH=`ls -d $R$B/lib32/gnumeric/*/plugins`
	export GNUMERIC_PLUGIN_PATH
	# the settings schemas of the stage (and of GOffice in the overlay),
	# compiled apart, in the place of the installed ones (copied last)
	mkdir -p schemas
	for d in $B/share/glib-2.0/schemas $O$B/share/glib-2.0/schemas $R$B/share/glib-2.0/schemas; do
		if [ -d $d ]; then cp $d/*.gschema.xml schemas/ 2>/dev/null; fi
	done
	$B/bin/glib-compile-schemas schemas || fail=1
	GSETTINGS_SCHEMA_DIR=$T/schemas
	export GSETTINGS_SCHEMA_DIR
fi

# (a formula with a comma is quoted, as any CSV field with one)
cat > t.csv <<'EOF'
Item,Qty,Price,Total
Café,3,2.5,=B2*C2
Thé,2,1.75,=B3*C3
Pâte,1,4,=B4*C4
Sum,=SUM(B2:B4),"=ROUND(STDEV(B2:B4),6)",=SUM(D2:D4)
Mean,"=MOD(-7,3)",=AVERAGE(C2:C4),=MAX(D2:D4)
Fn,"=ROUND(PI(),4)","=ROUND(SQRT(2),6)","=TEXT(DATE(2026,12,29),""yyyy-mm-dd"")"
Stat,"=ROUND(NORMSDIST(1.96),6)","=ROUND(LN(10),6)","=ROUND(FV(0.05,10,-100),2)"
EOF
cat > want.csv <<'EOF'
Item,Qty,Price,Total
Café,3,2.5,7.5
Thé,2,1.75,3.5
Pâte,1,4,4
Sum,6,1,15
Mean,2,2.75,7.5
Fn,3.1416,1.414214,2026-12-29
Stat,0.975002,2.302585,1257.79
EOF

# conv IN OUT [EXPORTER]
conv() {
	if [ -n "$3" ]; then
		$SSC --recalc -T $3 $1 $2 > $2.log 2>&1
	else
		$SSC --recalc $1 $2 > $2.log 2>&1
	fi
	r=$?
	if [ $r != 0 ] || [ ! -s $2 ]; then
		echo "$1 -> $2: FAILED (status $r)"; sed 5q $2.log; fail=1
	else
		echo "$1 -> $2: ok (`wc -c < $2 | tr -d ' '` bytes)"
	fi
}
# back FILE: FILE read back to CSV, compared with want.csv
back() {
	$SSC -T Gnumeric_stf:stf_csv $1 $1.csv > $1.csv.log 2>&1
	if cmp -s want.csv $1.csv; then
		echo "$1 read back: ok"
	else
		echo "$1 read back: FAILED"; diff want.csv $1.csv | sed 12q; sed 5q $1.csv.log; fail=1
	fi
}

$SSC --version 2>&1 | sed 1q
conv t.csv t.gnumeric
conv t.gnumeric t.ods Gnumeric_OpenCalc:odf
conv t.ods t.xlsx Gnumeric_Excel:xlsx
conv t.xlsx t.xls Gnumeric_Excel:excel_biff8
for f in t.gnumeric t.ods t.xlsx t.xls; do back $f; done
# the formulas are kept (not only their values) in the last format
# (Gnumeric writes the names of the functions in lower case)
$SSC -T Gnumeric_XmlIO:sax t.xls t2.gnumeric > t2.log 2>&1
if gzip -dc t2.gnumeric 2>/dev/null | egrep -i '=normsdist\(1\.96\)|=sum\(B2:B4\)' > /dev/null ||
    egrep -i '=normsdist\(1\.96\)|=sum\(B2:B4\)' t2.gnumeric > /dev/null; then
	echo "formulas kept through XLS: ok"
else
	echo "formulas kept through XLS: FAILED"; fail=1
fi
if [ -f core ]; then echo "core: $T/core"; fail=1; fi
if [ $fail = 0 ]; then echo "sstest.sh: all passed"; else echo "sstest.sh: FAILED"; exit 1; fi
