#!/bin/bash
# Nemo batch script: for each selected video, extract + process audio to FLAC
# (with front delay + end pad), then remux with the original video stream
# copied bit-for-bit into an MKV. Nemo passes files as "$@".

set -o pipefail

if [ "$#" -eq 0 ]; then
    echo "Usage: $0 <video_file> [video_file ...]" >&2
    exit 1
fi

TOTAL=0
OK=0
FAIL=0
SKIP=0

# Count valid inputs up front for progress display
for f in "$@"; do
    [ -f "$f" ] && TOTAL=$((TOTAL + 1))
done

echo "========================================"
echo "Batch FLAC remux: $TOTAL file(s) to process"
echo "========================================"

INDEX=0
for INPUT in "$@"; do
    [ -z "$INPUT" ] || [ ! -f "$INPUT" ] && continue
    INDEX=$((INDEX + 1))

    BASENAME="${INPUT%.*}"
    OUTPUT="${BASENAME}_FLAC.mkv"
    TMP_AUDIO="${BASENAME}.tmp.flac"

    echo ""
    echo "----------------------------------------"
    echo "[$INDEX/$TOTAL] $INPUT"
    echo "----------------------------------------"

    # ---- Probe video duration ----
    VID_DUR=$(ffprobe -v error -select_streams v:0 \
        -show_entries stream=duration -of default=nw=1:nk=1 "$INPUT")
    if [ -z "$VID_DUR" ] || [ "$VID_DUR" = "N/A" ]; then
        VID_DUR=$(ffprobe -v error \
            -show_entries format=duration -of default=nw=1:nk=1 "$INPUT")
    fi
    if [ -z "$VID_DUR" ] || [ "$VID_DUR" = "N/A" ]; then
        echo "SKIP: could not determine video duration."
        SKIP=$((SKIP + 1))
        continue
    fi

    # ---- Probe audio start offset ----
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

    # ---- Pass 1: audio only -> temp FLAC ----
    echo "Pass 1/2: extracting & processing audio..."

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
        echo "FAIL: Pass 1 (audio extraction) failed."
        rm -f "$TMP_AUDIO"
        FAIL=$((FAIL + 1))
        continue
    fi

    # ---- Pass 2: mux video copy + flac ----
    echo "Pass 2/2: muxing (video copy + flac copy)..."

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
        echo "✅ Done: $OUTPUT"
        OK=$((OK + 1))
    else
        echo "FAIL: Pass 2 (mux) exited with $STATUS"
        FAIL=$((FAIL + 1))
    fi
done

echo ""
echo "========================================"
echo "Batch complete: $OK ok, $SKIP skipped, $FAIL failed (of $TOTAL)"
echo "========================================"

[ "$FAIL" -gt 0 ] && exit 1
exit 0
