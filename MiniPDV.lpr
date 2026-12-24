program MiniPDV;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces, // necessário para a LCL funcionar em Windows/Linux/macOS
  Forms,
  uConfig,
  uConexao,
  uProdutoDAO,
  uPrincipal;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.CreateForm(TfrmPrincipal, frmPrincipal);
  Application.Run;
end.
