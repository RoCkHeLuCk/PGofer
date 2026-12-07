unit PGofer.Core;

interface

uses
  System.Classes, System.SyncObjs,
  System.Generics.Collections, System.Rtti, System.JSON;

const
  LOW_STRING = low( string );

type
  TPGLogType = ( pgLogInherit, pgLogInfo, pgLogOk, pgLogWarning, pgLogDebug, pgLogError);
  TPGLogFilter = set of TPGLogType;
  TPGLogNotify = procedure(const AValue: string; const AShow: Boolean) of object;

  IPGContext = interface
    ['{8A2B3C4D-5E6F-4A1B-BCDE-F1234567890A}']
    function GetContextName: string;
    function GetContextCoordinates: string;
    function GetContextFilter: TPGLogFilter;
    procedure SetError();
  end;

  TPGKernel = class
  private
    class var FFinalized: Boolean;

    //RTTI
    class var FRttiContext: TRttiContext;

    //Environments
    class var FPGoferPath: String;
    class var FDataPath: String;
    class var FIconPath: String;

    //Format
    class var FReplyFormat: String;
    class var FReplyPrefix: Boolean;
    class var FLoopLimit: Cardinal;
    class var FReportMemoryLeaks: Boolean;

    //LOG
    type TLogBuffer = record
      Msg: string;
      IsNewLine: Boolean;
      IsShow: Boolean;
    end;
    class var FLogFilter: TPGLogFilter;
    class var FLogBuffer: TQueue<TLogBuffer>;
    class var FLogNotify: TPGLogNotify;
    class var FLogFlush: Boolean;
    class var FLogLock: TCriticalSection;
    class var FLogScoops: array[TPGLogType] of TJSONObject;

    class function GetLogScoop(const ALogType: TPGLogType; out ATypeName: string): TJSONObject; static;
    class procedure LogFlush(); static;
    class procedure LogSetNotify(AValue: TPGLogNotify); static;
    class procedure LogLocked(); static;
    class procedure LogUnlocked(); static;

    //Language
    class var FLanguageJSON: TJSONObject;
    class var FLanguageName: String;
    class procedure LanguageSetFileName(const AFileName: String);
  public
    //RTTI
    class property RttiContext: TRttiContext read FRttiContext;

    //Environments
    class property Finalized: Boolean read FFinalized;
    class property PGoferPath: String read FPGoferPath;
    class property DataPath: String read FDataPath;
    class property IconPath: String read FIconPath;
    class property LanguageName: String read FLanguageName;
    class property LoopLimit: Cardinal read FLoopLimit write FLoopLimit;
    class property ReplyFormat: String read FReplyFormat write FReplyFormat;
    class property ReplyPrefix: Boolean read FReplyPrefix write FReplyPrefix;
    class property ReportMemoryLeaks: Boolean read FReportMemoryLeaks write FReportMemoryLeaks;

    // Gestão de Erros Windows (WinAPI/HRESULT)
    class procedure ClearWinCode(); static;
    class procedure SetWinCode(const ACode: Cardinal); static;
    class function GetWinCode(): Cardinal; static;
    class function LastWinMessage(): string; static;

    //LogSend
    class property LogFilter: TPGLogFilter read FLogFilter write FLogFilter;
    class property LogNotify: TPGLogNotify read FLogNotify write LogSetNotify;

    class procedure Log(
            const AValue: string;
            const ANewLine: Boolean = True;
            const AShow: Boolean = True
          ); static;
    class procedure LogRaw(
            const ALogType: TPGLogType;
            const AMsg: string;
            const ANewLine: Boolean = True
          ); static;
    class procedure LogTr(
            const ALogType: TPGLogType;
            const AKey: string;
            const AArgs: array of const;
            const ANewLine: Boolean
          ); static;

    //Translate
    class function LanguageGetPath(
            const APath: string;
            const ANode: TJSONValue = nil
          ): TJSONValue; static;
    class function Translate(
            const AValue: string;
            const ANode: TJSONValue = nil
          ): string; overload; static;
    class function Translate(
            const AKey: string;
            const AArgs: array of const;
            const ANode: TJSONValue = nil
          ): string; overload; static;

    //Standards
    class function IfThen<T>(const ACondition: Boolean; const ATrue, AFalse: T): T; static; inline;
  end;

  TPGClassRegAttribute = class(TCustomAttribute)
  private
    FPath: string;
    FName: string;
  public
    constructor Create(const APath: string; const AName: string = '');
    property Path: string read FPath;
    property Name: string read FName;
  end;

  procedure Initialize();
  procedure BeforeFinalize();
  procedure Finalize();

  procedure RunInMainThread(AMethod: TThreadMethod; Sync:Boolean = True); overload;
  procedure RunInMainThread(AProc: TThreadProcedure; Sync:Boolean = True); overload;

  function ValueToInt64(const AValue: TValue): Int64;
  function ValueToExtended(const AValue: TValue): Extended;
  function ValueToBoolean(const AValue: TValue): Boolean;
  function ValueToString(const AValue: TValue): string;
  function FormatCalculatorResult(const AValue: TValue): string;
  function ValueAdd(const AV1, AV2: TValue): TValue;
  function ValueAlign(const AValue: TValue; ATargetType: TRttiType): TValue;

