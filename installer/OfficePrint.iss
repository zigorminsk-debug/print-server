#ifndef AppVersion
  #error AppVersion must be provided by CI
#endif
#ifndef PublishDir
  #error PublishDir must be provided by CI
#endif

[Setup]
AppId={{98CBED8E-0B88-42C0-8529-B00F82BCE997}
AppName=OfficePrint
AppVersion={#AppVersion}
AppPublisher=OfficePrint
DefaultDirName={autopf}\OfficePrint
DefaultGroupName=OfficePrint
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\artifacts\installer
OutputBaseFilename=OfficePrint-Setup-{#AppVersion}-win-x64
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\OfficePrint.exe
CloseApplications=yes
#ifdef EnableSigning
SignTool=OfficePrintSign
SignedUninstaller=yes
SignToolRetryCount=2
#endif

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "{#PublishDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{commonprograms}\OfficePrint"; Filename: "{app}\OfficePrint.exe"
