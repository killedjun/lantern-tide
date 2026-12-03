; 潮汐灯塔 Windows 安装包脚本
; CI 用 ISCC /DMyAppVersion=1.2.0 /O<绝对输出目录> /F<输出文件名> 覆盖下面两项
; 本机不装 Inno Setup 也能改这个文件，编译交给 GitHub Actions

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

#define MyAppName      "潮汐灯塔"
#define MyAppExeName   "LanternTide.exe"
#define MyAppPublisher "Lantern Studio"

[Setup]
; ★ AppId 一旦发布就永远别改，否则玩家装新版会变成「装了两份」
AppId={{7C1E9A42-3B6D-4F18-9C05-2A8D6E4B1F30}}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\LanternTide
DefaultGroupName={#MyAppName}
; 普通玩家安装不弹 UAC；只有装到 Program Files 时才允许提权
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline dialog
OutputBaseFilename=LanternTide-setup
; 演练用的最小程序没有图标文件；真项目补上 assets/icon.ico 后这一行自动生效
#ifexist "..\dist\assets\icon.ico"
SetupIconFile=..\dist\assets\icon.ico
#endif
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
DisableProgramGroupPage=yes

[Languages]
Name: "chinesesimp"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "..\dist\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\assets\*";        DestDir: "{app}\assets"; Flags: ignoreversion recursesubdirs createallsubdirs skipifsourcedoesntexist
Source: "..\dist\LICENSE";         DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "..\dist\README.md";       DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "..\dist\CHANGELOG.md";    DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务:"; Flags: unchecked

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "立即启动游戏"; Flags: postinstall skipifsilent

; ★ 故意不写 [UninstallDelete] 清 {app}：
;   存档写在 %APPDATA%\LanternTide\saves，不在安装目录里，
;   卸载默认不碰它。别用通配符删 {app}，用户对存档被删极其敏感。
