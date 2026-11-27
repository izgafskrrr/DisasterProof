# สร้างไอคอนพิกเซล DisasterProof (บ้านบนเกาะ + ฟ้าผ่า) ทุกขนาดสำหรับเว็บและ iOS
# รัน: powershell -ExecutionPolicy Bypass -File tool/gen_icons.ps1
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot

$map = @(
  "................",
  "...........l....",
  "..........ll....",
  ".......rr.l.....",
  "......rrrrlll...",
  ".....rrrrrr.l...",
  "....rrrrrrrrl...",
  ".....wwwwww.....",
  ".....wywwdw.....",
  ".....wwwwdw.....",
  "...gggggggggg...",
  "..gggggggggggg..",
  "..eeeeeeeeeeee..",
  "sssfssssssfsssss",
  "sssssfsssssssfss",
  "ssssssssssssssss"
)
$colors = @{
  '.' = '#0F1B2A'; 'l' = '#F5E27A'; 'r' = '#E07A3A'; 'w' = '#F3EFE4'
  'y' = '#F5B85A'; 'd' = '#6B4A2B'; 'g' = '#4F8A3C'; 'e' = '#7A5A3A'
  's' = '#1E4E6E'; 'f' = '#7FD1C1'
}

function New-Icon([int]$size, [string]$path, [double]$inset = 0) {
  $bmp = New-Object System.Drawing.Bitmap $size, $size
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.Clear([System.Drawing.ColorTranslator]::FromHtml('#0F1B2A'))
  $area = $size * (1 - 2 * $inset)
  $off = $size * $inset
  $px = $area / 16.0
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      $c = [System.Drawing.ColorTranslator]::FromHtml($colors[[string]$map[$y][$x]])
      $brush = New-Object System.Drawing.SolidBrush $c
      $x0 = [math]::Floor($off + $x * $px); $y0 = [math]::Floor($off + $y * $px)
      $x1 = [math]::Floor($off + ($x + 1) * $px); $y1 = [math]::Floor($off + ($y + 1) * $px)
      $g.FillRectangle($brush, $x0, $y0, [math]::Max(1, $x1 - $x0), [math]::Max(1, $y1 - $y0))
      $brush.Dispose()
    }
  }
  $g.Dispose()
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

$web = Join-Path $root 'web'
New-Icon 32 (Join-Path $web 'favicon.png')
New-Icon 192 (Join-Path $web 'icons/Icon-192.png')
New-Icon 512 (Join-Path $web 'icons/Icon-512.png')
New-Icon 192 (Join-Path $web 'icons/Icon-maskable-192.png') 0.1
New-Icon 512 (Join-Path $web 'icons/Icon-maskable-512.png') 0.1

$ios = Join-Path $root 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
Get-ChildItem $ios -Filter 'Icon-App-*.png' | ForEach-Object {
  if ($_.Name -match 'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png') {
    $s = [int][math]::Round([double]$Matches[1] * [int]$Matches[2])
    New-Icon $s $_.FullName
  }
}
$launch = Join-Path $root 'ios/Runner/Assets.xcassets/LaunchImage.imageset'
if (Test-Path $launch) {
  New-Icon 128 (Join-Path $launch 'LaunchImage.png')
  New-Icon 256 (Join-Path $launch 'LaunchImage@2x.png')
  New-Icon 384 (Join-Path $launch 'LaunchImage@3x.png')
}
Write-Output 'icons done'
