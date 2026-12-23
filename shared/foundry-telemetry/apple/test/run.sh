#!/bin/zsh
# Builds the iPhone source for this Mac and tests it in headless Godot against published vectors and
# a local server. Mac only, so CI does not run it. Nothing leaves the machine.
set -euo pipefail
here=${0:A:h}; kit=$here/../..; godot=${GODOT:-/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot}
$here/../native/build.sh --test
work=$(mktemp -d); mkdir $work/seen $work/home; server=0; trap '(( server )) && kill $server; rm -rf $work' EXIT
mkdir $work/p; cp $kit/telemetry*.gd $here/../addon/apple_net.gd $here/test_native.gd $here/bin/apple_net.dylib $work/p; cp -R $kit/test-vectors $work/p
print 'config_version=5\n[application]\nconfig/name="Apple net test"' > $work/p/project.godot
print '[configuration]\nentry_symbol = "foundry_apple_net_init"\ncompatibility_minimum = "4.7"\n[libraries]\nmacos = "res://apple_net.dylib"' > $work/p/net.gdextension
python3 -I $here/server.py $work/seen > $work/port & server=$!
for i in {1..300}; do [[ -s $work/port ]] && break; sleep 0.1; done; [[ -s $work/port ]] || { echo "FAIL the local server did not start"; exit 1; }
export HOME=$work/home NET_PORT=$(<$work/port) NET_SEEN=$work/seen
# What the editor would write on import; the import itself is not needed.
mkdir $work/p/.godot; print 'res://net.gdextension' > $work/p/.godot/extension_list.cfg
timeout 170 $godot --headless --path $work/p --script res://test_native.gd 2>&1 | tee $work/log
! grep -qE "SCRIPT ERROR|FAIL" $work/log && grep -q "failures=0" $work/log
