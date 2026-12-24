unit uPrincipal;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DB, SQLDB, Forms, Controls, Graphics, Dialogs,
  StdCtrls, ExtCtrls, DBGrids, uConfig, uConexao, uProdutoDAO;

type

  { TfrmPrincipal }

  TfrmPrincipal = class(TForm)
    btnNovo: TButton;
    btnSalvar: TButton;
    btnExcluir: TButton;
    btnCancelar: TButton;
    chkAtivo: TCheckBox;
    dsProdutos: TDataSource;
    edtCodigo: TEdit;
    edtDescricao: TEdit;
    edtEstoque: TEdit;
    edtID: TEdit;
    edtPrecoVenda: TEdit;
    grdProdutos: TDBGrid;
    lblCodigo: TLabel;
    lblDescricao: TLabel;
    lblEstoque: TLabel;
    lblID: TLabel;
    lblPrecoVenda: TLabel;
    pnlBotoes: TPanel;
    pnlEdicao: TPanel;
    qryProdutos: TSQLQuery;
    procedure btnCancelarClick(Sender: TObject);
    procedure btnExcluirClick(Sender: TObject);
    procedure btnNovoClick(Sender: TObject);
    procedure btnSalvarClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure qryProdutosAfterScroll(DataSet: TDataSet);
  private
    FConexao: TConexaoBanco;
    FProdutoDAO: TProdutoDAO;
    FEmModoNovo: Boolean;

    procedure CarregarCamposDoGrid;
    procedure LimparCampos;
    procedure AtualizarEstadoBotoes;
    procedure RecarregarProdutos(AIdSelecionar: Integer = 0);
    function ValidarEColetarProduto(out AProduto: TProduto): Boolean;
  public

  end;

var
  frmPrincipal: TfrmPrincipal;

implementation

{$R *.lfm}

procedure TfrmPrincipal.FormCreate(Sender: TObject);
var
  LConfig: TConfigBanco;
begin
  FEmModoNovo := False;
  FConexao := TConexaoBanco.Create;
  FProdutoDAO := TProdutoDAO.Create(FConexao);

  try
    LConfig := CarregarConfigBanco;
    FConexao.Conectar(LConfig);
    RecarregarProdutos;
  except
    on E: Exception do
    begin
      MessageDlg(
        'Erro ao conectar no banco Firebird',
        'Não foi possível conectar ao banco de dados.' + sLineBreak +
        'Verifique o arquivo MiniPDV.ini ao lado do executável.' + sLineBreak +
        sLineBreak + 'Detalhe: ' + E.Message,
        mtError, [mbOK], 0
      );
      AtualizarEstadoBotoes;
    end;
  end;
end;

procedure TfrmPrincipal.FormDestroy(Sender: TObject);
begin
  qryProdutos.Close;
  FreeAndNil(FProdutoDAO);
  FreeAndNil(FConexao);
end;

procedure TfrmPrincipal.RecarregarProdutos(AIdSelecionar: Integer);
begin
  if not Assigned(FConexao) or not FConexao.Connector.Connected then
  begin
    AtualizarEstadoBotoes;
    Exit;
  end;

  FProdutoDAO.AbrirLista(qryProdutos);

  // Depois de salvar, volta o foco para o produto recém-gravado
  if (AIdSelecionar > 0) and not qryProdutos.IsEmpty then
    qryProdutos.Locate('ID', AIdSelecionar, []);

  if qryProdutos.IsEmpty then
    LimparCampos
  else
    CarregarCamposDoGrid;

  AtualizarEstadoBotoes;
end;

procedure TfrmPrincipal.qryProdutosAfterScroll(DataSet: TDataSet);
begin
  // Se o usuário clicou em Novo, não sobrescrevemos o que ele está digitando
  if not FEmModoNovo then
    CarregarCamposDoGrid;
  AtualizarEstadoBotoes;
end;

procedure TfrmPrincipal.CarregarCamposDoGrid;
begin
  if qryProdutos.IsEmpty then
  begin
    LimparCampos;
    Exit;
  end;

  edtID.Text := qryProdutos.FieldByName('ID').AsString;
  edtCodigo.Text := qryProdutos.FieldByName('CODIGO').AsString;
  edtDescricao.Text := qryProdutos.FieldByName('DESCRICAO').AsString;
  edtPrecoVenda.Text := FormatFloat('0.00', qryProdutos.FieldByName('PRECO_VENDA').AsCurrency);
  edtEstoque.Text := FormatFloat('0.000', qryProdutos.FieldByName('ESTOQUE').AsFloat);
  chkAtivo.Checked := UpperCase(Trim(qryProdutos.FieldByName('ATIVO').AsString)) <> 'N';
end;

procedure TfrmPrincipal.LimparCampos;
begin
  edtID.Text := '';
  edtCodigo.Text := '';
  edtDescricao.Text := '';
  edtPrecoVenda.Text := '';
  edtEstoque.Text := '0';
  chkAtivo.Checked := True;
end;

procedure TfrmPrincipal.AtualizarEstadoBotoes;
var
  LConectado: Boolean;
  LTemRegistro: Boolean;
begin
  LConectado := Assigned(FConexao) and FConexao.Connector.Connected;
  LTemRegistro := LConectado and qryProdutos.Active and (not qryProdutos.IsEmpty);

  btnNovo.Enabled := LConectado;
  btnSalvar.Enabled := LConectado and (FEmModoNovo or LTemRegistro);
  btnExcluir.Enabled := LTemRegistro and (not FEmModoNovo);
  btnCancelar.Enabled := LConectado;
end;

