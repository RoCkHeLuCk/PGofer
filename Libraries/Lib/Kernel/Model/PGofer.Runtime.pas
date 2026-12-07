unit PGofer.Runtime;

interface

uses
  System.Generics.Collections, System.Rtti, System.SysUtils, System.JSON,
  Vcl.Forms,
  PGofer.Core, PGofer.Classes, PGofer.Sintatico, PGofer.Item.Frame;

type
  TPGItemClassType = class of TPGItemClass;
  TPGItemFrameClass = class of TPGItemFrame;

  TPGItemExecute = class(TPGItem)
  private
    FFrame: TFrame;
  protected
    class function GetFrameClass(): TPGItemFrameClass; virtual;
  public
    constructor Create(const AItemDad: TPGItem; const AName: string = ''); override;
    destructor Destroy(); override;
    procedure Execute(const AGrammar: TPGGrammar); virtual; abstract;
    procedure BeforeAccess(); virtual;
    procedure UpdateNode(); override;
    procedure Frame(const AParent: TObject);
  end;

  TPGItemClass = class(TPGItemExecute)
  private
    FDefaultAction: TRttiMethod;
    FRttiLoaded: Boolean;
    class var FJSONClass: TJSONObject;
  protected
    class function GetClassArgsMap(const AClass: TClass): TArray<TRttiProperty>;
    class function ExecuteRttiMethod(const AGrammar: TPGGrammar; const AMethod: TRttiMethod; const ATarget: TValue): Boolean;
    class function GetMethodSignature(const AMethod: TRttiMethod; const ACustomName: string = ''): string;

    function RttiSyncChildren(const AHaveChildren:Boolean): Boolean; virtual;
    procedure RttiCreateDefaultAction; virtual;
    procedure ExecuteMember(const AGrammar: TPGGrammar);
    procedure ExecuteDefault(const AGrammar: TPGGrammar); virtual;
    function GetAbout: string; override;
  public
    class procedure AutoRegister(const AAttr: TPGClassRegAttribute); virtual;
    class function JSONTryValue(const AName: String; out AText: String; const AClassKey: string = ''): Boolean;

    constructor Create(const AItemDad: TPGItem; const AName: string = ''); override;
    destructor Destroy(); override;
    procedure Execute(const AGrammar: TPGGrammar); override;
    procedure BeforeAccess; override;
  end;

  TPGItemMember = class(TPGItemExecute)
  protected
    FMember: TRttiMember;
    FTarget: TValue;
    function JSONTryValue(const AName: String; out AText: String): Boolean;
  public
    constructor Create(const AItemDad: TPGItem; const AMember: TRttiMember; const ATargetClass: TClass = nil); reintroduce; virtual;
    destructor Destroy(); override;
  end;

  TPGItemProperty = class(TPGItemMember)
  private
    function GetValue: TValue;
    procedure SetValue(const Value: TValue);
  protected
    function GetAbout: string; override;
    class function GetFrameClass(): TPGItemFrameClass; override;
  public
    class function ClassNameEx(): string; override;
    constructor Create(const AItemDad: TPGItem; const AMember: TRttiMember; const ATargetClass: TClass = nil); override;
    procedure Execute(const AGrammar: TPGGrammar); override;
    property Value: TValue read GetValue write SetValue;
  end;

  TPGItemMethod = class(TPGItemMember)
  protected
    function GetAbout: string; override;
  public
    class function ClassNameEx(): string; override;
    procedure Execute(const AGrammar: TPGGrammar); override;
  end;

  TPGFolderClass = class of TPGFolder;
  TPGFolder = class(TPGItemClass)
  private
  protected
    function GetMaxOverlayFlag(): TPGItemFlag; override;
  public
    class function FindPath(const APath: string; const AFolderCreate: Boolean;
          const ATargetRoot: TPGItem; const AFolderClass: TPGFolderClass): TPGItem;
    constructor Create(const AItemDad: TPGItem; const AName: string = ''); override;
    procedure ExecuteAction(const AExpanded: Boolean = True; const ALocked: Boolean = False);
  published
    property _Expanded: Boolean read GetExpanded write SetExpanded;
  end;

  procedure Initialize();
  procedure Finalize();
  procedure DiscoverAndRegisterClasses();

  { Funções Globais de Execução }
  procedure ScriptExec(const AName, AScript: string; const ANivel: TPGItem = nil; const AWaitFor: Boolean = False);
  function FileScriptExec(const AFileName: string; const AWait: Boolean): Boolean;

implementation

