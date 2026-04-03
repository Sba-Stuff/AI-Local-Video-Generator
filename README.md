# 🎬 AI Local Video Generator (Local LLM + Free Stock APIs)

**Generate short, narrated videos automatically** – powered by a local LLM (LM Studio), free stock video APIs (Pexels + Pixabay), and ffmpeg. No cloud costs, no API keys for LLM, and no scraping.

---

## 📖 Description

This PowerShell script creates a complete short video (e.g., for YouTube Shorts, TikTok, Instagram Reels) in a fully automated pipeline:

1. **Idea & script generation** – a local LLM (via LM Studio) writes a title, keywords, and a narration.
2. **Stock video fetching** – downloads high‑quality, royalty‑free videos from **Pexels** and **Pixabay** using their official APIs.
3. **Text‑to‑speech** – Windows built‑in TTS voices the narration into a `.wav` file.
4. **Video assembly** – ffmpeg scales all clips to a uniform resolution, concatenates them, and mixes the voiceover to create the final MP4.

The script is designed to work even with small LLMs (e.g., `qwen3.5-0.8b` on an old Core i3) by automatically **expanding short narrations** to a usable length.

---

## 📌 About

- **100% local LLM** – no OpenAI API key, no internet dependency for the script generation.
- **Free stock media** – Pexels and Pixabay APIs are free (200 requests/hour on Pexels, no strict limit on Pixabay).
- **No scraping** – uses official APIs → never gets 403 errors.
- **Automatic narration expansion** – perfect for small LLMs that output very short text.
- **Cross‑source fallback** – downloads from both services; if one returns fewer videos, the other fills the gap.
- **Fully private** – API keys are hardcoded in the script (for personal use only).

---

## ⚙️ Setup

### 1. Install prerequisites

- **ffmpeg** – [Download](https://ffmpeg.org/download.html) and place `ffmpeg.exe` and `ffprobe.exe` in the script folder (or add to PATH).
- **PowerShell 5.1+** – Windows 10/11 built‑in.
- **LM Studio** – [Download](https://lmstudio.ai/) and install.  
  - Load any model (e.g., `qwen3.5-0.8b`, `Mistral-7B`, `Llama-3.2-3B`).  
  - Start the local inference server on port `1234` (Settings → Local Inference Server → Start Server).
  - Video Examples are added. This is prototype Framework. Modify as you like.
  - That is how it looks like:

 <img width="600" height="248" alt="image" src="https://github.com/user-attachments/assets/67b2cad6-f8b9-44ab-9f39-4704dd7bf03a" />

LM Studio Backend

<img width="1366" height="768" alt="image" src="https://github.com/user-attachments/assets/4384b021-8394-483f-a968-95050b76923a" />

Script Execution (In Action):

<img width="984" height="514" alt="image" src="https://github.com/user-attachments/assets/304428f1-d326-4e7e-a19e-2b1cb9d5cc42" />


### 2. Get API keys (free)

#### 🔑 Pexels API key
- Go to [Pexels API](https://www.pexels.com/api/)
- Sign up / log in → create an API key (free, 200 requests/hour).

#### 🔑 Pixabay API key
- Go to [Pixabay API docs](https://pixabay.com/api/docs/)
- Sign up / log in → your API key is shown on the page (no rate limit).

### 3. Download the script

Save the script as `Create-Video-BothAPIs.ps1` (the full script is at the end of this README).

### 4. Insert your API keys

Open the script in any text editor and **replace the placeholder values** at the top (around line 20):

```powershell
# ============================================
# HARDCODE YOUR API KEYS HERE (PRIVATE USE ONLY)
# ============================================
$pexelsKey = "YOUR_PEXELS_API_KEY_HERE"      # <-- paste your Pexels key
$pixabayKey = "YOUR_PIXABAY_API_KEY_HERE"    # <-- paste your Pixabay key
# ============================================
```
### 5. Run the script
Open a terminal in the script folder and execute:

```powershell
.\Create-Video-BothAPIs.ps1 -Topic "space exploration" -VideoLengthSeconds 20 -MaxClipsPerSource 2
Parameters (all optional):
```

-Topic : specific topic (if omitted, LLM chooses one)

-VideoLengthSeconds : target duration in seconds (default 25)

-MaxClipsPerSource : number of clips to download from each API (default 3 → total 6 clips)

-OutputFile : output filename (default output_video.mp4)

Example with default settings (auto topic, 25 seconds, 3+3 clips):

```powershell
.\Create-Video-BothAPIs.ps1
```
📂 Output
Final video – saved as output_video.mp4 (or your chosen name) in the script directory.

Temporary files – automatically deleted after successful run.
