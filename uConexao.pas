unit uConexao;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, SQLDB, IBConnection, uConfig;

type
  { Centraliza a conexão e a transação com o banco Firebird }
  TConexaoBanco = class
  private
    FConnector: TSQLConnector;
    FTransaction: TSQLTransaction;
    function ObjetoExiste(const ASql, ANomeObjeto: string): Boolean;
    procedure CriarBancoFirebird(const AConfig: TConfigBanco);
    procedure GarantirEstruturaProduto;
  public
    constructor Create;
    destructor Destroy; override;

    { Lê o .ini, conecta ao Firebird e cria a tabela PRODUTO se não existir }
    procedure Conectar(const AConfig: TConfigBanco);
    procedure Desconectar;

    property Connector: TSQLConnector read FConnector;
    property Transaction: TSQLTransaction read FTransaction;
  end;

implementation

constructor TConexaoBanco.Create;
begin
  inherited Create;
  FConnector := TSQLConnector.Create(nil);
  FTransaction := TSQLTransaction.Create(nil);

  // Liga o conector e a transação um ao outro
  FTransaction.DataBase := FConnector;
  FConnector.Transaction := FTransaction;
end;

destructor TConexaoBanco.Destroy;
begin
  Desconectar;
  FTransaction.Free;
  FConnector.Free;
  inherited Destroy;
end;

function HostComPorta(const AHost: string; APorta: Integer): string;
var
  LHost: string;
begin
  LHost := Trim(AHost);
  // No Firebird / TIBConnection, a porta vai junto ao HostName (ex.: localhost/3051)
  if (LHost <> '') and (APorta > 0) and (Pos('/', LHost) = 0) then
    Result := LHost + '/' + IntToStr(APorta)
  else
    Result := LHost;
end;

procedure TConexaoBanco.Conectar(const AConfig: TConfigBanco);
var
  LHostLocal: Boolean;
begin
  Desconectar;

  // Define o driver Firebird (usa a unit IBConnection registrada acima)
  FConnector.ConnectorType := 'Firebird';
  FConnector.HostName := HostComPorta(AConfig.Host, AConfig.Port);
  FConnector.DatabaseName := AConfig.Database;
  FConnector.UserName := AConfig.User;
  FConnector.Password := AConfig.Password;
  FConnector.CharSet := 'UTF8';
  FConnector.Params.Clear;

  // Só tenta criar automaticamente quando o banco for local
  LHostLocal := (Trim(AConfig.Host) = '') or
                SameText(Trim(AConfig.Host), 'localhost') or
                (Trim(AConfig.Host) = '127.0.0.1');

  if LHostLocal and (not FileExists(AConfig.Database)) then
    CriarBancoFirebird(AConfig);

  if not FConnector.Connected then
    FConnector.Connected := True;

  // Na primeira abertura, garante tabela, generator e índice único
  GarantirEstruturaProduto;
end;

procedure TConexaoBanco.CriarBancoFirebird(const AConfig: TConfigBanco);
var
  LConnCriacao: TIBConnection;
begin
  // Garante que a pasta de destino exista antes de criar o .fdb
  if ExtractFilePath(AConfig.Database) <> '' then
    ForceDirectories(ExtractFilePath(AConfig.Database));

  // No FPC 3.2.2, TSQLConnector não repassa CreateDB para o driver Firebird;
  // por isso usamos um TIBConnection temporário apenas para criar o arquivo .fdb.
  LConnCriacao := TIBConnection.Create(nil);
  try
    LConnCriacao.HostName := HostComPorta(AConfig.Host, AConfig.Port);
    LConnCriacao.DatabaseName := AConfig.Database;
    LConnCriacao.UserName := AConfig.User;
    LConnCriacao.Password := AConfig.Password;
    LConnCriacao.CharSet := 'UTF8';

    LConnCriacao.CreateDB;
  finally
    LConnCriacao.Free;
  end;
end;

procedure TConexaoBanco.Desconectar;
begin
  if FTransaction.Active then
    FTransaction.Rollback;

  if FConnector.Connected then
    FConnector.Connected := False;
end;

function TConexaoBanco.ObjetoExiste(const ASql, ANomeObjeto: string): Boolean;
var
  LQuery: TSQLQuery;
begin
  LQuery := TSQLQuery.Create(nil);
  try
    LQuery.DataBase := FConnector;
    LQuery.Transaction := FTransaction;
    LQuery.SQL.Text := ASql;
    // Sempre com parâmetro (:nome), nunca concatenação
    LQuery.ParamByName('nome').AsString := UpperCase(Trim(ANomeObjeto));
    LQuery.Open;
    Result := LQuery.Fields[0].AsInteger > 0;
  finally
    LQuery.Free;
  end;
end;

procedure TConexaoBanco.GarantirEstruturaProduto;
var
  LTabelaExiste: Boolean;
  LGeneratorExiste: Boolean;
  LIndiceExiste: Boolean;
begin
  if not FTransaction.Active then
    FTransaction.StartTransaction;

  try
    LTabelaExiste := ObjetoExiste(
      'SELECT COUNT(*) FROM RDB$RELATIONS ' +
      'WHERE RDB$RELATION_NAME = :nome AND COALESCE(RDB$SYSTEM_FLAG, 0) = 0',
      'PRODUTO'
    );

    if not LTabelaExiste then
    begin
      FConnector.ExecuteDirect(
        'CREATE TABLE PRODUTO (' +
        '  ID INTEGER NOT NULL PRIMARY KEY,' +
        '  CODIGO VARCHAR(20) NOT NULL,' +
        '  DESCRICAO VARCHAR(100) NOT NULL,' +
        '  PRECO_VENDA NUMERIC(12,2) DEFAULT 0,' +
        '  ESTOQUE NUMERIC(12,3) DEFAULT 0,' +
        '  ATIVO CHAR(1) DEFAULT ''S''' +
        ')'
      );
      FTransaction.CommitRetaining;
    end;

    LGeneratorExiste := ObjetoExiste(
      'SELECT COUNT(*) FROM RDB$GENERATORS WHERE RDB$GENERATOR_NAME = :nome',
      'GEN_PRODUTO_ID'
    );

    if not LGeneratorExiste then
    begin
      FConnector.ExecuteDirect('CREATE GENERATOR GEN_PRODUTO_ID');
      FTransaction.CommitRetaining;
    end;

    LIndiceExiste := ObjetoExiste(
      'SELECT COUNT(*) FROM RDB$INDICES WHERE RDB$INDEX_NAME = :nome',
      'UQ_PRODUTO_CODIGO'
    );

    if not LIndiceExiste then
    begin
      FConnector.ExecuteDirect(
        'CREATE UNIQUE INDEX UQ_PRODUTO_CODIGO ON PRODUTO (CODIGO)'
      );
      FTransaction.CommitRetaining;
    end;

    // Fecha a transação de verificação/criação deixando o banco limpo
    if FTransaction.Active then
      FTransaction.Commit;
  except
    if FTransaction.Active then
      FTransaction.Rollback;
    raise;
  end;
end;

end.
