unit uProdutoDAO;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, SQLDB, uConexao;

type
  { Representa um registro da tabela PRODUTO em memória }
  TProduto = record
    ID: Integer;
    Codigo: string;
    Descricao: string;
    PrecoVenda: Currency;
    Estoque: Double;
    Ativo: Char; // 'S' ou 'N'
  end;

  { Reúne todos os comandos SQL parametrizados da tabela PRODUTO }
  TProdutoDAO = class
  private
    FConexao: TConexaoBanco;
    function NovaQuery: TSQLQuery;
    function ProximoID: Integer;
  public
    constructor Create(AConexao: TConexaoBanco);

    { Carrega a lista de produtos na query ligada ao TDBGrid }
    procedure AbrirLista(AQuery: TSQLQuery);

    { Procura se já existe OUTRO produto usando o mesmo CODIGO.
      Na edição, passe o ID do próprio produto em AIdIgnorar para ele não contar como duplicado. }
    function CodigoJaExiste(const ACodigo: string; AIdIgnorar: Integer;
      out AIdExistente: Integer; out ADescricaoExistente: string): Boolean;

    { Insere um novo produto usando o próximo valor de GEN_PRODUTO_ID }
    procedure Inserir(var AProduto: TProduto);

    { Atualiza um produto já existente pelo ID }
    procedure Atualizar(const AProduto: TProduto);

    { Exclui um produto pelo ID }
    procedure Excluir(AId: Integer);
  end;

implementation

constructor TProdutoDAO.Create(AConexao: TConexaoBanco);
begin
  inherited Create;
  FConexao := AConexao;
end;

function TProdutoDAO.NovaQuery: TSQLQuery;
begin
  Result := TSQLQuery.Create(nil);
  Result.DataBase := FConexao.Connector;
  Result.Transaction := FConexao.Transaction;
end;

procedure TProdutoDAO.AbrirLista(AQuery: TSQLQuery);
begin
  AQuery.Close;
  AQuery.DataBase := FConexao.Connector;
  AQuery.Transaction := FConexao.Transaction;
  AQuery.SQL.Text :=
    'SELECT ID, CODIGO, DESCRICAO, PRECO_VENDA, ESTOQUE, ATIVO ' +
    'FROM PRODUTO ' +
    'ORDER BY ID';
  AQuery.Open;
end;

function TProdutoDAO.ProximoID: Integer;
var
  LQuery: TSQLQuery;
begin
  LQuery := NovaQuery;
  try
    // GEN_ID com passo 1 incrementa e retorna o novo código interno
    LQuery.SQL.Text := 'SELECT GEN_ID(GEN_PRODUTO_ID, 1) AS NOVO_ID FROM RDB$DATABASE';
    LQuery.Open;
    Result := LQuery.FieldByName('NOVO_ID').AsInteger;
  finally
    LQuery.Free;
  end;
end;

function TProdutoDAO.CodigoJaExiste(const ACodigo: string; AIdIgnorar: Integer;
  out AIdExistente: Integer; out ADescricaoExistente: string): Boolean;
var
  LQuery: TSQLQuery;
begin
  AIdExistente := 0;
  ADescricaoExistente := '';

  LQuery := NovaQuery;
  try
    // Compara CODIGO ignorando o próprio ID quando estiver em edição
    LQuery.SQL.Text :=
      'SELECT FIRST 1 ID, DESCRICAO ' +
      'FROM PRODUTO ' +
      'WHERE CODIGO = :codigo AND ID <> :id_ignorar';
    LQuery.ParamByName('codigo').AsString := Trim(ACodigo);
    LQuery.ParamByName('id_ignorar').AsInteger := AIdIgnorar;
    LQuery.Open;

    Result := not LQuery.IsEmpty;
    if Result then
    begin
      AIdExistente := LQuery.FieldByName('ID').AsInteger;
      ADescricaoExistente := LQuery.FieldByName('DESCRICAO').AsString;
    end;
  finally
    LQuery.Free;
  end;
end;

procedure TProdutoDAO.Inserir(var AProduto: TProduto);
var
  LQuery: TSQLQuery;
begin
  if not FConexao.Transaction.Active then
    FConexao.Transaction.StartTransaction;

  LQuery := NovaQuery;
  try
    try
      AProduto.ID := ProximoID;

      LQuery.SQL.Text :=
        'INSERT INTO PRODUTO (ID, CODIGO, DESCRICAO, PRECO_VENDA, ESTOQUE, ATIVO) ' +
        'VALUES (:id, :codigo, :descricao, :preco_venda, :estoque, :ativo)';
      LQuery.ParamByName('id').AsInteger := AProduto.ID;
      LQuery.ParamByName('codigo').AsString := Trim(AProduto.Codigo);
      LQuery.ParamByName('descricao').AsString := Trim(AProduto.Descricao);
      LQuery.ParamByName('preco_venda').AsCurrency := AProduto.PrecoVenda;
      LQuery.ParamByName('estoque').AsFloat := AProduto.Estoque;
      LQuery.ParamByName('ativo').AsString := AProduto.Ativo;
      LQuery.ExecSQL;

      FConexao.Transaction.Commit;
    except
      if FConexao.Transaction.Active then
        FConexao.Transaction.Rollback;
      raise;
    end;
  finally
    LQuery.Free;
  end;
end;

procedure TProdutoDAO.Atualizar(const AProduto: TProduto);
var
  LQuery: TSQLQuery;
begin
  if not FConexao.Transaction.Active then
    FConexao.Transaction.StartTransaction;

  LQuery := NovaQuery;
  try
    try
      LQuery.SQL.Text :=
        'UPDATE PRODUTO SET ' +
        '  CODIGO = :codigo, ' +
        '  DESCRICAO = :descricao, ' +
        '  PRECO_VENDA = :preco_venda, ' +
        '  ESTOQUE = :estoque, ' +
        '  ATIVO = :ativo ' +
        'WHERE ID = :id';
      LQuery.ParamByName('id').AsInteger := AProduto.ID;
      LQuery.ParamByName('codigo').AsString := Trim(AProduto.Codigo);
      LQuery.ParamByName('descricao').AsString := Trim(AProduto.Descricao);
      LQuery.ParamByName('preco_venda').AsCurrency := AProduto.PrecoVenda;
      LQuery.ParamByName('estoque').AsFloat := AProduto.Estoque;
      LQuery.ParamByName('ativo').AsString := AProduto.Ativo;
      LQuery.ExecSQL;

      FConexao.Transaction.Commit;
    except
      if FConexao.Transaction.Active then
        FConexao.Transaction.Rollback;
      raise;
    end;
  finally
    LQuery.Free;
  end;
end;

procedure TProdutoDAO.Excluir(AId: Integer);
var
  LQuery: TSQLQuery;
begin
  if not FConexao.Transaction.Active then
    FConexao.Transaction.StartTransaction;

  LQuery := NovaQuery;
  try
    try
      LQuery.SQL.Text := 'DELETE FROM PRODUTO WHERE ID = :id';
      LQuery.ParamByName('id').AsInteger := AId;
      LQuery.ExecSQL;

      FConexao.Transaction.Commit;
    except
      if FConexao.Transaction.Active then
        FConexao.Transaction.Rollback;
      raise;
    end;
  finally
    LQuery.Free;
  end;
end;

end.
