# Draws the SipCheck project logo (512x512 PNG) used as the CurseForge avatar.
# Same family as Nate's Toolkit's logo: deep blue radial background with a golden ring.
#
#   .\curseforge\make-logo.ps1                    # the chosen style, to curseforge\logo.png
#   .\curseforge\make-logo.ps1 -Style flask -Out dist\logo-flask.png
#
# Styles: goblet (a goblet of mana water with a green check), drop (a mana drop with a level line),
# flask (a round flask of mana).
param(
    [ValidateSet('goblet', 'drop', 'flask')]
    [string]$Style = 'goblet',
    [string]$Out = (Join-Path $PSScriptRoot 'logo.png')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$size = 512
$c = $size / 2
$bmp = New-Object System.Drawing.Bitmap $size, $size
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic

function Color($a, $r, $gr, $b) { [System.Drawing.Color]::FromArgb($a, $r, $gr, $b) }
function P($x, $y) { New-Object System.Drawing.PointF ([single]$x), ([single]$y) }
function Brush($a, $r, $gr, $b) { New-Object System.Drawing.SolidBrush (Color $a $r $gr $b) }
function Pen($a, $r, $gr, $b, $w) {
    $p = New-Object System.Drawing.Pen (Color $a $r $gr $b), $w
    $p.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $p.StartCap = $p.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $p
}
function VGradient($top, $bottom, $c1, $c2) {
    New-Object System.Drawing.Drawing2D.LinearGradientBrush (P 0 $top), (P 0 $bottom), $c1, $c2
}

# Background: radial navy glow
$bgPath = New-Object System.Drawing.Drawing2D.GraphicsPath
$bgPath.AddEllipse(-120, -120, $size + 240, $size + 240)
$bg = New-Object System.Drawing.Drawing2D.PathGradientBrush $bgPath
$bg.CenterColor = Color 255 28 52 92
$bg.SurroundColors = @(Color 255 6 10 22)
$g.FillRectangle($bg, 0, 0, $size, $size)

# Golden ring with a soft halo
for ($i = 0; $i -lt 18; $i++) {
    $r = 210 - $i * 3
    $g.DrawEllipse((Pen (6 + $i) 255 190 60 26), $c - $r, $c - $r, $r * 2, $r * 2)
}
$ringR = 190
foreach ($ring in @(@(255, 120, 70, 10, 26), @(255, 255, 200, 70, 13), @(255, 255, 245, 200, 3))) {
    $g.DrawEllipse((Pen $ring[0] $ring[1] $ring[2] $ring[3] $ring[4]), $c - $ringR, $c - $ringR, $ringR * 2, $ringR * 2)
}

$waterTop = Color 255 150 225 255
$waterBottom = Color 255 20 90 200

function Check($x, $y, $r) {
    # green badge with a white check mark
    $g.FillEllipse((Brush 255 20 60 20), $x - $r - 4, $y - $r - 4, ($r + 4) * 2, ($r + 4) * 2)
    $g.FillEllipse((VGradient ($y - $r) ($y + $r) (Color 255 120 230 110) (Color 255 30 140 40)), $x - $r, $y - $r, $r * 2, $r * 2)
    $g.DrawLines((Pen 255 255 255 255 ($r * 0.28)), [System.Drawing.PointF[]]@(
        (P ($x - $r * 0.45) ($y + $r * 0.02)), (P ($x - $r * 0.1) ($y + $r * 0.38)), (P ($x + $r * 0.5) ($y - $r * 0.35))))
}

function Drop($x, $y, $h, $alpha) {
    # teardrop: point at the top, round at the bottom
    $w = $h * 0.62
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddBezier((P $x $y), (P ($x + $w * 0.15) ($y + $h * 0.3)), (P ($x + $w / 2) ($y + $h * 0.45)), (P ($x + $w / 2) ($y + $h * 0.68)))
    $path.AddArc([single]($x - $w / 2), [single]($y + $h - $w), [single]$w, [single]$w, 0, 180)
    $path.AddBezier((P ($x - $w / 2) ($y + $h * 0.68)), (P ($x - $w / 2) ($y + $h * 0.45)), (P ($x - $w * 0.15) ($y + $h * 0.3)), (P $x $y))
    $path.CloseFigure()
    $g.FillPath((VGradient $y ($y + $h) (Color $alpha 190 240 255) (Color $alpha 30 110 220)), $path)
    $path
}

switch ($Style) {
    'goblet' {
        # cup: a bowl wider at the top, on a stem and a foot
        $top = $c - 120; $rim = 112; $bowlBottom = $c + 30
        $bowl = New-Object System.Drawing.Drawing2D.GraphicsPath
        $bowl.AddLine((P ($c - $rim) $top), (P ($c + $rim) $top))
        $bowl.AddBezier((P ($c + $rim) $top), (P ($c + $rim) ($top + 90)), (P ($c + 60) ($bowlBottom)), (P $c $bowlBottom))
        $bowl.AddBezier((P $c $bowlBottom), (P ($c - 60) ($bowlBottom)), (P ($c - $rim) ($top + 90)), (P ($c - $rim) $top))
        $bowl.CloseFigure()
        $g.FillPath((VGradient $top $bowlBottom (Color 70 220 235 255) (Color 70 120 150 200)), $bowl)
        # mana water: clip to the bowl below the waterline
        $state = $g.Save()
        $g.SetClip($bowl)
        $water = $top + 38
        $g.FillRectangle((VGradient $water $bowlBottom $waterTop $waterBottom), $c - $rim, $water, $rim * 2, $bowlBottom - $water + 2)
        $g.FillEllipse((Brush 200 210 245 255), $c - $rim + 6, $water - 9, ($rim - 6) * 2, 18)
        $g.Restore($state)
        # silver outline, stem and foot
        $silver = Pen 255 225 232 245 9
        $g.DrawPath($silver, $bowl)
        $g.DrawEllipse((Pen 255 225 232 245 6), $c - $rim, $top - 12, $rim * 2, 24)
        $g.FillRectangle((VGradient $bowlBottom ($c + 105) (Color 255 230 236 248) (Color 255 140 150 170)), $c - 12, $bowlBottom, 24, 75)
        $g.FillEllipse((VGradient ($c + 95) ($c + 135) (Color 255 235 240 250) (Color 255 120 130 150)), $c - 80, $c + 98, 160, 34)
        # a falling drop and the check
        [void](Drop $c ($top - 62) 50 255)
        Check ($c + 108) ($c + 92) 44
    }
    'drop' {
        $h = 290
        $path = Drop $c ($c - $h / 2 - 10) $h 255
        # a level line: the top part is "spent" and paler
        $state = $g.Save()
        $g.SetClip($path)
        $g.FillRectangle((Brush 150 6 10 22), 0, 0, $size, $c - 10)
        $g.DrawLine((Pen 255 255 220 120 8), 0, $c - 10, $size, $c - 10)
        $g.Restore($state)
        $g.DrawPath((Pen 255 225 240 255 8), $path)
        # highlight
        $g.FillEllipse((Brush 120 255 255 255), $c - 70, $c + 10, 28, 60)
        Check ($c + 100) ($c + 96) 46
    }
    'flask' {
        $r = 112; $cy = $c + 50
        $body = New-Object System.Drawing.Drawing2D.GraphicsPath
        $body.AddEllipse($c - $r, $cy - $r, $r * 2, $r * 2)
        $g.FillPath((Brush 60 200 220 255), $body)
        $state = $g.Save()
        $g.SetClip($body)
        $water = $cy - 30
        $g.FillRectangle((VGradient $water ($cy + $r) $waterTop $waterBottom), $c - $r, $water, $r * 2, $r * 2)
        $g.FillEllipse((Brush 200 210 245 255), $c - $r, $water - 10, $r * 2, 20)
        foreach ($b in @(@(-40, 40, 14), @(10, 70, 9), @(45, 20, 11), @(-10, 0, 7))) {
            $g.DrawEllipse((Pen 220 230 250 255 3), $c + $b[0] - $b[2], $cy + $b[1] - $b[2], $b[2] * 2, $b[2] * 2)
        }
        $g.Restore($state)
        # neck and cork
        $neckTop = $cy - $r - 58
        $g.FillRectangle((Brush 60 200 220 255), $c - 30, $neckTop, 60, 70)
        $g.FillRectangle((VGradient ($neckTop - 34) $neckTop (Color 255 200 150 90) (Color 255 120 80 40)), $c - 36, $neckTop - 34, 72, 38)
        $silver = Pen 255 225 232 245 8
        $g.DrawPath($silver, $body)
        $g.DrawLine($silver, $c - 30, $neckTop, $c - 30, $cy - $r + 12)
        $g.DrawLine($silver, $c + 30, $neckTop, $c + 30, $cy - $r + 12)
        $g.FillEllipse((Brush 110 255 255 255), $c - 80, $cy - 60, 26, 70)
    }
}

$g.Dispose()
$dir = Split-Path $Out -Parent
if ($dir) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $Out"
