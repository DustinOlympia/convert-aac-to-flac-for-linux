#!/bin/bash
# FULL SCRIPT: Audio extraction with start-point linked to video start.
# - Detects audio start offset (e.g., 2 seconds for silent intro)
# - Inserts that much silence at the front
# - Pads the end to match total video duration
# - Outputs FLAC with exact same length as video, ready for Resolve

INPUT="$1"

if [ -z "$INPUT" ] || [ ! -f "$INPUT" ]; then
    echo "Usage: $0 <video_file>" >&2
    exit 1
fi

OUTPUT="${INPUT%.*}.flac"

# 1. Get total video duration (try video stream first, fallback to container)
VID_DUR=$(ffprobe -v error -show_entries stream=duration -select_streams v:0 -of default=noprint_wrappers=1:nokey=1 "$INPUT")
if [ -z "$VID_DUR" ] || [ "$VID_DUR" = "N/A" ]; then
    VID_DUR=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$INPUT")
fi

if [ -z "$VID_DUR" ] || [ "$VID_DUR" = "N/A" ]; then
    echo "ERROR: Could not determine video duration." >&2
    exit 1
fi

# 2. Get audio stream start time (offset/delay)
AUDIO_START=$(ffprobe -v error -show_entries stream=start_time -select_streams a:0 -of default=noprint_wrappers=1:nokey=1 "$INPUT")
if [ -z "$AUDIO_START" ] || [ "$AUDIO_START" = "N/A" ] || (( $(echo "$AUDIO_START < 0" | bc -l 2>/dev/null) )); then
    AUDIO_START=0
fi

# 3. Convert start time to milliseconds (adelay expects milliseconds)
DELAY_MS=$(printf "%.0f" "$(echo "$AUDIO_START * 1000" | bc -l 2>/dev/null)")

echo "Video duration   : $VID_DUR seconds"
echo "Audio start offset: $AUDIO_START seconds (delay = ${DELAY_MS}ms)"

# 4. Build the filter
if (( $(echo "$DELAY_MS > 0" | bc -l 2>/dev/null) )); then
    FILTER="[0:a]adelay=delays=${DELAY_MS}:all=1,apad=whole_dur=$VID_DUR[a]"
else
    FILTER="[0:a]apad=whole_dur=$VID_DUR[a]"
fi

# 5. Run ffmpeg
ffmpeg -i "$INPUT" -vn -c:a flac -compression_level 8 -filter_complex "$FILTER" -map "[a]" -y "$OUTPUT"

if [ $? -eq 0 ]; then
    echo "Done! Output: $OUTPUT"
    echo "Audio start is now aligned with first video frame (silence inserted if needed)."
else
    echo "FFmpeg failed." >&2
    exit 1
fi
