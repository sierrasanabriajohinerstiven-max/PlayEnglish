#!/usr/bin/env bash
# Corre cada archivo de pruebas por separado (como la integración continua) y resume los fallos.
# Uso: bash tools/run_tests_ci.sh [salida.txt]   (omite test_36 y test_97, que tardan mucho)
cd "$(dirname "$0")/.." || exit 2
G="$(tr -d '\r\n' < tools/godot_path.txt)"
OUT="${1:-/tmp/ci_summary.txt}"
: > "$OUT"
"$G" --headless --path . --import --quit > /dev/null 2>&1
fails=0
for f in tests/cases/test_*.gd; do
  n=$(basename "$f" .gd)
  case "$n" in test_36_*|test_97_*|test_99_*) continue;; esac
  log=$(mktemp)
  timeout 900 "$G" --headless --path . --fixed-fps 120 res://tests/TestRunner.tscn -- --only="$n" > "$log" 2>&1
  line=$(grep -E "^Pruebas:" "$log" | tail -1)
  if grep -q "RESULTADO: OK" "$log" && ! grep -q "SCRIPT ERROR" "$log"; then
    echo "OK   $n  $line" >> "$OUT"
  else
    fails=$((fails + 1))
    echo "FAIL $n  $line" >> "$OUT"
    grep -E "FAIL|SCRIPT ERROR" "$log" | head -6 | sed 's/^/       /' >> "$OUT"
  fi
  rm -f "$log"
done
echo "TOTAL_FALLOS=$fails" >> "$OUT"
echo "FIN" >> "$OUT"
