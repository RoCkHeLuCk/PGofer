unit PGofer.Triggers.HotKeys.Frame;

interface

uses
  System.Classes,
  Vcl.Forms, Vcl.StdCtrls, Vcl.Graphics,
  Vcl.Controls, Vcl.ExtCtrls,
  PGofer.Triggers.Frame, PGofer.Triggers.HotKeys,
  PGofer.Component.Memo,
  PGofer.Triggers.HotKeys.Controls, PGofer.Item.Frame,
  PGofer.Classes, Pgofer.Component.Checkbox, Pgofer.Component.ComboBox, Vcl.ComCtrls,
  PGofer.Component.Edit;

type
  TPGHotKeyFrame = class( TPGTriggerFrame )
    GrbHotKeys: TGroupBox;
    MmoHotKeys: TMemo;
    BtnClean: TButton;
    LblDetect: TLabel;
    CmbDetect: TPGComboBox;
    CkbInhibit: TCheckBoxEx;
    GrbScript: TGroupBox;
    EdtScript: TMemoEx;
    sptScript: TSplitter;
    CkbDisabled: TCheckBoxEx;
    CkbStrictOrder: TCheckBoxEx;
    procedure CkbInhibitClick( Sender: TObject );
    procedure CmbDetectChange( Sender: TObject );
    procedure MmoHotKeysEnter( Sender: TObject );
    procedure MmoHotKeysExit( Sender: TObject );
    procedure BtnCleanClick( Sender: TObject );
    procedure EdtScriptKeyUp( Sender: TObject; var Key: Word;
      Shift: TShiftState );
    procedure CkbDisabledClick(Sender: TObject);
    procedure CkbStrictOrderClick(Sender: TObject);
  private
    {$HINTS OFF}
    function OnProcessKeys(AParamInput: TParamInput): Boolean;
    {$HINTS ON}
  protected
    procedure IniConfigSave( ); override;
    procedure IniConfigLoad( ); override;
    function GetItem( ): TPGHotKey; reintroduce;
    property Item: TPGHotKey read GetItem;
    procedure InhibitToogle();
  public
    constructor Create(const AItem: TPGItem; const AParent: TObject ); override;
    destructor Destroy( ); override;
    procedure SyncData(); override;
  end;

var
  PGHotKeyFrame: TPGHotKeyFrame;

implementation

uses

  PGofer.Core,
  PGofer.Forms.AutoComplete;

{$R *.dfm}
{ TPGFrameHotKey }

constructor TPGHotKeyFrame.Create(const AItem: TPGItem; const AParent: TObject );
begin
  inherited Create( AItem, AParent );
  FrmAutoComplete.EditCtrlAdd( EdtScript );
end;

destructor TPGHotKeyFrame.Destroy( );
begin
  FrmAutoComplete.EditCtrlRemove( EdtScript );
  MmoHotKeys.OnExit( Self );
  inherited Destroy( );
end;

function TPGHotKeyFrame.GetItem: TPGHotKey;
begin
  Result := TPGHotKey(inherited Item);
end;

procedure TPGHotKeyFrame.EdtScriptKeyUp( Sender: TObject; var Key: Word; Shift: TShiftState );
begin
  if Self.Loading then Exit;
  Item.Script := EdtScript.Text;
end;

procedure TPGHotKeyFrame.InhibitToogle();
var
  LVisible: Boolean;
begin
  LVisible := ((TPGHotKey.GetInputType = 2) and (Item.Detect = 0));
  CkbInhibit.Enabled := LVisible;
  CkbInhibit.ShowHint := not LVisible;
end;

procedure TPGHotKeyFrame.IniConfigLoad;
begin
  inherited IniConfigLoad( );
  EdtScript.Zoom := Self.IniFile.ReadInteger( Self.ClassName, 'ScritpZoom', EdtScript.Zoom );
  GrbScript.Height := Self.IniFile.ReadInteger( Self.ClassName, 'Scritp', GrbScript.Height );
end;

procedure TPGHotKeyFrame.IniConfigSave;
begin
  Self.IniFile.WriteInteger( Self.ClassName, 'ScritpZoom', EdtScript.Zoom );
  Self.IniFile.WriteInteger( Self.ClassName, 'Scritp', GrbScript.Height );
  inherited IniConfigSave( );
end;

procedure TPGHotKeyFrame.BtnCleanClick( Sender: TObject );
begin
  Item.Keys.Clear;
  MmoHotKeys.Clear;
end;

procedure TPGHotKeyFrame.CkbDisabledClick(Sender: TObject);
begin
  if Self.Loading then
    Exit;

  Item.Disabled := CkbDisabled.Checked;
end;

procedure TPGHotKeyFrame.CkbInhibitClick( Sender: TObject );
begin
  if Self.Loading then
    Exit;

  Item.Inhibit := CkbInhibit.Checked;
end;

procedure TPGHotKeyFrame.CkbStrictOrderClick(Sender: TObject);
begin
  if Self.Loading then
    Exit;

  Item.StrictOrder := CkbStrictOrder.Checked;
end;

procedure TPGHotKeyFrame.CmbDetectChange( Sender: TObject );
begin
  if Self.Loading then
    Exit;

  Item.Detect := CmbDetect.ItemIndex;
  Self.InhibitToogle();
end;

procedure TPGHotKeyFrame.MmoHotKeysEnter( Sender: TObject );
begin
  PGHotKeyFrame := Self;
  MmoHotKeys.Color := clWhite;
  TPGHotKey.SetProcessKeys( OnProcessKeys );
end;

procedure TPGHotKeyFrame.MmoHotKeysExit( Sender: TObject );
begin
  MmoHotKeys.Color := clSilver;
  TPGHotKey.SetProcessKeys( nil );
end;

function TPGHotKeyFrame.OnProcessKeys( AParamInput: TParamInput ): Boolean;
var
  Key: TKey;
begin
  Result := False;
  Key := TKey.CalcVirtualKey( AParamInput );
  if Key.wKey > 0 then
  begin
    if Key.bDetect in [ kd_Down, kd_Wheel ] then
    begin
      if not( PGHotKeyFrame.Item.Keys.Contains( Key.wKey ) ) then
      begin
        PGHotKeyFrame.Item.Keys.Add( Key.wKey );
        PGHotKeyFrame.CkbInhibit.Checked := False;
        PGHotKeyFrame.Item.Inhibit := False;
      end;
    end;
    PGHotKeyFrame.MmoHotKeys.Text := PGHotKeyFrame.Item.GetKeysName( );
    Result := True;
  end;
end;

procedure TPGHotKeyFrame.SyncData();
begin
  inherited SyncData();
  CmbDetect.SetIndexSilent( Item.Detect );
  CkbInhibit.SetCheckedSilent( Item.Inhibit );
  CkbStrictOrder.SetCheckedSilent( Item.StrictOrder );
  CkbDisabled.SetCheckedSilent( Item.Disabled );
  EdtScript.SetTextSilent( Item.Script );
  MmoHotKeys.Text := Item.GetKeysName( );
  Self.InhibitToogle();
  CkbInhibit.Hint := TPGKernel.Translate('Hint_HotKey_InhibitSupport');
end;

end.
