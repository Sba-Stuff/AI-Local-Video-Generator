<#
.SYNOPSIS
Creates a short video using local LLM (LM Studio) + stock videos from Pexels and Pixabay APIs.
.DESCRIPTION
1. LLM generates a script (title, keywords, possibly short narration).
2. If narration is too short (<60 words), it is automatically expanded using templates/sentences.
3. Downloads videos from Pexels and Pixabay using the first keyword.
4. TTS generates narration audio.
5. ffmpeg scales, concatenates, and merges audio to produce final MP4.
.PARAMETER Topic
Optional topic. If omitted, LLM chooses one.
.PARAMETER VideoLengthSeconds
Target duration (default 25s).
.PARAMETER MaxClipsPerSource
Number of clips from each API (default 3 each → total 6 clips).
.PARAMETER OutputFile
Output video filename (default output_video.mp4).
#>

param(
    [string]$Topic = "",
    [int]$VideoLengthSeconds = 25,
    [int]$MaxClipsPerSource = 3,
    [string]$OutputFile = "output_video.mp4"
)

# ============================================
# HARDCODE YOUR API KEYS HERE (PRIVATE USE ONLY)
# ============================================
$pexelsKey = "Put Your Pexels Key Here"
$pixabayKey = "Put Your Pixabay Key Here"
# ============================================

#region Helper functions
function Test-Command($cmd) {
    $null = Get-Command $cmd -ErrorAction SilentlyContinue
    return $?
}
function Write-Info($msg) { Write-Host "[INFO] $msg" -ForegroundColor Cyan }
function Write-ErrorMsg($msg) { Write-Host "[ERROR] $msg" -ForegroundColor Red }
function Write-Success($msg) { Write-Host "[SUCCESS] $msg" -ForegroundColor Green }

# Function to expand short narration (for small LLMs like 0.8B)
function Expand-Narration {
    param([string]$text, [int]$targetWords = 80)
    
    $words = $text -split '\s+' | Where-Object { $_ -ne '' }
    $wordCount = $words.Count
    Write-Info "Original narration word count: $wordCount"
    
    if ($wordCount -ge $targetWords) {
        Write-Info "Narration length is sufficient."
        return $text
    }
    
    Write-Info "Narration too short ($wordCount words). Expanding automatically..."
    
    # Template expansions based on common topics (fallback)
    $lowerText = $text.ToLower()
    $template = ""
    
    if ($lowerText -match "ai|artificial intelligence|machine learning") {
        $template = "Artificial Intelligence is transforming our world in remarkable ways. From healthcare to transportation, AI systems are becoming smarter every day. Machine learning algorithms can now recognize patterns that humans might miss. This technology helps doctors diagnose diseases earlier and more accurately. Self-driving cars use AI to navigate safely through city streets. Virtual assistants like Siri and Alexa understand our voice commands. The future of AI promises even more exciting developments. However, we must also consider ethical implications and responsible development. As AI continues to evolve, it will create new job opportunities. Learning about AI today prepares us for tomorrow's innovations."
    }
    elseif ($lowerText -match "nature|mountain|forest|ocean|landscape") {
        $template = "Nature provides us with incredible beauty and resources. Forests cover about thirty percent of our planet's land area. These green spaces produce oxygen and absorb carbon dioxide. Mountains offer breathtaking views and challenging adventures. Oceans contain countless species yet to be discovered. Protecting our environment ensures future generations can enjoy these wonders. Simple actions like recycling and planting trees make a difference. Every creature plays an important role in our ecosystem. Taking time to appreciate nature improves our mental health. Let's work together to preserve Earth's natural treasures for years to come."
    }
    elseif ($lowerText -match "technology|innovation|digital|future") {
        $template = "Technology connects people across the globe in seconds. Smartphones have become essential tools in our daily routines. The internet provides access to unlimited information and knowledge. Social media allows us to share experiences with friends worldwide. Cloud computing stores our data safely and accessibly anywhere. Artificial intelligence helps solve complex problems efficiently. Renewable energy technologies are fighting climate change. Virtual reality creates immersive experiences for training and entertainment. As technology advances, we must use it responsibly. Embracing innovation while maintaining human connections is the key to our digital future."
    }
    elseif ($lowerText -match "space|universe|planet|galaxy") {
        $template = "Space exploration has always fascinated humanity. From the first moon landing to Mars rovers, we keep pushing boundaries. The universe is vast and full of mysteries waiting to be solved. Telescopes like Hubble and James Webb reveal stunning images of distant galaxies. Understanding space helps us understand our own planet better. Scientists search for signs of life beyond Earth. Private companies are now making space travel more accessible. The International Space Station orbits Earth every ninety minutes. Future missions aim to establish colonies on the Moon and Mars. Every discovery brings us closer to answering the big questions about our existence."
    }
    else {
        # Generic expansion
        $template = "Today we are exploring an important topic that affects many people. Let me explain it in more detail. $text This concept is truly fascinating and deserves our attention. It impacts our daily lives in meaningful ways. Whether you are a beginner or an expert, understanding this helps you grow. There are many interesting aspects to consider. For example, real-world applications are already showing great results. Experts agree that this area will continue to develop rapidly. Learning about it now gives you an advantage. So remember these key points as we continue exploring this amazing topic together."
    }
    
    # Merge original text with template to keep original context
    $expanded = "$text $template"
    
    # Ensure we don't exceed reasonable length (200 words max)
    $newWords = $expanded -split '\s+' | Where-Object { $_ -ne '' }
    if ($newWords.Count -gt 200) {
        $expanded = ($newWords | Select-Object -First 200) -join " "
    }
    
    Write-Info "Expanded to $($newWords.Count) words."
    return $expanded
}
#endregion

