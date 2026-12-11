# Builds keyboard-mouse.cur: a white arrow with a blue outline, used as the pointer in mouse mode.
# Sizes 32/48/64 px in one file, so Windows picks the one matching the display scale.
# Run: pwsh -File make-cursor.ps1   (then reload keyboard-mouse.ahk)
param(
    [string]$Color = '3A7BFF',   # outline colour (hex RGB)
    [int]$Alpha = 230,           # outline opacity 0-255
    [double]$Width = 3.5         # outline thickness in px at 32-px size
)
Add-Type -AssemblyName System.Drawing
$out = Join-Path $PSScriptRoot 'keyboard-mouse.cur'
$rgb = [Convert]::ToInt32($Color, 16)
$outline = [Drawing.Color]::FromArgb($Alpha, ($rgb -shr 16) -band 255, ($rgb -shr 8) -band 255, $rgb -band 255)
# arrow shape on a 32-px grid, tip at (0,0)
$shape = @(@(0,0), @(0,19), @(4.5,14.5), @(7.5,21), @(10,20), @(7,13.5), @(13,13.5))

$images = foreach ($n in 32, 48, 64) {
    $s = $n / 32; $pad = [Math]::Ceiling($Width * $s / 2) + 1
    $pts = [Drawing.PointF[]]($shape | ForEach-Object { [Drawing.PointF]::new($pad + $_[0] * $s, $pad + $_[1] * $s) })
    $bmp = [Drawing.Bitmap]::new($n, $n, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
    $pen = [Drawing.Pen]::new($outline, $Width * $s); $pen.LineJoin = 'Round'
    $g.DrawPolygon($pen, $pts)
    $g.FillPolygon([Drawing.Brushes]::White, $pts)
    $g.DrawPolygon([Drawing.Pen]::new([Drawing.Color]::Black, [Math]::Max(1, $s)), $pts)
    $g.Dispose()
    # DIB: header (height doubled), BGRA rows bottom-up, then an all-zero AND mask
    $ms = [IO.MemoryStream]::new(); $w = [IO.BinaryWriter]::new($ms)
    $maskRow = [Math]::Ceiling($n / 32) * 4
    $w.Write([int]40); $w.Write([int]$n); $w.Write([int]($n * 2)); $w.Write([int16]1); $w.Write([int16]32)
    $w.Write([int]0); $w.Write([int]($n * $n * 4 + $maskRow * $n)); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0)
    for ($y = $n - 1; $y -ge 0; $y--) { for ($x = 0; $x -lt $n; $x++) {
        $c = $bmp.GetPixel($x, $y); $w.Write([byte]$c.B); $w.Write([byte]$c.G); $w.Write([byte]$c.R); $w.Write([byte]$c.A) } }
    $w.Write([byte[]]::new($maskRow * $n))
    $bmp.Dispose()
    [pscustomobject]@{ N = $n; Hot = [int]$pad; Data = $ms.ToArray() }
}

$f = [IO.BinaryWriter]::new([IO.File]::Create($out))
$f.Write([int16]0); $f.Write([int16]2); $f.Write([int16]$images.Count)
$offset = 6 + 16 * $images.Count
foreach ($i in $images) {
    $f.Write([byte]$i.N); $f.Write([byte]$i.N); $f.Write([byte]0); $f.Write([byte]0)
    $f.Write([int16]$i.Hot); $f.Write([int16]$i.Hot); $f.Write([int]$i.Data.Length); $f.Write([int]$offset)
    $offset += $i.Data.Length
}
foreach ($i in $images) { $f.Write($i.Data) }
$f.Close()
"wrote $out"
