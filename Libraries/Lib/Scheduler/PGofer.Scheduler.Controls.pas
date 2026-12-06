unit PGofer.Scheduler.Controls;

interface

uses
  System.SysUtils, System.Win.ComObj, System.Masks,
  Winapi.ActiveX, Winapi.Windows, System.Variants;

  function SchedulerResolveMask(const AMachine, AMask: string): TArray<string>;
  function SchedulerRun(const AMachine, ATaskPath: string): Boolean;
  function SchedulerStop(const AMachine, ATaskPath: string): Boolean;
  function SchedulerSetConfig(const AMachine, ATaskPath: string; const AEnabled: Boolean): Boolean;
  function SchedulerDelete(const AMachine, ATaskPath: string): Boolean;
  function SchedulerGetConfig(const AMachine, ATaskPath: string): Integer;
  function SchedulerGetLastResult(const AMachine, ATaskPath: string): Integer;
  function SchedulerRegisterXML(const AMachineName, ATaskPath, AFileName: string): String;

implementation

uses
  Winapi.ShellApi,
  PGofer.Files.Controls;


function GetTaskService(const AMachine: string): OleVariant;
begin
  Result := CreateOleObject('Schedule.Service');
  if AMachine <> '' then
    Result.Connect(AMachine, EmptyParam, EmptyParam, EmptyParam)
  else
    Result.Connect();
end;

procedure EnumerateTasks(const Folder: OleVariant; const AMask: string; var List: TArray<string>);
var
  Tasks, SubFolders, CurrentTask: OleVariant;
  I: Integer;
  TPath, UMask, UPath, TName: string;
