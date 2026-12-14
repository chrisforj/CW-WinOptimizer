#ifndef AppVersion
  #define AppVersion "9.13.15"
#endif
[Setup]
AppId={{CE7C7D4A-B04E-48A5-9AA8-31FD6D86EE40}
AppName=CW-WinOptimizer Native Engine 3.0 Beta
AppVersion={#AppVersion}
AppPublisher=CW TECH
AppPublisherURL=https://github.com/chrisforj/CW-WinOptimizer
DefaultDirName={autopf}\CW-WinOptimizer-Native-Beta
DisableDirPage=yes
UsePreviousAppDir=no
DefaultGroupName=CW TECH Native Beta
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0
WizardStyle=modern
SetupIconFile=build\CW-WinOptimizer.ico
UninstallDisplayIcon={app}\CW-WinOptimizer.exe
AppMutex=Global\CWWinOptimizerNativeBetaInstalled
CloseApplications=no
RestartApplications=no
OutputDir=output
OutputBaseFilename=CW-WinOptimizer-Native-Engine-3.0-Beta-Setup
Compression=lzma2
SolidCompression=yes
[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"
[CustomMessages]
spanish.DesktopShortcut=Crear acceso directo en el escritorio
english.DesktopShortcut=Create a desktop shortcut
spanish.LaunchApp=Abrir CW-WinOptimizer Native Beta
english.LaunchApp=Launch CW-WinOptimizer Native Beta
[Tasks]
Name: "desktopicon"; Description: "{cm:DesktopShortcut}"; Flags: unchecked
[Files]
Source: "build\CW-WinOptimizer.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\CW-BetaUpdater.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\CW-WinOptimizer.ico"; DestDir: "{app}"; DestName: "CW-WinOptimizer-Taskbar.ico"; Flags: ignoreversion
Source: "build\CW-WinOptimizer-2.4.ps1"; DestDir: "{app}\engine"; Flags: ignoreversion
[Icons]
Name: "{group}\CW-WinOptimizer Native Beta"; Filename: "{app}\CW-WinOptimizer.exe"; WorkingDir: "{app}"; IconFilename: "{app}\CW-WinOptimizer-Taskbar.ico"; IconIndex: 0; AppUserModelID: "CWTech.CWWinOptimizer.NativeBeta"
Name: "{group}\{cm:UninstallProgram,CW-WinOptimizer Native Beta}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\CW-WinOptimizer Native Beta"; Filename: "{app}\CW-WinOptimizer.exe"; Tasks: desktopicon; WorkingDir: "{app}"; IconFilename: "{app}\CW-WinOptimizer-Taskbar.ico"; IconIndex: 0; AppUserModelID: "CWTech.CWWinOptimizer.NativeBeta"
[Run]
Filename: "{app}\CW-WinOptimizer.exe"; Description: "{cm:LaunchApp}"; Flags: postinstall nowait shellexec runasoriginaluser skipifsilent
[UninstallDelete]
Type: files; Name: "{app}\engine\CW-WinOptimizer-2.4.ps1.previous"
Type: files; Name: "{app}\engine\cw-update-*.ps1"
Type: files; Name: "{app}\engine\CWUpdateReady-*.ready"
Type: dirifempty; Name: "{app}\engine"
