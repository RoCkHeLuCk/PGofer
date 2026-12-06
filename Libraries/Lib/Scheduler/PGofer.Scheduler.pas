unit PGofer.Scheduler;

interface

uses
  System.SysUtils, System.Rtti, System.IOUtils, PGofer.Core, PGofer.Classes, PGofer.Runtime;

type
  [TPGClassReg('Commands')]
  TPGScheduler = class( TPGItemClass )
  private
    FMachineName: string;
  public
    constructor Create(const AItemDad: TPGItem; const AName: string = '' ); override;
  published
    property MachineName: string read FMachineName write FMachineName;
    function Run(const ATaskMask: string): Boolean;
    function Stop(const ATaskMask: string): Boolean;
    function Delete(const ATaskMask: string): Boolean;
    function SetConfig(const ATaskMask: string; const AEnabled: Byte): Boolean;
    function GetConfig(const ATaskMask: string): TValue;
    function Exists(const ATaskPath: string): Boolean;
    function GetLastResult(const ATaskMask: string): TValue;
    function RegisterXML(const ATaskPath, AFileName: string): Boolean;
  end;

implementation

uses
  PGofer.Scheduler.Controls;

{ TPGScheduler }

constructor TPGScheduler.Create(const AItemDad: TPGItem; const AName: string);
begin
  inherited Create(AItemDad, AName);
  FMachineName := '';
end;

function TPGScheduler.Run(const ATaskMask: string): Boolean;
var
  Lista: TArray<string>;
  Tarefa: string;
begin
  Result := True;
  Lista := SchedulerResolveMask(FMachineName, ATaskMask);
  if Length(Lista) = 0 then Exit(False);

  for Tarefa in Lista do
    if not SchedulerRun(FMachineName, Tarefa) then
      Result := False;
end;

function TPGScheduler.Stop(const ATaskMask: string): Boolean;
var
  Lista: TArray<string>;
  Tarefa: string;
  Res: Boolean;
begin
  Result := True;
  Lista := SchedulerResolveMask(FMachineName, ATaskMask);
  if Length(Lista) = 0 then Exit(False);

  for Tarefa in Lista do
  begin
    Res := SchedulerStop(FMachineName, Tarefa);
    if not Res then Result := False;
  end;
end;

function TPGScheduler.SetConfig(const ATaskMask: string; const AEnabled: Byte): Boolean;
var
  Lista: TArray<string>;
  Tarefa: string;
  Res: Boolean;
begin
  Result := True;
  Lista := SchedulerResolveMask(FMachineName, ATaskMask);
  if Length(Lista) = 0 then
  begin
    TPGKernel.LogTr(pgLogWarning, 'SchedulerNoFound', [ATaskMask], True);
    Exit(False);
  end;

  for Tarefa in Lista do
  begin
    Res := SchedulerSetConfig(FMachineName, Tarefa, AEnabled = 1);
    if not Res then Result := False;
  end;
end;

function TPGScheduler.Delete(const ATaskMask: string): Boolean;
var
  Lista: TArray<string>;
  Tarefa: string;
  Res: Boolean;
begin
  Result := True;
  Lista := SchedulerResolveMask(FMachineName, ATaskMask);
  for Tarefa in Lista do
  begin
    Res := SchedulerDelete(FMachineName, Tarefa);
    if not Res then Result := False;
  end;
end;

function TPGScheduler.GetConfig(const ATaskMask: string): TValue;
var
  Lista: TArray<string>;
  Arr: TArray<TValue>;
  I: Integer;
begin
  Lista := SchedulerResolveMask(FMachineName, ATaskMask);
  if Length(Lista) = 0 then Exit(TValue.Empty);
  if Length(Lista) = 1 then Exit(TValue.From<Integer>(SchedulerGetConfig(FMachineName, Lista[0])));

  SetLength(Arr, Length(Lista));
  for I := 0 to High(Lista) do
    Arr[I] := TValue.From<Integer>(SchedulerGetConfig(FMachineName, Lista[I]));
  Result := TValue.From<TArray<TValue>>(Arr);
end;

function TPGScheduler.GetLastResult(const ATaskMask: string): TValue;
var
  Lista: TArray<string>;
  Arr: TArray<TValue>;
  I: Integer;
begin
  Lista := SchedulerResolveMask(FMachineName, ATaskMask);
  if Length(Lista) = 0 then Exit(TValue.Empty);
  if Length(Lista) = 1 then Exit(TValue.From<Integer>(SchedulerGetLastResult(FMachineName, Lista[0])));

  SetLength(Arr, Length(Lista));
  for I := 0 to High(Lista) do
    Arr[I] := TValue.From<Integer>(SchedulerGetLastResult(FMachineName, Lista[I]));
  Result := TValue.From<TArray<TValue>>(Arr);
end;

function TPGScheduler.Exists(const ATaskPath: string): Boolean;
begin
  Result := SchedulerGetConfig(FMachineName, ATaskPath) <> -1;
end;

function TPGScheduler.RegisterXML(const ATaskPath, AFileName: string): Boolean;
var
  XMLResult: string;
begin
  Result := False;
  XMLResult := SchedulerRegisterXML(FMachineName, ATaskPath, AFileName);
  if XMLResult <> '' then
    TPGKernel.LogTr(pgLogError, XMLResult, [ATaskPath, AFileName], True)
  else
    Result := True;
end;

initialization

finalization

end.
