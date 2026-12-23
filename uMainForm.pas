unit uMainForm;

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.JSON, System.DateUtils, System.Character,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Clipbrd,
  uWVLoader, uWVBrowser, uWVTypes, uWVWindowParent, uWVTypeLibrary;

type
  TfrmMain = class(TForm)
    pnlTop: TPanel;
    lblTitle: TLabel;
    chkRealtime: TCheckBox;
    lblLimit: TLabel;
    cboLimit: TComboBox;
    cboMode: TComboBox;
    btnTranslate: TButton;
    btnStop: TButton;
    btnClear: TButton;
    btnCopy: TButton;
    pnlWork: TPanel;
    pnlLeft: TPanel;
    pnlRight: TPanel;
    splMain: TSplitter;
    lblSrcCount: TLabel;
    memoSource: TMemo;
    lblResult: TLabel;
    memoResult: TMemo;
    pnlWeb: TPanel;
    pnlWebBar: TPanel;
    lblWebHint: TLabel;
    StatusBar1: TStatusBar;
    tmrDebounce: TTimer;
    tmrPoll: TTimer;
    tmrInit: TTimer;
    tmrGap: TTimer;
    tmrRetry: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure memoSourceChange(Sender: TObject);
    procedure btnTranslateClick(Sender: TObject);
    procedure btnStopClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure cboLimitChange(Sender: TObject);
    procedure tmrDebounceTimer(Sender: TObject);
    procedure tmrPollTimer(Sender: TObject);
    procedure tmrInitTimer(Sender: TObject);
    procedure tmrGapTimer(Sender: TObject);
    procedure tmrRetryTimer(Sender: TObject);
  private
    FBrowser: TWVBrowser;
    FWindowParent: TWVWindowParent;
    FPageReady: Boolean;
    FBrowserCreated: Boolean;
    FInitTries: Integer;
    FBusy: Boolean;
    FCancelled: Boolean;
    FPending: Boolean;
    FHadError: Boolean;
    FChunks: TArray<string>;
    FResults: TArray<string>;
    FChunkLine: TArray<Integer>;  // 每个 chunk 对应的源文本行号（超长行切分后多行共享同一行号）
    FLineCount: Integer;          // 源文本总行数
    FChunkIndex: Integer;
    FLastText: string;
    FLastSrc: string;
    FStable: Integer;
    FWaitStart: TDateTime;
    FRetryCount: Integer;
    FDiagPath: string;
    FLastDiagOut: string;
    FLastDiagTick: Integer;
    FBaselineOut: string;   // 本次翻译开始前网页结果区的文本，用于区分新旧译文
    FReloadCount: Integer;  // 重载次数，防止无限循环
    FReloadPending: Boolean; // 页面重载中，导航完成后重启当前段翻译
    FInjectLines: TArray<string>; // 当前段按换行拆分后的行
    FInjectIndex: Integer;        // 逐行注入的当前行索引
    FNavTried: Boolean;           // 是否已执行过空白页兜底导航
    FUseMarker: Boolean;          // 整段模式启用换行哨兵标记保护
    FExpectedMarkers: Integer;    // 源文本中换行数 = 期望恢复的标记数
    function GetChunkSize: Integer;
    function LastPosCI(const S, Sub: string): Integer;
    function RestoreMarkers(const S: string; out Found: Integer): string;
    function HasTranslatableChar(const S: string): Boolean;
    function JsString(const S: string): string;
    function BuildFocusJS: string;
    function BuildSetTextJS(const S: string): string;
    function BuildReadJS: string;
    procedure WriteDiag(const S: string);
    procedure SetStatus(const S: string);
    procedure UpdateUI;
    procedure CheckPageReady;
    procedure StartTranslation;
    procedure TranslateNext;
    procedure FinishTranslation;
    procedure InjectCurrentChunk;
    procedure InjectLineAndContinue;
    procedure ScheduleNextChunk;
    procedure ReloadAndRestart;
    procedure BrowserAfterCreated(Sender: TObject);
    procedure BrowserNavigationCompleted(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2NavigationCompletedEventArgs);
    procedure BrowserInitError(Sender: TObject; aErrorCode: HRESULT; const aErrorMessage: wvstring);
    procedure BrowserScriptDone(Sender: TObject; aErrorCode: HRESULT;
      const aResultObjectAsJson: wvstring; aExecutionID: Integer);
    procedure BrowserCdpDone(Sender: TObject; aErrorCode: HRESULT;
      const aReturnObjectAsJson: wvstring; aExecutionID: Integer);
  public
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

