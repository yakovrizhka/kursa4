param(
    [int]$DepthBits = 10,
    [int]$DataBits  = 12,
    [string]$OutFile = "$PSScriptRoot\..\sim\sin_lut_1024x12.mem"
)

$depth = 1 -shl $DepthBits
$mid   = 1 -shl ($DataBits - 1)
$full  = (1 -shl $DataBits) - 1
$amp   = $mid - 1

$lines = for ($i = 0; $i -lt $depth; $i++) {
    $phase = 2.0 * [math]::PI * $i / $depth
    $val   = [int]($mid + [math]::Round($amp * [math]::Sin($phase)))
    if ($val -lt 0)     { $val = 0 }
    if ($val -gt $full) { $val = $full }
    "{0:X3}" -f $val
}
$lines | Set-Content -Path $OutFile -Encoding ASCII
Write-Host "OK: $depth znacheniy $OutFile"