#region Find ffmpeg/ffprobe
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ffmpeg = $null; $ffprobe = $null

if (Test-Path (Join-Path $scriptDir "ffmpeg.exe")) { 
    $ffmpeg = Join-Path $scriptDir "ffmpeg.exe" 
    Write-Info "Found ffmpeg.exe in script directory"
}
elseif (Test-Command "ffmpeg") { 
    $ffmpeg = "ffmpeg" 
    Write-Info "Found ffmpeg in PATH"
}
else { 
    Write-ErrorMsg "ffmpeg not found"; exit 1 
}

if (Test-Path (Join-Path $scriptDir "ffprobe.exe")) { 
    $ffprobe = Join-Path $scriptDir "ffprobe.exe" 
    Write-Info "Found ffprobe.exe in script directory"
}
elseif (Test-Command "ffprobe") { 
    $ffprobe = "ffprobe" 
    Write-Info "Found ffprobe in PATH"
}
else { 
    Write-ErrorMsg "ffprobe not found"; exit 1 
}
#endregion

#region Check API keys
if ($pexelsKey -eq "YOUR_PEXELS_API_KEY_HERE") {
    Write-ErrorMsg "Please replace YOUR_PEXELS_API_KEY_HERE with your actual Pexels API key"
    Write-Info "Get your free key from: https://www.pexels.com/api/"
    exit 1
}
if ($pixabayKey -eq "YOUR_PIXABAY_API_KEY_HERE") {
    Write-ErrorMsg "Please replace YOUR_PIXABAY_API_KEY_HERE with your actual Pixabay API key"
    Write-Info "Get your free key from: https://pixabay.com/api/docs/"
    exit 1
}
#endregion

#region LLM: generate script via LM Studio
$lmStudioUrl = "http://localhost:1234/v1/chat/completions"
$systemPrompt = @"
You are a professional video script writer. Create a detailed, engaging script.

REQUIREMENTS:
- Narration must be 80-120 words (not shorter)
- Use natural, conversational language
- Include specific examples or facts
- Have a clear beginning, middle, and end

Output JSON format:
{
  "title": "Catchy Video Title",
  "keywords": ["keyword1","keyword2","keyword3"],
  "narration": "Your 80-120 word script goes here. Make it informative and engaging. Include multiple sentences. Add interesting details. Keep the viewer interested throughout. End with a strong conclusion that reinforces the main message."
}
Only output the JSON, no other text.
"@
$userPrompt = if ($Topic) { "Topic: $Topic" } else { "Choose an engaging topic yourself." }
$body = @{
    model = "local-model"
    messages = @(
        @{ role = "system"; content = $systemPrompt }
        @{ role = "user"; content = $userPrompt }
    )
    temperature = 0.7
} | ConvertTo-Json -Depth 3