const
  BAIDU_URL = 'https://fanyi.baidu.com/mtpe-individual/transText?ext_channel=DuSearch';
  JS_CHECK  = 101;
  JS_SET    = 102;  // 兜底 execCommand 注入
  JS_READ   = 103;
  JS_FOCUS  = 104;  // 聚焦编辑器并清空结果区（不做破坏性删除）
  CDP_INSERT     = 201; // CDP Input.insertText 完成
  CDP_SELECT_DOWN= 202; // CDP Ctrl+A keydown
  CDP_SELECT_UP  = 203; // CDP Ctrl+A keyup
  CDP_ENTER_DOWN = 204; // CDP Enter keydown（换行分段）
  CDP_ENTER_UP   = 205; // CDP Enter keyup
  CDP_LINE_INSERT= 206; // 逐行 Input.insertText 完成
  MAX_WAIT_SECONDS = 18;
  MAX_RETRY = 2;          // 每段无结果时最多重试次数
  MAX_RELOAD = 2;         // 编辑器丢失时最多重载页面次数
  STABLE_ROUNDS = 1;      // 连续 N 次一致即完成；配合 200ms 轮询约 400ms。
                          // 短行译文一次即稳定，无需连续 3 次（原为 2=需 3 轮）
  GAP_MS = 400;           // 逐行间隔；翻译本身耗时已形成天然节流，
                          // 400ms 仅作轻量缓冲（原 1200ms 是主要卡顿来源）
  RETRY_MS = 1500;        // 重试前等待
  DEBOUNCE_MS = 1400;     // 实时翻译防抖
  NL_MARKER = 'SLNBK';    // 整段模式的换行哨兵标记（无元音，AI 一般不会翻译）
  NL_MARKER_SP = ' SLNBK '; // 带空格，避免与相邻词粘连

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  // VCL 的 Application.Icon 按名称 "MAINICON" 加载图标，只提供数字 ID 1 时
  // 标题栏与任务栏会退回 Delphi 默认图标；这里显式加载命名为 MAINICON 的资源。
  if FindResource(HInstance, 'MAINICON', RT_GROUP_ICON) <> 0 then
  begin
    Application.Icon.LoadFromResourceName(HInstance, 'MAINICON');
    Icon.LoadFromResourceName(HInstance, 'MAINICON');
  end;

  FPageReady := False;
  FBrowserCreated := False;
  FInitTries := 0;
  FBusy := False;
  FCancelled := False;
  FPending := False;
  FHadError := False;
  FNavTried := False;
  FChunkIndex := 0;
  FRetryCount := 0;
  FLastDiagTick := 0;
  FLastDiagOut := '';
  SetLength(FChunks, 0);
  SetLength(FResults, 0);
  FLastText := '';
  FLastSrc := '';
  FStable := 0;

  FDiagPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'translate_diag.log';

  FWindowParent := TWVWindowParent.Create(Self);
  FWindowParent.Parent := pnlWeb;
  FWindowParent.Align := alClient;

  FBrowser := TWVBrowser.Create(Self);
  FWindowParent.Browser := FBrowser;
  FBrowser.DefaultURL := BAIDU_URL;
  FBrowser.OnAfterCreated := BrowserAfterCreated;
  FBrowser.OnNavigationCompleted := BrowserNavigationCompleted;
  FBrowser.OnInitializationError := BrowserInitError;
  FBrowser.OnExecuteScriptCompleted := BrowserScriptDone;
  FBrowser.OnCallDevToolsProtocolMethodCompleted := BrowserCdpDone;

  tmrDebounce.Interval := DEBOUNCE_MS;
  tmrDebounce.Enabled := False;
  tmrPoll.Interval := 200;  // 原 350，缩短以更快发现译文
  tmrPoll.Enabled := False;
  tmrInit.Interval := 300;
  tmrInit.Enabled := False;
  tmrGap.Interval := GAP_MS;
  tmrGap.Enabled := False;
  tmrRetry.Interval := RETRY_MS;
  tmrRetry.Enabled := False;

  cboLimit.ItemIndex := 0;
  chkRealtime.Checked := True;
  UpdateUI;
  SetStatus('正在初始化 WebView2 ...');
end;

procedure TfrmMain.FormShow(Sender: TObject);
begin
  // 强制刷新标题栏大小图标，避免 Windows 沿用窗口类默认图标
  if HandleAllocated and (Icon.Handle <> 0) then
  begin
    SendMessage(Handle, WM_SETICON, ICON_SMALL, LPARAM(Icon.Handle));
    SendMessage(Handle, WM_SETICON, ICON_BIG, LPARAM(Icon.Handle));
  end;

  if GlobalWebView2Loader.InitializationError then
  begin
    SetStatus('WebView2 初始化失败: ' + string(GlobalWebView2Loader.ErrorMessage));
    Exit;
  end;

  if GlobalWebView2Loader.Initialized then
  begin
    FBrowser.CreateBrowser(FWindowParent.Handle);
    FBrowserCreated := True;
  end
  else
    tmrInit.Enabled := True;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  tmrPoll.Enabled := False;
  tmrDebounce.Enabled := False;
  tmrInit.Enabled := False;
  tmrGap.Enabled := False;
  tmrRetry.Enabled := False;
  FBrowser := nil;
  FWindowParent := nil;
end;

procedure TfrmMain.WriteDiag(const S: string);
var
  F: TextFile;
begin
  try
    AssignFile(F, FDiagPath);
    if FileExists(FDiagPath) then
      Append(F)
    else
      Rewrite(F);
    Writeln(F, FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' | ' + S);
    CloseFile(F);
  except
    // 诊断日志写入失败不影响主功能
  end;
end;

procedure TfrmMain.tmrInitTimer(Sender: TObject);
begin
  tmrInit.Enabled := False;
  if GlobalWebView2Loader.InitializationError then
  begin
    SetStatus('WebView2 初始化失败: ' + string(GlobalWebView2Loader.ErrorMessage));
    Exit;
  end;
  if GlobalWebView2Loader.Initialized then
  begin
    if not FBrowserCreated then
    begin
      FBrowser.CreateBrowser(FWindowParent.Handle);
      FBrowserCreated := True;
      SetStatus('正在加载百度翻译页面 ...');
      tmrInit.Enabled := True;
    end
    else if not FPageReady then
    begin
      Inc(FInitTries);
      // 兜底：某些环境 DefaultURL 不自动导航，页面停在 about:blank。
      // 连续多次仍未就绪时主动导航一次（正常环境此时已 ready，不会触发）。
      if (FInitTries = 8) and (not FNavTried) then
      begin
        FNavTried := True;
        WriteDiag('Fallback navigate to Baidu page (still about:blank)');
        FBrowser.Navigate(BAIDU_URL);
      end;
      if FInitTries > 200 then
        SetStatus('页面加载超时，请检查网络或点击"立即翻译"重试')
      else
      begin
        CheckPageReady;
        tmrInit.Enabled := True;
      end;
    end;
  end
  else
  begin
    Inc(FInitTries);
    if FInitTries > 100 then
      SetStatus('WebView2 初始化超时，请确认已安装 Edge WebView2 Runtime')
    else
      tmrInit.Enabled := True;
  end;
end;

procedure TfrmMain.BrowserAfterCreated(Sender: TObject);
begin
  SetStatus('百度翻译页面已加载，等待页面就绪 ...');
  CheckPageReady;
end;

procedure TfrmMain.BrowserInitError(Sender: TObject; aErrorCode: HRESULT;
  const aErrorMessage: wvstring);
begin
  SetStatus('浏览器初始化错误 ' + IntToStr(aErrorCode) + ': ' + string(aErrorMessage));
  WriteDiag('BrowserInitError code=' + IntToStr(aErrorCode) + ' msg=' + string(aErrorMessage));
end;

procedure TfrmMain.BrowserNavigationCompleted(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2NavigationCompletedEventArgs);
begin
  WriteDiag('NavigationCompleted source=' + string(FBrowser.Source));
  if not FPageReady then
    CheckPageReady;
end;