threadvar
  CurrentContext: IPGContext;
  LastWinCode: Cardinal;

implementation

uses
  System.SysUtils, System.IOUtils, System.TypInfo, System.JSON.Readers,
  Winapi.Windows,
  PGofer.Files.Controls;

procedure Initialize();
var
  LLanguageFile: String;
begin
  TPGKernel.FFinalized := False;
  System.SysUtils.FormatSettings.DecimalSeparator := '.';

  //Var
  TPGKernel.FLogLock := TCriticalSection.Create();
  TPGKernel.FRttiContext := TRttiContext.Create;
  TPGKernel.FPGoferPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  TPGKernel.FReportMemoryLeaks := False;
  TPGKernel.FLoopLimit := 1000000;
  TPGKernel.FReplyFormat := '';
  TPGKernel.FReplyPrefix := False;

  //Log
  TPGKernel.FLogFilter := [pgLogInfo, pgLogOk, pgLogWarning, pgLogDebug, pgLogError];
  TPGKernel.FLogBuffer := TQueue<TPGKernel.TLogBuffer>.Create;
  TPGKernel.FLogFlush := False;
  TPGKernel.FLogNotify := nil;

  //Data Folder
  if (not FindCmdLineSwitch('Data', TPGKernel.FDataPath, True)) then
    TPGKernel.FDataPath := TPGKernel.FPGoferPath + 'Data\';

  if not DirectoryExistsEx(TPGKernel.FDataPath) then
     MkDir(TPGKernel.FDataPath);

  //Icons Folder
  {$IFDEF DEBUG}
    TPGKernel.FIconPath := TPGKernel.FPGoferPath + '..\..\..\..\Documents\Imagens\Icons\';
  {$ELSE}
    if (not FindCmdLineSwitch('Icons', TPGKernel.FIconPath, True)) then
      TPGKernel.FIconPath := TPGKernel.FPGoferPath + 'Icons\';
  {$ENDIF}

  //translate
  TPGKernel.FLanguageJSON := nil;
  {$IFDEF DEBUG}
    LLanguageFile := TPGKernel.FPGoferPath + '..\..\..\..\Documents\Languages\Language.json';
  {$ELSE}
    if (not FindCmdLineSwitch('Language', LLanguageFile, True)) then
      LLanguageFile := TPGKernel.FPGoferPath + 'Language.json';
  {$ENDIF}
  TPGKernel.LanguageSetFileName( LLanguageFile );
end;

procedure BeforeFinalize();
begin
  TPGKernel.FFinalized := True;
end;

procedure Finalize();
var
  LType: TPGLogType;
begin
  for LType := Low(TPGLogType) to High(TPGLogType) do
    TPGKernel.FLogScoops[LType] := nil;
  TPGKernel.FLogFilter := [];

  TPGKernel.FLogFlush := False;
  TPGKernel.FLogNotify := nil;
  TPGKernel.FLogBuffer.Free;
  TPGKernel.FLogBuffer := nil;
  TPGKernel.FLogLock.Free;
  TPGKernel.FLogLock := nil;
  TPGKernel.FLanguageJSON.Free;
  TPGKernel.FLanguageJSON := nil;
  TPGKernel.FRttiContext.Free;
  TPGKernel.FRttiContext := Default(TRttiContext);
end;

{ TPGKernel }

