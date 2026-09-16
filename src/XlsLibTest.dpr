//****************************************************************
// XlsLibTest.dpr - xls-pas-lib test projesi
// Derleme: Project > Build XlsLibTest
// Çalıştırma: Konsol uygulaması, çıktı ekranda görünür
//****************************************************************
program XlsLibTest;

{$APPTYPE CONSOLE}
{$R *.res}

uses
  SysUtils,
  Classes,
  zexmlss,
  zexlsx,
  zeodfs,
  zeSave,
  zeSaveXLSX,
  zeSaveODS;

// ── Yardımcı ──────────────────────────────────────────────────
procedure Log(const Msg: string);
begin
  Writeln(Msg);
end;

procedure LogOK(const Msg: string);
begin
  Writeln('  [OK] ' + Msg);
end;

procedure LogFail(const Msg: string; const E: Exception);
begin
  Writeln('  [FAIL] ' + Msg + ': ' + E.Message);
end;

// ── Test 1: Boş kitap oluştur ve XLSX'e kaydet ────────────────
procedure Test_CreateAndSaveXLSX;
var
  Book: TZEXMLSS;
  Sheet: TZSheet;
  Path: string;
begin
  Log('Test 1: XLSX oluşturma ve kaydetme');
  Path := ExtractFilePath(ParamStr(0)) + 'test_output.xlsx';
  Book := TZEXMLSS.Create(nil);
  try
    Book.Sheets.Count := 1;
    Sheet := Book.Sheets[0];
    Sheet.Title := 'Test Sayfası';
    Sheet.ColCount := 5;
    Sheet.RowCount := 3;

    // Başlık satırı
    Sheet.Cell[0, 0].AsString  := 'ID';
    Sheet.Cell[0, 1].AsString  := 'Ad';
    Sheet.Cell[0, 2].AsString  := 'Değer';

    // Veri satırları
    Sheet.Cell[1, 0].AsDouble  := 1;
    Sheet.Cell[1, 1].AsString  := 'Ahmet';
    Sheet.Cell[1, 2].AsDouble  := 1234.56;

    Sheet.Cell[2, 0].AsDouble  := 2;
    Sheet.Cell[2, 1].AsString  := 'Mehmet';
    Sheet.Cell[2, 2].AsDouble  := 9876.54;

    // Boolean
    Sheet.Cell[3, 0].AsDouble  := 3;
    Sheet.Cell[3, 1].AsString  := 'Ayşe';
    Sheet.Cell[3, 2].CellType  := ZEBoolean;

    // Tarih
    Sheet.Cell[4, 0].AsDouble   := 4;
    Sheet.Cell[4, 1].AsString   := 'Fatma';
    Sheet.Cell[4, 2].AsDateTime := Now;
    Sheet.Cell[4, 2].CellType   := ZEDateTime;

    // Kaydet
    ExportXmlssToXLSX(Book, Path, [0], [Book.Sheets[0].Title]);
    LogOK('Kaydedildi: ' + Path);
  finally
    Book.Free;
  end;
end;

// ── Test 2: XLSX oku ───────────────────────────────────────────
procedure Test_ReadXLSX;
var
  Book: TZEXMLSS;
  Sheet: TZSheet;
  Path: string;
  i, j: integer;
begin
  Log('Test 2: XLSX okuma');
  Path := ExtractFilePath(ParamStr(0)) + 'test_output.xlsx';

  if not FileExists(Path) then
  begin
    Log('  [SKIP] Önce Test 1 çalıştırılmalı');
    Exit;
  end;

  Book := TZEXMLSS.Create(nil);
  try
    ReadXLSX(Book, Path);
    Sheet := Book.Sheets[0];

    LogOK(Format('Sayfa: "%s" | Satır: %d | Kolon: %d',
      [Sheet.Title, Sheet.RowCount, Sheet.ColCount]));

    for i := 0 to Sheet.RowCount - 1 do
    begin
      Write('  Satır ' + IntToStr(i) + ': ');
      for j := 0 to Sheet.ColCount - 1 do
        Write('[' + Sheet.Cell[i, j].AsString + '] ');
      Writeln;
    end;
  finally
    Book.Free;
  end;
end;

// ── Test 3: ODS kaydet ────────────────────────────────────────
procedure Test_SaveODS;
var
  Book: TZEXMLSS;
  Sheet: TZSheet;
  Path: string;
begin
  Log('Test 3: ODS kaydetme');
  Path := ExtractFilePath(ParamStr(0)) + 'test_output.ods';
  Book := TZEXMLSS.Create(nil);
  try
    Book.Sheets.Count := 1;
    Sheet := Book.Sheets[0];
    Sheet.ColCount := 2;
    Sheet.RowCount := 1;
    Sheet.Title := 'ODS Test';
    Sheet.Cell[0, 0].AsString := 'ODS çalışıyor!';
    Sheet.Cell[1, 0].AsDouble := 42;

    ExportXmlssToODFS(Book, Path, [0], [Book.Sheets[0].Title]);
    LogOK('Kaydedildi: ' + Path);
  finally
    Book.Free;
  end;
end;

// ── Test 4: Çok sayfalı kitap ─────────────────────────────────
procedure Test_MultiSheet;
var
  Book: TZEXMLSS;
  i: integer;
  Path: string;
begin
  Log('Test 5: Çok sayfalı kitap');
  Path := ExtractFilePath(ParamStr(0)) + 'test_multisheet.xlsx';
  Book := TZEXMLSS.Create(nil);
  try
    Book.Sheets.Count := 3;
    for i := 0 to 2 do
    begin
      Book.Sheets[i].Title := 'Sayfa ' + IntToStr(i + 1);
      Book.Sheets[i].ColCount := 2;
      Book.Sheets[i].RowCount := 1;
      Book.Sheets[i].Cell[0, 0].AsString := 'Sayfa ' + IntToStr(i + 1);
      Book.Sheets[i].Cell[1, 0].AsDouble := i * 100;
    end;

    ExportXmlssToXLSX(Book, Path, [0], [Book.Sheets[0].Title]);
    LogOK('3 sayfalı kitap kaydedildi: ' + Path);
  finally
    Book.Free;
  end;
end;

// ── Ana program ────────────────────────────────────────────────
begin
  Writeln('=== xls-pas-lib Test Suite ===');
  Writeln('Çalışma klasörü: ' + ExtractFilePath(ParamStr(0)));
  Writeln;

  try Test_CreateAndSaveXLSX; except on E: Exception do LogFail('Test 1', E); end;
  Writeln;
  try Test_ReadXLSX;           except on E: Exception do LogFail('Test 2', E); end;
  Writeln;
  try Test_SaveODS;            except on E: Exception do LogFail('Test 3', E); end;
  Writeln;
  try Test_MultiSheet;         except on E: Exception do LogFail('Test 4', E); end;

  Writeln;
  Writeln('=== Tamamlandı. Devam etmek için Enter''a bas ===');
  Readln;
end.
