
@echo off
setlocal enabledelayedexpansion

echo Scanning for .safetensors files...
echo.

set "output_file=models_data.json"

:: Clear temp file
echo [ > "%output_file%"
set "first=1"

for /r %%f in (*.safetensors) do (
    echo Processing: %%~nxf

    :: Calculate SHA256 hash using PowerShell
    for /f "delims=" %%h in ('powershell -NoProfile -Command "(Get-FileHash -Path '%%f' -Algorithm SHA256).Hash"') do set "hash=%%h"

    :: Get relative path
    set "fullpath=%%f"
    set "relpath=!fullpath:%CD%\=!"

    :: Escape backslashes and quotes for JSON
    set "relpath=!relpath:\=/!"
    set "filename=%%~nxf"

    :: Add comma if not first entry
    if !first! equ 0 (
        echo   , >> "%output_file%"
    )

    :: Write JSON entry
    echo   { >> "%output_file%"
    echo     "name": "!filename!", >> "%output_file%"
    echo     "path": "!relpath!", >> "%output_file%"
    echo     "hash": "!hash!" >> "%output_file%"
    echo   } >> "%output_file%"

    set "first=0"
)

echo ] >> "%output_file%"

echo.
echo Done! Data saved to: %output_file%
echo Open civitai-lora-viewer.html in your browser.
pause