class procedure TPGKernel.ClearWinCode();
begin
  LastWinCode := 0;
end;

class procedure TPGKernel.SetWinCode(const ACode: Cardinal);
begin
  LastWinCode := ACode;
end;

class function TPGKernel.GetWinCode(): Cardinal;
begin
  Result := LastWinCode;
end;

class function TPGKernel.LastWinMessage(): string;
begin
  if LastWinCode = 0 then Result := ''
  else Result := System.SysUtils.SysErrorMessage(LastWinCode);
end;

class procedure TPGKernel.LogLocked;
begin
  if TPGKernel.FFinalized
  or (not Assigned(TPGKernel.FLogLock)) then
    Exit;

  TPGKernel.FLogLock.Acquire;
end;

class procedure TPGKernel.LogUnlocked;
begin
  if TPGKernel.FFinalized
  or (not Assigned(TPGKernel.FLogLock)) then
    Exit;

  TPGKernel.FLogLock.Release;
end;

class procedure TPGKernel.LogFlush();
var
  LBatchText: TStringBuilder;
  LItem: TLogBuffer;
  LCount: Integer;
begin
  if TPGKernel.FFinalized or (not Assigned(FLogNotify)) or
     (not Assigned(FLogLock)) then
  begin
    TPGKernel.FLogFlush := False;
    Exit;
  end;

  LBatchText := TStringBuilder.Create;
  try
    TPGKernel.LogLocked;
    try
      LCount := 0;
      while (TPGKernel.FLogBuffer.Count > 0) and (LCount < 100) do
      begin
        LItem := TPGKernel.FLogBuffer.Dequeue;
        if LItem.IsShow then
        begin
          LBatchText.Append(LItem.Msg);
          if LItem.IsNewLine then
            LBatchText.AppendLine;
        end;
        Inc(LCount);
      end;

      if TPGKernel.FLogBuffer.Count > 0 then
        TThread.Queue(nil, LogFlush)
      else
        TPGKernel.FLogFlush := False;
    finally
      TPGKernel.LogUnlocked;
    end;

    if (LBatchText.Length > 0) then
      TPGKernel.FLogNotify(LBatchText.ToString, True);

  finally
    LBatchText.Free;
  end;
end;

class procedure TPGKernel.LogSetNotify(AValue: TPGLogNotify);
begin
  if TPGKernel.FFinalized
  or (not Assigned(TPGKernel.FLogLock)) then
  begin
    TPGKernel.FLogNotify := AValue;
    Exit;
  end;

  TPGKernel.LogLocked;
  try
    TPGKernel.FLogNotify := AValue;
    if Assigned(TPGKernel.FLogNotify) and (TPGKernel.FLogBuffer.Count > 0) then
    begin
      if not TPGKernel.FLogFlush then
      begin
        TPGKernel.FLogFlush := True;
        RunInMainThread(LogFlush, False);
      end;
    end;
  finally
    TPGKernel.LogUnlocked;
  end;
end;

class function TPGKernel.GetLogScoop(const ALogType: TPGLogType; out ATypeName: string): TJSONObject;
var
  LJSON: TJSONValue;
begin
  ATypeName := GetEnumName(TypeInfo(TPGLogType), Ord(ALogType)).Substring(5);
  if Assigned(TPGKernel.FLogScoops[ALogType]) then
    Exit(TPGKernel.FLogScoops[ALogType]);

  LJSON := TPGKernel.LanguageGetPath(ATypeName, nil);
  if Assigned(LJSON) and (LJSON is TJSONObject) then
    FLogScoops[ALogType] := TJSONObject(LJSON)
  else
    FLogScoops[ALogType] := nil;

  Result := FLogScoops[ALogType];
end;

class procedure TPGKernel.Log(const AValue: string; const ANewLine, AShow: Boolean);
var
  LItem: TLogBuffer;
begin
  if TPGKernel.FFinalized
  or (not Assigned(TPGKernel.FLogLock))
  or (not Assigned(TPGKernel.FLogBuffer)) then
    Exit;

  LItem.Msg := AValue;
  LItem.IsNewLine := ANewLine;
  LItem.IsShow := AShow;

  TPGKernel.LogLocked;
  try
    TPGKernel.FLogBuffer.Enqueue(LItem);
    if not TPGKernel.FLogFlush then
    begin
      TPGKernel.FLogFlush := True;
      RunInMainThread(TPGKernel.LogFlush, False);
    end;
  finally
    TPGKernel.LogUnlocked;
  end;