uses
  System.Classes, System.TypInfo,
  PGofer.Lexico, PGofer.Sintatico.Controls,
  PGofer.Properties.Frame;

procedure Initialize();
begin
  TPGItemClass.FJSONClass := nil;
  DiscoverAndRegisterClasses();
end;

procedure Finalize();
begin
  TPGItemClass.FJSONClass := nil;
  {$IFDEF DEBUG}
  {$ENDIF}
end;

procedure DiscoverAndRegisterClasses();
var
  LType: TRttiType;
  LAttr: TCustomAttribute;
begin
  for LType in TPGKernel.RttiContext.GetTypes do
    if LType.IsInstance and LType.AsInstance.MetaclassType.InheritsFrom(TPGItemClass) then
      for LAttr in LType.GetAttributes do
        if LAttr is TPGClassRegAttribute then
          TPGItemClassType(LType.AsInstance.MetaclassType)
            .AutoRegister(TPGClassRegAttribute(LAttr));
end;

{ TPGItemExecute }

class function TPGItemExecute.GetFrameClass(): TPGItemFrameClass;
begin
  Result := TPGItemFrame;
end;

constructor TPGItemExecute.Create(const AItemDad: TPGItem; const AName: string);
begin
  inherited Create(AItemDad, AName);
  FFrame := nil;
end;

destructor TPGItemExecute.Destroy();
begin
  FFrame := nil;
  inherited Destroy();
end;

procedure TPGItemExecute.UpdateNode();
begin
  inherited UpdateNode();
  if Assigned(FFrame) then
    TPGItemFrame(FFrame).SyncData;
end;

procedure TPGItemExecute.BeforeAccess();
begin
  if Self.Count = 0 then
     Self.HasChildren := False;
end;

procedure TPGItemExecute.Frame(const AParent: TObject);
begin
  if Assigned(AParent) then
    FFrame := Self.GetFrameClass.Create(Self, AParent)
  else
    FFrame := nil;
end;

{ TPGItemClass }

class procedure TPGItemClass.AutoRegister(const AAttr: TPGClassRegAttribute);
var
  LTargetFolder: TPGItem;
  LClassName: string;
begin
  // 1. Resolve o nome
  if (AAttr.Name <> '') then
    LClassName := AAttr.Name
  else
    LClassName := Self.ClassNameEx;

  // 2. Resolve a pasta
  LTargetFolder := TPGFolder.FindPath(AAttr.Path, True, GlobalCollection, TPGFolder);

  // 3. Cria
  if Assigned(LTargetFolder) then
    Self.Create(LTargetFolder, LClassName);
end;

class function TPGItemClass.ExecuteRttiMethod(const AGrammar: TPGGrammar; const AMethod: TRttiMethod; const ATarget: TValue): Boolean;
var
  LParams: TArray<TRttiParameter>;
  LValues: array of TValue;
  LCount, LIndex: Integer;
  LResult: TValue;
  LFullScope: string;
begin
  Result := False;
  if not Assigned(AMethod) then Exit;

  LParams := AMethod.GetParameters;
  SetLength(LValues, Length(LParams));
  LCount := ReadParameters(AGrammar, 0, Length(LParams));

  if not AGrammar.HasError then
  begin
    if ATarget.IsObject and (pgfDisabled in TPGItem(ATarget.AsObject).Flags) then
    begin
      for LIndex := 0 to LCount - 1 do AGrammar.Stack.Pop;
      Exit(True);
    end;

    for LIndex := LCount - 1 downto 0 do
      LValues[LIndex] := AGrammar.Stack.Pop;

    for LIndex := LCount to High(LParams) do
      LValues[LIndex] := TValue.Empty;

    for LIndex := 0 to High(LValues) do
      LValues[LIndex] := ValueAlign(LValues[LIndex], LParams[LIndex].ParamType);

    TPGKernel.ClearWinCode;
    try
      if Assigned(AMethod.ReturnType) then
      begin
        LResult := AMethod.Invoke(ATarget, LValues);
        if (LResult.Kind = tkRecord) and (LResult.TypeInfo = TypeInfo(TValue)) then
          LResult := LResult.AsType<TValue>;
        AGrammar.Stack.Push(LResult);
      end else
        AMethod.Invoke(ATarget, LValues);


      if TPGKernel.GetWinCode <> 0 then
      begin
        LFullScope := TPGItem(ATarget.AsObject).Name + '.' + AMethod.Name;
        TPGKernel.LogTr(pgLogWarning, 'WinAPIFail', [LFullScope, TPGKernel.LastWinMessage], True);
        TPGKernel.ClearWinCode;
      end;

      Result := True;
    except
      on E: Exception do TPGKernel.LogTr(pgLogError,'Runtime', [E.Message], True);
    end;
  end;
