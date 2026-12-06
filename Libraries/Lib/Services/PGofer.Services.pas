unit PGofer.Services;

interface

uses
  System.SysUtils, System.Rtti, PGofer.Core, PGofer.Classes, PGofer.Runtime;

type
  {$M+}
  [TPGClassReg('Commands')]
  TPGService = class( TPGItemClass )
  private
    FMachineName: string;
  public
    constructor Create(const AItemDad: TPGItem; const AName: string = '' ); override;
  published
    property MachineName: string read FMachineName write FMachineName;
    function Created( const AService, ADisplayName, APathFile: string ): Cardinal;
    function Delete( const AService: string ): Boolean;
    function GetConfig( const AService: string ): TValue;
    function GetDescription( const AService: string ): TValue;
    function GetState( const AService: string ): TValue;
    function SetConfig( const AService: string; const AConfig: Byte ): Boolean;
    function SetDescription( const AService, ADescription: string ): Boolean;
    function SetState( const AService: string; const AControl: Byte ): Boolean;
    function WaitFor( const AService: string; const AState: Byte = 4; const ATimeout: Cardinal = 2000 ): Boolean;
  end;
  {$TYPEINFO ON}

implementation

uses
  WinApi.Windows,
  PGofer.Services.Controls;

{ TPGService }

constructor TPGService.Create(const AItemDad: TPGItem; const AName: string = '' );
begin
  inherited Create( AItemDad, AName );
  FMachineName := '';
end;

function TPGService.Created( const AService, ADisplayName, APathFile: string ): Cardinal;
begin
  Result := ServiceCreate( FMachineName, AService, ADisplayName, APathFile );
end;

function TPGService.Delete( const AService: string ): Boolean;
var
  Lista: TArray<string>;
  NomeReal: string;
  Res: Boolean;
begin
  Result := True;
  Lista := ResolveServiceMask(AService);
  for NomeReal in Lista do
  begin
    Res := ServiceDelete( FMachineName, NomeReal );
    if not Res then Result := False;
  end;
end;

function TPGService.GetConfig( const AService: string ): TValue;
var
  Lista: TArray<string>;
  Arr: TArray<TValue>;
  I: Integer;
begin
  Lista := ResolveServiceMask(AService);
  if Length(Lista) = 0 then Exit(TValue.Empty);

  if Length(Lista) = 1 then
    Exit(TValue.From<Byte>(ServiceGetConfig(FMachineName, Lista[0])));

  SetLength(Arr, Length(Lista));
  for I := 0 to High(Lista) do
    Arr[I] := TValue.From<Byte>(ServiceGetConfig(FMachineName, Lista[I]));

  Result := TValue.From<TArray<TValue>>(Arr);
end;

function TPGService.GetDescription( const AService: string ): TValue;
var
  Lista: TArray<string>;
  Arr: TArray<TValue>;
  I: Integer;
begin
  Lista := ResolveServiceMask(AService);
  if Length(Lista) = 0 then Exit(TValue.Empty);

  if Length(Lista) = 1 then
    Exit(TValue.From<string>(ServiceGetDescription(FMachineName, Lista[0])));

  SetLength(Arr, Length(Lista));
  for I := 0 to High(Lista) do
    Arr[I] := TValue.From<string>(ServiceGetDescription(FMachineName, Lista[I]));

  Result := TValue.From<TArray<TValue>>(Arr);
end;

function TPGService.GetState( const AService: string ): TValue;
var
  Lista: TArray<string>;
  Arr: TArray<TValue>;
  I: Integer;
begin
  Lista := ResolveServiceMask(AService);
  if Length(Lista) = 0 then Exit(TValue.Empty);

  if Length(Lista) = 1 then
    Exit(TValue.From<Byte>(ServiceGetState(FMachineName, Lista[0])));

  SetLength(Arr, Length(Lista));
  for I := 0 to High(Lista) do
    Arr[I] := TValue.From<Byte>(ServiceGetState(FMachineName, Lista[I]));

  Result := TValue.From<TArray<TValue>>(Arr);
end;

function TPGService.SetConfig( const AService: string; const AConfig: Byte ): Boolean;
var
  Lista: TArray<string>;
  NomeReal: string;
  Res: Boolean;
begin
  Result := True;
  Lista := ResolveServiceMask(AService);

  if Length(Lista) = 0 then Exit(False);

  for NomeReal in Lista do
  begin
    Res := ServiceSetConfig( FMachineName, NomeReal, AConfig );
    if not Res then Result := False;
  end;
end;

function TPGService.SetDescription( const AService, ADescription: string ): Boolean;
var
  Lista: TArray<string>;
  NomeReal: string;
  Res: Boolean;
begin
  Result := True;
  Lista := ResolveServiceMask(AService);

  if Length(Lista) = 0 then Exit(False);

  for NomeReal in Lista do
  begin
    Res := ServiceSetDescription( FMachineName, NomeReal, ADescription );
    if not Res then Result := False;
  end;
end;

function TPGService.SetState( const AService: string; const AControl: Byte ): Boolean;
var
  Lista: TArray<string>;
  NomeReal: string;
  Res: Boolean;
begin
  Result := True;
  Lista := ResolveServiceMask(AService);

  if Length(Lista) = 0 then Exit(False);

  for NomeReal in Lista do
  begin
    Res := ServiceSetState( FMachineName, NomeReal, AControl );
    if not Res then Result := False;
  end;
end;

function TPGService.WaitFor( const AService: string; const AState: Byte; const ATimeout: Cardinal ): Boolean;
var
  Start: Cardinal;
  Lista: TArray<string>;
  NomeReal: string;
  AllDone: Boolean;
begin
  Result := False;
  Lista := ResolveServiceMask(AService);

  if Length(Lista) = 0 then Exit(False);

  for NomeReal in Lista do
  begin
    if ServiceGetState( FMachineName, NomeReal ) <> AState then
    begin
      //????
    end;
  end;

  Start := GetTickCount;

  while ( GetTickCount - Start ) < ATimeout do
  begin
    AllDone := True;
    for NomeReal in Lista do
    begin
      if ServiceGetState( FMachineName, NomeReal ) <> AState then
      begin
        AllDone := False;
        Break;
      end;
    end;

    if AllDone then
    begin
      Result := True;
      Exit();
    end;

    Sleep( 100 );
  end;

  if not Result then
  begin
    TPGKernel.LogTr(pgLogError, 'ServiceTimeout', [AService], True);
  end;
end;

initialization

finalization

end.
