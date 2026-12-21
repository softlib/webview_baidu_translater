program BaiduTranslate;

{$APPTYPE GUI}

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