end;

class function TPGItemClass.GetClassArgsMap(const AClass: TClass): TArray<TRttiProperty>;
var
  LType: TRttiType;
  LProp: TRttiProperty;
begin
  LType := TPGKernel.RttiContext.GetType(AClass);
  for LProp in LType.GetProperties do
    if (LProp.Visibility = mvPublished) and LProp.IsWritable then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := LProp;
    end;
end;

class function TPGItemClass.GetMethodSignature(const AMethod: TRttiMethod; const ACustomName: string = ''): string;
var
  LParams: TArray<TRttiParameter>;
  LIndex: Integer;
  LPrefix: string;
begin
  if not Assigned(AMethod) then Exit('');

  if ACustomName <> '' then
    Result := ACustomName + '('
  else
    Result := 'Function ' + AMethod.Name + '(';

  LParams := AMethod.GetParameters;
  for LIndex := Low(LParams) to High(LParams) do
  begin
    LPrefix := '';
    if pfVar in LParams[LIndex].Flags then LPrefix := 'Var '
    else if pfOut in LParams[LIndex].Flags then LPrefix := 'Out '
    else if pfConst in LParams[LIndex].Flags then LPrefix := 'Const ';

    Result := Result + LPrefix + LParams[LIndex].Name;

    if Assigned(LParams[LIndex].ParamType) then
      Result := Result + ': ' + LParams[LIndex].ParamType.Name;

    if LIndex < High(LParams) then
      Result := Result + '; ';
  end;
  Result := Result + ')';

  if AMethod.ReturnType <> nil then
    Result := Result + ': ' + AMethod.ReturnType.Name;

  Result := Result + ';';
end;

class function TPGItemClass.JSONTryValue(const AName: String; out AText: String; const AClassKey: string): Boolean;
var
  LJSONValue: TJSONValue;
  LClassKey: string;
begin
  AText := '';
  Result := False;

  if (not Assigned(TPGItemClass.FJSONClass)) then
  begin
    LJSONValue := TPGKernel.LanguageGetPath('Classes');
    if Assigned(LJSONValue) and (LJSONValue is TJSONObject) then
      TPGItemClass.FJSONClass := TJSONObject(LJSONValue)
    else
      Exit(False);
  end;

  if AClassKey <> '' then
    LClassKey := AClassKey
  else
    LClassKey := Self.ClassNameEx;

  if (not TPGItemClass.FJSONClass.TryGetValue(LClassKey, LJSONValue)) then
    Exit(False);

  if (not Assigned(LJSONValue)) or (not (LJSONValue is TJSONObject)) then
  begin
    TPGKernel.LogTr(pgLogError, 'LangStruct', ['Classes.'+LClassKey], True);
    Exit(False);
  end;

  Result := TJSONObject(LJSONValue).TryGetValue(AName, LJSONValue);
  if (not Result) or (not Assigned(LJSONValue)) or (not (LJSONValue is TJSONString)) then
     Exit(False);
  AText := '"'+LJSONValue.Value+'"';
end;

constructor TPGItemClass.Create(const AItemDad: TPGItem; const AName: string);
begin
  inherited Create(AItemDad, AName);
  FDefaultAction := nil;
  FRttiLoaded := False;
  Self.Namespace := True;
  Self.HasChildren := Self.RttiSyncChildren(True);
end;

destructor TPGItemClass.Destroy();
begin
  FRttiLoaded := True;
  FDefaultAction := nil;
  inherited Destroy();
end;

procedure TPGItemClass.BeforeAccess();
begin
  if FRttiLoaded then Exit;

  //try
    FRttiLoaded := True;
    Self.RttiSyncChildren(False);
//  except
//    on E: Exception do
//    begin
//      FRttiLoaded := False;
//      TPGKernel.LogTr(pgLogError, 'loading class "%s" - "%s"',[Self.ClassName,E.Message], True);
//    end;
//  end;
  inherited BeforeAccess();
end;

function TPGItemClass.RttiSyncChildren(const AHaveChildren:Boolean): Boolean;
var
  LType: TRttiType;
  LProp: TRttiProperty;
  LMethod: TRttiMethod;
