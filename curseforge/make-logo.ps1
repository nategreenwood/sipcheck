# Draws the SipCheck project logo (512x512 PNG) used as the CurseForge avatar.
# Same family as Nate's Toolkit's logo: deep blue radial background with a golden ring.
#
#   .\curseforge\make-logo.ps1                    # the chosen style, to curseforge\logo.png
#   .\curseforge\make-logo.ps1 -Style goblet -Out dist\logo-goblet.png
#
# Styles, all with the green check unless noted:
#   goblet        a silver goblet of mana water
#   goblet-gold   the goblet in gold with sparkles
#   flute         a tall flute glass with sparkles
#   potion-round  a squat round potion bottle with gold straps, collar and cork
#   potion-pyramid a pyramid flask with gold edges, a patterned gold base and a gold stopper (the chosen logo)
#   drop, flask   early drafts (drop has a check; flask has none)
param(
    [ValidateSet('goblet', 'goblet-gold', 'flute', 'potion-round', 'potion-pyramid', 'drop', 'flask')]
    [string]$Style = 'potion-pyramid',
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

function Gold($top, $bottom) { VGradient $top $bottom (Color 255 255 228 140) (Color 255 165 105 25) }
function GoldPen($w) { Pen 255 110 65 10 $w }

function Sparkle($x, $y, $r, $alpha) {
    $star = New-Object System.Drawing.Drawing2D.GraphicsPath
    $k = $r * 0.22
    $star.AddPolygon([System.Drawing.PointF[]]@(
        (P $x ($y - $r)), (P ($x + $k) ($y - $k)), (P ($x + $r) $y), (P ($x + $k) ($y + $k)),
        (P $x ($y + $r)), (P ($x - $k) ($y + $k)), (P ($x - $r) $y), (P ($x - $k) ($y - $k))))
    $g.FillEllipse((Brush ([int]($alpha * 0.25)) 180 230 255), $x - $r * 0.6, $y - $r * 0.6, $r * 1.2, $r * 1.2)
    $g.FillPath((Brush $alpha 235 248 255), $star)
}

function Motes() {
    # soft blue specks, like magic in the air
    $rnd = New-Object System.Random 7
    for ($i = 0; $i -lt 26; $i++) {
        $a = $rnd.NextDouble() * 2 * [Math]::PI
        $d = 70 + $rnd.NextDouble() * 105
        $r = 3 + $rnd.NextDouble() * 6
        $g.FillEllipse((Brush (60 + $rnd.Next(80)) 90 180 255), $c + [Math]::Cos($a) * $d - $r, $c + [Math]::Sin($a) * $d - $r, $r * 2, $r * 2)
    }
}

# Liquid inside a shape: clip, fill below the level, add a lighter surface ellipse.
function Liquid($shape, $level, $left, $width, $bottom) {
    $state = $g.Save()
    $g.SetClip($shape)
    $g.FillRectangle((VGradient $level $bottom $waterTop $waterBottom), $left, $level, $width, $bottom - $level + 2)
    $g.FillEllipse((Brush 200 210 245 255), $left + 4, $level - 9, $width - 8, 18)
    $g.Restore($state)
}

function Goblet($metal) {
    $top = $c - 120; $rim = 112; $bowlBottom = $c + 30
    $bowl = New-Object System.Drawing.Drawing2D.GraphicsPath
    $bowl.AddLine((P ($c - $rim) $top), (P ($c + $rim) $top))
    $bowl.AddBezier((P ($c + $rim) $top), (P ($c + $rim) ($top + 90)), (P ($c + 60) ($bowlBottom)), (P $c $bowlBottom))
    $bowl.AddBezier((P $c $bowlBottom), (P ($c - 60) ($bowlBottom)), (P ($c - $rim) ($top + 90)), (P ($c - $rim) $top))
    $bowl.CloseFigure()
    $g.FillPath((VGradient $top $bowlBottom (Color 70 220 235 255) (Color 70 120 150 200)), $bowl)
    Liquid $bowl ($top + 38) ($c - $rim) ($rim * 2) $bowlBottom
    if ($metal -eq 'gold') {
        $g.DrawPath((GoldPen 12), $bowl)
        $g.DrawPath((Pen 255 255 215 110 6), $bowl)
        $g.FillRectangle((Gold $bowlBottom ($c + 105)), $c - 13, $bowlBottom, 26, 75)
        $g.DrawRectangle((GoldPen 3), $c - 13, $bowlBottom, 26, 75)
        $g.FillEllipse((Gold ($c + 95) ($c + 135)), $c - 82, $c + 98, 164, 36)
        $g.DrawEllipse((GoldPen 4), $c - 82, $c + 98, 164, 36)
        $g.FillEllipse((Gold ($bowlBottom - 8) ($bowlBottom + 16)), $c - 30, $bowlBottom - 6, 60, 20)
        $g.DrawEllipse((Pen 255 255 215 110 6), $c - $rim, $top - 12, $rim * 2, 24)
    } else {
        $g.DrawPath((Pen 255 225 232 245 9), $bowl)
        $g.DrawEllipse((Pen 255 225 232 245 6), $c - $rim, $top - 12, $rim * 2, 24)
        $g.FillRectangle((VGradient $bowlBottom ($c + 105) (Color 255 230 236 248) (Color 255 140 150 170)), $c - 12, $bowlBottom, 24, 75)
        $g.FillEllipse((VGradient ($c + 95) ($c + 135) (Color 255 235 240 250) (Color 255 120 130 150)), $c - 80, $c + 98, 160, 34)
    }
}

switch ($Style) {
    'goblet' {
        Goblet 'silver'
        [void](Drop $c ($c - 182) 50 255)
        Check ($c + 108) ($c + 92) 44
    }
    'goblet-gold' {
        Motes
        Goblet 'gold'
        Sparkle ($c - 128) ($c - 120) 22 255
        Sparkle ($c + 135) ($c - 95) 15 230
        Sparkle ($c - 105) ($c + 70) 12 200
        Check ($c + 108) ($c + 92) 44
    }
    'flute' {
        # a tall narrow glass that tapers to the stem
        $top = $c - 148; $rim = 60; $bowlBottom = $c + 52
        $glass = New-Object System.Drawing.Drawing2D.GraphicsPath
        $glass.AddLine((P ($c - $rim) $top), (P ($c + $rim) $top))
        $glass.AddBezier((P ($c + $rim) $top), (P ($c + $rim + 4) ($top + 120)), (P ($c + 26) ($bowlBottom - 10)), (P $c $bowlBottom))
        $glass.AddBezier((P $c $bowlBottom), (P ($c - 26) ($bowlBottom - 10)), (P ($c - $rim - 4) ($top + 120)), (P ($c - $rim) $top))
        $glass.CloseFigure()
        $g.FillPath((Brush 60 200 230 255), $glass)
        Liquid $glass ($top + 45) ($c - $rim - 6) ($rim * 2 + 12) $bowlBottom
        $teal = Pen 255 150 235 225 8
        $g.DrawPath($teal, $glass)
        $g.DrawEllipse((Pen 255 150 235 225 5), $c - $rim, $top - 9, $rim * 2, 18)
        $g.FillRectangle((VGradient $bowlBottom ($c + 125) (Color 255 170 240 230) (Color 255 60 150 150)), $c - 8, $bowlBottom, 16, 72)
        $g.FillEllipse((VGradient ($c + 110) ($c + 140) (Color 255 170 240 230) (Color 255 60 150 150)), $c - 62, $c + 112, 124, 28)
        $g.FillEllipse((Brush 120 255 255 255), $c - 40, $top + 30, 14, 80)
        Sparkle ($c - 110) ($c - 110) 24 255
        Sparkle ($c + 100) ($c - 140) 16 240
        Sparkle ($c + 115) ($c - 20) 13 220
        Sparkle ($c - 95) ($c + 40) 14 220
        Check ($c + 100) ($c + 95) 44
    }
    'potion-round' {
        Motes
        # squat round body
        $bw = 250; $bh = 205; $by = $c + 45
        $body = New-Object System.Drawing.Drawing2D.GraphicsPath
        $body.AddEllipse($c - $bw / 2, $by - $bh / 2, $bw, $bh)
        $g.FillPath((Brush 70 160 200 255), $body)
        Liquid $body ($by - 35) ($c - $bw / 2) $bw ($by + $bh / 2)
        # gold straps wrapping the body (lower halves of flat ellipses, clipped to the body)
        $state = $g.Save()
        $g.SetClip($body)
        foreach ($yy in @(($by - 62), ($by + 38))) {
            $g.DrawArc((Pen 255 110 65 10 16), [single]($c - $bw / 2 - 10), [single]($yy - 22), [single]($bw + 20), 44, 0, 180)
            $g.DrawArc((Pen 255 240 195 90 9), [single]($c - $bw / 2 - 10), [single]($yy - 22), [single]($bw + 20), 44, 0, 180)
        }
        $g.Restore($state)
        $g.DrawPath((Pen 255 205 225 255 7), $body)
        $g.FillEllipse((Brush 130 255 255 255), $c - 92, $by - 40, 24, 70)
        # neck, gold collar and cork
        $neckTop = $by - $bh / 2 - 62
        $g.FillRectangle((Brush 90 170 210 255), $c - 30, $neckTop, 60, 66)
        $g.DrawLine((Pen 255 205 225 255 5), $c - 30, $neckTop, $c - 30, $by - $bh / 2 + 6)
        $g.DrawLine((Pen 255 205 225 255 5), $c + 30, $neckTop, $c + 30, $by - $bh / 2 + 6)
        $g.FillRectangle((Gold ($by - $bh / 2 - 22) ($by - $bh / 2 + 4)), $c - 52, $by - $bh / 2 - 22, 104, 26)
        $g.DrawRectangle((GoldPen 3), $c - 52, $by - $bh / 2 - 22, 104, 26)
        $g.FillRectangle((Gold ($neckTop - 6) ($neckTop + 12)), $c - 40, $neckTop - 4, 80, 16)
        $g.DrawRectangle((GoldPen 3), $c - 40, $neckTop - 4, 80, 16)
        $cork = New-Object System.Drawing.Drawing2D.GraphicsPath
        $cork.AddPolygon([System.Drawing.PointF[]]@((P ($c - 26) ($neckTop - 4)), (P ($c - 32) ($neckTop - 42)), (P ($c + 32) ($neckTop - 42)), (P ($c + 26) ($neckTop - 4))))
        $g.FillPath((VGradient ($neckTop - 42) $neckTop (Color 255 240 190 150) (Color 255 175 115 80)), $cork)
        $g.DrawPath((Pen 255 110 65 30 3), $cork)
        Check ($c + 112) ($c + 108) 44
    }
    'potion-pyramid' {
        Motes
        $apexY = $c - 85; $baseY = $c + 92; $half = 115
        $body = New-Object System.Drawing.Drawing2D.GraphicsPath
        $body.AddPolygon([System.Drawing.PointF[]]@((P ($c - 22) $apexY), (P ($c + 22) $apexY), (P ($c + $half) $baseY), (P ($c - $half) $baseY)))
        $g.FillPath((Brush 70 160 200 255), $body)
        Liquid $body ($c + 5) ($c - $half) ($half * 2) $baseY
        # facet line down the middle for a cut-glass look
        $g.DrawLine((Pen 90 220 240 255 3), $c, $apexY + 4, $c, $baseY)
        $g.FillPolygon((Brush 90 255 255 255), [System.Drawing.PointF[]]@((P ($c - 18) ($apexY + 12)), (P ($c - 8) ($apexY + 12)), (P ($c - 70) ($baseY - 30)), (P ($c - 92) ($baseY - 30))))
        $g.DrawPath((GoldPen 14), $body)
        $g.DrawPath((Pen 255 250 205 100 7), $body)
        # patterned gold base
        $g.FillRectangle((Gold ($baseY - 6) ($baseY + 34)), $c - $half - 12, $baseY - 6, ($half + 12) * 2, 38)
        $g.DrawRectangle((GoldPen 4), $c - $half - 12, $baseY - 6, ($half + 12) * 2, 38)
        for ($x = $c - $half - 8; $x -lt $c + $half + 10; $x += 28) {
            $g.FillPolygon((Brush 200 120 70 15), [System.Drawing.PointF[]]@((P $x ($baseY + 26)), (P ($x + 9) ($baseY + 4)), (P ($x + 18) ($baseY + 26))))
        }
        # gold stopper
        $g.FillRectangle((Gold ($apexY - 52) $apexY), $c - 22, $apexY - 46, 44, 48)
        $g.DrawRectangle((GoldPen 3), $c - 22, $apexY - 46, 44, 48)
        $g.FillRectangle((Gold ($apexY - 68) ($apexY - 44)), $c - 32, $apexY - 66, 64, 22)
        $g.DrawRectangle((GoldPen 3), $c - 32, $apexY - 66, 64, 22)
        Sparkle ($c + 95) ($c - 120) 18 240
        Sparkle ($c - 120) ($c - 60) 13 220
        Check ($c + 116) ($c + 30) 42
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