procedure TfrmMain.CheckPageReady;
const
  JS = '(function(){var e=document.querySelector("#editor-text [contenteditable=\"true\"]");' +
       'var r=document.querySelector("#machineResContent");' +
       'return {ready:!!(e&&r),url:location.href};})()';
begin
  if FBrowser = nil then Exit;
  if not FBrowser.Initialized then Exit;
  FBrowser.ExecuteScript(JS, JS_CHECK);
end;

function TfrmMain.HasTranslatableChar(const S: string): Boolean;
var
  I: Integer;
  C: WideChar;
begin
  Result := False;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    // 字母或数字（含中文、波兰语等所有 Unicode 字母）才算"可翻译内容"
    if C.IsLetterOrDigit then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

function TfrmMain.LastPosCI(const S, Sub: string): Integer;
// 大小写不敏感地查找 Sub 在 S 中最后一次出现的位置（1 基），找不到返回 0
var
  US, USub: string;
begin
  Result := 0;
  if (S = '') or (Sub = '') then Exit;
  US := UpperCase(S);
  USub := UpperCase(Sub);
  Result := LastDelimiter(USub, US); // Sub 为单字符时 LastDelimiter 正好可用；多字符时取末字符近似
  // 精确定位：逐个回退确认完整子串
  while Result > 0 do
  begin
    if (Result - Length(USub) + 1 >= 1) and
       (Copy(US, Result - Length(USub) + 1, Length(USub)) = USub) then
      Exit;
    Dec(Result);
  end;
end;

function TfrmMain.RestoreMarkers(const S: string; out Found: Integer): string;
// 把译文中的哨兵标记（大小写不敏感、容忍两侧空格）还原为换行 CRLF。
// 返回还原后的文本，Found 为成功还原的标记个数。
var
  I, N, M: Integer;
  L, R: string;
begin
  Found := 0;
  Result := S;
  N := Length(NL_MARKER);
  if N = 0 then Exit;

  I := 1;
  while I <= Length(Result) do
  begin
    if (I + N - 1 <= Length(Result)) and
       (UpperCase(Copy(Result, I, N)) = NL_MARKER) then
    begin
      Inc(Found);
      // 向左吞掉紧邻的空格
      L := Copy(Result, 1, I - 1);
      while (Length(L) > 0) and (L[Length(L)] = ' ') do
        SetLength(L, Length(L) - 1);
      // 向右吞掉紧邻的空格
      M := I + N;
      while (M <= Length(Result)) and (Result[M] = ' ') do
        Inc(M);
      R := Copy(Result, M, MaxInt);
      if L <> '' then
        Result := L + #13#10 + R
      else
        Result := #13#10 + R;
      // 从拼接后的换行处继续（L 长度 + 2 个字符的换行）
      I := Length(L) + 3;
    end
    else
      Inc(I);
  end;
end;

function TfrmMain.JsString(const S: string): string;
var
  I: Integer;
  C: WideChar;
  Code: Integer;
begin
  Result := '"';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    Code := Ord(C);
    case C of
      '"'  : Result := Result + '\"';
      '\'  : Result := Result + '\\';
      #8   : Result := Result + '\b';
      #9   : Result := Result + '\t';
      #10  : Result := Result + '\n';
      #12  : Result := Result + '\f';
      #13  : Result := Result + '\r';
    else
      if Code < 32 then
        Result := Result + '\u' + IntToHex(Code, 4)
      else
        Result := Result + C;
    end;
  end;
  Result := Result + '"';
end;

function TfrmMain.BuildFocusJS: string;
begin
  // 关键修复（第二次翻译失败根因）：绝对不要直接改写百度结果区 DOM。
  // 百度翻译页是 React/Slate 应用，res.innerText="" 会破坏虚拟 DOM 与真实 DOM
  // 的一致性，导致 React 组件异常、编辑器被重新挂载销毁、百度停止发起翻译请求。
  // 这里只做纯聚焦：读取当前结果区文本作为 baseline 返回，交由 CDP 真实键盘输入
  // 触发翻译；新旧译文的区分完全在 Delphi 侧用 baseline 比对完成。
  Result := '(function(){' +
    'var ed=document.querySelector("#editor-text [contenteditable=\"true\"]");' +
    'var res=document.querySelector("#machineResContent");' +
    'if(!ed){return {ok:false,err:"no editor"};}' +
    'try{' +
      'var baseline=res?((res.innerText||"").replace(/\uFEFF/g,"")):"";' +
      'ed.focus();' +
      'var sel=window.getSelection();' +
      'var range=document.createRange();' +
      'range.selectNodeContents(ed);' +
      'range.collapse(false);' +
      'sel.removeAllRanges();' +
      'sel.addRange(range);' +
      'return {ok:true,baseline:baseline};' +
    '}catch(e){return {ok:false,err:String(e)};}' +
  '})()';
end;

function TfrmMain.BuildSetTextJS(const S: string): string;
begin
  // 兜底方案：execCommand 逐行插入（对 Slate 不可靠，仅当 CDP 完全不可用时尝试）
  Result := '(function(){' +
    'var txt=' + JsString(S) + ';' +
    'var ed=document.querySelector("#editor-text [contenteditable=\"true\"]");' +
    'var res=document.querySelector("#machineResContent");' +
    'if(!ed){return {ok:false,err:"no editor"};}' +
    'try{' +
      'ed.focus();' +
      'document.execCommand("selectAll",false,null);' +
      'document.execCommand("delete",false,null);' +
      'var lines=txt.split("\n");' +
      'for(var i=0;i<lines.length;i++){' +
        'if(i>0){document.execCommand("insertParagraph",false,null);}' +
        'if(lines[i].length>0){document.execCommand("insertText",false,lines[i]);}' +
      '}' +
      'var actual=(ed.innerText||"").replace(/\uFEFF/g,"");' +
      'return {ok:true,len:actual.length,expect:txt.length};' +
    '}catch(e){return {ok:false,err:String(e)};}' +
  '})()';
end;

