; Instalador de Recetarios de Mamá para Windows
; Requiere Inno Setup 6.x  —  https://jrsoftware.org/isinfo.php
;
; Compilar desde la raíz del repositorio:
;   iscc build\installer.iss
; O usar el script auxiliar:
;   powershell -File build\build-windows.ps1 -BuildInstaller
;
; Prerequisito: el directorio dist\recetarios-mama\ debe existir ya
; (generado por build-windows.ps1 sin el flag -BuildInstaller).

#define AppName    "Recetarios de Mamá"
; AppVersion puede sobreescribirse desde la línea de comandos:
;   ISCC.exe /DAppVersion=1.2.3 installer.iss
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#define AppExeName "recetarios.exe"
#define AppDefaultDir "C:\recetarios-mama"

[Setup]
AppId={{A3B4C5D6-E7F8-9012-BCDE-F12345678901}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Recetarios de Mamá
DefaultDirName={#AppDefaultDir}
DisableDirPage=no
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=recetarios-mama-setup
SetupIconFile=..\frontend\windows\runner\resources\app_icon.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ShowLanguageDialog=no
LanguageDetectionMethod=none
PrivilegesRequired=admin
MinVersion=10.0.17763
UninstallDisplayIcon={app}\{#AppExeName}
CloseApplications=yes
; Refresca Explorer tras registrar los tipos de archivo de [Registry].
ChangesAssociations=yes

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Files]
Source: "..\dist\recetarios-mama\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Registry]
; Tipos de archivo de la aplicación (app-platform: "Windows knows the app's files"):
; icono de la aplicación, descripción en español y "Abrir" con la aplicación.
; Se borran al desinstalar.
Root: HKA; Subkey: "Software\Classes\.recetarios"; ValueType: string; ValueName: ""; ValueData: "RecetariosMama.Biblioteca"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Biblioteca"; ValueType: string; ValueName: ""; ValueData: "Biblioteca de {#AppName}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Biblioteca\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExeName},0"
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Biblioteca\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExeName}"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.libro"; ValueType: string; ValueName: ""; ValueData: "RecetariosMama.Libro"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Libro"; ValueType: string; ValueName: ""; ValueData: "Libro de {#AppName}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Libro\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExeName},0"
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Libro\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExeName}"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.receta"; ValueType: string; ValueName: ""; ValueData: "RecetariosMama.Receta"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Receta"; ValueType: string; ValueName: ""; ValueData: "Receta de {#AppName}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Receta\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExeName},0"
Root: HKA; Subkey: "Software\Classes\RecetariosMama.Receta\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExeName}"" ""%1"""

[Icons]
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"

[Run]
Filename: "{app}\{#AppExeName}"; Description: "Iniciar {#AppName}"; Flags: nowait postinstall skipifsilent
