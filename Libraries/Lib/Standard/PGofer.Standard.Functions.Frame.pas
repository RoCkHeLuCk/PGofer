unit PGofer.Standard.Functions.Frame;

interface

uses
  System.Classes,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Controls,
  PGofer.Classes, PGofer.Item.Frame,
  PGofer.Standard.Functions,
  PGofer.Component.Memo, PGofer.Component.Edit;

type
  TPGFunctionFrame = class( TPGItemFrame )
    GrbScript: TGroupBox;
    EdtScript: TMemoEx;
    sptScript: TSplitter;
    procedure EdtScriptKeyUp( Sender: TObject; var Key: Word;
      Shift: TShiftState );
  private
  protected
    procedure IniConfigSave( ); override;
    procedure IniConfigLoad( ); override;
    function GetItem( ): TPGFunction; reintroduce;
    property Item: TPGFunction read GetItem;
  public
    constructor Create(const AItem: TPGItem; const AParent: TObject ); override;
    destructor Destroy( ); override;
    procedure SyncData(); override;
  end;

var
  PGFunctionFrame: TPGFunctionFrame;

implementation

uses
  PGofer.Forms.AutoComplete;

{$R *.dfm}
{ TPGFrameFunction }

constructor TPGFunctionFrame.Create(const AItem: TPGItem; const AParent: TObject );
begin
  inherited Create( AItem, AParent );
  FrmAutoComplete.EditCtrlAdd( EdtScript );
end;

destructor TPGFunctionFrame.Destroy( );
begin
  FrmAutoComplete.EditCtrlRemove( EdtScript );
  if EdtScript.Modified then
    Item.Compile( );
  inherited Destroy( );
end;

function TPGFunctionFrame.GetItem: TPGFunction;
begin
  Result := TPGFunction(inherited Item);
end;

procedure TPGFunctionFrame.IniConfigLoad;
begin
  inherited IniConfigLoad( );
  EdtScript.Zoom := Self.IniFile.ReadInteger( Self.ClassName, 'ScritpZoom', EdtScript.Zoom );
  GrbScript.Height := Self.IniFile.ReadInteger( Self.ClassName, 'Scritp', GrbScript.Height );
end;

procedure TPGFunctionFrame.IniConfigSave;
begin
  Self.IniFile.WriteInteger( Self.ClassName, 'ScritpZoom', EdtScript.Zoom );
  Self.IniFile.WriteInteger( Self.ClassName, 'Scritp', GrbScript.Height );
  inherited IniConfigSave( );
end;

procedure TPGFunctionFrame.SyncData();
begin
  inherited SyncData();
  EdtScript.SetTextSilent( Item.Script );
end;

procedure TPGFunctionFrame.EdtScriptKeyUp( Sender: TObject; var Key: Word;
  Shift: TShiftState );
begin
  if Self.Loading then Exit;
  Item.Script := EdtScript.Text;
end;

end.
