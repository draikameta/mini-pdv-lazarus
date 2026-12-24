unit uConfig;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, IniFiles;

type
  { Guarda os dados lidos do arquivo MiniPDV.ini }
  TConfigBanco = record
    Database: string;
    Host: string;
    Port: Integer;
    User: string;
    Password: string;
  end;

{ Retorna o caminho completo do arquivo MiniPDV.ini ao lado do executável }
function CaminhoArquivoIni: string;

{ Lê o arquivo .ini; se ele não existir ainda, cria um arquivo padrão }
function CarregarConfigBanco: TConfigBanco;

implementation

const
  SECAO_BANCO = 'Banco';
  ARQUIVO_INI = 'MiniPDV.ini';

function CaminhoArquivoIni: string;
begin
  // ParamStr(0) retorna o caminho completo do executável
  Result := ExtractFilePath(ParamStr(0)) + ARQUIVO_INI;
end;

function ResolverCaminhoDatabase(const AValorIni: string): string;
begin
  // Se o usuário informou um caminho relativo (ex.: "MiniPDV.fdb"),
  // colocamos o arquivo na mesma pasta do executável.
  if ExtractFilePath(Trim(AValorIni)) = '' then
    Result := ExtractFilePath(ParamStr(0)) + Trim(AValorIni)
  else
    Result := Trim(AValorIni);
end;

function CarregarConfigBanco: TConfigBanco;
var
  LIni: TIniFile;
  LCaminhoIni: string;
  LIniExiste: Boolean;
begin
  LCaminhoIni := CaminhoArquivoIni;
  LIniExiste := FileExists(LCaminhoIni);
  LIni := TIniFile.Create(LCaminhoIni);
  try
    // Se o arquivo .ini ainda não existir, gravamos os valores padrão
    if not LIniExiste then
    begin
      LIni.WriteString(SECAO_BANCO, 'Database', 'MiniPDV.fdb');
      LIni.WriteString(SECAO_BANCO, 'Host', 'localhost');
      LIni.WriteInteger(SECAO_BANCO, 'Port', 3050);
      LIni.WriteString(SECAO_BANCO, 'User', 'SYSDBA');
      LIni.WriteString(SECAO_BANCO, 'Password', 'masterkey');
    end;

    Result.Database := ResolverCaminhoDatabase(
      LIni.ReadString(SECAO_BANCO, 'Database', 'MiniPDV.fdb')
    );
    Result.Host := Trim(LIni.ReadString(SECAO_BANCO, 'Host', 'localhost'));
    Result.Port := LIni.ReadInteger(SECAO_BANCO, 'Port', 3050);
    Result.User := Trim(LIni.ReadString(SECAO_BANCO, 'User', 'SYSDBA'));
    Result.Password := LIni.ReadString(SECAO_BANCO, 'Password', 'masterkey');
  finally
    LIni.Free;
  end;
end;

end.
