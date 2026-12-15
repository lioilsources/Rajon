#!/usr/bin/env bash
# Cut and join pieces of a raw video into one clip (Prompts/03-VIDEO_HANDOFF.md).
# Usage: bin/video-cut.sh <in> <out> <scale filter> <start:end>...
set -e
in=$1 out=$2 sc=$3; shift 3
f=""; n=0; c=""
if ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$in" | grep -q .; then
  a=1
else
  a=0
fi
for seg in "$@"; do
  s=${seg%:*}; e=${seg#*:}
  f+="[0:v]trim=$s:$e,setpts=PTS-STARTPTS,fps=30[v$n];"; c+="[v$n]"
  if [ $a = 1 ]; then f+="[0:a]atrim=$s:$e,asetpts=PTS-STARTPTS[a$n];"; c+="[a$n]"; fi
  n=$((n+1))
done
if [ $a = 1 ]; then
  ffmpeg -loglevel error -y -i "$in" -filter_complex "${f}${c}concat=n=$n:v=1:a=1[c][ca];[c]${sc}[o]" \
    -map "[o]" -map "[ca]" -c:v libx264 -pix_fmt yuv420p -r 30 -c:a aac -b:a 128k "$out"
else
  ffmpeg -loglevel error -y -i "$in" -filter_complex "${f}${c}concat=n=$n:v=1:a=0[c];[c]${sc}[o]" \
    -map "[o]" -c:v libx264 -pix_fmt yuv420p -r 30 -an "$out"
fi