begin
  Result := False;
  LType := TPGKernel.RttiContext.GetType(Self.ClassType);

  for LProp in LType.GetProperties do
  begin
    if (LProp.Visibility = mvPublished)
    and (not Assigned(Self.FindName(LProp.Name))) then
    begin
      if AHaveChildren then
        Exit(True);

      if (LProp.PropertyType.IsInstance)
      and(LProp.PropertyType.AsInstance.MetaclassType.InheritsFrom(TPGItemClass)) then
        TPGItemClassType(LProp.PropertyType.AsInstance.MetaclassType).Create(Self, LProp.Name)
      else
        TPGItemProperty.Create(Self, LProp);
    end;
  end;

  for LMethod in LType.GetMethods do
  begin
    if (LMethod.Visibility = mvPublished)
    and (not LMethod.IsClassMethod)
    and (not Assigned(Self.FindName(LMethod.Name))) then
    begin
      if AHaveChildren then
        Exit(True);

      TPGItemMethod.Create(Self, LMethod);
    end;
  end;
end;

procedure TPGItemClass.RttiCreateDefaultAction();
var
  LType: TRttiType;
begin
  if not Assigned(FDefaultAction) then
  begin
    LType := TPGKernel.RttiContext.GetType(Self.ClassType);
    FDefaultAction := LType.GetMethod('ExecuteAction');
  end;
end;

procedure TPGItemClass.Execute(const AGrammar: TPGGrammar);
begin
  AGrammar.Next;

  case AGrammar.TokenList.Current.Kind of
    pgkDot:   ExecuteMember(AGrammar);
    pgkLPar:
    begin
      Self.RttiCreateDefaultAction();
      if Assigned(FDefaultAction) then
        ExecuteRttiMethod(AGrammar, FDefaultAction, Self)
      else
        TPGKernel.LogTr(pgLogError,'NoArgsSupported', [Self.Name], True );
    end;
    pgkSemiColon, pgkEOF, pgkEnd: ExecuteDefault(AGrammar);
  else
    TPGKernel.LogTr(pgLogError,'Unrecognized', [AGrammar.TokenList.Current.Value.ToString], True);
  end;
end;

procedure TPGItemClass.ExecuteMember(const AGrammar: TPGGrammar);
var
  LMemberName: String;
  LMember: TPGItem;
begin
  Self.BeforeAccess();
  AGrammar.Next; // Pula o "."
  LMemberName := AGrammar.TokenList.Current.Value.ToString;
  LMember := Self.FindName(LMemberName);

  if Assigned(LMember) and (LMember is TPGItemExecute) then
  begin
    TPGItemExecute(LMember).BeforeAccess();
    TPGItemExecute(LMember).Execute(AGrammar);
  end else
    TPGKernel.LogTr(pgLogError, 'MemberNotFound', [Self.Name, LMemberName], True);
end;

procedure TPGItemClass.ExecuteDefault(const AGrammar: TPGGrammar);
begin
  // Ação padrão quando apenas o nome do objeto é citado
end;

function TPGItemClass.GetAbout: string;
var
  LClassAbout: TDictionary<string, string>;
  LText: String;
begin
  if not FAbout.TryGetValue(Self.ClassType, LClassAbout) then
  begin
    LClassAbout := TDictionary<string, string>.Create;
    FAbout.Add(Self.ClassType, LClassAbout);
  end;

  if not LClassAbout.TryGetValue(Self.ClassName, Result) then
  begin
    Result := 'Class ' + Self.ClassNameEx + ';';

    Self.RttiCreateDefaultAction;
    if Assigned(FDefaultAction) then
    begin
      Result := Result + sLineBreak + GetMethodSignature(FDefaultAction, Self.Name);
      if Self.JSONTryValue('DefaultAction', LText) then
        Result := Result + sLineBreak + '[' + LText + ']';
    end;

    if Self.JSONTryValue('@', LText) then
       Result := Result + sLineBreak + LText;

    LClassAbout.Add(Self.ClassName, Result);
  end;
end;

{ TPGItemMember }
function TPGItemMember.JSONTryValue(const AName: String; out AText: String): Boolean;
var
  LClassKey: string;
begin
  AText := '';
  if not (Assigned(Self.Parent) and (Self.Parent is TPGItemClass)) then
    Exit(False);

  if FTarget.IsClass then
    LClassKey := Self.Parent.Name
  else
    LClassKey := '';

  Result := TPGItemClass(Self.Parent).JSONTryValue(AName, AText, LClassKey);
end;