function TfrmMain.BuildReadJS: string;
begin
  // 读取编辑器内容与译文，并检测百度页面上的错误提示（限流/验证码）
  Result := '(function(){' +
    'var ed=document.querySelector("#editor-text [contenteditable=\"true\"]");' +
    'var res=document.querySelector("#machineResContent");' +
    'var src=ed?(ed.innerText||"").replace(/\uFEFF/g,""):"";' +
    'var out=res?(res.innerText||"").replace(/\uFEFF/g,""):"";' +
    'var err="";' +
    'try{' +
      'var t=document.body?document.body.innerText:"";' +
      'if(t.indexOf("访问出现异常")>=0||t.indexOf("操作频繁")>=0||' +
        't.indexOf("请刷新后重试")>=0||t.indexOf("验证码")>=0||' +
        't.indexOf("安全验证")>=0)err="limit";' +
    '}catch(e){}' +
    'var srcLines=(src.match(/\n/g)||[]).length+1;' +
    'var outLines=(out.match(/\n/g)||[]).length+1;' +
    'return {src:src,out:out,err:err,srcLines:srcLines,outLines:outLines};' +
  '})()';
end;

function TfrmMain.GetChunkSize: Integer;
begin
  case cboLimit.ItemIndex of
    1: Result := 5000;
    2: Result := 10000;
  else
    Result := 1000;
  end;
end;

procedure TfrmMain.SetStatus(const S: string);
begin
  StatusBar1.SimpleText := S;
end;

procedure TfrmMain.UpdateUI;
begin
  btnTranslate.Enabled := not FBusy;
  btnStop.Enabled := FBusy;
  lblSrcCount.Caption := Format('源文本字符数: %d', [Length(memoSource.Text)]);
end;

procedure TfrmMain.memoSourceChange(Sender: TObject);
begin
  UpdateUI;
  if chkRealtime.Checked then
  begin
    tmrDebounce.Enabled := False;
    tmrDebounce.Enabled := True;
  end;
end;

procedure TfrmMain.cboLimitChange(Sender: TObject);
begin
  if chkRealtime.Checked and (Trim(memoSource.Text) <> '') then
  begin
    tmrDebounce.Enabled := False;
    tmrDebounce.Enabled := True;
  end;
end;

procedure TfrmMain.tmrDebounceTimer(Sender: TObject);
begin
  tmrDebounce.Enabled := False;
  StartTranslation;
end;

procedure TfrmMain.btnTranslateClick(Sender: TObject);
begin
  tmrDebounce.Enabled := False;
  StartTranslation;
end;

procedure TfrmMain.btnStopClick(Sender: TObject);
begin
  FCancelled := True;
  tmrPoll.Enabled := False;
  tmrGap.Enabled := False;
  tmrRetry.Enabled := False;
  SetStatus('已在当前分段后停止');
end;

procedure TfrmMain.btnClearClick(Sender: TObject);
begin
  tmrDebounce.Enabled := False;
  tmrGap.Enabled := False;
  tmrRetry.Enabled := False;
  FCancelled := True;
  memoSource.Clear;
  memoResult.Clear;
  FBaselineOut := '';
  FLastText := '';
  FLastSrc := '';
  FStable := 0;
  FReloadPending := False;
  FReloadCount := 0;
  UpdateUI;
  SetStatus('已清空');
end;

procedure TfrmMain.btnCopyClick(Sender: TObject);
begin
  if memoResult.Text <> '' then
  begin
    Clipboard.AsText := memoResult.Text;
    SetStatus('译文已复制到剪贴板');
  end;
end;

procedure TfrmMain.StartTranslation;
var
  Text: string;
