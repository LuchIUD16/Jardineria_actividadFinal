@echo off
REM ============================================================
REM  BK_Jardineria.bat - Respaldos de las 3 bases (MariaDB)
REM  Ejecutar DESPUES de correr 03_ETL_DataMart_Jardineria_MariaDB.sql
REM  Los 3 archivos .sql quedan en la misma carpeta que este .bat
REM ============================================================

REM 1) Ajusta esta ruta a tu instalacion (carpeta bin de MariaDB).
REM    Si solo tienes mysqldump.exe, cambia el nombre del archivo.
set DUMP="C:\Program Files\MariaDB 13.0\bin\mariadb-dump.exe"
set USUARIO=root

if not exist %DUMP% (
  echo No se encontro %DUMP%
  echo Edita la linea "set DUMP=" de este archivo con la ruta correcta.
  pause
  exit /b 1
)

cd /d "%~dp0"

echo.
echo [1/3] Respaldo de jardineria (te pedira la contrasena)
%DUMP% -u %USUARIO% -p --routines --triggers --databases jardineria --result-file=BK_jardineria.sql
if errorlevel 1 goto error

echo.
echo [2/3] Respaldo de staging_jardineria (te pedira la contrasena)
%DUMP% -u %USUARIO% -p --routines --triggers --databases staging_jardineria --result-file=BK_staging_jardineria.sql
if errorlevel 1 goto error

echo.
echo [3/3] Respaldo de datamart_jardineria (te pedira la contrasena)
%DUMP% -u %USUARIO% -p --routines --triggers --databases datamart_jardineria --result-file=BK_datamart_jardineria.sql
if errorlevel 1 goto error

echo.
echo Listo. Archivos generados en: %CD%
dir BK_*.sql
pause
exit /b 0

:error
echo.
echo Hubo un error. Revisa la contrasena, que MariaDB este encendido y que las bases existan.
pause
exit /b 1
