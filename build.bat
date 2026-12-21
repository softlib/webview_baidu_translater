@echo off
setlocal

REM === Adjust the following paths to your Delphi 11.3 installation ===
set "DELPHI_BIN=C:\Program Files (x86)\Embarcadero\Studio\22.0\bin"
set "LIB32=C:\Program Files (x86)\Embarcadero\Studio\22.0\lib\win32\release"
set "LIB64=C:\Program Files (x86)\Embarcadero\Studio\22.0\lib\win64\release"

set "PROJ_DIR=%~dp0"
set "DCC32=%DELPHI_BIN%\dcc32.exe"
set "DCC64=%DELPHI_BIN%\dcc64.exe"
set "WV4D=%PROJ_DIR%ThirdParty\WebView4Delphi"
set "NSLIST=-NSsystem;system.win;winapi;vcl;vcl.win;data;xml;bindcomp;bindcompfmx;bindcompvclcl"

if not exist "%DCC32%" goto NO_DCC
if not exist "%DCC64%" goto NO_DCC

if not exist "%PROJ_DIR%bin\Win32" mkdir "%PROJ_DIR%bin\Win32"
if not exist "%PROJ_DIR%bin\Win64" mkdir "%PROJ_DIR%bin\Win64"
if not exist "%PROJ_DIR%dcu\Win32" mkdir "%PROJ_DIR%dcu\Win32"
if not exist "%PROJ_DIR%dcu\Win64" mkdir "%PROJ_DIR%dcu\Win64"

echo.
echo ===== Building Win32 =====
"%DCC32%" -B -U"%LIB32%;%WV4D%" -I"%LIB32%;%WV4D%" %NSLIST% -NU"%PROJ_DIR%dcu\Win32" -E"%PROJ_DIR%bin\Win32" "%PROJ_DIR%BaiduTranslate.dpr"
if errorlevel 1 goto FAILED

echo.
echo ===== Building Win64 =====
"%DCC64%" -B -U"%LIB64%;%WV4D%" -I"%LIB64%;%WV4D%" %NSLIST% -NU"%PROJ_DIR%dcu\Win64" -E"%PROJ_DIR%bin\Win64" "%PROJ_DIR%BaiduTranslate.dpr"
if errorlevel 1 goto FAILED

echo.
echo [OK] Win32: %PROJ_DIR%bin\Win32\BaiduTranslate.exe
echo [OK] Win64: %PROJ_DIR%bin\Win64\BaiduTranslate.exe
endlocal
exit /b 0

:NO_DCC
echo [ERROR] Cannot find Delphi compiler in %DELPHI_BIN%
echo Please edit DELPHI_BIN in this script.
endlocal
exit /b 1

:FAILED
echo [FAILED] Compilation error.
endlocal
exit /b 1
