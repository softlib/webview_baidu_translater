object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = #30334#24230#32763#35793#23454#26102#24037#20855' - WebView4Delphi'
  ClientHeight = 760
  ClientWidth = 1180
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnShow = FormShow
  TextHeight = 15
  object pnlWork: TPanel
    Left = 0
    Top = 56
    Width = 1180
    Height = 506
    Align = alClient
    Padding.Left = 4
    Padding.Top = 4
    Padding.Right = 4
    Padding.Bottom = 4
    TabOrder = 0
    ExplicitWidth = 1176
    ExplicitHeight = 505
    object splMain: TSplitter
      Left = 589
      Top = 5
      Width = 4
      Height = 496
      ExplicitLeft = 588
      ExplicitTop = 4
      ExplicitHeight = 528
    end
    object pnlRight: TPanel
      Left = 593
      Top = 5
      Width = 582
      Height = 496
      Align = alClient
      Caption = ' '
      TabOrder = 0
      ExplicitWidth = 578
      ExplicitHeight = 495
      object lblResult: TLabel
        Left = 1
        Top = 1
        Width = 580
        Height = 15
        Align = alTop
        Caption = #32763#35793#32467#26524
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = False
        ExplicitWidth = 56
      end
      object memoResult: TMemo
        Left = 1
        Top = 16
        Width = 580
        Height = 479
        Align = alClient
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 0
        WordWrap = False
        ExplicitWidth = 576
        ExplicitHeight = 478
      end
    end
    object pnlLeft: TPanel
      Left = 5
      Top = 5
      Width = 584
      Height = 496
      Align = alLeft
      Caption = ' '
      TabOrder = 1
      ExplicitHeight = 495
      object lblSrcCount: TLabel
        Left = 1
        Top = 1
        Width = 582
        Height = 15
        Align = alTop
        Caption = #28304#25991#26412#23383#31526#25968': 0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = False
        ExplicitWidth = 97
      end
      object memoSource: TMemo
        Left = 1
        Top = 16
        Width = 582
        Height = 479
        Align = alClient
        ScrollBars = ssBoth
        TabOrder = 0
        WordWrap = False
        OnChange = memoSourceChange
        ExplicitHeight = 478
      end
    end
  end
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 1180
    Height = 56
    Align = alTop
    Caption = ' '
    TabOrder = 1
    ExplicitWidth = 1176
    object lblTitle: TLabel
      Left = 12
      Top = 19
      Width = 240
      Height = 15
      Caption = #28304#25991#26412' '#8594' '#35793#25991#65288#30334#24230#32593#39029#29256#23454#26102#32763#35793#65289
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblLimit: TLabel
      Left = 452
      Top = 20
      Width = 52
      Height = 15
      Caption = #21333#27425#19978#38480
    end
    object chkRealtime: TCheckBox
      Left = 340
      Top = 16
      Width = 100
      Height = 25
      Caption = #23454#26102#32763#35793
      Checked = True
      State = cbChecked
      TabOrder = 0
    end
    object cboLimit: TComboBox
      Left = 516
      Top = 14
      Width = 160
      Height = 23
      Style = csDropDownList
      ItemIndex = 0
      TabOrder = 1
      Text = '1000 '#65288#26410#30331#24405#65289
      OnChange = cboLimitChange
      Items.Strings = (
        '1000 '#65288#26410#30331#24405#65289
        '5000 '#65288#30331#24405'/VIP'#65289
        '10000 '#65288'SVIP'#65289)
    end
    object cboMode: TComboBox
      Left = 1044
      Top = 14
      Width = 130
      Height = 23
      Style = csDropDownList
      ItemIndex = 0
      TabOrder = 6
      Text = #36880#34892#183#34892#25968#19968#33268
      Items.Strings = (
        #36880#34892#183#34892#25968#19968#33268
        #25972#27573#183#19978#19979#25991#36830#36143)
    end
    object btnTranslate: TButton
      Left = 700
      Top = 12
      Width = 96
      Height = 30
      Caption = #31435#21363#32763#35793
      TabOrder = 2
      OnClick = btnTranslateClick
    end
    object btnStop: TButton
      Left = 804
      Top = 12
      Width = 72
      Height = 30
      Caption = #20572#27490
      TabOrder = 3
      OnClick = btnStopClick
    end
    object btnClear: TButton
      Left = 884
      Top = 12
      Width = 72
      Height = 30
      Caption = #28165#31354
      TabOrder = 4
      OnClick = btnClearClick
    end
    object btnCopy: TButton
      Left = 964
      Top = 12
      Width = 72
      Height = 30
      Caption = #22797#21046#35793#25991
      TabOrder = 5
      OnClick = btnCopyClick
    end
  end
  object pnlWeb: TPanel
    Left = 0
    Top = 588
    Width = 1180
    Height = 146
    Align = alBottom
    Caption = ' '
    TabOrder = 2
    ExplicitTop = 587
    ExplicitWidth = 1176
  end
  object pnlWebBar: TPanel
    Left = 0
    Top = 562
    Width = 1180
    Height = 26
    Align = alBottom
    Caption = ' '
    TabOrder = 3
    ExplicitTop = 561
    ExplicitWidth = 1176
    object lblWebHint: TLabel
      Left = 8
      Top = 5
      Width = 284
      Height = 15
      Caption = #30334#24230#32763#35793#39029#38754#65288#21487#22312#27492#39029#38754#35774#32622#35821#35328#26041#21521' / '#30331#24405#65289
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clBlue
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
  end
  object StatusBar1: TStatusBar
    Left = 0
    Top = 734
    Width = 1180
    Height = 26
    Panels = <>
    SimplePanel = True
    SizeGrip = False
    ExplicitTop = 733
    ExplicitWidth = 1176
  end
  object tmrDebounce: TTimer
    Enabled = False
    Interval = 900
    OnTimer = tmrDebounceTimer
    Left = 24
    Top = 24
  end
  object tmrPoll: TTimer
    Enabled = False
    Interval = 350
    OnTimer = tmrPollTimer
    Left = 64
    Top = 24
  end
  object tmrInit: TTimer
    Enabled = False
    Interval = 300
    OnTimer = tmrInitTimer
    Left = 104
    Top = 24
  end
  object tmrGap: TTimer
    Enabled = False
    Interval = 900
    OnTimer = tmrGapTimer
    Left = 144
    Top = 24
  end
  object tmrRetry: TTimer
    Enabled = False
    Interval = 1500
    OnTimer = tmrRetryTimer
    Left = 184
    Top = 24
  end
end