end;

class procedure TPGKernel.LogRaw(
        const ALogType: TPGLogType;
        const AMsg: string;
        const ANewLine: Boolean
      );
var
  LPrefix, LTypeName: string;
  LFilter: TPGLogFilter;
  LShow: Boolean;
begin
  // Calculo do Filtro
  if Assigned(CurrentContext) then
    LFilter := CurrentContext.GetContextFilter
  else
    LFilter := [pgLogInherit];

  if pgLogInherit in LFilter then
    LFilter := TPGKernel.LogFilter;

  LShow := (ALogType in LFilter);
  LTypeName := GetEnumName(TypeInfo(TPGLogType), Ord(ALogType)).Substring(5);

  //Formatação
  if Assigned(CurrentContext) then
  begin
    LPrefix := Format('{%s} %s [%s]: ', [
      LTypeName,
      CurrentContext.GetContextName,
      CurrentContext.GetContextCoordinates
    ]);
    if ALogType = pgLogError then
       CurrentContext.SetError();
  end else begin
    LPrefix := Format('{%s} System: ', [LTypeName]);
  end;

  TPGKernel.Log(LPrefix + AMsg, ANewLine, LShow);
end;

class procedure TPGKernel.LogTr(
        const ALogType: TPGLogType;
        const AKey: string;
        const AArgs: array of const;
        const ANewLine: Boolean
      );
var
  LMsg, LTypeName: string;
  LScoop: TJSONObject;
begin
  // Tradução
  LScoop := TPGKernel.GetLogScoop(ALogType, LTypeName);
  LMsg := TPGKernel.Translate(AKey, AArgs, LScoop);
  TPGKernel.LogRaw(ALogType, LMsg, ANewLine);
end;

class procedure TPGKernel.LanguageSetFileName(const AFileName: String);
var
  LJSONValue: TJSONValue;
  LContent: string;
  LType: TPGLogType;
begin
  if TPGKernel.FFinalized then
    Exit;

  for LType := Low(TPGLogType) to High(TPGLogType) do
    TPGKernel.FLogScoops[LType] := nil;

  if Assigned(TPGKernel.FLanguageJSON) then
  begin
     TPGKernel.FLanguageJSON.Free;
     TPGKernel.FLanguageJSON := nil;
     TPGKernel.FLanguageName := '';
  end;

  if (not FileExistsEx(AFileName)) then
  begin
    TPGKernel.LogTr(pgLogError, 'Language File missing "%s".',[AFileName], True);
    Exit;
  end;

  LContent := TFile.ReadAllText(AFileName, TEncoding.UTF8).Trim;
  if LContent = '' then
  begin
    TPGKernel.LogTr(pgLogError, 'Language File Empty "%s".',[AFileName], True);
    Exit;
  end;

  LJSONValue := TJSONObject.ParseJSONValue(LContent);
  if Assigned(LJSONValue) and (LJSONValue is TJSONObject) then
  begin
    TPGKernel.FLanguageJSON := TJSONObject(LJSONValue);
    if TPGKernel.FLanguageJSON.TryGetValue('Language',LJSONValue)
    and Assigned(LJSONValue)
    and (LJSONValue is TJSONObject)
    and TJSONObject(LJSONValue).TryGetValue('Name',LJSONValue)
    and Assigned(LJSONValue) then
    begin
      TPGKernel.FLanguageName := LJSONValue.Value;
      Exit;
    end;
  end;

  if Assigned(LJSONValue) then
    LJSONValue.Free;

  TPGKernel.LogTr( pgLogError, 'Language File JSON Format Invalid "%s"', [AFileName], True);
end;

class function TPGKernel.LanguageGetPath(
        const APath: string;
        const ANode: TJSONValue = nil
      ): TJSONValue;
var
  LParts: TArray<string>;
  LValue: string;
begin
  if TPGKernel.FFinalized
  or (not Assigned(TPGKernel.FLanguageJSON)) then
    Exit(nil);

  if Assigned(ANode) then
    Result := ANode
  else
    Result := TPGKernel.FLanguageJSON;

  if APath = '' then
    Exit;
  LParts := APath.Split(['.']);

  for LValue in LParts do
  begin
    if (Result is TJSONObject) then
      Result := TJSONObject(Result).Values[LValue]
    else
      Exit(nil);
  end;
