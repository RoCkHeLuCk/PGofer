inherited PGPropertiesFrame: TPGPropertiesFrame
  inherited grbAbout: TGroupBox
    Top = 65
    Height = 75
    inherited mmoAbout: TMemoEx
      Height = 38
    end
  end
  inherited pnlItem: TPanel
    Height = 62
    ExplicitHeight = 62
    object LblValue: TLabel [1]
      Left = 5
      Top = 36
      Width = 59
      Height = 13
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Value:'
    end
    object EdtValue: TEditEx
      Left = 70
      Top = 33
      Width = 325
      Height = 21
      Anchors = [akLeft, akTop, akRight]
      Color = clSilver
      Constraints.MinWidth = 325
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clBlack
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      TabOrder = 1
      OnAfterValidate = EdtValueAfterValidate
    end
  end
end
