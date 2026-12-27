@echo off
rem SDK: der SDK-Ordner aus dem ViceHook-Paket
if "%~1"=="" (echo bauen.bat SDK-Ordner & exit /b 1)
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
cl /nologo /std:c++17 /O2 /EHsc /MT /W4 /utf-8 /DNOMINMAX /DWIN32_LEAN_AND_MEAN /I "%~1\inc" /LD flitzgeld.cpp /Fe:FlitzGeld.asi /link "%~1\lib\ViceHook.lib"
set F=%errorlevel%
del flitzgeld.obj FlitzGeld.exp FlitzGeld.lib 2>nul
exit /b %F%