constructor TPGItemMember.Create(const AItemDad: TPGItem; const AMember: TRttiMember; const ATargetClass: TClass);
begin
  FMember := AMember;
  if Assigned(ATargetClass) then
    FTarget := TValue.From<TClass>(ATargetClass)
  else
    FTarget := TValue.From<TObject>(AItemDad);

  inherited Create(AItemDad, AMember.Name);
end;

destructor TPGItemMember.Destroy();
begin
  FMember := nil;
  FTarget := TValue.Empty;
  inherited Destroy();
end;

{ TPGItemProperty }

class function TPGItemProperty.ClassNameEx: string;
begin
  Result := 'Property';
end;

constructor TPGItemProperty.Create(const AItemDad: TPGItem; const AMember: TRttiMember; const ATargetClass: TClass);
begin
  inherited Create(AItemDad, AMember, ATargetClass);
  if not TRttiProperty(FMember).IsWritable then
     Self.ReadOnly := True;
end;

procedure TPGItemProperty.Execute(const AGrammar: TPGGrammar);
var
  LProp: TRttiProperty;
  LVal: TValue;
begin
  LProp := TRttiProperty(FMember);

  if LProp.IsReadable then
    LVal := LProp.GetValue(FTarget.AsObject);

  LVal := Assignment(AGrammar, LVal);

  if (not AGrammar.HasError) and LProp.IsWritable then
  begin
    try
      LVal := ValueAlign(LVal, LProp.PropertyType);
      LProp.SetValue(FTarget.AsObject, LVal);
      if FTarget.AsObject is TPGItem then
        TPGItem(FTarget.AsObject).UpdateNode();
    except
      on E: Exception do
        TPGKernel.LogTr(pgLogError,'Typecast', [LProp.Name, E.Message], True);
    end;
  end;
end;

function TPGItemProperty.GetAbout(): string;
var
  LClassAbout: TDictionary<string, string>;
  LProp: TRttiProperty;
  LText: String;
  LTargetClass: TClass;
begin
  Result := '';
  if FTarget.IsObject then
    LTargetClass := FTarget.AsObject.ClassType
  else
    LTargetClass := FTarget.AsClass;

  if not FAbout.TryGetValue(LTargetClass, LClassAbout) then
  begin
    LClassAbout := TDictionary<string, string>.Create;
    FAbout.Add(LTargetClass, LClassAbout);
  end;

  if not LClassAbout.TryGetValue(Self.Name, Result) then
  begin
    LProp := TRttiProperty(FMember);
    Result := 'Class ' + Self.ClassNameEx + ';' + sLineBreak;
    Result := Result + 'Property ' + Self.Name + ': ' + LProp.PropertyType.Name + '; {';

    if LProp.IsReadable then
      Result := Result + 'R';

    if LProp.IsWritable then
    begin
      if LProp.IsReadable then
        Result := Result + ',';
      Result := Result + 'W';
    end;
    Result := Result + '}';

    if Self.JSONTryValue(Self.Name, LText) then
      Result := Result + sLineBreak + LText;

    LClassAbout.Add(Self.Name, Result);
  end;
end;

class function TPGItemProperty.GetFrameClass: TPGItemFrameClass;
begin
  Result := TPGPropertiesFrame;
end;

function TPGItemProperty.GetValue(): TValue;
var
  LProp: TRttiProperty;
begin
  LProp := TRttiProperty(FMember);
  if LProp.IsReadable then
    Result := LProp.GetValue(FTarget.AsObject)
  else
    Result := TValue.Empty;
end;

procedure TPGItemProperty.SetValue(const Value: TValue);
var
  LProp: TRttiProperty;
  LAlignedValue: TValue;
begin
  if not Self.ReadOnly then
  begin
    LProp := TRttiProperty(FMember);
    LAlignedValue := ValueAlign(Value, LProp.PropertyType);
    LProp.SetValue(FTarget.AsObject, LAlignedValue);
    if FTarget.IsObject then
      TPGItem(FTarget.AsObject).UpdateNode;
  end;
end;

{ TPGItemMethod }

class function TPGItemMethod.ClassNameEx: string;
begin
  Result := 'Method';
end;

procedure TPGItemMethod.Execute(const AGrammar: TPGGrammar);
//var
//  LTarget: TValue;
begin
  AGrammar.Next;
  //LTarget := TPGKernel.IfThen<TValue>(Assigned(FTargetClass), TValue.From<TClass>(FTargetClass), TValue.From<TPGItem>(Self.Parent));
  TPGItemClass.ExecuteRttiMethod(AGrammar, TRttiMethod(FMember), FTarget);
