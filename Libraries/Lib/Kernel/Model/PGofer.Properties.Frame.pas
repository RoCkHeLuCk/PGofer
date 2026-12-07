unit PGofer.Properties.Frame;

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Variants, System.Classes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls,
  PGofer.Component.Edit, PGofer.Component.Memo,
  PGofer.Item.Frame, PGofer.Core, PGofer.Runtime;

type
  TPGPropertiesFrame = class(TPGItemFrame)
    LblValue: TLabel;
    EdtValue: TEditEx;
    procedure EdtValueAfterValidate(Sender: TObject);
  private
  protected
    function GetItem( ): TPGItemProperty; reintroduce;
  public
    property Item: TPGItemProperty read GetItem;
    procedure SyncData(); override;
  end;

var
  PGPropertiesFrame: TPGPropertiesFrame;

implementation

{$R *.dfm}

{ TPGPropertiesFrame }

procedure TPGPropertiesFrame.EdtValueAfterValidate(Sender: TObject);
begin
  if Self.Loading then
    Exit;

  Self.Item.Value :=  EdtValue.Text;
end;

function TPGPropertiesFrame.GetItem: TPGItemProperty;
begin
  Result := TPGItemProperty(inherited Item);
end;

procedure TPGPropertiesFrame.SyncData;
begin
  inherited SyncData();
  EdtValue.ReadOnly := Self.Item.ReadOnly;
  EdtValue.SetTextSilent( ValueToString(Self.Item.Value) );
end;

end.
