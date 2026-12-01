# Convert AAC to FLAC for Linux (DaVinci Resolve fix) — Nemo Script

> Right-click a video in Nemo, get a `.mkv` with **FLAC audio and untouched video**,
> so the clip actually imports into **DaVinci Resolve on Linux**.

**Author:** Dustin Olympia ([@dustinolympia](https://github.com/dustinolympia))

---

## The Problem

DaVinci Resolve on Linux ships without AAC audio decoding. Drop an `.mp4`, `.mov`,
or `.m4v` with AAC audio on the timeline and Resolve either rejects it or imports
a silent clip. On Windows and macOS the same file just works.

Re-encoding the video to fix the audio is wasteful and lossy. You only need to
touch the audio.

## The Solution

A Nemo file manager script that:

1. Extracts the first audio stream from your selected file.
2. Re-encodes it to lossless **FLAC**, padding/delaying it so it lines up exactly
   with the video duration.
3. Remuxes it back with the original video stream using `-c:v copy`.

**The video is bit-for-bit identical to the source.** No re-encode, no quality
loss, no wasted hours on a 4K timeline.

Output: `yourfile_FLAC.mkv` next to the original. The source file is never modified.

## Features

- One right-click in Nemo — no terminal needed
- **Video stream copied, not re-encoded** (fast even on large files)
- Handles AAC audio start-time offsets via `adelay`, pads short audio via `apad`
- Preserves metadata (`-map_metadata 0`) and chapters (`-map_chapters 0`)
- Two-pass design: audio is processed in isolation, then muxed cleanly
- Cleans up its temp FLAC on failure

## Requirements

- Linux with the **Nemo** file manager (Cinnamon, Linux Mint, etc.)
- `ffmpeg` and `ffprobe`

```bash
# Debian / Ubuntu / Mint
sudo apt install ffmpeg

# Fedora
sudo dnf install ffmpeg

# Arch
sudo pacman -S ffmpeg

<img width="436" height="611" alt="image" src="https://github.com/user-attachments/assets/9b519984-1f48-4b2e-a3a7-1b7624ffb58f" />
