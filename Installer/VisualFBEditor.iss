; Installer of VisualFBEditor for Windows (Inno Setup 6)
;
;   ISCC /DStage=<folder of package.sh> /DAppVersion=1.3.8.4662 /O<folder> /F<name of the file> VisualFBEditor.iss

#ifndef Stage
	#error Stage (the folder made by package.sh) is not defined
#endif
#ifndef AppVersion
	#define AppVersion GetVersionNumbersString(AddBackslash(Stage) + "VisualFBEditor64.exe")
#endif
#ifndef AppVerName
	#define AppVerName "Visual FB Editor " + AppVersion
#endif
; /DPack=zip: a bigger file, but made in seconds (for tests)
#ifndef Pack
	#define Pack "lzma2"
#endif

[Setup]
AppId={{0C3B4C0E-6B7E-4E0B-9C57-7B0B8B9C2D61}
AppName=Visual FB Editor
AppVersion={#AppVersion}
AppVerName={#AppVerName}
VersionInfoVersion={#AppVersion}
AppPublisher=Xusinboy Bekchanov
AppPublisherURL=https://github.com/XusinboyBekchanov/VisualFBEditor
AppSupportURL=https://github.com/XusinboyBekchanov/VisualFBEditor/issues
AppUpdatesURL=https://github.com/XusinboyBekchanov/VisualFBEditor/releases
LicenseFile={#Stage}\license.txt
; For the current user, without the rights of an administrator: the examples and the projects in the folder of the IDE
; can be compiled (the programs are made next to their sources), in Program Files they can not
PrivilegesRequired=lowest
DefaultDirName={autopf}\VisualFBEditor
DefaultGroupName=Visual FB Editor
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\Resources\VisualFBEditor.ico
UninstallDisplayName=Visual FB Editor
SetupIconFile={#Stage}\Resources\VisualFBEditor.ico
WizardStyle=modern
ChangesAssociations=yes
Compression={#Pack}
SolidCompression=yes
LZMAUseSeparateProcess=yes

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "it"; MessagesFile: "compiler:Languages\Italian.isl"
Name: "pt"; MessagesFile: "compiler:Languages\Portuguese.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "uk"; MessagesFile: "compiler:Languages\Ukrainian.isl"

[Types]
Name: "full"; Description: "{code:GetFullName}"
Name: "custom"; Description: "{code:GetCustomName}"; Flags: iscustom

[Components]
Name: "ide"; Description: "Visual FB Editor, MyFbFramework"; Types: full custom; Flags: fixed
Name: "compiler"; Description: "FreeBASIC (32-bit, 64-bit)"; Types: full custom
Name: "debuggers"; Description: "GDB (32-bit, 64-bit)"; Types: full custom

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "associate"; Description: "{cm:AssocFileExtension,Visual FB Editor,.vfp}"; Flags: unchecked

[InstallDelete]
; The files of an older compiler must not stay among the files of the new one
Type: filesandordirs; Name: "{app}\Compilers\fbc"

[Files]
Source: "{#Stage}\*"; DestDir: "{app}"; Excludes: "\Compilers\fbc,\Debuggers"; Components: ide; Flags: recursesubdirs createallsubdirs ignoreversion
Source: "{#Stage}\Compilers\fbc\*"; DestDir: "{app}\Compilers\fbc"; Components: compiler; Flags: recursesubdirs createallsubdirs ignoreversion
Source: "{#Stage}\Debuggers\*"; DestDir: "{app}\Debuggers"; Components: debuggers; Flags: recursesubdirs createallsubdirs ignoreversion skipifsourcedoesntexist

[Icons]
Name: "{group}\Visual FB Editor"; Filename: "{app}\VisualFBEditor64.exe"; WorkingDir: "{app}"; Check: IsX64Compatible
Name: "{group}\Visual FB Editor (32-bit)"; Filename: "{app}\VisualFBEditor32.exe"; WorkingDir: "{app}"
Name: "{group}\{cm:UninstallProgram,Visual FB Editor}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Visual FB Editor"; Filename: "{code:GetIDE}"; WorkingDir: "{app}"; Tasks: desktopicon

[Registry]
Root: HKA; Subkey: "Software\Classes\.vfp"; ValueType: string; ValueData: "VisualFBEditor.Project"; Flags: uninsdeletevalue; Tasks: associate
Root: HKA; Subkey: "Software\Classes\VisualFBEditor.Project"; ValueType: string; ValueData: "Visual FB Editor Project"; Flags: uninsdeletekey; Tasks: associate
Root: HKA; Subkey: "Software\Classes\VisualFBEditor.Project\DefaultIcon"; ValueType: string; ValueData: "{app}\Resources\VisualFBEditor.ico"; Tasks: associate
Root: HKA; Subkey: "Software\Classes\VisualFBEditor.Project\shell\open\command"; ValueType: string; ValueData: """{code:GetIDE}"" ""%1"""; Tasks: associate

[Run]
Filename: "{code:GetIDE}"; Description: "{cm:LaunchProgram,Visual FB Editor}"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent

[Code]
function GetIDE(Param: String): String;
begin
	if IsX64Compatible then
		Result := ExpandConstant('{app}\VisualFBEditor64.exe')
	else
		Result := ExpandConstant('{app}\VisualFBEditor32.exe');
end;

function GetFullName(Param: String): String;
begin
	Result := SetupMessage(msgFullInstallation);
end;

function GetCustomName(Param: String): String;
begin
	Result := SetupMessage(msgCustomInstallation);
end;
