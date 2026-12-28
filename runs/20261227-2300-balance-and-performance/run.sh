#!/bin/bash
# run.sh NAME script args: headless, capped log
A=$(cd "$(dirname "$0")/.." && pwd); o=$A/sims/$1.log; export HOME=$A/sims/h_$1; mkdir -p $HOME; export XDG_DATA_HOME=$HOME XDG_CONFIG_HOME=$HOME; shift; s=$1; shift
cd $A/copy; timeout 60 godot --headless --fixed-fps 60 --path . --script $A/sims/launch.gd -- $A/sims/$s "$@" 2>&1 | head -c 300000 > $o
grep -hE "RESULT|SCRIPT ERROR" $o | sort | uniq -c | head -30
