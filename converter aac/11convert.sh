#!/bin/bash
# FAST: extract & process audio to temp FLAC, then remux with original video (copy).
# Video is bit-for-bit identical to the source; only audio is re-encoded.

set -o pipefail

INPUT="$1"
if [ -z "$INPUT" ] || [ ! -f "$INPUT" ]; then
    echo "Usage: $0 <video_file>" >&2
    exit 1
fi

BASENAME="${INPUT%.*}"
OUTPUT="${BASENAME}_FLAC.mkv"
TMP_AUDIO="${BASENAME}.tmp.flac"

echo "----------------------------------------"
echo "Analyzing..."
echo "----------------------------------------"

VID_DUR=$(ffprobe -v error -select_streams v:0 \
    -show_entries stream=duration -of default=nw=1:nk=1 "$INPUT")
if [ -z "$VID_DUR" ] || [ "$VID_DUR" = "N/A" ]; then
    VID_DUR=$(ffprobe -v error \
        -show_entries format=duration -of default=nw=1:nk=1 "$INPUT")
fi
if [ -z "$VID_DUR" ] || [ "$VID_DUR" = "N/A" ]; then
    echo "ERROR: could not determine video duration." >&2
    exit 1
fi

AUDIO_START=$(ffprobe -v error -select_streams a:0 \
    -show_entries stream=start_time -of default=nw=1:nk=1 "$INPUT")
if [ -z "$AUDIO_START" ] || [ "$AUDIO_START" = "N/A" ]; then
    AUDIO_START=0
fi
if awk -v a="$AUDIO_START" 'BEGIN{exit !(a < 0)}'; then
    AUDIO_START=0
fi
DELAY_MS=$(awk -v a="$AUDIO_START" 'BEGIN{printf "%.0f", a*1000}')

echo "Video duration : $VID_DUR s"
echo "Audio offset   : $AUDIO_START s  (delay = ${DELAY_MS} ms)"

# ---- Pass 1: audio only ----
echo ""
echo "----------------------------------------"
echo "Pass 1/2: extracting & processing audio..."
echo "----------------------------------------"

if [ "$DELAY_MS" -gt 0 ]; then
    AF="adelay=delays=${DELAY_MS}:all=1,apad=whole_dur=$VID_DUR"
else
    AF="apad=whole_dur=$VID_DUR"
fi

ffmpeg -hide_banner -y \
  -i "$INPUT" \
  -map 0:a:0 \
  -af "$AF" \
  -c:a flac -compression_level 8 \
  "$TMP_AUDIO"

if [ $? -ne 0 ]; then
    echo "❌ Pass 1 failed." >&2
    rm -f "$TMP_AUDIO"
    exit 1
fi

# ---- Pass 2: mux with video copy, no filter graph ----
echo ""
echo "----------------------------------------"
echo "Pass 2/2: muxing (video copy + flac copy)..."
echo "----------------------------------------"

ffmpeg -hide_banner -y \
  -i "$INPUT" \
  -i "$TMP_AUDIO" \
  -map 0:v:0 -map 1:a:0 \
  -c:v copy -c:a copy \
  -map_metadata 0 \
  -map_chapters 0 \
  "$OUTPUT"

STATUS=$?
rm -f "$TMP_AUDIO"

if [ $STATUS -eq 0 ]; then
    echo ""
    echo "✅ Done: $OUTPUT"
else
    echo "❌ Pass 2 failed (exit $STATUS)." >&2
    exit $STATUS
fi
