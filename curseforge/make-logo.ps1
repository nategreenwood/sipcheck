# Draws the SipCheck project logo (512x512 PNG) used as the CurseForge avatar.
# Same family as Nate's Toolkit's logo: deep blue radial background with a riveted silver octagon edged in brown.
#
#   .\curseforge\make-logo.ps1                    # the chosen style, to curseforge\logo.png
#   .\curseforge\make-logo.ps1 -Style goblet -Out dist\logo-goblet.png
#
# Styles, all with the green check unless noted:
#   goblet        a silver goblet of mana water
#   goblet-gold   the goblet in bronze with sparkles
#   flute         a tall flute glass with sparkles
#   potion-round  a squat round potion bottle with leather straps, a bronze collar and cork
#   potion-pyramid a pyramid flask of glowing mana in Nate's Toolkit's style: silver-and-brown lines, a light
#                  beam inside, a glowing lens under it and NTK's star on the stopper (the chosen logo)
#   -Hardened     adds riveted iron or bronze bands, collars and plates to every style except potion-pyramid
#   drop, flask   early drafts (drop has a check; flask has none)
param(
    [ValidateSet('goblet', 'goblet-gold', 'flute', 'potion-round', 'potion-pyramid', 'drop', 'flask')]
    [string]$Style = 'potion-pyramid',
    [string]$Out = (Join-Path $PSScriptRoot 'logo.png'),
    # armoured look for the non-chosen styles: riveted iron (or bronze) bands, collars and plates
    [switch]$Hardened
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

# Silver octagon frame with a dark brown edge, no glow, like Nate's Toolkit's.
# $ringR is the distance to the middle of each side; $corner to each corner.
$ringR = 190
$corner = $ringR / [Math]::Cos([Math]::PI / 8)
$frame = New-Object System.Drawing.Drawing2D.GraphicsPath
$frame.AddPolygon([System.Drawing.PointF[]]@(0..7 | ForEach-Object {
    $t = (22.5 + 45 * $_) * [Math]::PI / 180
    New-Object System.Drawing.PointF ([single]($c + $corner * [Math]::Cos($t))), ([single]($c + $corner * [Math]::Sin($t)))
}))
foreach ($layer in @(@(62, 40, 22, 26), @(172, 178, 190, 13), @(238, 242, 248, 3))) {
    $pen = New-Object System.Drawing.Pen (Color 255 $layer[0] $layer[1] $layer[2]), $layer[3]
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter
    $g.DrawPath($pen, $frame)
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

function Bronze($top, $bottom) { VGradient $top $bottom (Color 255 190 140 95) (Color 255 92 58 30) }
function BronzePen($w) { Pen 255 55 34 18 $w }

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

# --- Hardware for -Hardened: domed rivets and riveted bands, in iron or bronze ---
function MetalBrush($top, $bottom, $metal) {
    if ($metal -eq 'bronze') { VGradient $top $bottom (Color 255 196 148 100) (Color 255 88 55 28) }
    else { VGradient $top $bottom (Color 255 200 206 218) (Color 255 62 66 78) }
}
function Rivet($x, $y, $r, $metal) {
    $g.FillEllipse((Brush 170 0 0 0), $x - $r + 1, $y - $r + 2, $r * 2, $r * 2)
    if ($metal -eq 'bronze') { $hi = Color 255 232 200 160; $lo = Color 255 85 52 24 }
    else { $hi = Color 255 245 247 252; $lo = Color 255 70 74 86 }
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush (P ($x - $r) ($y - $r)), (P ($x + $r) ($y + $r)), $hi, $lo
    $g.FillEllipse($br, $x - $r, $y - $r, $r * 2, $r * 2)
    $g.DrawEllipse((Pen 255 30 30 36 1.5), $x - $r, $y - $r, $r * 2, $r * 2)
    $g.FillEllipse((Brush 230 255 255 255), $x - $r * 0.55, $y - $r * 0.62, $r * 0.6, $r * 0.48)
}
function Rivets($xs, $y, $r, $metal) { foreach ($x in $xs) { Rivet $x $y $r $metal } }
# bronze rivets on the frame's corners
for ($i = 0; $i -lt 8; $i++) {
    $t = (22.5 + 45 * $i) * [Math]::PI / 180
    Rivet ($c + $corner * [Math]::Cos($t)) ($c + $corner * [Math]::Sin($t)) 6 'bronze'
}
# A horizontal band, clipped to $shape when given, with dark edges and a highlight along its top.
function Band($shape, $y, $h, $metal) {
    $state = $g.Save()
    if ($shape) { $g.SetClip($shape) }
    $g.FillRectangle((MetalBrush $y ($y + $h) $metal), 0, $y, $size, $h)
    $g.DrawLine((Pen 255 25 25 32 3), 0, $y, $size, $y)
    $g.DrawLine((Pen 255 25 25 32 3), 0, $y + $h, $size, $y + $h)
    $g.DrawLine((Pen 150 255 255 255 2), 0, $y + 3, $size, $y + 3)
    $g.Restore($state)
}
# A vertical band, clipped to $shape.
function VBand($shape, $x, $w, $metal) {
    $state = $g.Save()
    $g.SetClip($shape)
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush (P $x 0), (P ($x + $w) 0), (Color 255 200 206 218), (Color 255 62 66 78)
    $g.FillRectangle($br, $x, 0, $w, $size)
    $g.DrawLine((Pen 255 25 25 32 3), $x, 0, $x, $size)
    $g.DrawLine((Pen 255 25 25 32 3), $x + $w, 0, $x + $w, $size)
    $g.Restore($state)
}
# A small riveted plate (collars on stems and necks).
function Plate($x, $y, $w, $h, $metal) {
    $g.FillRectangle((MetalBrush $y ($y + $h) $metal), $x, $y, $w, $h)
    $g.DrawRectangle((Pen 255 25 25 32 3), $x, $y, $w, $h)
    $g.DrawLine((Pen 150 255 255 255 2), $x + 3, $y + 3, $x + $w - 3, $y + 3)
    Rivets @(($x + 8), ($x + $w - 8)) ($y + $h / 2) 4.5 $metal
}

# Line in the ring's three layers: dark brown edge, silver body, pale core.
function RingLines($path, $w) {
    $g.DrawPath((Pen 255 62 40 22 $w), $path)
    $g.DrawPath((Pen 255 172 178 190 ($w * 0.5)), $path)
    $g.DrawPath((Pen 255 238 242 248 ([Math]::Max(2, $w * 0.14))), $path)
}

# Nate's Toolkit's four-point star, in silver-white.
function Spark($x, $y, $r) {
    $k = $r * 0.22
    $g.FillPolygon((Brush 255 240 244 250), [System.Drawing.PointF[]]@(
        (P $x ($y - $r)), (P ($x + $k) ($y - $k)), (P ($x + $r) $y), (P ($x + $k) ($y + $k)),
        (P $x ($y + $r)), (P ($x - $k) ($y + $k)), (P ($x - $r) $y), (P ($x - $k) ($y - $k))))
}

# The check badge with a rim like the ring.
function RimCheck($x, $y, $r) {
    for ($i = 0; $i -lt 6; $i++) {
        $gr = $r + 18 - $i * 3
        $g.FillEllipse((Brush (8 + $i * 4) 120 255 120), $x - $gr, $y - $gr, $gr * 2, $gr * 2)
    }
    $g.FillEllipse((VGradient ($y - $r) ($y + $r) (Color 255 120 230 110) (Color 255 25 125 40)), $x - $r, $y - $r, $r * 2, $r * 2)
    $rim = New-Object System.Drawing.Drawing2D.GraphicsPath
    $rim.AddEllipse([single]($x - $r), [single]($y - $r), [single]($r * 2), [single]($r * 2))
    RingLines $rim 10
    $g.DrawLines((Pen 255 255 255 255 ($r * 0.26)), [System.Drawing.PointF[]]@(
        (P ($x - $r * 0.42) ($y + $r * 0.02)), (P ($x - $r * 0.1) ($y + $r * 0.36)), (P ($x + $r * 0.46) ($y - $r * 0.33))))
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
    if ($metal -eq 'bronze') {
        $g.DrawPath((BronzePen 12), $bowl)
        $g.DrawPath((Pen 255 200 205 215 6), $bowl)
        $g.FillRectangle((Bronze $bowlBottom ($c + 105)), $c - 13, $bowlBottom, 26, 75)
        $g.DrawRectangle((BronzePen 3), $c - 13, $bowlBottom, 26, 75)
        $g.FillEllipse((Bronze ($c + 95) ($c + 135)), $c - 82, $c + 98, 164, 36)
        $g.DrawEllipse((BronzePen 4), $c - 82, $c + 98, 164, 36)
        $g.FillEllipse((Bronze ($bowlBottom - 8) ($bowlBottom + 16)), $c - 30, $bowlBottom - 6, 60, 20)
        $g.DrawEllipse((Pen 255 200 205 215 6), $c - $rim, $top - 12, $rim * 2, 24)
    } else {
        $g.DrawPath((Pen 255 225 232 245 9), $bowl)
        $g.DrawEllipse((Pen 255 225 232 245 6), $c - $rim, $top - 12, $rim * 2, 24)
        $g.FillRectangle((VGradient $bowlBottom ($c + 105) (Color 255 230 236 248) (Color 255 140 150 170)), $c - 12, $bowlBottom, 24, 75)
        $g.FillEllipse((VGradient ($c + 95) ($c + 135) (Color 255 235 240 250) (Color 255 120 130 150)), $c - 80, $c + 98, 160, 34)
    }
    if ($Hardened) {
        $m = if ($metal -eq 'bronze') { 'bronze' } else { 'iron' }
        Band $bowl ($top + 4) 30 $m
        Rivets @(($c - 92), ($c - 46), $c, ($c + 46), ($c + 92)) ($top + 19) 6 $m
        Band $bowl ($bowlBottom - 46) 20 $m
        Rivets @(($c - 30), $c, ($c + 30)) ($bowlBottom - 36) 5 $m
        $g.DrawEllipse((Pen 255 25 25 32 4), $c - $rim, $top - 12, $rim * 2, 24)
        Plate ($c - 24) ($bowlBottom + 6) 48 18 $m
        Plate ($c - 24) ($c + 72) 48 18 $m
        Rivets @(($c - 56), ($c - 28), $c, ($c + 28), ($c + 56)) ($c + 120) 5 $m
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
        Goblet 'bronze'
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
        if ($Hardened) {
            Band $glass ($top + 2) 24 'iron'
            Rivets @(($c - 40), $c, ($c + 40)) ($top + 14) 5.5 'iron'
            Band $glass ($c - 30) 18 'iron'
            Rivets @(($c - 30), $c, ($c + 30)) ($c - 21) 4.5 'iron'
            Plate ($c - 20) ($c + 78) 40 18 'iron'
            Rivets @(($c - 42), ($c - 14), ($c + 14), ($c + 42)) ($c + 128) 4.5 'iron'
        }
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
        # leather straps wrapping the body (lower halves of flat ellipses, clipped to the body)
        $state = $g.Save()
        $g.SetClip($body)
        foreach ($yy in @(($by - 62), ($by + 38))) {
            $g.DrawArc((Pen 255 50 30 15 16), [single]($c - $bw / 2 - 10), [single]($yy - 22), [single]($bw + 20), 44, 0, 180)
            $g.DrawArc((Pen 255 140 92 52 9), [single]($c - $bw / 2 - 10), [single]($yy - 22), [single]($bw + 20), 44, 0, 180)
        }
        $g.Restore($state)
        $g.DrawPath((Pen 255 205 225 255 7), $body)
        $g.FillEllipse((Brush 130 255 255 255), $c - 92, $by - 40, 24, 70)
        # neck, bronze collar and cork
        $neckTop = $by - $bh / 2 - 62
        $g.FillRectangle((Brush 90 170 210 255), $c - 30, $neckTop, 60, 66)
        $g.DrawLine((Pen 255 205 225 255 5), $c - 30, $neckTop, $c - 30, $by - $bh / 2 + 6)
        $g.DrawLine((Pen 255 205 225 255 5), $c + 30, $neckTop, $c + 30, $by - $bh / 2 + 6)
        $g.FillRectangle((Bronze ($by - $bh / 2 - 22) ($by - $bh / 2 + 4)), $c - 52, $by - $bh / 2 - 22, 104, 26)
        $g.DrawRectangle((BronzePen 3), $c - 52, $by - $bh / 2 - 22, 104, 26)
        $g.FillRectangle((Bronze ($neckTop - 6) ($neckTop + 12)), $c - 40, $neckTop - 4, 80, 16)
        $g.DrawRectangle((BronzePen 3), $c - 40, $neckTop - 4, 80, 16)
        $cork = New-Object System.Drawing.Drawing2D.GraphicsPath
        $cork.AddPolygon([System.Drawing.PointF[]]@((P ($c - 26) ($neckTop - 4)), (P ($c - 32) ($neckTop - 42)), (P ($c + 32) ($neckTop - 42)), (P ($c + 26) ($neckTop - 4))))
        $g.FillPath((VGradient ($neckTop - 42) $neckTop (Color 255 240 190 150) (Color 255 175 115 80)), $cork)
        $g.DrawPath((Pen 255 110 65 30 3), $cork)
        if ($Hardened) {
            # rivets along both straps, inside the body
            foreach ($yy in @(($by - 62), ($by + 38))) {
                for ($t = 15; $t -le 165; $t += 18.75) {
                    $rx = $c + ($bw / 2 + 10) * [Math]::Cos($t * [Math]::PI / 180)
                    $ry = $yy + 22 * [Math]::Sin($t * [Math]::PI / 180)
                    $dy = ($ry - $by) / ($bh / 2)
                    $inside = ($bw / 2 - 12) * [Math]::Sqrt([Math]::Max(0, 1 - $dy * $dy))
                    if ([Math]::Abs($rx - $c) -lt $inside) { Rivet $rx $ry 5.5 'bronze' }
                }
            }
            Rivets @(($c - 40), ($c - 13), ($c + 13), ($c + 40)) ($by - $bh / 2 - 9) 4.5 'iron'
            Rivets @(($c - 28), $c, ($c + 28)) ($neckTop + 4) 4 'iron'
        }
        Check ($c + 112) ($c + 108) 44
    }
    'potion-pyramid' {
        # Drawn in Nate's Toolkit's language: glowing light instead of flat fills, lines in the ring's
        # three layers (brown edge, silver, pale core), a glowing lens under it and NTK's four-point star on top.
        $apexY = $c - 78; $baseY = $c + 100; $half = 112; $neck = 20
        $body = New-Object System.Drawing.Drawing2D.GraphicsPath
        $body.AddPolygon([System.Drawing.PointF[]]@((P ($c - $neck) $apexY), (P ($c + $neck) $apexY), (P ($c + $half) $baseY), (P ($c - $half) $baseY)))
        # soft blue glow around the flask
        for ($i = 0; $i -lt 10; $i++) { $g.DrawPath((Pen (5 + $i) 90 170 255 (44 - $i * 4)), $body) }
        # glowing lens under the flask, as under NTK's beam
        for ($i = 0; $i -lt 10; $i++) {
            $lw = 300 - $i * 18; $lh = 46 - $i * 3
            $g.FillEllipse((Brush (14 + $i * 12) (80 + $i * 12) (180 + $i * 6) 255), $c - $lw / 2, $baseY + 14 - $lh / 2, $lw, $lh)
        }
        # dark glass, then liquid that glows from the surface down to deep blue
        $g.FillPath((Brush 150 10 22 48), $body)
        $level = $c + 8
        $state = $g.Save()
        $g.SetClip($body)
        $g.FillRectangle((VGradient $level $baseY (Color 255 170 225 255) (Color 255 25 95 210)), $c - $half, $level, $half * 2, $baseY - $level + 2)
        # NTK-style beam: tapered light rising from the base, a white core inside a blue glow
        $beam = New-Object System.Drawing.Drawing2D.GraphicsPath
        $beam.AddPolygon([System.Drawing.PointF[]]@((P ($c - 9) $apexY), (P ($c + 9) $apexY), (P ($c + 44) $baseY), (P ($c - 44) $baseY)))
        $g.FillPath((VGradient $apexY $baseY (Color 120 235 245 255) (Color 200 120 200 255)), $beam)
        $core = New-Object System.Drawing.Drawing2D.GraphicsPath
        $core.AddPolygon([System.Drawing.PointF[]]@((P ($c - 3) $apexY), (P ($c + 3) $apexY), (P ($c + 13) $baseY), (P ($c - 13) $baseY)))
        $g.FillPath((VGradient $apexY $baseY (Color 230 255 255 255) (Color 255 245 250 255)), $core)
        # bright surface line and a faint glass highlight
        $g.FillEllipse((Brush 230 225 245 255), $c - $half, $level - 7, $half * 2, 14)
        $g.FillPolygon((Brush 45 255 255 255), [System.Drawing.PointF[]]@((P ($c - $neck + 4) ($apexY + 10)), (P ($c - $neck + 12) ($apexY + 10)), (P ($c - 72) ($baseY - 24)), (P ($c - 90) ($baseY - 24))))
        $g.Restore($state)
        RingLines $body 14
        # slim silver base bar
        $bar = New-Object System.Drawing.Drawing2D.GraphicsPath
        $bar.AddLine((P ($c - $half - 22) ($baseY + 2)), (P ($c + $half + 22) ($baseY + 2)))
        RingLines $bar 12
        # bronze stopper: neck band and cap, outlined like the ring
        $stopper = New-Object System.Drawing.Drawing2D.GraphicsPath
        $stopper.AddRectangle((New-Object System.Drawing.RectangleF ([single]($c - 15)), ([single]($apexY - 30)), 30, 30))
        $g.FillPath((Bronze ($apexY - 30) $apexY), $stopper)
        RingLines $stopper 8
        $cap = New-Object System.Drawing.Drawing2D.GraphicsPath
        $cap.AddLine((P ($c - 26) ($apexY - 34)), (P ($c + 26) ($apexY - 34)))
        RingLines $cap 10
        # NTK's star on top of the stopper
        Spark $c ($apexY - 62) 38
        RimCheck ($c + 118) ($c + 42) 40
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
        if ($Hardened) {
            Band $path ($c - 24) 28 'iron'
            Rivets @(($c - 62), ($c - 21), ($c + 21), ($c + 62)) ($c - 10) 6 'iron'
            Band $path ($c + 96) 22 'iron'
            Rivets @(($c - 56), $c, ($c + 56)) ($c + 107) 5 'iron'
            $g.DrawPath((Pen 255 25 25 32 3), $path)
        }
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
        if ($Hardened) {
            # an iron cage: one band round the middle, one down the front, a riveted collar on the neck
            VBand $body ($c - 12) 24 'iron'
            Band $body ($cy - 12) 24 'iron'
            Rivets @(($c - 92), ($c - 50), ($c + 50), ($c + 92)) $cy 6 'iron'
            Rivet $c $cy 7 'iron'
            Rivet $c ($cy - 72) 6 'iron'
            Rivet $c ($cy + 72) 6 'iron'
            $g.DrawPath((Pen 255 25 25 32 3), $body)
            Plate ($c - 38) ($cy - $r - 8) 76 20 'iron'
        }
    }
}

$g.Dispose()
$dir = Split-Path $Out -Parent
if ($dir) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $Out"
