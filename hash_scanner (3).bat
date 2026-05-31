<# : batch portion
@echo off
setlocal Enabledelayedexpansion
title CivitAI LoRA Viewer - Scan Hashes

echo ========================================================
echo   CivitAI LoRA Viewer - Hash Scanner (Ultra-Fast)
echo ========================================================
echo.

:: Execute PowerShell portion of this same file
powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-Expression ([System.IO.File]::ReadAllText('%~f0'))"

echo.
echo Press any key to exit...
pause >nul
exit /b
#>

# ========================================================
#  PowerShell Portion (Executed natively inside batch)
# ========================================================

$outputFile = "models_data.json"

# Optimized .NET Hashing Function with a large 4MB buffer for maximum I/O throughput
function Get-FastSHA256 {
    param ([string]$filePath)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    # 4MB Buffer (4194304 bytes)
    $stream = [System.IO.FileStream]::new($filePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read, 4194304)
    try {
        $hashBytes = $sha.ComputeHash($stream)
        $sb = [System.Text.StringBuilder]::new()
        foreach ($b in $hashBytes) {
            [void]$sb.Append($b.ToString("X2"))
        }
        return $sb.ToString()
    }
    finally {
        $stream.Close()
        $stream.Dispose()
        $sha.Dispose()
    }
}

# 1. Load existing hashes for incremental scanning (Instant updates)
$existingHashes = @{}
if (Test-Path $outputFile) {
    Write-Host "Reading existing database for incremental updates..." -ForegroundColor Gray
    try {
        $jsonContent = Get-Content $outputFile -Raw -ErrorAction SilentlyContinue
        if ($jsonContent) {
            $existingList = ConvertFrom-Json $jsonContent -ErrorAction SilentlyContinue
            foreach ($item in $existingList) {
                if ($item.path -and $item.hash) {
                    $existingHashes[$item.path] = $item.hash
                }
            }
        }
    } catch {
        Write-Host "Could not parse existing database; starting fresh." -ForegroundColor Yellow
    }
}

# 2. Search recursively for all .safetensors files
Write-Host "Scanning directory for .safetensors files..." -ForegroundColor Cyan
$files = Get-ChildItem -Recurse -Filter *.safetensors

$total = $files.Count
if ($total -eq 0) {
    Write-Host "No .safetensors files found in this directory or its subdirectories." -ForegroundColor Red
    "[]" | Out-File -FilePath $outputFile -Encoding utf8
    exit
}

Write-Host "Found $total file(s). Starting processing..." -ForegroundColor Cyan
Write-Host "--------------------------------------------------------"

$results = [System.Collections.Generic.List[PSCustomObject]]::new()
$i = 0
$cachedCount = 0
$hashedCount = 0

foreach ($f in $files) {
    $i++
    $percent = [Math]::Round(($i / $total) * 100)
    
    # Calculate relative path from current directory
    $relPath = ($f.FullName -replace [regex]::Escape($pwd.Path + '\'), '').Replace('\', '/')
    
    # Display graphical CLI progress bar
    Write-Progress -Activity "Processing Models" -Status "File $i of $total: $($f.Name)" -PercentComplete $percent
    
    Write-Host "[$i/$total] " -NoNewline -ForegroundColor Gray
    
    # Check if we already have the hash cached
    if ($existingHashes.ContainsKey($relPath)) {
        Write-Host "Cached: " -NoNewline -ForegroundColor Green
        Write-Host "$($f.Name)" -ForegroundColor White
        
        $results.Add([PSCustomObject]@{
            name = $f.Name
            path = $relPath
            hash = $existingHashes[$relPath]
        })
        $cachedCount++
    } else {
        # Calculate new hash
        Write-Host "Hashing: " -NoNewline -ForegroundColor Yellow
        Write-Host "$($f.Name)... " -NoNewline -ForegroundColor White
        
        try {
            $hash = Get-FastSHA256 -filePath $f.FullName
            $results.Add([PSCustomObject]@{
                name = $f.Name
                path = $relPath
                hash = $hash
            })
            $hashedCount++
            Write-Host "SUCCESS" -ForegroundColor Green
        }
        catch {
            Write-Host "FAILED" -ForegroundColor Red
            Write-Host "  Error: $_" -ForegroundColor DarkRed
        }
    }
}

# Clear active progress bar
Write-Progress -Activity "Processing Models" -Completed

# Convert to clean, pretty-printed JSON array
Write-Host "--------------------------------------------------------"
Write-Host "Updating database..." -ForegroundColor Cyan

$json = ConvertTo-Json -InputObject $results -Depth 3

# Write file with UTF-8 encoding (no BOM for best web compatibility)
[System.IO.File]::WriteAllText($outputFile, $json, [System.Text.Encoding]::UTF8)

Write-Host "Done! Successfully processed $total model(s)." -ForegroundColor Green
Write-Host "  - Reused cache for: $cachedCount model(s)" -ForegroundColor DarkGreen
Write-Host "  - Newly hashed:     $hashedCount model(s)" -ForegroundColor Yellow
Write-Host "Database saved to: $outputFile" -ForegroundColor Green