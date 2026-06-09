<#
.SYNOPSIS
    Prueba de conectividad con APIs del Estado Peruano
    para validación de postores (RUC, RNP, SUNAT)
.DESCRIPTION
    Este script prueba los endpoints disponibles para consultar
    información de proveedores del Estado.
    
    REQUISITOS: PowerShell 7+, conexión a internet
    
    Para SUNAT: es público, sin token
    Para RNP: requiere token de OSCE (se simula con datos de ejemplo)
    Para ApisPeru: requiere token gratuito en https://apisperu.com
#>

$ErrorActionPreference = "Continue"
$results = @()

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  PRUEBA DE APIs DEL ESTADO PERUANO" -ForegroundColor Cyan
Write-Host "  Validación de Postores (RUC)" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# === CONFIGURACIÓN ===
$RUC_PRUEBA = "20123456789"  # RUC de prueba (SUNAT responde con datos dummy)
$RUC_REAL = "20562574241"    # RUC real (Ejemplo: Ajinomoto)
$TOKEN_APISPERU = ""          # Opcional: https://apisperu.com

# ============================================================
# 1. SUNAT - Consulta RUC (pública, endpoint gratuito)
# ============================================================
Write-Host "[1/4] SUNAT - Consulta RUC pública..." -ForegroundColor Yellow

try {
    # SUNAT tiene un endpoint JSON público
    $urlSunat = "https://api.sunat.gob.pe/v1/contribuyente/ruc/$RUC_REAL"
    $response = Invoke-RestMethod -Uri $urlSunat -Method Get -TimeoutSec 10 -ErrorAction Stop
    Write-Host "  ? OK - SUNAT JSON API responde" -ForegroundColor Green
    Write-Host "  RUC : $($response.ruc)" -ForegroundColor Gray
    Write-Host "  RS  : $($response.razonSocial)" -ForegroundColor Gray
    $results += [PSCustomObject]@{ API = "SUNAT (JSON)"; Estado = "OK"; Token = "No requiere"; Notas = "Endpoint público" }
}
catch {
    Write-Host "  ? Falló SUNAT JSON. Probando endpoint HTML..." -ForegroundColor DarkYellow
    
    # Fallback: Consulta RUC vía web scraping (pública)
    try {
        $urlSunat2 = "https://e-consultaruc.sunat.gob.pe/cl-ti-itmrconsruc/jcrS00Alias"
        $body = @{accion = "consPorRuc"; nroRuc = $RUC_REAL} | ConvertTo-Json
        $response2 = Invoke-RestMethod -Uri $urlSunat2 -Method Post -TimeoutSec 15 -ErrorAction Stop
        if ($response2 -match $RUC_REAL) {
            Write-Host "  ? OK - SUNAT HTML responde (no estructurado)" -ForegroundColor Green
            $results += [PSCustomObject]@{ API = "SUNAT (HTML)"; Estado = "OK (HTML)"; Token = "No requiere"; Notas = "Respuesta HTML, requiere parseo" }
        }
    }
    catch {
        Write-Host "  ? SUNAT no responde. Probablemente requiere token." -ForegroundColor DarkYellow
        $results += [PSCustomObject]@{ API = "SUNAT"; Estado = "NO DISPONIBLE"; Token = "Pendiente"; Notas = "No responde sin autenticación" }
    }
}

Write-Host ""

# ============================================================
# 2. RNP/FUP - Consulta OSCE (requiere token)
# ============================================================
Write-Host "[2/4] RNP/FUP - Registro Nacional de Proveedores..." -ForegroundColor Yellow

try {
    # El RNP tiene un webservice SOAP
    $urlRNP = "https://www.rnp.gob.pe/ws/RNPWebService?wsdl"
    
    # Test básico: ¿el WSDL responde?
    $wsdlResponse = Invoke-RestMethod -Uri $urlRNP -Method Get -TimeoutSec 10 -ErrorAction Stop
    if ($wsdlResponse -match "wsdl|definitions|schema") {
        Write-Host "  ? WSDL encontrado. Servicio SOAP disponible." -ForegroundColor Green
        Write-Host "  NOTA: Requiere token SOAP de OSCE para consultar" -ForegroundColor Gray
        $results += [PSCustomObject]@{ API = "RNP/FUP (OSCE)"; Estado = "WSDL OK"; Token = "Requiere token SOAP"; Notas = "Contactar OSCE para credenciales" }
    }
    else {
        throw "No es WSDL"
    }
}
catch {
    Write-Host "  ? RNP no disponible públicamente. Requiere credenciales OSCE." -ForegroundColor DarkYellow
    $results += [PSCustomObject]@{ API = "RNP/FUP (OSCE)"; Estado = "NO DISPONIBLE"; Token = "Requiere"; Notas = "Sin acceso público. Solicitar a OSCE." }
}