end;

class function TPGKernel.Translate(
        const AValue: string;
        const ANode: TJSONValue = nil
      ): string;
var
  LNode: TJSONValue;
begin
  if TPGKernel.FFinalized
  or (not Assigned(TPGKernel.FLanguageJSON)) then
    Exit(AValue);

  LNode := TPGKernel.LanguageGetPath(AValue, ANode);
  if (not Assigned(LNode)) then
    Exit(AValue);

  if LNode is TJSONObject then
    TJSONObject(LNode).TryGetValue('', Result)
  else
    Result := LNode.Value;
end;

class function TPGKernel.Translate(
        const AKey: string;
        const AArgs: array of const;
        const ANode: TJSONValue = nil
      ): string;
var
  LNode: TJSONValue;
begin
  Result := '';
  if TPGKernel.FFinalized then
    Exit('');

  if Assigned(TPGKernel.FLanguageJSON) then
  begin
    LNode := TPGKernel.LanguageGetPath(AKey, ANode);
    if Assigned(LNode) then
    begin
      if LNode is TJSONObject then
        TJSONObject(LNode).TryGetValue('', Result)
      else
        Result := LNode.Value;
    end;
  end;

  if Result = '' then
    Result := AKey;

  if Length(AArgs) > 0 then
  begin
    try
      Result := Format(Result, AArgs);
    except
      TPGKernel.LogTr(pgLogError, 'Format', [AKey], True);
      //TPGKernel.Log('{Error} System.Format error on key "' + AKey + '"', True, True);
    end;
  end;
end;

class function TPGKernel.IfThen<T>(const ACondition: Boolean; const ATrue, AFalse: T): T;
begin
  if ACondition then
    Result := ATrue
  else
    Result := AFalse;
end;

{ TPGClassRegAttribute }

constructor TPGClassRegAttribute.Create(const APath: string; const AName: string);
begin
  FPath := APath;
  FName := AName;
end;

{ RunInMainThread }

procedure RunInMainThread(AMethod: TThreadMethod; Sync:Boolean = True);
begin
  if GetCurrentThreadId = MainThreadID then
    AMethod()
  else begin
    if Sync then
      TThread.Synchronize(nil, AMethod)
    else
      TThread.Queue(nil, AMethod);
  end;
end;

procedure RunInMainThread(AProc: TThreadProcedure; Sync:Boolean = True);
begin
  if GetCurrentThreadId = MainThreadID then
    AProc()
  else begin
    if Sync then
      TThread.Synchronize(nil, AProc)
    else
      TThread.Queue(nil, AProc);
  end;
end;

function ValueUnbox(const AValue: TValue): TValue;
begin
  Result := AValue;
  if (AValue.Kind = tkRecord) and (AValue.TypeInfo = TypeInfo(TValue)) then
    Result := AValue.AsType<TValue>;
end;

function ValueToExtended(const AValue: TValue): Extended;
var
  LValue: TValue;
begin
  LValue := ValueUnbox(AValue);
  if LValue.IsEmpty then Exit(0);

  if LValue.IsType<Extended> or LValue.IsType<Double> or LValue.IsType<Single> then
    Exit(LValue.AsExtended);

  if LValue.IsType<Int64> or LValue.IsType<Integer> then
    Exit(LValue.AsExtended);

  if AValue.IsType<Boolean> then
    Exit(TPGKernel.IfThen<Extended>(AValue.AsBoolean, 1, 0));

  Result := StrToFloatDef(LValue.ToString, 0, FormatSettings);
end;

function ValueToInt64(const AValue: TValue): Int64;
begin
  Result := Trunc(ValueToExtended(AValue));
end;

function ValueToBoolean(const AValue: TValue): Boolean;
begin
  Result := ValueToExtended(AValue) <> 0;
end;

function ValueToString(const AValue: TValue): string;
var
  LArray: TArray<TValue>;
  I: Integer;
  LV: TValue;