procedure TfrmPrincipal.btnNovoClick(Sender: TObject);
begin
  FEmModoNovo := True;
  LimparCampos;
  AtualizarEstadoBotoes;
  edtCodigo.SetFocus;
end;

procedure TfrmPrincipal.btnCancelarClick(Sender: TObject);
begin
  FEmModoNovo := False;
  CarregarCamposDoGrid;
  AtualizarEstadoBotoes;
end;

function TfrmPrincipal.ValidarEColetarProduto(out AProduto: TProduto): Boolean;
var
  LPrecoTexto: string;
  LEstoqueTexto: string;
  LPreco: Currency;
  LEstoque: Double;
  LIdIgnorar: Integer;
  LIdDuplicado: Integer;
  LDescricaoDuplicada: string;
begin
  Result := False;

  AProduto.ID := StrToIntDef(Trim(edtID.Text), 0);
  AProduto.Codigo := Trim(edtCodigo.Text);
  AProduto.Descricao := Trim(edtDescricao.Text);
  if chkAtivo.Checked then
    AProduto.Ativo := 'S'
  else
    AProduto.Ativo := 'N';

  // --- Validação 1: CODIGO obrigatório ---
  if AProduto.Codigo = '' then
  begin
    MessageDlg('Atenção', 'Informe o código de referência/barras do produto.', mtWarning, [mbOK], 0);
    edtCodigo.SetFocus;
    Exit;
  end;

  // --- Validação 2: DESCRICAO vazia ou só espaços ---
  if AProduto.Descricao = '' then
  begin
    MessageDlg('Atenção', 'A descrição do produto é obrigatória.', mtWarning, [mbOK], 0);
    edtDescricao.SetFocus;
    Exit;
  end;

  // --- Validação 3: PRECO_VENDA vazio, inválido ou negativo ---
  LPrecoTexto := Trim(edtPrecoVenda.Text);
  if LPrecoTexto = '' then
  begin
    MessageDlg('Atenção', 'Informe o preço de venda do produto.', mtWarning, [mbOK], 0);
    edtPrecoVenda.SetFocus;
    Exit;
  end;

  if not TryStrToCurr(LPrecoTexto, LPreco) then
  begin
    MessageDlg('Atenção', 'Preço de venda inválido! Informe um valor numérico.', mtWarning, [mbOK], 0);
    edtPrecoVenda.SetFocus;
    Exit;
  end;

  if LPreco < 0 then
  begin
    MessageDlg('Atenção', 'O valor não pode ser negativo!', mtWarning, [mbOK], 0);
    edtPrecoVenda.SetFocus;
    Exit;
  end;
  AProduto.PrecoVenda := LPreco;

  // --- Validação simples de estoque (vazio vira 0) ---
  LEstoqueTexto := Trim(edtEstoque.Text);
  if LEstoqueTexto = '' then
    LEstoque := 0
  else if not TryStrToFloat(LEstoqueTexto, LEstoque) then
  begin
    MessageDlg('Atenção', 'Estoque inválido! Informe um valor numérico.', mtWarning, [mbOK], 0);
    edtEstoque.SetFocus;
    Exit;
  end;
  AProduto.Estoque := LEstoque;

  // --- Validação 4: CODIGO duplicado (na edição, ignora o próprio ID) ---
  if FEmModoNovo then
    LIdIgnorar := -1
  else
    LIdIgnorar := AProduto.ID;

  if FProdutoDAO.CodigoJaExiste(AProduto.Codigo, LIdIgnorar, LIdDuplicado, LDescricaoDuplicada) then
  begin
    MessageDlg(
      'Código duplicado',
      'O código "' + AProduto.Codigo + '" já está sendo usado por outro produto:' + sLineBreak +
      'ID: ' + IntToStr(LIdDuplicado) + ' - ' + LDescricaoDuplicada,
      mtWarning, [mbOK], 0
    );
    edtCodigo.SetFocus;
    Exit;
  end;

  Result := True;
end;

procedure TfrmPrincipal.btnSalvarClick(Sender: TObject);
var
  LProduto: TProduto;
begin
  // Se qualquer validação falhar, saímos aqui preservando todos os campos na tela
  if not ValidarEColetarProduto(LProduto) then
    Exit;

  try
    if FEmModoNovo or (LProduto.ID = 0) then
      FProdutoDAO.Inserir(LProduto)
    else
      FProdutoDAO.Atualizar(LProduto);

    FEmModoNovo := False;
    RecarregarProdutos(LProduto.ID);
    MessageDlg('Sucesso', 'Produto salvo com sucesso!', mtInformation, [mbOK], 0);
  except
    on E: Exception do
      MessageDlg(
        'Erro ao salvar',
        'Não foi possível salvar o produto.' + sLineBreak + E.Message,
        mtError, [mbOK], 0
      );
  end;
end;

procedure TfrmPrincipal.btnExcluirClick(Sender: TObject);
var
  LId: Integer;
  LDescricao: string;
begin
  if qryProdutos.IsEmpty then
    Exit;

  LId := qryProdutos.FieldByName('ID').AsInteger;
  LDescricao := qryProdutos.FieldByName('DESCRICAO').AsString;

  if MessageDlg(
       'Confirmar exclusão',
       'Deseja realmente excluir o produto "' + IntToStr(LId) + ' - ' + LDescricao + '"?',
       mtConfirmation, [mbYes, mbNo], 0
     ) <> mrYes then
    Exit;

  try
    FProdutoDAO.Excluir(LId);
    FEmModoNovo := False;
    RecarregarProdutos;
  except
    on E: Exception do
      MessageDlg(
        'Erro ao excluir',
        'Não foi possível excluir o produto.' + sLineBreak + E.Message,
        mtError, [mbOK], 0
      );
  end;
end;

end.
