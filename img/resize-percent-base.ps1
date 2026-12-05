
# Process images in the current folder only (no subfolders)
# Resize images by the specified percentage, including upscaling
# Filename format: width x height_random 3-character lowercase alphanumeric string

$scale = 150

# Supported image extensions
$extensions = @(".jpg", ".jpeg", ".png", ".webp", ".bmp", ".tiff")

# Output folder
$outDir = "resized_${scale}pct"

New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# Check ImageMagick installation
if (!(Get-Command magick -ErrorAction SilentlyContinue)) {
    Write-Host "Error: ImageMagick is not installed or not added to PATH." -ForegroundColor Red
    exit
}

# Generate random 3-character lowercase alphanumeric string
function Get-RandomAlphanumeric {
    $chars = "abcdefghijklmnopqrstuvwxyz0123456789".ToCharArray()
    return -join (1..3 | ForEach-Object {
        Get-Random -InputObject $chars
    })
}

# Prevent duplicate filenames
$usedNames = @{}

# Get images from current folder only
$files = Get-ChildItem -File | Where-Object {
    $extensions -contains $_.Extension.ToLower()
}

if ($files.Count -eq 0) {
    Write-Host "No image files found." -ForegroundColor Yellow
    exit
}

# Process images
foreach ($file in $files) {

    $inputFile = $file.FullName
    $ext = $file.Extension.ToLower()

    # Create temporary file
    $tempFile = Join-Path $env:TEMP "temp_$([guid]::NewGuid())$ext"

    try {

        # Resize image
        & magick "$inputFile" `
            -auto-orient `
            -resize "${scale}%" `
            "$tempFile"

        # Check conversion result
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $tempFile)) {
            Write-Host "Failed: $($file.Name)" -ForegroundColor Red
            continue
        }

        # Get actual resized dimensions
        $info = & magick identify -format "%w %h" "$tempFile"

        if ($LASTEXITCODE -ne 0 -or !$info) {
            Write-Host "Failed to identify: $($file.Name)" -ForegroundColor Red
            continue
        }

        $dimensions = $info.Trim() -split "\s+"
        $w = $dimensions[0]
        $h = $dimensions[1]

        # Generate unique filename
        do {
            $rand = Get-RandomAlphanumeric
            $fileName = "${w}x${h}_${rand}${ext}"
            $output = Join-Path $outDir $fileName

        } while (
            $usedNames.ContainsKey($fileName) -or
            (Test-Path -LiteralPath $output)
        )

        $usedNames[$fileName] = $true

        # Move temporary file to output folder
        Move-Item -LiteralPath $tempFile -Destination $output -ErrorAction Stop

        Write-Host "Completed: $($file.Name) -> $fileName" -ForegroundColor Green

    }
    catch {
        Write-Host "Error: $($file.Name) - $($_.Exception.Message)" -ForegroundColor Red
    }
    finally {
        # Remove temporary file if it still exists
        if (Test-Path -LiteralPath $tempFile) {
            Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
        }
    }
}

Write-Host "`nCompleted! Results saved in '$outDir'." -ForegroundColor Cyan
