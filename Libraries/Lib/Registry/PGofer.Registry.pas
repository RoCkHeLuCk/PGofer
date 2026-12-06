unit PGofer.Registry;

interface

uses
   PGofer.Core, PGofer.Runtime, PGofer.Registry.Environment;

type
  [TPGClassReg('Commands')]
  TPGRegistry = class( TPGItemClass )
  private
    FEnvironment: TPGRegistryEnvironment;
  public
  published
    property Environment: TPGRegistryEnvironment read FEnvironment;
    function Delete( RootKey: NativeUInt; OpenKey, Key: string ): Boolean;
    function Read( RootKey: NativeUInt; OpenKey, Key: string ): string;
    function Write( RootKey: NativeUInt; OpenKey, Key, Value: string ): Boolean;
  end;

implementation

uses
  PGofer.Registry.Controls;

{ TPGRegistry }

function TPGRegistry.Delete( RootKey: NativeUInt;
  OpenKey, Key: string ): Boolean;
begin
  Result := RegistryDelete( RootKey, OpenKey, Key );
end;

function TPGRegistry.Read( RootKey: NativeUInt; OpenKey, Key: string ): string;
begin
  Result := RegistryRead( RootKey, OpenKey, Key );
end;

function TPGRegistry.Write( RootKey: NativeUInt;
  OpenKey, Key, Value: string ): Boolean;
begin
  Result := RegistryWrite( RootKey, OpenKey, Key, Value );
end;

initialization

finalization

end.
