#!/bin/bash
# Builds slurm-stubs.so: placeholder symbols that conda-forge Slurm 22.05 plugins reference
# but that only another Slurm daemon defines. Loaded via LD_PRELOAD into slurmctld and slurmd
# so plugins load; a daemon's own definitions always take precedence over these placeholders.
S=$HOME/slurm-env; cd "$(dirname "$0")"
nm -D --defined-only $S/lib/*.so* $S/lib/slurm/libslurmfull*.so /lib/x86_64-linux-gnu/*.so* /usr/lib/x86_64-linux-gnu/*.so* 2>/dev/null | awk 'NF==3{print $3}' | sed 's/@.*//' | sort -u > defined.txt
for p in $S/lib/slurm/*.so; do case $p in *libslurmfull*) continue;; esac; nm -D --undefined-only $p 2>/dev/null; done | awk '{print $2}' | grep -v @ | sort -u > needed.txt
comm -23 needed.txt defined.txt | grep -v -e ^_ITM -e ^__gmon > missing.txt
echo "placeholder symbols: $(wc -l < missing.txt)"
awk '{print "char " $1 "[64];"}' missing.txt > stubs.c
gcc -shared -fPIC -o slurm-stubs.so stubs.c && echo "built $(pwd)/slurm-stubs.so"
