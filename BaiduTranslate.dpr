program BaiduTranslate;

{$APPTYPE GUI}

{$R AppIcon.res}   // 应用图标（资源 ID 1，VCL 自动用作程序与窗体图标）

uses
  Forms,
  uMainForm in 'uMainForm.pas' {frmMain};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := '百度翻译实时工具 (WebView4Delphi)';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
