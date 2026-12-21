#!/bin/bash
export PATH=$HOME/.deno/bin:$HOME/.local/bin:$PATH
set -a; . ~/heardle/.env; set +a
~/heardle/repo/scripts/run-until-done.sh "$@" >> ~/heardle/ingest.log 2>&1
