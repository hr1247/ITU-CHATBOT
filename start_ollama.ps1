[CmdletBinding()]
param(
    [ValidateSet("Cpu", "Gpu")]
    [string]$Mode = "Gpu"
)

$ErrorActionPreference = "Stop"

Write-Host "=========================================="
Write-Host " Starting Ollama in $Mode mode"
Write-Host "=========================================="

# 1. Kill any existing Ollama processes
Write-Host "[1/4] Stopping existing Ollama processes..."
Get-Process -Name "ollama*", "ollama app*" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2

# 2. Set environment variables based on selected mode
Write-Host "[2/4] Configuring environment variables for $Mode..."
if ($Mode -eq "Gpu") {
    $env:OLLAMA_VULKAN = "1"
    $env:OLLAMA_IGPU_ENABLE = "1"
    $env:GGML_VK_DISABLE_F16 = "1"
    $env:GGML_VK_DISABLE_INTEGER_DOT_PRODUCT = "1"
    $env:OLLAMA_FLASH_ATTENTION = "0"
    $env:OLLAMA_KV_CACHE_TYPE = "f16"
    $env:OLLAMA_MAX_LOADED_MODELS = "2"
    $env:OLLAMA_NUM_PARALLEL = "1"
    $env:OLLAMA_KEEP_ALIVE = "1h"
} else {
    $env:OLLAMA_VULKAN = "0"
    $env:OLLAMA_IGPU_ENABLE = "0"
    $env:GGML_VK_DISABLE_F16 = "0"
    $env:GGML_VK_DISABLE_INTEGER_DOT_PRODUCT = "0"
    $env:OLLAMA_FLASH_ATTENTION = "1"
    $env:OLLAMA_KV_CACHE_TYPE = "q8_0"
    $env:OLLAMA_MAX_LOADED_MODELS = "2"
    $env:OLLAMA_NUM_PARALLEL = "1"
    $env:OLLAMA_KEEP_ALIVE = "1h"
}

$logPath = "E:\updated itu\ollama.log"

# 3. Start ollama serve in background with logs written to ollama.log
Write-Host "[3/4] Starting ollama serve in background (log: $logPath)..."
Start-Process -FilePath "cmd.exe" -ArgumentList "/c ollama serve >> `"$logPath`" 2>&1" -WindowStyle Hidden

# 4. Wait until http://127.0.0.1:11434 returns "Ollama is running" (timeout 60s)
Write-Host "[4/4] Waiting for Ollama server to become ready (timeout 60s)..."
$ready = $false
$sw = [System.Diagnostics.Stopwatch]::StartNew()

while ($sw.Elapsed.TotalSeconds -lt 60) {
    Start-Sleep -Seconds 1
    try {
        $resp = Invoke-RestMethod -Uri "http://127.0.0.1:11434" -TimeoutSec 1 -ErrorAction Stop
        if ($resp -match "Ollama is running") {
            $ready = $true
            break
        }
    } catch {}
}

if (-not $ready) {
    Write-Error "Ollama failed to start within 60 seconds."
    if (Test-Path $logPath) {
        Write-Host "`nLast 20 log lines from $($logPath):" -ForegroundColor Red
        Get-Content $logPath | Select-Object -Last 20
    }
    exit 1
}

Write-Host "Ollama is running successfully on http://127.0.0.1:11434 ($Mode mode)." -ForegroundColor Green

# 5. Preload LLM and embedding model so the first user request is fast
Write-Host "Preloading models into GPU memory..."
try {
    $llmBody = @{ model = "qwen2.5:1.5b"; keep_alive = "1h"; options = @{ num_ctx = 2048 } } | ConvertTo-Json
    $null = Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/generate" -Method Post -Body $llmBody -ContentType "application/json" -TimeoutSec 60
    Write-Host "qwen2.5:1.5b preloaded successfully." -ForegroundColor Green

    $embedBody = @{ model = "nomic-embed-text"; input = "warmup"; keep_alive = "1h" } | ConvertTo-Json
    $null = Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/embed" -Method Post -Body $embedBody -ContentType "application/json" -TimeoutSec 60
    Write-Host "nomic-embed-text preloaded successfully." -ForegroundColor Green
} catch {
    Write-Warning "Model preload attempt reported: $_"
}

# Display status
Write-Host "`nCurrent Ollama Status:"
& ollama ps