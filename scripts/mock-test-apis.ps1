<#
.SYNOPSIS
    Simulador de APIs del Estado Peruano para desarrollo local
.DESCRIPTION
    Este script simula las respuestas de SUNAT, RNP/FUP y RENIEC
    para poder desarrollar el flujo de registro sin depender
    de APIs reales. Útil para MVP y desarrollo offline.
    
USO:
    .\mock-test-apis.ps1 -RUC "20562574241"
    .\mock-test-apis.ps1 -DNI "12345678"
    .\mock-test-apis.ps1 -Modo "registro-completo"
#>

param(
    [string]$RUC = "20562574241",
    [string]$DNI = "12345678",
    [ValidateSet("ruc", "dni", "registro-completo")]
    [string]$Modo = "registro-completo"
)

# === DATOS MOCK ===
$MOCK_DATA = @{
    ruc = @{
        "20562574241" = @{
            ruc = "20562574241"
            razonSocial = "AJINOMOTO DEL PERU S.A."
            nombreComercial = "Ajinomoto"
            estado = "ACTIVO"
            condicion = "HABIDO"
            domicilioFiscal = "AV. REPUBLICA DE COLOMBIA 791, SAN ISIDRO, LIMA"
            actividadEconomica = "ELABORACION DE ALIMENTOS"
            representantes = @(
                @{ documento = "12345678"; nombres = "JUAN CARLOS"; cargo = "GERENTE GENERAL" }
            )
        }
        "20123456789" = @{
            ruc = "20123456789"
            razonSocial = "EMPRESA DE PRUEBA S.A.C."
            nombreComercial = "Prueba SAC"
            estado = "ACTIVO"
            condicion = "HABIDO"
            domicilioFiscal = "AV. PRUEBA 123, LIMA"
            actividadEconomica = "SERVICIOS DE CONSULTORIA"
            representantes = @(
                @{ documento = "87654321"; nombres = "MARIA GARCIA"; cargo = "GERENTE GENERAL" }
            )
        }
        "default" = @{
            ruc = $RUC
            razonSocial = "EMPRESA SIMULADA S.A.C."
            nombreComercial = "Simulada"
            estado = "ACTIVO"
            condicion = "HABIDO"
            domicilioFiscal = "AV. SIMULACION 456, LIMA"
            actividadEconomica = "SERVICIOS TECNICOS"
            representantes = @(
                @{ documento = $DNI; nombres = "NOMBRE SIMULADO"; cargo = "REPRESENTANTE LEGAL" }
            )
        }
    }
    rnp = @{
        "20562574241" = @{
            ruc = "20562574241"
            inscrito = $true
            categoria = "A"
            habil = $true
            cclcVigente = $true
            cclcVencimiento = "2027-12-31"
            inhabilitado = $false
            motivoInhabilitacion = $null
        }
        "default" = @{
            ruc = $RUC
            inscrito = $true
            categoria = "B"
            habil = $true
            cclcVigente = $true
            cclcVencimiento = "2026-12-31"
            inhabilitado = $false
            motivoInhabilitacion = $null
        }
    }
}

# === FUNCIONES MOCK ===

function Mock-ConsultarSunat {
    param([string]$ruc)
    
    Write-Host "? [MOCK SUNAT] Consultando RUC: $ruc" -ForegroundColor Cyan
    
    $data = if ($MOCK_DATA.ruc.ContainsKey($ruc)) { $MOCK_DATA.ruc[$ruc] } else { $MOCK_DATA.ruc["default"] }
    
    $data | ConvertTo-Json
}

function Mock-ConsultarRNP {
    param([string]$ruc)
    
    Write-Host "? [MOCK RNP/FUP] Consultando proveedor: $ruc" -ForegroundColor Cyan
    
    $data = if ($MOCK_DATA.rnp.ContainsKey($ruc)) { $MOCK_DATA.rnp[$ruc] } else { $MOCK_DATA.rnp["default"] }
    
    $data | ConvertTo-Json
}