begin
  if FBusy then
  begin
    FPending := True;
    Exit;
  end;

  Text := memoSource.Text;
  if Trim(Text) = '' then
  begin
    memoResult.Clear;
    SetStatus('请输入待翻译文本');
    Exit;
  end;

  if not FPageReady then
  begin
    CheckPageReady;
    SetStatus('页面尚未就绪，请稍候重试');
    Exit;
  end;

  FCancelled := False;
  FPending := False;
  FHadError := False;

  SetLength(FChunks, 0);
  SetLength(FResults, 0);
  SetLength(FChunkLine, 0);
  FLastText := '';
  FLastSrc := '';
  FStable := 0;
  FRetryCount := 0;
  FReloadCount := 0;
  FReloadPending := False;
  FBaselineOut := '';
  FChunkIndex := 0;

  Text := StringReplace(Text, #13#10, #10, [rfReplaceAll]);
  Text := StringReplace(Text, #13, #10, [rfReplaceAll]);

  FLineCount := 0;
  var LineNo, P, RestPos: Integer;
  var CurLine, Rest: string;

  if cboMode.ItemIndex = 1 then
  begin
    // ===== 整段模式：换行编码为哨兵标记，让 AI 看到整段上下文，再还原换行 =====
    // 原理：百度把多行当一个 query 合并翻译，译文里的 \n 会丢失。
    // 做法：把每个 \n 换成 ' SLNBK '（无元音、带空格的标记），AI 一般原样保留；
    //       译文读出后大小写不敏感地把 SLNBK 还原为换行，从而行数一致。
    FLineCount := 1;
    FUseMarker := False;
    FExpectedMarkers := 0;

    // 统计换行数（期望恢复的标记数）并把 \n 替换为带空格标记
    var MarkerText: string;
    MarkerText := StringReplace(Text, #10, NL_MARKER_SP, [rfReplaceAll]);
    if MarkerText <> Text then
    begin
      FUseMarker := True;
      // 期望数 = 替换次数 = (替换后长度 - 替换前长度) / 每个标记净增长度
      FExpectedMarkers := (Length(MarkerText) - Length(Text)) div
        (Length(NL_MARKER_SP) - Length(#10));
      Text := MarkerText;
      WriteDiag('Whole-mode: ' + IntToStr(FExpectedMarkers) +
        ' newlines encoded as ' + NL_MARKER);
    end;

    RestPos := 1;
    while RestPos <= Length(Text) do
    begin
      CurLine := Copy(Text, RestPos, GetChunkSize);
      // 尽量在哨兵标记 / 句末标点处切断，避免把标记切两半或句子切两半
      if (RestPos + GetChunkSize - 1 < Length(Text)) and (Length(CurLine) = GetChunkSize) then
      begin
        var Cand: Integer;
        Cand := 0;
        if FUseMarker then
          Cand := LastPosCI(CurLine, NL_MARKER_SP); // 优先在标记后切，保证标记完整
        if Cand < GetChunkSize div 2 then
        begin
          var Punc: string;
          var J, Q: Integer;
          Punc := '。！？!?；;.— ';
          for J := 1 to Length(Punc) do
          begin
            Q := LastDelimiter(Punc[J], CurLine);
            if Q > Cand then Cand := Q;
          end;
        end;
        if Cand >= GetChunkSize div 2 then
          CurLine := Copy(CurLine, 1, Cand);
      end;
      if CurLine <> '' then
      begin
        SetLength(FChunks, Length(FChunks) + 1);
        FChunks[High(FChunks)] := CurLine;
        SetLength(FChunkLine, Length(FChunkLine) + 1);
        FChunkLine[High(FChunkLine)] := 0;  // 全部归到同一"行"，拼成连贯译文
        Inc(RestPos, Length(CurLine));
      end
      else
        Break;
    end;
  end
  else
  begin
    FUseMarker := False;
    // ===== 逐行模式：按行拆分，每行独立翻译，行数严格一致 =====
    // 百度把整段（含 \n）当一个 query 处理时会合并译文/只取第一行，
    // 所以必须逐行单独请求，才能行数一致。
    Rest := Text;
    repeat
      P := Pos(#10, Rest);
      if P > 0 then
      begin
        CurLine := Copy(Rest, 1, P - 1);
        Rest := Copy(Rest, P + 1, MaxInt);
      end
      else
      begin
        CurLine := Rest;
        Rest := '';
      end;
      Inc(FLineCount);
      LineNo := FLineCount - 1;   // 0 基行号

      if CurLine = '' then
      begin
        // 空行也占一个 chunk，但标记后直接产出空译文，不发起翻译
        SetLength(FChunks, Length(FChunks) + 1);
        FChunks[High(FChunks)] := '';
        SetLength(FChunkLine, Length(FChunkLine) + 1);
        FChunkLine[High(FChunkLine)] := LineNo;
      end
      else if Length(CurLine) <= GetChunkSize then
      begin
        SetLength(FChunks, Length(FChunks) + 1);
        FChunks[High(FChunks)] := CurLine;
        SetLength(FChunkLine, Length(FChunkLine) + 1);
        FChunkLine[High(FChunkLine)] := LineNo;
      end
      else
      begin
        // 单行超过字符上限：按字符切段，共享同一行号，结果会拼回同一行
        RestPos := 1;
        while RestPos <= Length(CurLine) do
        begin
          SetLength(FChunks, Length(FChunks) + 1);
          FChunks[High(FChunks)] := Copy(CurLine, RestPos, GetChunkSize);
          SetLength(FChunkLine, Length(FChunkLine) + 1);
          FChunkLine[High(FChunkLine)] := LineNo;
          Inc(RestPos, GetChunkSize);
        end;
      end;
    until Rest = '';
  end;

  SetLength(FResults, Length(FChunks));
  FBusy := True;
  FChunkIndex := 0;
  memoResult.Clear;
  UpdateUI;
  WriteDiag('==== StartTranslation chunks=' + IntToStr(Length(FChunks)) +
    ' limit=' + IntToStr(GetChunkSize) + ' ====');
  TranslateNext;
end;

procedure TfrmMain.TranslateNext;
begin
  if FCancelled then
  begin
    FinishTranslation;
    Exit;
  end;

  if FChunkIndex >= Length(FChunks) then
  begin
    FinishTranslation;
    Exit;
  end;

  SetStatus(Format('正在翻译第 %d/%d 行 ...',
    [FChunkIndex + 1, Length(FChunks)]));

  // 空行：不发起翻译，直接产出空译文（保持行数一致）
  if FChunks[FChunkIndex] = '' then
  begin
    FResults[FChunkIndex] := '';
    WriteDiag('TranslateNext chunk=' + IntToStr(FChunkIndex + 1) + ' -> empty line, skip');
    ScheduleNextChunk;
    Exit;
  end;

  // 无字母数字的行（孤立 emoji、纯标点/符号，如单独一行 "✨"）：
  // 百度对这类内容不返回译文，翻译只会白白超时 3 次（约 54 秒）。
  // 直接保留原文，既不丢行也不浪费时间。
  if not HasTranslatableChar(FChunks[FChunkIndex]) then
  begin
    FResults[FChunkIndex] := FChunks[FChunkIndex];
    WriteDiag('TranslateNext chunk=' + IntToStr(FChunkIndex + 1) +
      ' -> no letter/digit, keep original: ' + Copy(FChunks[FChunkIndex], 1, 20));
    ScheduleNextChunk;
    Exit;
  end;

  FLastText := '';
  FLastSrc := '';
  FStable := 0;
  FRetryCount := 0;
  FWaitStart := Now;
  FLastDiagTick := 0;
  FLastDiagOut := '';
  WriteDiag('TranslateNext chunk=' + IntToStr(FChunkIndex + 1) +
    ' len=' + IntToStr(Length(FChunks[FChunkIndex])) + ' -> focus editor');
  FBrowser.ExecuteScript(BuildFocusJS, JS_FOCUS);
end;

procedure TfrmMain.InjectCurrentChunk;
var
  ParamJson: string;
  S, Line: string;
  P: Integer;
begin
  // 关键：按换行把当前段拆成多行。Slate 编辑器只有收到真实 Enter 键才会创建
  // 新段落；insertText 里的 \n 只是普通字符，会被压成一行，百度因此按单行翻译。
  // 拆分后逐行 insertText + 行间 CDP Enter，保证编辑器里是真正的多段落。
  SetLength(FInjectLines, 0);
  S := FChunks[FChunkIndex];
  repeat
    P := Pos(#10, S);
    if P > 0 then
    begin
      Line := Copy(S, 1, P - 1);
      SetLength(FInjectLines, Length(FInjectLines) + 1);
      FInjectLines[High(FInjectLines)] := Line;
      S := Copy(S, P + 1, MaxInt);
    end
    else
    begin
      SetLength(FInjectLines, Length(FInjectLines) + 1);
      FInjectLines[High(FInjectLines)] := S;
      Break;
    end;
  until S = '';
  FInjectIndex := 0;
  WriteDiag('Focus OK -> split into ' + IntToStr(Length(FInjectLines)) + ' lines -> Ctrl+A keydown');

  // 全选替换旧内容：JS 聚焦 → CDP Ctrl+A 全选 → 逐行 insertText + Enter
  ParamJson := '{"type":"rawKeyDown","modifiers":2,"windowsVirtualKeyCode":65,' +
               '"nativeVirtualKeyCode":65,"code":"KeyA","key":"a"}';
  if not FBrowser.CallDevToolsProtocolMethod('Input.dispatchKeyEvent', ParamJson, CDP_SELECT_DOWN) then
  begin
    WriteDiag('CDP Ctrl+A failed -> fallback execCommand');
    FBrowser.ExecuteScript(BuildSetTextJS(FChunks[FChunkIndex]), JS_SET);
  end;
end;

procedure TfrmMain.ScheduleNextChunk;
begin
  // 分段之间留间隔，降低百度限流概率
  Inc(FChunkIndex);
  if FCancelled then
  begin
    FinishTranslation;
    Exit;
  end;
  if FChunkIndex >= Length(FChunks) then
    FinishTranslation
  else
    tmrGap.Enabled := True;
end;

procedure TfrmMain.ReloadAndRestart;
begin
  // 百度 React/Slate 组件异常导致编辑器 DOM 被销毁时，唯一的恢复手段是重载页面。
  // 重载后 OnNavigationCompleted 会重新 CheckPageReady，页面就绪时若
  // FReloadPending 为真则重新执行当前段翻译。
  Inc(FReloadCount);
  WriteDiag('ReloadAndRestart: reload page, attempt ' + IntToStr(FReloadCount));
  SetStatus('页面异常，正在重新加载后重试 ...');
  tmrPoll.Enabled := False;
  tmrRetry.Enabled := False;
  tmrGap.Enabled := False;
  FReloadPending := True;
  FPageReady := False;
  FInitTries := 0;
  // 用 tmrInit 轮询兜底：即使 NavigationCompleted 未触发也能重新检测到页面就绪
  tmrInit.Enabled := True;
  if not FBrowser.Refresh then
  begin
    WriteDiag('Refresh failed -> Navigate fallback');
    FBrowser.Navigate(BAIDU_URL);
  end;
end;

procedure TfrmMain.tmrGapTimer(Sender: TObject);
begin
  tmrGap.Enabled := False;
  if not FBusy then Exit;
  TranslateNext;
end;

procedure TfrmMain.tmrRetryTimer(Sender: TObject);
begin
  tmrRetry.Enabled := False;
  if (not FBusy) or FCancelled then Exit;
  WriteDiag('Retry injection attempt ' + IntToStr(FRetryCount));
  FLastText := '';
  FLastSrc := '';
  FStable := 0;
  FWaitStart := Now;
  FLastDiagTick := 0;
  FBrowser.ExecuteScript(BuildFocusJS, JS_FOCUS);
end;

procedure TfrmMain.FinishTranslation;
var
  I, L: Integer;
  S, LineText, Joined: string;
  ValidCount, Found: Integer;
  MarkerMismatch: Boolean;
begin
  MarkerMismatch := False;
  tmrPoll.Enabled := False;
  tmrGap.Enabled := False;
  tmrRetry.Enabled := False;
  ValidCount := 0;
  for I := 0 to High(FResults) do
    if FResults[I] <> '' then
      Inc(ValidCount);

  // 按源文本行号重组译文：同一行的多段译文直接连接，不同行之间加换行。
  // 这样译文行数与源文本行数严格一致。
  if FLineCount <= 1 then
  begin
    // 整段模式（或单行文本）：多段译文按顺序拼接，段间加空格避免粘连。
    Joined := '';
    for I := 0 to High(FResults) do
      if FResults[I] <> '' then
      begin
        if Joined <> '' then
          Joined := Joined + ' ';
        Joined := Joined + FResults[I];
      end;

    if FUseMarker then
    begin
      // 把哨兵标记还原为换行（大小写不敏感、容忍两侧空格）
      S := RestoreMarkers(Joined, Found);
      WriteDiag('Marker restore: expected=' + IntToStr(FExpectedMarkers) +
        ' found=' + IntToStr(Found));
      if (FExpectedMarkers > 0) and (Found < FExpectedMarkers) then
      begin
        // 标记部分丢失（AI 改写/吞掉）：保留已还原的换行，行数可能不完整。
        // 用状态提示明确告知，不隐藏问题。
        MarkerMismatch := True;
        WriteDiag('Marker MISMATCH: ' + IntToStr(Found) + '/' +
          IntToStr(FExpectedMarkers) + ' restored; some line breaks lost');
      end;
    end
    else
      S := Joined;
  end
  else
  begin
    S := '';
    for L := 0 to FLineCount - 1 do
    begin
      LineText := '';
      for I := 0 to High(FResults) do
        if (I < Length(FChunkLine)) and (FChunkLine[I] = L) then
          LineText := LineText + FResults[I];
      if L > 0 then
        S := S + #13#10;
      S := S + LineText;
    end;
  end;
  memoResult.Text := S;
  FBusy := False;
  UpdateUI;

  if FCancelled then
    SetStatus('已停止，已完成 ' + IntToStr(FChunkIndex) + ' 段')
  else if ValidCount = 0 then
  begin
    SetStatus('翻译失败：未获取到译文，请查看 translate_diag.log，或确认百度页面已正常加载');
    WriteDiag('FinishTranslation: NO RESULT for all chunks');
  end
  else
  begin
    if MarkerMismatch then
    begin
      SetStatus(Format('翻译完成，但仅恢复 %d/%d 个换行（AI 改写了部分标记）；若要严格对齐行数请改用逐行模式',
        [Found, FExpectedMarkers]));
      WriteDiag('FinishTranslation: OK with marker mismatch, restored=' +
        IntToStr(Found) + '/' + IntToStr(FExpectedMarkers));
    end
    else if FHadError then
    begin
      SetStatus(Format('已完成，共 %d 行（部分行百度未返回译文，已保留原文）',
        [FLineCount]));
      WriteDiag('FinishTranslation: OK with fallback, validChunks=' + IntToStr(ValidCount));
    end
    else
    begin
      SetStatus(Format('翻译完成，共 %d 行 / %d 字符',
        [FLineCount, Length(memoSource.Text)]));
      WriteDiag('FinishTranslation: OK validChunks=' + IntToStr(ValidCount));
    end;
  end;

  if FPending and (not FCancelled) then
  begin
    FPending := False;
    tmrDebounce.Enabled := True;
  end;
end;

procedure TfrmMain.tmrPollTimer(Sender: TObject);
begin
  if (not FBusy) or (FBrowser = nil) then
  begin
    tmrPoll.Enabled := False;
    Exit;
  end;

  if SecondsBetween(Now, FWaitStart) > MAX_WAIT_SECONDS then
  begin
    if FLastText <> '' then
    begin
      tmrPoll.Enabled := False;  // 同样必须关闭，防止重复触发跳行
      FResults[FChunkIndex] := FLastText;
      WriteDiag('Poll TIMEOUT but got partial result, accepted');
      ScheduleNextChunk;
    end
    else if FRetryCount < MAX_RETRY then
    begin
      Inc(FRetryCount);
      tmrPoll.Enabled := False;
      WriteDiag('Poll TIMEOUT no result -> schedule retry ' + IntToStr(FRetryCount));
      tmrRetry.Enabled := True;
    end
    else
    begin
      // 关键修复1：关闭轮询。此前该分支未关闭 tmrPoll，200ms 后定时器再次触发，
      // 又走到同一分支并再次 ScheduleNextChunk，导致 FChunkIndex 多增、跳过后续行。
      tmrPoll.Enabled := False;
      FHadError := True;
      // 关键修复2：用源文本兜底，绝不写空——否则该行译文消失、行数对不上。
      FResults[FChunkIndex] := FChunks[FChunkIndex];
      WriteDiag('Poll TIMEOUT -> keep original line as fallback (src=' + FLastSrc + ')');
      ScheduleNextChunk;
    end;
    Exit;
  end;

  FBrowser.ExecuteScript(BuildReadJS, JS_READ);
end;

procedure TfrmMain.InjectLineAndContinue;
var
  ParamJson: string;
begin
  // 插入当前行；完成后由 CDP_LINE_INSERT 回调决定是否插入 Enter 换到下一行。
  ParamJson := '{"text":' + JsString(FInjectLines[FInjectIndex]) + '}';
  WriteDiag('Inject line ' + IntToStr(FInjectIndex + 1) + '/' +
    IntToStr(Length(FInjectLines)) + ' len=' + IntToStr(Length(FInjectLines[FInjectIndex])));
  if not FBrowser.CallDevToolsProtocolMethod('Input.insertText', ParamJson, CDP_LINE_INSERT) then
  begin
    WriteDiag('CDP line insertText call returned false -> fallback execCommand');
    FBrowser.ExecuteScript(BuildSetTextJS(FChunks[FChunkIndex]), JS_SET);
  end;
end;

procedure TfrmMain.BrowserCdpDone(Sender: TObject; aErrorCode: HRESULT;
  const aReturnObjectAsJson: wvstring; aExecutionID: Integer);
var
  ParamJson: string;
  HasMore: Boolean;
begin
  case aExecutionID of
    CDP_SELECT_DOWN:
      begin
        // Ctrl+A keydown 完成，发送 keyup，然后插入第一行
        ParamJson := '{"type":"keyUp","modifiers":2,"windowsVirtualKeyCode":65,' +
                     '"nativeVirtualKeyCode":65,"code":"KeyA","key":"a"}';
        FBrowser.CallDevToolsProtocolMethod('Input.dispatchKeyEvent', ParamJson, CDP_SELECT_UP);
      end;

    CDP_SELECT_UP:
      begin
        // 全选已完成，插入第 1 行（索引 0）
        WriteDiag('CDP Ctrl+A OK -> insert line 1');
        FInjectIndex := 0;
        InjectLineAndContinue;
      end;

    CDP_LINE_INSERT:
      begin
        if aErrorCode <> 0 then
        begin
          WriteDiag('CDP line insertText FAILED code=' + IntToStr(aErrorCode) +
            ' -> fallback execCommand');
          FBrowser.ExecuteScript(BuildSetTextJS(FChunks[FChunkIndex]), JS_SET);
          Exit;
        end;
        HasMore := FInjectIndex < (Length(FInjectLines) - 1);
        if HasMore then
        begin
          // 还有下一行：发送真实 Enter 键让 Slate 创建新段落。
          // 关键：必须用 type="keyDown" 且带 text/unmodifiedText="\r"，这样才会触发
          // keypress 与浏览器默认换行动作；rawKeyDown 不产生字符插入，Slate 不会分行。
          ParamJson := '{"type":"keyDown","windowsVirtualKeyCode":13,' +
                       '"nativeVirtualKeyCode":13,"code":"Enter","key":"Enter",' +
                       '"text":"\r","unmodifiedText":"\r"}';
          FBrowser.CallDevToolsProtocolMethod('Input.dispatchKeyEvent', ParamJson, CDP_ENTER_DOWN);
        end
        else
        begin
          WriteDiag('All ' + IntToStr(Length(FInjectLines)) + ' lines inserted -> start polling');
          tmrPoll.Enabled := True;
        end;
      end;

    CDP_ENTER_DOWN:
      begin
        // Enter keydown 完成，发送 keyup，然后插入下一行
        ParamJson := '{"type":"keyUp","windowsVirtualKeyCode":13,' +
                     '"nativeVirtualKeyCode":13,"code":"Enter","key":"Enter"}';
        FBrowser.CallDevToolsProtocolMethod('Input.dispatchKeyEvent', ParamJson, CDP_ENTER_UP);
      end;

    CDP_ENTER_UP:
      begin
        Inc(FInjectIndex);
        InjectLineAndContinue;
      end;

    CDP_INSERT:
      begin
        // 兜底 execCommand 路径的完成回调（BuildSetTextJS → JS_SET 走的是另一路，
        // 这里保留仅为兼容旧调用）
        if aErrorCode = 0 then
        begin
          WriteDiag('CDP Input.insertText OK -> start polling');
          tmrPoll.Enabled := True;
        end
        else
        begin
          WriteDiag('CDP Input.insertText FAILED code=' + IntToStr(aErrorCode));
          FBrowser.ExecuteScript(BuildSetTextJS(FChunks[FChunkIndex]), JS_SET);
        end;
      end;
  end;
end;

procedure TfrmMain.BrowserScriptDone(Sender: TObject; aErrorCode: HRESULT;
  const aResultObjectAsJson: wvstring; aExecutionID: Integer);
var
  Json: TJSONValue;
  Obj: TJSONObject;
  V: TJSONValue;
  S: string;
  Ok: Boolean;
begin
  if aErrorCode <> 0 then
  begin
    SetStatus('脚本执行失败, code=' + IntToStr(aErrorCode));
    Exit;
  end;

  Json := nil;
  try
    try
      Json := TJSONObject.ParseJSONValue(string(aResultObjectAsJson));
    except
      Exit;
    end;

    if Json = nil then Exit;

    case aExecutionID of
      JS_CHECK:
        begin
          if Json is TJSONObject then
          begin
            Obj := TJSONObject(Json);
            V := Obj.GetValue('ready');
            if (V <> nil) and (V is TJSONBool) then
            begin
              if TJSONBool(V).AsBoolean and (not FPageReady) then
              begin
                FPageReady := True;
                if FReloadPending then
                  WriteDiag('Page READY (reload pending)')
                else
                  WriteDiag('Page READY');
                if FReloadPending and FBusy then
                begin
                  // 重载完成后，重新开始当前段翻译（不推进 FChunkIndex）
                  FReloadPending := False;
                  FLastText := '';
                  FLastSrc := '';
                  FStable := 0;
                  FWaitStart := Now;
                  FLastDiagTick := 0;
                  FLastDiagOut := '';
                  WriteDiag('Reload done -> restart chunk ' + IntToStr(FChunkIndex + 1));
                  TranslateNext;
                end
                else
                  SetStatus('百度翻译页面已就绪，可以开始翻译');
              end
              else if not TJSONBool(V).AsBoolean then
                SetStatus('正在等待百度翻译页面加载 ...');
            end;
            V := Obj.GetValue('url');
            if V <> nil then
              WriteDiag('CheckPageReady url=' + V.Value);
          end;
          if not FPageReady then
          begin
            tmrInit.Interval := 800;
            tmrInit.Enabled := True;
          end;
        end;

      JS_FOCUS:
        begin
          Ok := False;
          if Json is TJSONObject then
          begin
            Obj := TJSONObject(Json);
            V := Obj.GetValue('ok');
            if (V <> nil) and (V is TJSONBool) then
              Ok := TJSONBool(V).AsBoolean;
            if Ok then
            begin
              // 记录本次翻译前结果区的文本作为基线，用于区分新旧译文
              V := Obj.GetValue('baseline');
              if V <> nil then
                FBaselineOut := V.Value
              else
                FBaselineOut := '';
            end;
          end;
          if Ok then
            InjectCurrentChunk
          else
          begin
            // 编辑器 DOM 丢失（百度重新挂载了 React 组件）：重载页面后重试当前段
            var ErrMsg: string;
            ErrMsg := '';
            if Json is TJSONObject then
            begin
              V := TJSONObject(Json).GetValue('err');
              if V <> nil then ErrMsg := V.Value;
            end;
            WriteDiag('Focus FAILED: ' + ErrMsg);
            if (ErrMsg = 'no editor') and (FReloadCount < MAX_RELOAD) then
              ReloadAndRestart
            else
            begin
              SetStatus('聚焦编辑器失败: ' + ErrMsg);
              FHadError := True;
              FResults[FChunkIndex] := '';
              ScheduleNextChunk;
            end;
          end;
        end;

      JS_SET:
        begin
          Ok := False;
          if Json is TJSONObject then
          begin
            Obj := TJSONObject(Json);
            V := Obj.GetValue('ok');
            if (V <> nil) and (V is TJSONBool) then
              Ok := TJSONBool(V).AsBoolean;
            if not Ok then
            begin
              V := Obj.GetValue('err');
              if V <> nil then
                SetStatus('设置文本失败: ' + V.Value);
            end;
          end;
          if Ok then
            tmrPoll.Enabled := True
          else
          begin
            FHadError := True;
            FResults[FChunkIndex] := '';
            ScheduleNextChunk;
          end;
        end;

      JS_READ:
        begin
          if Json is TJSONObject then
          begin
            Obj := TJSONObject(Json);

            // 检测百度限流 / 验证码提示
            V := Obj.GetValue('err');
            if (V <> nil) and (V.Value = 'limit') then
            begin
              tmrPoll.Enabled := False;
              SetStatus('百度触发访问限制，请稍候或登录百度账号后重试');
              WriteDiag('BAIDU LIMIT detected -> abort current chunk');
              FHadError := True;
              FResults[FChunkIndex] := '';
              ScheduleNextChunk;
              Exit;
            end;

            V := Obj.GetValue('src');
            if V <> nil then
              FLastSrc := V.Value;
            V := Obj.GetValue('out');
            if V <> nil then
            begin
              S := V.Value;
              // 记录源文本/译文的行数，用于确认编辑器分行是否生效
              var SrcLines, OutLines: Integer;
              SrcLines := 0;
              OutLines := 0;
              V := Obj.GetValue('srcLines');
              if V <> nil then SrcLines := StrToIntDef(V.Value, 0);
              V := Obj.GetValue('outLines');
              if V <> nil then OutLines := StrToIntDef(V.Value, 0);
              // 节流诊断输出（内容变化或每 20 次tick记录一次）
              Inc(FLastDiagTick);
              if (S <> FLastDiagOut) or (FLastDiagTick mod 20 = 0) then
              begin
                WriteDiag('Poll srcLines=' + IntToStr(SrcLines) +
                  ' outLines=' + IntToStr(OutLines) +
                  ' src=' + Copy(FLastSrc, 1, 30) +
                  ' out=' + Copy(S, 1, 50));
                FLastDiagOut := S;
              end;

              // 关键：译文必须区别于本次翻译前的基线（上次译文），
              // 否则第二次翻译时旧译文仍在结果区，会被误判为新结果。
              if (S <> '') and (S <> FBaselineOut) and (S <> '请输入文本') then
              begin
                if S = FLastText then
                  Inc(FStable)
                else
                begin
                  FLastText := S;
                  FStable := 0;
                end;
                if FStable >= STABLE_ROUNDS then
                begin
                  tmrPoll.Enabled := False;
                  FResults[FChunkIndex] := FLastText;
                  WriteDiag('Chunk ' + IntToStr(FChunkIndex + 1) +
                    ' result=' + Copy(FLastText, 1, 60));
                  ScheduleNextChunk;
                end;
              end;
            end;
          end;
        end;
    end;
  finally
    Json.Free;
  end;
end;

initialization
  GlobalWebView2Loader := TWVLoader.Create(nil);
  GlobalWebView2Loader.UseInternalLoader := True;
  GlobalWebView2Loader.UserDataFolder :=
    IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'WebView2UserData';
  GlobalWebView2Loader.StartWebView2;

end.
