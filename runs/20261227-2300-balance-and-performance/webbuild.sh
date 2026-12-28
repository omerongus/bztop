#!/bin/bash
# exports the worktree to $A/web/build/web (web part of tools/export.sh)
A=$HOME/.cache/bztop-agent; rm -rf $A/web; cp -r $A/copy $A/web; cd $A/web
export HOME=$A/home XDG_DATA_HOME=$A/home/.local/share XDG_CONFIG_HOME=$A/home/.config XDG_CACHE_HOME=$A/home/.cache
mkdir -p $XDG_DATA_HOME/godot/export_templates; ln -sfn $A/tpl/templates $XDG_DATA_HOME/godot/export_templates/4.8.stable
rm -rf addons/godot_ai addons/webrtc_native addons/headless_tests tests playtests script_runner.gd* .godot/extension_list.cfg
sed -i -e '/^_mcp_game_helper=/d' -e '/res:\/\/addons\/.*plugin.cfg/d' project.godot
[ -n "$1" ] && mkdir -p sims && cp $1 sims/ 
mkdir -p build/web; touch build/.gdignore
timeout 60 godot --headless --import > $A/web_import.log 2>&1
timeout 80 godot --headless --export-release Web build/web/index.html 2>&1 | head -c 200000 > $A/web_export.log; grep -E "^(SCRIPT )?ERROR" $A/web_export.log | head -4; ls -la build/web | awk '{print $5,$9}'