Write-Info "Calling LM Studio to generate script..."
try {
    $response = Invoke-RestMethod -Uri $lmStudioUrl -Method Post -Headers @{"Content-Type"="application/json"} -Body $body
    $content = $response.choices[0].message.content -replace '```json\s*', '' -replace '```', ''
    $scriptData = $content | ConvertFrom-Json
    $title = $scriptData.title
    $keywords = $scriptData.keywords
    $narration = $scriptData.narration
    
    # Expand narration if too short (for small models)
    $narration = Expand-Narration -text $narration -targetWords 80
    
    Write-Success "Title: $title"
    Write-Info "Keywords: $($keywords -join ', ')"
    Write-Info "Narration (first 100 chars): $($narration.Substring(0, [Math]::Min(100, $narration.Length)))..."
} catch {
    Write-ErrorMsg "LM Studio call failed. Is it running on port 1234? Error: $_"
    exit 1
}
#endregion

#region Download videos from Pexels API
function Get-PexelsVideos {
    param([string]$query, [int]$count)
    $url = "https://api.pexels.com/videos/search?query=$([uri]::EscapeDataString($query))&per_page=$count&orientation=landscape"
    $headers = @{ Authorization = $pexelsKey }
    try {
        $resp = Invoke-RestMethod -Uri $url -Headers $headers -Method Get
        $videoUrls = @()
        foreach ($video in $resp.videos) {
            $file = $video.video_files | Where-Object { $_.quality -eq "hd" -and $_.file_type -eq "video/mp4" } | Select-Object -First 1
            if (-not $file) { $file = $video.video_files | Where-Object { $_.quality -eq "sd" -and $_.file_type -eq "video/mp4" } | Select-Object -First 1 }
            if (-not $file) { $file = $video.video_files | Where-Object { $_.file_type -eq "video/mp4" } | Select-Object -First 1 }
            if ($file -and $file.link) { $videoUrls += $file.link }
        }
        return $videoUrls | Select-Object -First $count
    } catch { Write-ErrorMsg "Pexels API error: $_"; return @() }
}

function Get-PixabayVideos {
    param([string]$query, [int]$count)
    $url = "https://pixabay.com/api/videos/?key=$pixabayKey&q=$([uri]::EscapeDataString($query))&per_page=$count&safesearch=true"
    try {
        $resp = Invoke-RestMethod -Uri $url -Method Get
        $videoUrls = @()
        foreach ($hit in $resp.hits) {
            $video = $hit.videos | Get-Member -MemberType NoteProperty | ForEach-Object { $hit.videos.($_.Name) } | Where-Object { $_.width -ge 640 } | Sort-Object width -Descending | Select-Object -First 1
            if ($video -and $video.url) { $videoUrls += $video.url }
        }
        return $videoUrls | Select-Object -First $count
    } catch { Write-ErrorMsg "Pixabay API error: $_"; return @() }
}
#endregion

#region Download from both APIs
$tempDir = Join-Path $env:TEMP "video_creator_$(Get-Random)"
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
$allVideoFiles = @()
$searchKeyword = $keywords[0]

Write-Info "Downloading $MaxClipsPerSource videos from Pexels..."
$pexelsUrls = Get-PexelsVideos -query $searchKeyword -count $MaxClipsPerSource
$i = 1
foreach ($url in $pexelsUrls) {
    $outPath = Join-Path $tempDir "pexels_$i.mp4"
    Write-Info "Downloading Pexels $i"
    Invoke-WebRequest -Uri $url -OutFile $outPath -Headers @{"User-Agent"="Mozilla/5.0"}
    if (Test-Path $outPath) { 
        $allVideoFiles += $outPath
        Write-Success "Pexels clip $i downloaded"
        $i++ 
    }
}

Write-Info "Downloading $MaxClipsPerSource videos from Pixabay..."
$pixabayUrls = Get-PixabayVideos -query $searchKeyword -count $MaxClipsPerSource
$i = 1
foreach ($url in $pixabayUrls) {
    $outPath = Join-Path $tempDir "pixabay_$i.mp4"
    Write-Info "Downloading Pixabay $i"
    Invoke-WebRequest -Uri $url -OutFile $outPath -Headers @{"User-Agent"="Mozilla/5.0"}
    if (Test-Path $outPath) { 
        $allVideoFiles += $outPath
        Write-Success "Pixabay clip $i downloaded"
        $i++ 
    }
}

if ($allVideoFiles.Count -eq 0) {
    Write-ErrorMsg "No videos downloaded"
    exit 1
}
Write-Success "Total videos: $($allVideoFiles.Count)"
#endregion