end;

function TPGItemMethod.GetAbout(): string;
var
  LClassAbout: TDictionary<string, string>;
  LTargetClass: TClass;
  LText: string;
begin
  Result := '';

  if FTarget.IsObject then
    LTargetClass := FTarget.AsObject.ClassType
  else
    LTargetClass := FTarget.AsClass;

  if not FAbout.TryGetValue(LTargetClass, LClassAbout) then
  begin
    LClassAbout := TDictionary<string, string>.Create;
    FAbout.Add(LTargetClass, LClassAbout);
  end;

  if not LClassAbout.TryGetValue(Self.Name, Result) then
  begin
    Result := 'Class ' + Self.ClassNameEx + ';' + sLineBreak;
    Result := Result + TPGItemClass.GetMethodSignature(TRttiMethod(FMember));
    if Self.JSONTryValue(Self.Name, LText) then
      Result := Result + sLineBreak + LText;

    LClassAbout.Add(Self.Name, Result);
  end;
end;

{ TPGFolder }
class function TPGFolder.FindPath(const APath: string; const AFolderCreate: Boolean;
      const ATargetRoot: TPGItem; const AFolderClass: TPGFolderClass): TPGItem;
  procedure Error(const AAPath: string);
  begin
    if (not Assigned(AFolderClass)) then
      Exit;

    if AFolderCreate then
      TPGKernel.LogTr(pgLogError, 'Folder_NoCreate', [AAPath], True)
    else
      TPGKernel.LogTr(pgLogError, 'Folder_NoFound', [AAPath], True);
  end;

var
  LParts: TArray<string>;
  LNext: TPGItem;
  LIndex: Integer;
begin
  if APath = '' then
    Exit(ATargetRoot);

  LParts := APath.Split(['.']);

  // Busca global pelo primeiro nível
  Result := TPGItem.FindName(nil, LParts[0]);

  // Se não achou e temos uma raiz de destino, cria o primeiro nível lá
  if (not Assigned(Result)) and Assigned(ATargetRoot)
  and AFolderCreate and Assigned(AFolderClass) then
    Result := AFolderClass.Create(ATargetRoot, LParts[0]);

  if (not Assigned(Result)) or ( AFolderCreate and (not (Result is TPGFolder)) ) then
  begin
    Error(LParts[0]);
    Exit(nil);
  end;

  // 2. NAVEGAÇÃO E CRIAÇÃO EM CASCATA
  for LIndex := 1 to High(LParts) do
  begin
    TPGItemExecute(Result).BeforeAccess;
    LNext := Result.FindName(LParts[LIndex]);

    if (not Assigned(LNext)) and Assigned(ATargetRoot)
    and AFolderCreate and Assigned(AFolderClass) then
      Result := AFolderClass.Create(Result, LParts[LIndex])
    else
      Result := LNext;

    if (not Assigned(Result)) or ( AFolderCreate and (not (Result is TPGFolder))) then
    begin
      Error(LParts[LIndex]);
      Exit(nil);
    end;
  end;
end;

constructor TPGFolder.Create(const AItemDad: TPGItem; const AName: string);
begin
  inherited Create(AItemDad, AName);
  Self.Internal := True;
  Self.Namespace := False;
  Self.HasChildren := False;
end;

procedure TPGFolder.ExecuteAction(const AExpanded, ALocked: Boolean);
begin
  Self.Expanded := AExpanded;
  Self.Locked := ALocked;
end;

function TPGFolder.GetMaxOverlayFlag(): TPGItemFlag;
begin
  Result := pgfNamespace;
end;

{ Execução de Scripts }

procedure ScriptExec(const AName, AScript: string; const ANivel: TPGItem; const AWaitFor: Boolean);
var
  LGrammar: TPGGrammar;
begin
  LGrammar := TPGGrammar.Create(AName, ANivel, not AWaitFor);
  LGrammar.SetScript(AScript);
  LGrammar.Start;
  if AWaitFor then
  begin
    LGrammar.WaitFor;
    LGrammar.Free;
  end;
end;

function FileScriptExec(const AFileName: string; const AWait: Boolean): Boolean;
var
  LContent: TStringList;
begin
  Result := FileExists(AFileName);
  if Result then
  begin
    LContent := TStringList.Create;
    try
      LContent.LoadFromFile(AFileName);
      ScriptExec(ExtractFileName(AFileName), LContent.Text, nil, AWait);
    finally
      LContent.Free;
    end;
  end;
end;

initialization

finalization

end.