function Mock-RegistroCompleto {
    param([string]$ruc, [string]$dni)
    
    Write-Host ""
    Write-Host "============================================" -ForegroundColor Green
    Write-Host "  SIMULACIÓN: REGISTRO DE POSTOR COMPLETO" -ForegroundColor Green
    Write-Host "============================================" -ForegroundColor Green
    Write-Host ""

    # Paso 1: Ingresa RUC
    Write-Host "[PASO 1] Postor ingresa RUC: $ruc" -ForegroundColor Yellow
    Start-Sleep -Milliseconds 500
    
    # Paso 2: Validar SUNAT
    Write-Host "[PASO 2] Validando en SUNAT..." -ForegroundColor Yellow
    $sunat = Mock-ConsultarSunat -ruc $ruc | ConvertFrom-Json
    Start-Sleep -Milliseconds 500
    
    if ($sunat.estado -ne "ACTIVO" -or $sunat.condicion -ne "HABIDO") {
        Write-Host "  ? FALLO: RUC no activo o no habido" -ForegroundColor Red
        return
    }
    Write-Host "  ? OK: $($sunat.razonSocial) - $($sunat.estado)" -ForegroundColor Green
    
    # Paso 3: Validar RNP
    Write-Host "[PASO 3] Validando en RNP/FUP..." -ForegroundColor Yellow
    $rnp = Mock-ConsultarRNP -ruc $ruc | ConvertFrom-Json
    Start-Sleep -Milliseconds 500
    
    if (-not $rnp.inscrito) {
        Write-Host "  ? FALLO: No es proveedor del Estado" -ForegroundColor Red
        return
    }
    Write-Host "  ? OK: Categoría $($rnp.categoria) - Hábil: $($rnp.habil)" -ForegroundColor Green
    
    if ($rnp.inhabilitado) {
        Write-Host "  ? FALLO: Proveedor INHABILITADO" -ForegroundColor Red
        return
    }
    Write-Host "  ? OK: Sin impedimentos para contratar" -ForegroundColor Green
    
    # Paso 4: Validar CCLC
    Write-Host "[PASO 4] Validando CCLC..." -ForegroundColor Yellow
    if (-not $rnp.cclcVigente) {
        Write-Host "  ? FALLO: CCLC vencida" -ForegroundColor Red
        return
    }
    Write-Host "  ? OK: CCLC vigente hasta $($rnp.cclcVencimiento)" -ForegroundColor Green
    
    # Paso 5: Crear cuenta
    Write-Host ""
    Write-Host "[PASO 5] CREANDO CUENTA DE POSTOR..." -ForegroundColor Yellow
    Start-Sleep -Milliseconds 1000
    
    $cuenta = @{
        ruc = $ruc
        razonSocial = $sunat.razonSocial
        domicilioFiscal = $sunat.domicilioFiscal
        actividadEconomica = $sunat.actividadEconomica
        categoriaRNP = $rnp.categoria
        representanteLegal = $sunat.representantes[0].nombres
        estado = "ACTIVO"
        fechaCreacion = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    }
    
    Write-Host ""
    Write-Host "============================================" -ForegroundColor Green
    Write-Host "  ? CUENTA CREADA EXITOSAMENTE" -ForegroundColor Green
    Write-Host "============================================" -ForegroundColor Green
    $cuenta | Format-Table -AutoSize
    
    Write-Host ""
    Write-Host "PRÓXIMOS PASOS PARA EL POSTOR:" -ForegroundColor White
    Write-Host "  1. Iniciar sesión con RUC" -ForegroundColor Gray
    Write-Host "  2. Vincular email o Google (opcional)" -ForegroundColor Gray
    Write-Host "  3. Buscar procedimientos activos" -ForegroundColor Gray
    Write-Host "  4. Comenzar a armar propuesta" -ForegroundColor Gray
}

# === EJECUCIÓN ===

switch ($Modo) {
    "ruc" {
        Write-Host "? [MOCK] Consultando RUC: $RUC" -ForegroundColor Cyan
        Mock-ConsultarSunat -ruc $RUC
    }
    "dni" {
        Write-Host "? [MOCK] Consultando DNI: $DNI" -ForegroundColor Cyan
        Write-Host "  (simulado) DNI válido: $DNI" -ForegroundColor Green
    }
    "registro-completo" {
        Mock-RegistroCompleto -ruc $RUC -dni $DNI
    }
}
