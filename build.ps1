# Builds the GorstakOS ISO inside a privileged Arch Linux container.
# Requires Docker Desktop (WSL2 backend). Output goes to .\out
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

docker run --rm --privileged `
    -v "${PSScriptRoot}:/work" `
    archlinux:latest `
    bash /work/build.sh
