#!/bin/bash
# ab.sh MODE: old and new version in turns, one process at a time
A=$HOME/.cache/bztop-agent; R=${2:-2}
for i in $(seq $R); do for v in old copy; do
 export HOME_=$A/sims/h_ab; o=$(cd $A/$v && HOME=$HOME_ XDG_DATA_HOME=$HOME_ XDG_CONFIG_HOME=$HOME_ timeout 60 godot --headless --fixed-fps 60 --path . --script $A/sims/launch.gd -- $A/sims/perf_ab.gd $1 2>&1 | grep "frame ms"); echo "$v $o"; done; done
