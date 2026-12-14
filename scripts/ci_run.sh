#!/usr/bin/env bash
# CI helper: run one stage script, keep its output in ci-logs/ and, if it
# fails, show the end of the output as an error annotation of the job.
# (Reading a job log on GitHub needs a login; annotations are public.)
#   ci_run.sh <stage script>
set -uo pipefail
mkdir -p ci-logs
log=ci-logs/${1%.sh}.log
bash "$(dirname "$0")/$1" 2>&1 | tee "$log"
rc=${PIPESTATUS[0]}
if [ "$rc" -ne 0 ]; then
  # "%0A" is a line break inside a workflow command
  text=$(tail -n 60 "$log" | tr -d '\r' | cut -c1-240 | sed -e 's/%/%25/g' | awk '{printf "%s%%0A", $0}')
  echo "::error title=$1 failed with exit code $rc::$text"
fi
exit "$rc"
