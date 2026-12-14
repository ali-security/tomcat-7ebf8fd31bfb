#!/usr/bin/env bash
# Seal: print per-suite totals plus every skipped test with its reason (and the
# cause of bare JUnit assumption messages) as the last output of a test job.
set -uo pipefail
cd output/build/logs 2>/dev/null || { echo "No test logs directory"; exit 0; }
ls TEST-*.txt > /dev/null 2>&1 || { echo "No test report files"; exit 0; }
awk '
  FNR == 1 { suite = FILENAME; sub(/^TEST-/, "", suite); sub(/\.txt$/, "", suite); nsuites++; last = "" }
  /^Tests run: / { l = $0; gsub(",", "", l); split(l, a, " "); t += a[3]; f += a[5]; e += a[7]; s += a[9]; hdr[FILENAME] = 1 }
  /^Testcase: / { tc++; last = $2 }
  /^\tSKIPPED/ {
    r = $0; sub(/^\tSKIPPED:? ?/, "", r); if (r == "") r = "(no message)"
    if (suite ~ /TestAstIdentifier/)
      r = r " [cause: Assume.assumeFalse(JreCompat.isJre9Available()) - test checks the pre-Java-9 Character.isJavaIdentifierStart/Part definitions, so it only runs on Java 8; this job runs JDK 25]"
    else if (last ~ /\[OpenSSL/ && r ~ /expected: is <true>/)
      r = r " [cause: Assume OpenSSL/Tomcat Native variant available - the native library for this OpenSSL variant could not be loaded in this JVM; the JSSE variant of the same test ran]"
    printf "SKIPPED %s :: %s -- reason: %s\n", suite, last, r; grp[suite " -- " r]++
  }
  /^\tFAILED/ { printf "FAILED %s :: %s\n", suite, last }
  /^\tCaused an ERROR/ { printf "ERROR %s :: %s\n", suite, last }
  END {
    for (k in grp) printf "SKIP-GROUP %d x %s\n", grp[k], k
    printf "TOTALS: suites=%d tests=%d passed=%d failures=%d errors=%d skipped=%d (testcase lines=%d)\n", nsuites, t, t - f - e - s, f, e, s, tc
  }
' TEST-*.txt
for fn in TEST-*.txt; do grep -aq "^Tests run: " "$fn" || echo "NOTE: $fn has no Tests run header; its testcases are counted in testcase lines above"; done
