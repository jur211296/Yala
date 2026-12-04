#!/bin/bash
# Muestrea CPU y memoria del Mac cada N s a un CSV, con la etiqueta de la fase
# que esté en $1/fase (la cambia quien mide). Uso: muestrear.sh <dir> [segundos]
dir="$1"; every="${2:-5}"; out="$dir/recursos.csv"
mkdir -p "$dir"; [ -f "$out" ] || echo "t,fase,cpu_user,cpu_sys,cpu_idle,mem_usada_mb,mem_comprimida_mb,swap_usada_mb" > "$out"
while true; do
  fase=$(cat "$dir/fase" 2>/dev/null || echo "-")
  line=$(top -l 2 -n 0 -s 1 | grep -E 'CPU usage|PhysMem' | tail -2 | tr '\n' ' ')
  cpu=$(echo "$line" | sed -E 's/.*CPU usage: ([0-9.]+)% user, ([0-9.]+)% sys, ([0-9.]+)% idle.*/\1,\2,\3/')
  used=$(echo "$line" | sed -E 's/.*PhysMem: ([0-9]+)([MG]) used.*/\1 \2/' | awk '{print ($2=="G")?$1*1024:$1}')
  comp=$(echo "$line" | sed -E 's/.* ([0-9]+)([MG]) compressor.*/\1 \2/' | awk '{print ($2=="G")?$1*1024:$1}')
  swap=$(sysctl -n vm.swapusage | sed -E 's/.*used = ([0-9.]+)M.*/\1/')
  echo "$(date +%s),$fase,$cpu,$used,$comp,$swap" >> "$out"
  sleep "$every"
done
