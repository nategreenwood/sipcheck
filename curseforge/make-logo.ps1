# Draws the SipCheck project logo (512x512 PNG) used as the CurseForge avatar.
# Same family as Nate's Toolkit's logo: dark slate background, a brushed-steel octagon edged in brown with bronze
# rivets, materials shaded as real ones (soft shadows, thin edges).
#
#   .\curseforge\make-logo.ps1                    # the chosen style, to curseforge\logo.png
#   .\curseforge\make-logo.ps1 -Style goblet -Out dist\logo-goblet.png
#
# Styles, all with the green check unless noted:
#   goblet        a silver goblet of mana water
#   goblet-gold   the goblet in bronze with sparkles
#   flute         a tall flute glass with sparkles
#   potion-round  a squat round potion bottle with leather straps, a bronze collar and cork
#   potion-pyramid a glass pyramid flask of mana on a riveted steel plinth, with a cork and a steel-and-enamel
#                  check plate (the chosen logo)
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

# --- Grounded rendering (shared with Nate's Toolkit's logo): multi-stop gradients, soft shadows, thin edges ---
$rnd = New-Object System.Random 11
function Poly($pts) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddPolygon([System.Drawing.PointF[]]$pts)
    $path
}
function LinG($p1, $p2, $cols, $pos) {
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush $p1, $p2, (Color 255 0 0 0), (Color 255 0 0 0)
    $blend = New-Object System.Drawing.Drawing2D.ColorBlend $cols.Count
    $blend.Colors = [System.Drawing.Color[]]@($cols | ForEach-Object { Color 255 $_[0] $_[1] $_[2] })
    $blend.Positions = [single[]]$pos
    $br.InterpolationColors = $blend
    $br
}
function Lin($p1, $p2, $cols, $pos) { LinG $p1 $p2 $cols $pos }
function SteelG($p1, $p2) { LinG $p1 $p2 @(@(122, 126, 134), @(224, 227, 233), @(168, 172, 180), @(196, 199, 206), @(92, 95, 103)) @(0, 0.3, 0.55, 0.72, 1) }
function Edge($w) { $p = New-Object System.Drawing.Pen (Color 210 22 18 16), $w; $p.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter; $p }
function Shadow($path, $dx, $dy) {
    $s = $path.Clone()
    $m = New-Object System.Drawing.Drawing2D.Matrix
    $m.Translate($dx, $dy)
    $s.Transform($m)
    for ($i = 5; $i -ge 1; $i--) { $g.DrawPath((Pen 12 0 0 0 ($i * 3)), $s) }
    $g.FillPath((Brush 95 0 0 0), $s)
}
function Part($path, $fill, $shadow = 6) {
    if ($shadow) { Shadow $path ($shadow * 0.7) $shadow }
    $g.FillPath($fill, $path)
    $g.DrawPath((Edge 1.5), $path)
}
function OctagonAt($x, $y, $apothem) {
    $r = $apothem / [Math]::Cos([Math]::PI / 8)
    Poly @(0..7 | ForEach-Object {
        $t = (22.5 + 45 * $_) * [Math]::PI / 180
        P ($x + $r * [Math]::Cos($t)) ($y + $r * [Math]::Sin($t))
    })
}
# A brushed-steel octagon band between two apothems, with a bevel and brown edges.
function SteelOctagon($x, $y, $inner, $outer, $shadow) {
    $band = New-Object System.Drawing.Drawing2D.GraphicsPath
    $band.AddPath((OctagonAt $x $y $outer), $false)
    $band.AddPath((OctagonAt $x $y $inner), $false)
    if ($shadow) { Shadow $band ($shadow * 0.7) $shadow }
    $g.FillPath((LinG (P ($x - $outer) ($y - $outer)) (P ($x + $outer) ($y + $outer)) @(@(222, 225, 231), @(150, 154, 163), @(200, 203, 210), @(118, 121, 130), @(170, 173, 181), @(84, 86, 94)) @(0, 0.28, 0.45, 0.62, 0.8, 1)), $band)
    $state = $g.Save()
    $g.SetClip($band)
    for ($k = $inner; $k -lt $outer; $k += 0.75) {
        $v = if ($rnd.Next(2)) { 255 } else { 0 }
        $g.DrawPath((Pen (8 + $rnd.Next(18)) $v $v $v 0.8), (OctagonAt $x $y $k))
    }
    $g.Restore($state)
    $g.DrawPath((Pen 110 255 255 255 1.5), (OctagonAt $x $y ($outer - 3)))
    $g.DrawPath((Pen 100 0 0 0 1.5), (OctagonAt $x $y ($inner + 3)))
    $g.DrawPath((Edge 3), (OctagonAt $x $y $outer))
    $g.DrawPath((Edge 3), (OctagonAt $x $y $inner))
}