begin
  UMask := UpperCase(AMask);
  if (UMask <> '*') and (not UMask.StartsWith('\')) and (not UMask.StartsWith('*')) then
    UMask := '*' + UMask;

  try
    Tasks := Folder.GetTasks(1);
    for I := 1 to Tasks.Count do
    begin
      try
        CurrentTask := Tasks.Item[I];
        TPath := CurrentTask.Path;
        TName := CurrentTask.Name;
        UPath := UpperCase(TPath);

        if (UMask = '*') or MatchesMask(UPath, UMask) or MatchesMask(UpperCase(TName), UMask) then
        begin
          SetLength(List, Length(List) + 1);
          List[High(List)] := TPath;
        end;
      except
        continue;
      end;
    end;
  except
  end;

  try
    SubFolders := Folder.GetFolders(0);
    for I := 1 to SubFolders.Count do
    begin
      try
        EnumerateTasks(SubFolders.Item[I], AMask, List);
      except
        continue;
      end;
    end;
  except
  end;
end;

function SchedulerResolveMask(const AMachine, AMask: string): TArray<string>;
var
  Service, RootFolder: OleVariant;
  ComInit: HRESULT;
begin
  SetLength(Result, 0);
  ComInit := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Service := GetTaskService(AMachine);
      RootFolder := Service.GetFolder('\');
      EnumerateTasks(RootFolder, AMask, Result);
    except
    end;
  finally
    if Succeeded(ComInit) then CoUninitialize;
  end;
end;

function SchedulerRun(const AMachine, ATaskPath: string): Boolean;
var
  Service: OleVariant;
  ComInit: HRESULT;
begin
  Result := False;
  ComInit := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Service := GetTaskService(AMachine);
      Service.GetFolder('\').GetTask(ATaskPath).Run(0);
      Result := True;
    except
    end;
  finally
    if Succeeded(ComInit) then CoUninitialize;
  end;
end;

function SchedulerStop(const AMachine, ATaskPath: string): Boolean;
var
  Service: OleVariant;
  ComInit: HRESULT;
begin
  Result := False;
  ComInit := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Service := GetTaskService(AMachine);
      Service.GetFolder('\').GetTask(ATaskPath).Stop(0);
      Result := True;
    except
    end;
  finally
    if Succeeded(ComInit) then CoUninitialize;
  end;
end;

function SchedulerSetConfig(const AMachine, ATaskPath: string; const AEnabled: Boolean): Boolean;
var
  Service: OleVariant;
  ComInit: HRESULT;
begin
  Result := False;
  ComInit := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Service := GetTaskService(AMachine);
      Service.GetFolder('\').GetTask(ATaskPath).Enabled := AEnabled;
      Result := True;
    except
    end;
  finally
    if Succeeded(ComInit) then CoUninitialize;
  end;
end;

function SchedulerDelete(const AMachine, ATaskPath: string): Boolean;
var
  Service: OleVariant;
  Path, Name: string;
  LPos: Integer;
  ComInit: HRESULT;
begin
  Result := False;
  ComInit := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Service := GetTaskService(AMachine);
      LPos := LastDelimiter('\', ATaskPath);
      if LPos > 0 then
      begin
        Path := Copy(ATaskPath, 1, LPos - 1);
        Name := Copy(ATaskPath, LPos + 1, MaxInt);
        if Path = '' then Path := '\';
        Service.GetFolder(Path).DeleteTask(Name, 0);
      end
      else
        Service.GetFolder('\').DeleteTask(ATaskPath, 0);
      Result := True;
    except
    end;
  finally
    if Succeeded(ComInit) then CoUninitialize;
  end;
end;

function SchedulerGetConfig(const AMachine, ATaskPath: string): Integer;
var
  ComInit: HRESULT;
begin
  Result := -1;
  ComInit := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Result := GetTaskService(AMachine).GetFolder('\').GetTask(ATaskPath).State;
    except
    end;
  finally
    if Succeeded(ComInit) then CoUninitialize;
  end;
end;

function SchedulerGetLastResult(const AMachine, ATaskPath: string): Integer;
var
  ComInit: HRESULT;
begin
  Result := -1;
  ComInit := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Result := GetTaskService(AMachine).GetFolder('\').GetTask(ATaskPath).LastTaskResult;
    except
    end;
  finally
    if Succeeded(ComInit) then CoUninitialize;
  end;
end;

function SchedulerRegisterXML(const AMachineName, ATaskPath, AFileName: string): String;
var
  SEInfo: TShellExecuteInfo;
  ExitCode: DWORD;
  LParameters: string;
  LTaskPath: string;
begin
  Result := '';

  if (not FileExistsEx(AFileName)) then
    Exit('SchedulerXMLNoFound');

  LTaskPath := ATaskPath;
  if (LTaskPath <> '') and (LTaskPath[1] <> '\') then
    LTaskPath := '\' + LTaskPath;

  {
    Monta os parâmetros para o schtasks.exe:
    /Create -> Criar nova tarefa
    /TN     -> Nome da tarefa (Task Name)
    /XML    -> Caminho do arquivo XML
    /F      -> Força a criação (sobrescreve se já existir)
  }
  LParameters := Format('/Create /TN "%s" /XML "%s" /F', [LTaskPath, AFileName]);

  // Se houver uma máquina remota definida no componente
  if AMachineName <> '' then
    LParameters := '/S ' + AMachineName + ' ' + LParameters;

  FillChar(SEInfo, SizeOf(SEInfo), 0);
  SEInfo.cbSize := SizeOf(TShellExecuteInfo);
  SEInfo.fMask := SEE_MASK_NOCLOSEPROCESS;
  SEInfo.Wnd := 0;
  SEInfo.lpVerb := 'runas'; // Executa como admin
  SEInfo.lpFile := 'schtasks.exe';
  SEInfo.lpParameters := PChar(LParameters);
  SEInfo.nShow := SW_HIDE; // Oculta a janela preta do CMD

  if ShellExecuteEx(@SEInfo) then
  begin
    try
      // Espera o schtasks terminar a importação
      WaitForSingleObject(SEInfo.hProcess, INFINITE);
      GetExitCodeProcess(SEInfo.hProcess, ExitCode);

      if ExitCode <> 0 then
        Result := 'SchedulerXMLNoWorking';

    finally
      CloseHandle(SEInfo.hProcess);
    end;
  end
  else
    Result := 'SchedulerXMLNoWorking';
end;

end.
