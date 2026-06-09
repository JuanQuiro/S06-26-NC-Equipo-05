# ============================================================
# compile-all.ps1 — Compila los 8 documentos GovTech
# Plataforma de Automatización para Procesos de Selección
# ============================================================

$ScriptPath = Split-Path -Parent $PSCommandPath
Set-Location -LiteralPath $ScriptPath

$Docs = @(
    "01-arquitectura-negocio",
    "02-flujos-reglas-negocio",
    "03-gestion-proyecto",
    "04-mvp-roadmap",
    "05-logica-negocio-ideal",
    "06-impacto-legal-32069",
    "07-auth-usuarios",
    "08-flujo-navegacion"
)

Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host "  GovTech — Compilación de Documentos" -ForegroundColor Cyan
Write-Host "============================================`n" -ForegroundColor Cyan

$Results = @()
$Errors = $false

foreach ($Doc in $Docs) {
    Write-Host "[>>] $Doc.tex ... " -NoNewline

    # Primera pasada
    $Output1 = & pdflatex -interaction=nonstopmode "$Doc.tex" 2>&1
    $Exit1 = $LASTEXITCODE

    # Segunda pasada (referencias cruzadas)
    $Output2 = & pdflatex -interaction=nonstopmode "$Doc.tex" 2>&1
    $Exit2 = $LASTEXITCODE

    # Leer log para diagnóstico
    $LogPath = "$Doc.log"
    if (Test-Path $LogPath) {
        $LogText = Get-Content $LogPath -Raw
        $Pages = if ($LogText -match "Output written on .+ \((\d+) pages") { $Matches[1] } else { "?" }
        $FatalErrors = @($LogText | Select-String -Pattern "^!" -SimpleMatch).Count
        $Overfulls = @($LogText | Select-String -Pattern "Overfull" -SimpleMatch).Count
    } else {
        $Pages = "?"
        $FatalErrors = "?"
        $Overfulls = "?"
    }

    if ($FatalErrors -gt 0 -or $FatalErrors -eq "?") {
        Write-Host "ERROR ($FatalErrors errores)" -ForegroundColor Red
        $Errors = $true
    } else {
        Write-Host "OK — ${Pages}p" -ForegroundColor Green
    }

    $Results += [PSCustomObject]@{
        Documento  = $Doc
        Paginas    = $Pages
        Overfulls  = $Overfulls
        Errores    = $FatalErrors
    }
}

Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host "  RESUMEN" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan

$Results | Format-Table -Property Documento, Paginas, Overfulls, Errores -AutoSize

$TotalPages = ($Results | Where-Object { $_ -notmatch '\?' } | Measure-Object -Property Paginas -Sum).Sum
if ($TotalPages) {
    Write-Host "Total: $TotalPages páginas" -ForegroundColor Cyan
}

if ($Errors) {
    Write-Host "`n⚠  Algunos documentos tienen errores. Revisa los logs." -ForegroundColor Yellow
} else {
    Write-Host "`n✅ Todos los documentos compilaron correctamente." -ForegroundColor Green
}

Write-Host "`nPresiona cualquier tecla para salir..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
