# Windows PowerShell 5.1; match OCR in memory without exporting images or page text.
param(
    [Parameter(Mandatory)][string]$Pdf,
    [Parameter(Mandatory)][hashtable]$Patterns,
    [int[]]$Pages
)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -ne 'Desktop') {
    throw 'Run this script in Windows PowerShell (powershell.exe), not PowerShell Core.'
}
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Data.Pdf.PdfDocument, Windows.Data.Pdf, ContentType = WindowsRuntime]
[void][Windows.Data.Pdf.PdfPageRenderOptions, Windows.Data.Pdf, ContentType = WindowsRuntime]
[void][Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
[void][Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
[void][Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
[void][Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
[void][Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType = WindowsRuntime]
[void][Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]

$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Length -eq 1
}
$operationTask = $asTask | Where-Object {
    $_.IsGenericMethod -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
}
$actionTask = $asTask | Where-Object {
    -not $_.IsGenericMethod -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction'
}

function Wait-WinRtOperation($Operation, [type]$ResultType) {
    $task = $operationTask.MakeGenericMethod($ResultType).Invoke($null, @($Operation))
    $task.GetAwaiter().GetResult()
}

$path = (Resolve-Path -LiteralPath $Pdf).ProviderPath
$file = Wait-WinRtOperation ([Windows.Storage.StorageFile]::GetFileFromPathAsync($path)) ([Windows.Storage.StorageFile])
$document = Wait-WinRtOperation ([Windows.Data.Pdf.PdfDocument]::LoadFromFileAsync($file)) ([Windows.Data.Pdf.PdfDocument])
$ocr = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage([Windows.Globalization.Language]::new('en-US'))
if ($null -eq $ocr) { throw 'Offline Windows OCR for en-US is unavailable.' }
if (-not $Pages) { $Pages = 1..$document.PageCount }

foreach ($number in $Pages) {
    if ($number -lt 1 -or $number -gt $document.PageCount) { throw "Invalid PDF page: $number" }
    $page = $document.GetPage($number - 1)
    $stream = [Windows.Storage.Streams.InMemoryRandomAccessStream]::new()
    try {
        $options = [Windows.Data.Pdf.PdfPageRenderOptions]::new()
        $options.DestinationWidth = [uint32][Math]::Min(1800, [Windows.Media.Ocr.OcrEngine]::MaxImageDimension)
        $render = $actionTask.Invoke($null, @($page.RenderToStreamAsync($stream, $options)))
        $render.GetAwaiter().GetResult()
        $stream.Seek(0)
        $decoder = Wait-WinRtOperation ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $bitmap = Wait-WinRtOperation ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        try {
            $recognized = Wait-WinRtOperation ($ocr.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
            $text = ($recognized.Text -replace '[\u2010-\u2015]', '-') -replace '\s+', ' '
            foreach ($label in ($Patterns.Keys | Sort-Object)) {
                if ($text -match $Patterns[$label]) {
                    [pscustomobject]@{ Page = $number; Match = $label }
                }
            }
        } finally {
            $bitmap.Dispose()
        }
    } finally {
        $stream.Dispose()
        $page.Dispose()
    }
}
