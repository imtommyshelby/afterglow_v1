@echo off
rem Builds the Windows part. Run it in the "x64 Native Tools Command Prompt" of Visual Studio (C++ and the Windows SDK are needed).
cd /d "%~dp0"
if not exist ..\addons\afterglow_sound\windows mkdir ..\addons\afterglow_sound\windows
if not exist ..\build mkdir ..\build
cl /nologo /std:c++17 /utf-8 /O2 /EHsc /MT /W3 /LD /Fo..\build\ godot.cpp core.cpp windows.cpp /Fe:..\addons\afterglow_sound\windows\afterglow_sound.dll /link /IMPLIB:..\build\afterglow_sound.lib /DELAYLOAD:mfplat.dll /DELAYLOAD:mfreadwrite.dll delayimp.lib mfplat.lib mfreadwrite.lib mfuuid.lib mmdevapi.lib ole32.lib oleaut32.lib propsys.lib user32.lib windowsapp.lib || exit /b 1
cl /nologo /std:c++17 /utf-8 /O2 /EHsc /MT /Fo..\build\ test.cpp core.cpp test_system.cpp /Fe:..\build\sound_test.exe || exit /b 1
..\build\sound_test.exe