Write-Host ""

# ============================================================
# 3. ApisPeru (tercero, tiene free tier)
# ============================================================
Write-Host "[3/4] ApisPeru.com (API REST tercero)..." -ForegroundColor Yellow

if ($TOKEN_APISPERU) {
    try {
        $urlApiPeru = "https://dniruc.apisperu.com/api/v1/ruc/$RUC_REAL?token=$TOKEN_APISPERU"
        $responseApiPeru = Invoke-RestMethod -Uri $urlApiPeru -Method Get -TimeoutSec 10 -ErrorAction Stop
        Write-Host "  ? OK - ApisPeru responde:" -ForegroundColor Green
        Write-Host "  RUC : $($responseApiPeru.ruc)" -ForegroundColor Gray
        Write-Host "  RS  : $($responseApiPeru.razonSocial)" -ForegroundColor Gray
        Write-Host "  Estado: $($responseApiPeru.estado)" -ForegroundColor Gray
        $results += [PSCustomObject]@{ API = "ApisPeru"; Estado = "OK"; Token = "Configurado"; Notas = "Requiere token gratuito en apisperu.com" }
    }
    catch {
        Write-Host "  ? Error consultando ApisPeru: $_" -ForegroundColor DarkYellow
        $results += [PSCustomObject]@{ API = "ApisPeru"; Estado = "ERROR"; Token = "Configurado"; Notas = "Revisar token o conexión" }
    }
}
else {
    Write-Host "  ? No configurado. Para probarlo:" -ForegroundColor Gray
    Write-Host "  1. Ir a https://apisperu.com" -ForegroundColor Gray
    Write-Host "  2. Registrarse (gratis)" -ForegroundColor Gray
    Write-Host "  3. Copiar el token en TOKEN_APISPERU (linea 17)" -ForegroundColor Gray
    $results += [PSCustomObject]@{ API = "ApisPeru"; Estado = "NO CONFIGURADO"; Token = "Gratuito"; Notas = "Crear cuenta en apisperu.com" }
}

Write-Host ""

# ============================================================
# 4. Pladicop / OSCE (futura - en construcción)
# ============================================================
Write-Host "[4/4] Pladicop - Plataforma Digital (en construcción)..." -ForegroundColor Yellow

try {
    $urlPladicop = "https://www.gob.pe/pladicop"
    $responsePladicop = Invoke-WebRequest -Uri $urlPladicop -TimeoutSec 10 -ErrorAction Stop
    Write-Host "  ? Sitio de Pladicop existe (sin API pública aún)" -ForegroundColor Green
    $results += [PSCustomObject]@{ API = "Pladicop"; Estado = "SITIO WEB"; Token = "N/A"; Notas = "Sin API pública. En construcción según DS 009-2025-EF" }
}
catch {
    Write-Host "  ? Pladicop no disponible" -ForegroundColor DarkYellow
    $results += [PSCustomObject]@{ API = "Pladicop"; Estado = "NO DISPONIBLE"; Token = "N/A"; Notas = "Aún no implementado" }
}

Write-Host ""

# ============================================================
# RESUMEN
# ============================================================
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  RESUMEN DE RESULTADOS" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

$results | Format-Table -AutoSize

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  PRÓXIMOS PASOS" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "1. SUNAT: Si falló el JSON, probar con token en:" -ForegroundColor White
Write-Host "   https://api.sunat.gob.pe/v1/contribuyente/ruc/{ruc}" -ForegroundColor Gray
Write-Host ""
Write-Host "2. RNP: Solicitar credenciales SOAP a OSCE" -ForegroundColor White
Write-Host "   (mesa de partes virtual: https://www.osce.gob.pe)" -ForegroundColor Gray
Write-Host ""
Write-Host "3. ApisPeru: Registrarse gratis en https://apisperu.com" -ForegroundColor White
Write-Host "   Tiene plan gratuito con 50 consultas/día" -ForegroundColor Gray
Write-Host ""
Write-Host "4. Para desarrollo local sin APIs reales:" -ForegroundColor White
Write-Host "   Usar el script mock-test-apis.ps1 (simula respuestas)" -ForegroundColor Gray