#region TTS
$ttsOutput = Join-Path $tempDir "narration.wav"
Add-Type -AssemblyName System.Speech
$speech = New-Object System.Speech.Synthesis.SpeechSynthesizer
$speech.SetOutputToWaveFile($ttsOutput)
$speech.Speak($narration)
$speech.Dispose()
$audioDuration = [double](& $ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 $ttsOutput 2>$null)
if (-not $audioDuration) { $audioDuration = $VideoLengthSeconds }
Write-Info "Audio duration: $audioDuration seconds"
#endregion

#region ffmpeg scaling + concat
$targetW = 1280
$targetH = 720
$concatList = Join-Path $tempDir "concat_list.txt"
$scaledFiles = @()
$idx = 1

Write-Info "Scaling videos to ${targetW}x${targetH}..."

foreach ($vid in $allVideoFiles) {
    $scaled = Join-Path $tempDir "scaled_$idx.mp4"
    
    $scaleFilter = "scale=" + $targetW + ":" + $targetH + ":force_original_aspect_ratio=decrease"
    $padFilter = "pad=" + $targetW + ":" + $targetH + ":(ow-iw)/2:(oh-ih)/2"
    $fullFilter = $scaleFilter + "," + $padFilter + ",setsar=1"
    
    $ffmpegArgs = @(
        "-i", "`"$vid`"",
        "-vf", "`"$fullFilter`"",
        "-c:v", "libx264",
        "-preset", "fast",
        "-crf", "23",
        "-an",
        "-y",
        "`"$scaled`""
    )
    
    Write-Info "Scaling clip $idx/$($allVideoFiles.Count)..."
    $process = Start-Process -FilePath $ffmpeg -ArgumentList $ffmpegArgs -NoNewWindow -Wait -PassThru
    
    if ($process.ExitCode -eq 0 -and (Test-Path $scaled)) {
        $scaledFiles += $scaled
        Add-Content -Path $concatList -Value "file '$scaled'"
        Write-Success "Scaled clip $idx"
    } else {
        Write-ErrorMsg "Failed to scale clip $idx"
    }
    $idx++
}

if ($scaledFiles.Count -eq 0) { 
    Write-ErrorMsg "No videos scaled"
    exit 1 
}

$concatFile = Join-Path $tempDir "concat.mp4"
Write-Info "Concatenating $($scaledFiles.Count) videos..."

$concatArgs = @(
    "-f", "concat",
    "-safe", "0",
    "-i", "`"$concatList`"",
    "-c", "copy",
    "-y",
    "`"$concatFile`""
)

$process = Start-Process -FilePath $ffmpeg -ArgumentList $concatArgs -NoNewWindow -Wait -PassThru

$trimmed = Join-Path $tempDir "trimmed.mp4"
$videoDur = [double](& $ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 $concatFile 2>$null)

if ($videoDur -gt $audioDuration) {
    Write-Info "Trimming to $audioDuration seconds"
    $trimArgs = @(
        "-i", "`"$concatFile`"",
        "-t", "$audioDuration",
        "-c", "copy",
        "-y",
        "`"$trimmed`""
    )
    $process = Start-Process -FilePath $ffmpeg -ArgumentList $trimArgs -NoNewWindow -Wait -PassThru
} else { 
    Write-Info "Video duration ($videoDur) <= audio duration, using as-is"
    Copy-Item $concatFile $trimmed -Force 
}

Write-Info "Adding audio to video -> $OutputFile"
$mergeArgs = @(
    "-i", "`"$trimmed`"",
    "-i", "`"$ttsOutput`"",
    "-c:v", "copy",
    "-c:a", "aac",
    "-map", "0:v:0",
    "-map", "1:a:0",
    "-shortest",
    "-y",
    "`"$OutputFile`""
)

$process = Start-Process -FilePath $ffmpeg -ArgumentList $mergeArgs -NoNewWindow -Wait -PassThru

if (Test-Path $OutputFile) {
    Write-Success "=" * 60
    Write-Success "VIDEO CREATED: $OutputFile"
    $size = [math]::Round((Get-Item $OutputFile).Length / 1MB, 2)
    Write-Success "Size: ${size}MB"
    Write-Success "=" * 60
} else { 
    Write-ErrorMsg "Final video creation failed"
    exit 1
}
#endregion

#region Cleanup
Write-Info "Cleaning temporary files..."
Remove-Item $tempDir -Recurse -Force -ErrorAction SilentlyContinue
#endregion