$ErrorActionPreference = 'Stop'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$base = (Resolve-Path 'report').Path
foreach ($n in 'valuation','inspection') {
  $doc = $word.Documents.Open("$base\$n.docx", $false, $true)
  $doc.ExportAsFixedFormat("$base\${n}_word.pdf", 17)
  "$n word pages: " + $doc.ComputeStatistics(2)
  $doc.Close($false)
}
$word.Quit()