# Background: dark slate with a fine grain (a vignette goes on last)
$bgPath = New-Object System.Drawing.Drawing2D.GraphicsPath
$bgPath.AddEllipse(-120, -120, $size + 240, $size + 240)
$bg = New-Object System.Drawing.Drawing2D.PathGradientBrush $bgPath
$bg.CenterColor = Color 255 36 46 64
$bg.SurroundColors = @(Color 255 9 11 17)
$g.FillRectangle($bg, 0, 0, $size, $size)
for ($i = 0; $i -lt 9000; $i++) {
    $v = if ($rnd.Next(2)) { 255 } else { 0 }
    $g.FillRectangle((Brush (4 + $rnd.Next(9)) $v $v $v), $rnd.Next($size), $rnd.Next($size), 1, 1)
}

# Brushed-steel octagon frame edged in brown, like Nate's Toolkit's.
# $ringR is the distance to the middle of each side; $corner to each corner.
$ringR = 190
$corner = $ringR / [Math]::Cos([Math]::PI / 8)
SteelOctagon $c $c ($ringR - 14) ($ringR + 14) 6
$g.DrawPath((Pen 255 70 45 25 4), (OctagonAt $c $c ($ringR + 14)))
$g.DrawPath((Pen 255 70 45 25 4), (OctagonAt $c $c ($ringR - 14)))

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
    $g.FillEllipse((Brush 110 0 0 0), $x - $r + 1.5, $y - $r + 2.5, $r * 2, $r * 2)
    $dome = New-Object System.Drawing.Drawing2D.GraphicsPath
    $dome.AddEllipse([single]($x - $r), [single]($y - $r), [single]($r * 2), [single]($r * 2))
    $br = New-Object System.Drawing.Drawing2D.PathGradientBrush $dome
    $br.CenterPoint = P ($x - $r * 0.35) ($y - $r * 0.4)
    if ($metal -eq 'bronze') { $br.CenterColor = Color 255 214 170 120; $br.SurroundColors = @(Color 255 70 44 22) }
    else { $br.CenterColor = Color 255 228 230 235; $br.SurroundColors = @(Color 255 60 62 70) }
    $g.FillPath($br, $dome)
    $g.DrawPath((Pen 200 25 20 18 1), $dome)
}
function Rivets($xs, $y, $r, $metal) { foreach ($x in $xs) { Rivet $x $y $r $metal } }
# bronze rivets on the frame's corners
for ($i = 0; $i -lt 8; $i++) {
    $t = (22.5 + 45 * $i) * [Math]::PI / 180
    Rivet ($c + $corner * [Math]::Cos($t)) ($c + $corner * [Math]::Sin($t)) 5.5 'bronze'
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

# The check as a small riveted-steel octagon plate with dark green enamel and an engraved check.
function PlateCheck($x, $y, $a) {
    $face = OctagonAt $x $y ($a - 8)
    Shadow (OctagonAt $x $y $a) 5 7
    $g.FillPath((LinG (P 0 ($y - $a)) (P 0 ($y + $a)) @(@(78, 136, 76), @(46, 96, 50), @(24, 60, 30)) @(0, 0.5, 1)), $face)
    SteelOctagon $x $y ($a - 8) $a 0
    $s = $a - 8
    $pts = [System.Drawing.PointF[]]@((P ($x - $s * 0.45) ($y + $s * 0.02)), (P ($x - $s * 0.1) ($y + $s * 0.38)), (P ($x + $s * 0.5) ($y - $s * 0.36)))
    $sh = [System.Drawing.PointF[]]@($pts | ForEach-Object { P ($_.X + 1) ($_.Y + 1.5) })
    $p1 = Pen 170 8 24 10 ($s * 0.26); $p1.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter; $p1.StartCap = $p1.EndCap = [System.Drawing.Drawing2D.LineCap]::Flat
    $g.DrawLines($p1, $sh)
    $p2 = Pen 255 222 226 214 ($s * 0.24); $p2.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Miter; $p2.StartCap = $p2.EndCap = [System.Drawing.Drawing2D.LineCap]::Flat
    $g.DrawLines($p2, $pts)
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
        # Grounded, like Nate's Toolkit's logo: real glass, dark mana, a brushed-steel plinth, a cork, soft shadows.
        $apexY = $c - 78; $baseY = $c + 100; $half = 112; $neck = 20
        $body = Poly @((P ($c - $neck) $apexY), (P ($c + $neck) $apexY), (P ($c + $half) $baseY), (P ($c - $half) $baseY))
        $plinth = Poly @((P ($c - 120) $baseY), (P ($c + 120) $baseY), (P ($c + 126) ($baseY + 16)), (P ($c - 126) ($baseY + 16)))
        Shadow $body 8 11
        Shadow $plinth 6 8
        # glass, then the mana inside it
        $g.FillPath((Brush 36 170 195 220), $body)
        $level = $c + 8
        $state = $g.Save()
        $g.SetClip($body)
        $g.FillRectangle((Lin (P 0 $level) (P 0 $baseY) @(@(66, 130, 196), @(30, 80, 150), @(12, 36, 80)) @(0, 0.4, 1)), $c - $half, $level, $half * 2, $baseY - $level + 2)
        $g.FillRectangle((Brush 70 150 200 240), $c - $half, $level, $half * 2, 6)
        $g.DrawLine((Pen 170 200 228 248 1.5), $c - $half, $level, $c + $half, $level)
        for ($i = 0; $i -lt 14; $i++) {
            $x = $c - 90 + $rnd.NextDouble() * 180
            $g.DrawLine((Pen (8 + $rnd.Next(14)) 160 210 255 (1 + $rnd.NextDouble() * 2)), $x, $level + 8, $x + ($rnd.NextDouble() - 0.5) * 20, $baseY)
        }
        # reflections on the glass: a long one down the left face, a thin one on the right
        $g.FillPolygon((Brush 60 255 255 255), [System.Drawing.PointF[]]@((P ($c - $neck + 5) ($apexY + 10)), (P ($c - $neck + 11) ($apexY + 10)),
            (P ($c - $half + 26) ($baseY - 12)), (P ($c - $half + 16) ($baseY - 12))))
        $g.DrawLine((Pen 40 255 255 255 2), $c + $neck - 6, $apexY + 14, $c + $half - 22, $baseY - 14)
        $g.Restore($state)
        $g.DrawPath((Pen 150 200 220 235 2.5), $body)
        $g.DrawPath((Pen 120 10 14 20 1), $body)
        # brushed-steel plinth with bronze rivets
        Part $plinth (SteelG (P 0 $baseY) (P 0 ($baseY + 16))) 0
        $g.DrawLine((Pen 130 255 255 255 1), $c - 118, $baseY + 2, $c + 118, $baseY + 2)
        foreach ($x in @(($c - 92), ($c - 46), $c, ($c + 46), ($c + 92))) { Rivet $x ($baseY + 8) 4 'bronze' }
        # steel neck collar and a cork
        $cork = Poly @((P ($c - 16) ($apexY - 4)), (P ($c + 16) ($apexY - 4)), (P ($c + 19) ($apexY - 36)), (P ($c - 19) ($apexY - 36)))
        Part $cork (LinG (P ($c - 19) 0) (P ($c + 19) 0) @(@(198, 158, 110), @(166, 124, 80), @(118, 84, 50)) @(0, 0.45, 1)) 4
        $state = $g.Save()
        $g.SetClip($cork)
        for ($i = 0; $i -lt 40; $i++) {
            $g.FillRectangle((Brush (40 + $rnd.Next(60)) 90 60 32), $c - 19 + $rnd.NextDouble() * 38, $apexY - 36 + $rnd.NextDouble() * 32, 1.5, 1.5)
        }
        $g.Restore($state)
        $collar = Poly @((P ($c - 25) ($apexY - 6)), (P ($c + 25) ($apexY - 6)), (P ($c + 25) ($apexY + 8)), (P ($c - 25) ($apexY + 8)))
        Part $collar (SteelG (P 0 ($apexY - 6)) (P 0 ($apexY + 8))) 3
        $g.DrawLine((Pen 130 255 255 255 1), $c - 23, $apexY - 4, $c + 23, $apexY - 4)
        PlateCheck ($c + 122) ($c + 44) 42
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

# vignette
$vig = New-Object System.Drawing.Drawing2D.GraphicsPath
$vig.AddEllipse(-180, -180, $size + 360, $size + 360)
$vb = New-Object System.Drawing.Drawing2D.PathGradientBrush $vig
$vb.CenterColor = Color 0 0 0 0
$vb.SurroundColors = @(Color 170 0 0 0)
$g.FillRectangle($vb, 0, 0, $size, $size)

$g.Dispose()
$dir = Split-Path $Out -Parent
if ($dir) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $Out"