begin
  // 1. Remove embalagem dupla se existir
  LV := ValueUnbox(AValue);

  if LV.IsEmpty then Exit('');

  case LV.Kind of
    tkString, tkLString, tkWString, tkUString, tkChar:
      Result := LV.AsString;

    tkInteger, tkInt64, tkFloat:
      Result := LV.ToString;

    tkEnumeration:
    begin
      if LV.TypeInfo = TypeInfo(Boolean) then
        Result := TPGKernel.IfThen<string>(LV.AsBoolean, 'True', 'False')
      else
        Result := LV.ToString;
    end;

    tkArray, tkDynArray:
    begin
      if LV.IsType<TArray<TValue>> then
      begin
        LArray := LV.AsType<TArray<TValue>>;
        Result := '[';
        for I := 0 to High(LArray) do
        begin
          Result := Result + ValueToString(LArray[I]);
          if I < High(LArray) then Result := Result + ', ';
        end;
        Result := Result + ']';
      end else Result := '(array)';
    end;
  else
    Result := LV.ToString;
  end;
end;

{ Função auxiliar para o Modo Calculadora (=) }
function FormatCalculatorResult(const AValue: TValue): string;
var
  LNum: Extended;
begin
  if AValue.IsType<Extended> or AValue.IsType<Double> or AValue.IsType<Single> then
  begin
    LNum := AValue.AsExtended;
    // Usa o ReplyFormat do Kernel (ex: '0.00')
    if TPGKernel.ReplyFormat <> '' then
      Result := FormatFloat(TPGKernel.ReplyFormat, LNum)
    else
      Result := FloatToStr(LNum, FormatSettings);
  end
  else
    Result := ValueToString(AValue);

  // Adiciona o prefixo se estiver ativo (ex: "Result: ")
  if TPGKernel.ReplyPrefix then
    Result := TPGKernel.Translate('Reply_Prefix') + ' ' + Result;
end;

function ValueAdd(const AV1, AV2: TValue): TValue;
var
  LS1, LS2: string;
  LN1, LN2: Extended;
begin
  // 1. TENTA SER MATEMÁTICO:
  // Se os dois forem números (físicos ou strings numéricas), soma.
  LS1 := ValueToString(AV1);
  LS2 := ValueToString(AV2);

  if TryStrToFloat(LS1, LN1, FormatSettings) and
     TryStrToFloat(LS2, LN2, FormatSettings) then
  begin
    Result := LN1 + LN2;
  end else begin
    // 2. CASO CONTRÁRIO, CONCATENA (Resgate do texto original)
    Result := LS1 + LS2;
  end;
end;

function ValueAlign(const AValue: TValue; ATargetType: TRttiType): TValue;
begin
  if (ATargetType = nil) or AValue.IsEmpty then Exit(AValue);

  // 1. Se o alvo já é um TValue, passa o que temos (Unboxed)
  if ATargetType.Handle = TypeInfo(TValue) then
    Exit(ValueUnbox(AValue));

  // 2. Se os tipos já forem idênticos, não processa nada (ganha performance)
  if AValue.TypeInfo = ATargetType.Handle then
    Exit(AValue);

  // 3. Alinhamento por tipo físico exato
  case ATargetType.TypeKind of
    tkInteger: // Propriedades 32-bit (maioria da VCL)
      Result := TValue.From<Integer>(Integer(ValueToInt64(AValue)));

    tkInt64:   // Propriedades 64-bit
      Result := TValue.From<Int64>(ValueToInt64(AValue));

    tkFloat:   // Ponto flutuante (Single, Double, Extended, Currency)
    begin
      if ATargetType.Handle = TypeInfo(Single) then
        Result := TValue.From<Single>(Single(ValueToExtended(AValue)))
      else if ATargetType.Handle = TypeInfo(Double) then
        Result := TValue.From<Double>(Double(ValueToExtended(AValue)))
      else if ATargetType.Handle = TypeInfo(Currency) then
        Result := TValue.From<Currency>(ValueToExtended(AValue))
      else
        Result := TValue.From<Extended>(ValueToExtended(AValue));
    end;

    tkUString, tkString, tkWString, tkLString:
      Result := TValue.From<string>(ValueToString(AValue));

    tkEnumeration:
    begin
      if ATargetType.Handle = TypeInfo(Boolean) then
        Result := TValue.From<Boolean>(ValueToBoolean(AValue))
      else
        Result := TValue.FromOrdinal(ATargetType.Handle, ValueToInt64(AValue));
    end;
  else
    Result := AValue;
  end;
end;

initialization

finalization

end.
