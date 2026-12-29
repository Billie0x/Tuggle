# Turns art.html into the PNGs the tweak ships. Run on Windows after changing the artwork.
#   pwsh tools/art/render.ps1 [-Avatar picture.jpg]
param([string]$Avatar)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = (Resolve-Path "$PSScriptRoot/../..").Path
$res = "$root/Prefs/Resources"; $art = "$root/assets"; $docs = "$root/docs"
$tmp = Join-Path ([IO.Path]::GetTempPath()) 'tuggle-art'
New-Item -ItemType Directory -Force $res, $art, $docs, $tmp | Out-Null
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
$page = ([Uri]"$PSScriptRoot/art.html").AbsoluteUri

# Each view gets its own profile so all of them can render at the same time.
$views = @(@('sheet', '600,1350', 3), @('icon', '1024,1024', 1), @('gallery', '1000,840', 2), @('hero', '1200,420', 1))
$jobs = foreach ($v in $views) {
    $out = "$tmp/$($v[0]).png"
    if (Test-Path $out) { Remove-Item $out }
    Start-Process $edge -PassThru -WindowStyle Hidden -ArgumentList '--headless', '--disable-gpu', '--hide-scrollbars', '--no-first-run',
        "--user-data-dir=`"$tmp\profile-$($v[0])`"", '--default-background-color=00000000', "--window-size=$($v[1])",
        "--force-device-scale-factor=$($v[2])", "--screenshot=`"$out`"", "$page`?view=$($v[0])"
}
$jobs | Wait-Process -Timeout 40
foreach ($v in $views) { if (!(Test-Path "$tmp/$($v[0]).png")) { throw "Edge did not render $($v[0])" } }

function Save-Crop($image, [Drawing.Rectangle]$from, [int]$w, [int]$h, [string]$path) {
    $bmp = [Drawing.Bitmap]::new($w, $h)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $wrap = [Drawing.Imaging.ImageAttributes]::new(); $wrap.SetWrapMode('TileFlipXY') # clean edges
    $g.DrawImage($image, [Drawing.Rectangle]::new(0, 0, $w, $h), $from.X, $from.Y, $from.Width, $from.Height, 'Pixel', $wrap)
    $g.Dispose(); $bmp.Save($path, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

$sheet = [Drawing.Image]::FromFile("$tmp/sheet.png")
$row = 0
foreach ($design in 'classic', 'bulb', 'lantern', 'tassel', 'shade', 'moon', 'star', 'planet', 'ufo', 'jellyfish', 'crystal', 'potion', 'skull', 'oni', 'balloon') { # as in art.html
    $col = 0
    foreach ($part in 'mask', 'shade', 'lit') {
        Save-Crop $sheet ([Drawing.Rectangle]::new($col * 180, $row * 270, 180, 270)) 180 270 "$art/$design-$part.png"
        $col++
    }
    $row++
}
$sheet.Dispose()

$icon = [Drawing.Image]::FromFile("$tmp/icon.png")
$all = [Drawing.Rectangle]::new(0, 0, 1024, 1024)
Save-Crop $icon $all 512 512 "$root/icon.png"
Save-Crop $icon $all 180 180 "$res/logo.png"
# Settings draws list icons as they are, so these get rounded corners.
foreach ($s in @(29, ''), @(58, '@2x'), @(87, '@3x')) {
    $n = $s[0]; $square = "$tmp/square-$n.png"
    Save-Crop $icon $all ($n * 4) ($n * 4) $square
    $src = [Drawing.Image]::FromFile($square)
    $big = [Drawing.Bitmap]::new($n * 4, $n * 4); $g = [Drawing.Graphics]::FromImage($big); $g.SmoothingMode = 'AntiAlias'
    $p = [Drawing.Drawing2D.GraphicsPath]::new(); $d = $n * 4 * 0.45; $e = $n * 4 - $d
    $p.AddArc(0, 0, $d, $d, 180, 90); $p.AddArc($e, 0, $d, $d, 270, 90); $p.AddArc($e, $e, $d, $d, 0, 90); $p.AddArc(0, $e, $d, $d, 90, 90); $p.CloseFigure()
    $brush = [Drawing.TextureBrush]::new($src); $g.FillPath($brush, $p); $brush.Dispose(); $g.Dispose(); $src.Dispose()
    Save-Crop $big ([Drawing.Rectangle]::new(0, 0, $n * 4, $n * 4)) $n $n "$res/icon$($s[1]).png"
    $big.Dispose()
}
$icon.Dispose()

if ($Avatar) { # zoomed in on the head and mask, so it still reads as a small circle
    $img = [Drawing.Image]::FromFile((Resolve-Path $Avatar).Path)
    $s = [Math]::Min($img.Width, $img.Height) / 1600
    Save-Crop $img ([Drawing.Rectangle]::new(100 * $s, 0, 1100 * $s, 1100 * $s)) 192 192 "$res/avatar.png"
    $img.Dispose()
}
# For the README. The moving one stays an SVG, taken from the page as Edge built it.
Copy-Item "$tmp/gallery.png" "$docs/designs.png"
Start-Process $edge -Wait -WindowStyle Hidden -RedirectStandardOutput "$tmp/hero.html" -ArgumentList '--headless', '--disable-gpu', '--no-first-run',
    "--user-data-dir=`"$tmp\profile-hero`"", '--dump-dom', "$page`?view=hero"
$dom = [IO.File]::ReadAllText("$tmp/hero.html")
$from = $dom.IndexOf('<svg', $dom.IndexOf('<body')); $to = $dom.LastIndexOf('</svg>')
if ($from -lt 0 -or $to -lt 0) { throw 'Edge did not return the moving picture' }
[IO.File]::WriteAllText("$docs/hero.svg", $dom.Substring($from, $to + 6 - $from) + "`n")
$face = [Drawing.Image]::FromFile("$res/avatar.png")
$round = [Drawing.Bitmap]::new($face.Width, $face.Height); $g = [Drawing.Graphics]::FromImage($round); $g.SmoothingMode = 'AntiAlias'
$brush = [Drawing.TextureBrush]::new($face); $g.FillEllipse($brush, 0, 0, $face.Width - 1, $face.Height - 1)
$brush.Dispose(); $g.Dispose(); $round.Save("$docs/billie.png", [Drawing.Imaging.ImageFormat]::Png); $round.Dispose(); $face.Dispose()
"rendered"
