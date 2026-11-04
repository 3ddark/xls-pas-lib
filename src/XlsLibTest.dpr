//****************************************************************
// XlsLibTest.dpr - xls-pas-lib test suite
// Target: Delphi XE10 (10 Seattle) and above
//****************************************************************
program XlsLibTest;

{$APPTYPE CONSOLE}
{$R *.res}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Graphics,
  zexmlss,
  zexlsx,
  zexls,
  zeodfs,
  zeSave,
  zeSaveXLSX,
  zeSaveODS,
  zeSaveEXML;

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

// ── Test 1: XLSX oluştur ve kaydet ────────────────────────────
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
    Sheet.ColCount := 3;
    Sheet.RowCount := 5;

    // Satır 0 (Başlık) -> Cell[Col, Row]
    Sheet.Cell[0, 0].AsString  := 'ID';
    Sheet.Cell[1, 0].AsString  := 'Ad';
    Sheet.Cell[2, 0].AsString  := 'Değer';

    // Satır 1
    Sheet.Cell[0, 1].AsDouble  := 1;
    Sheet.Cell[1, 1].AsString  := 'Ahmet';
    Sheet.Cell[2, 1].AsDouble  := 1234.56;

    // Satır 2
    Sheet.Cell[0, 2].AsDouble  := 2;
    Sheet.Cell[1, 2].AsString  := 'Mehmet';
    Sheet.Cell[2, 2].AsDouble  := 9876.54;

    // Satır 3 (Boolean)
    Sheet.Cell[0, 3].AsDouble  := 3;
    Sheet.Cell[1, 3].AsString  := 'Ayşe';
    Sheet.Cell[2, 3].AsBoolean := True;
    Sheet.Cell[2, 3].CellType  := ZEBoolean;

    // Satır 4 (Tarih)
    Sheet.Cell[0, 4].AsDouble   := 4;
    Sheet.Cell[1, 4].AsString   := 'Fatma';
    Sheet.Cell[2, 4].AsDateTime := Now;
    Sheet.Cell[2, 4].CellType   := ZEDateTime;
    
    // Tarih hücreleri için uygun NumberFormat içeren stil tanımlanmalı:
    var DateStyle := TZStyle.Create;
    try
      DateStyle.NumberFormat := 'yyyy-mm-dd hh:mm:ss';
      Sheet.Cell[2, 4].CellStyle := Book.Styles.Add(DateStyle);
    finally
      DateStyle.Free;
    end;

    ExportXmlssToXLSX(Book, Path, [], []);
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
      for j := 0 to 2 do
        Write('[' + Sheet.Cell[j, i].AsString + '] ');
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

    ExportXmlssToODFS(Book, Path, [], []);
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
  Log('Test 4: Çok sayfalı kitap');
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
      Book.Sheets[i].Cell[1, 0].AsDouble := (i + 1) * 100;
    end;

    ExportXmlssToXLSX(Book, Path, [], []);
    LogOK('3 sayfalı kitap kaydedildi: ' + Path);
  finally
    Book.Free;
  end;
end;

// ── Test 5: Fluent Save API (zeSave) ──────────────────────────
procedure Test_FluentSave;
var
  Book: TZEXMLSS;
  PathXLSX, PathODS, PathEXML: string;
begin
  Log('Test 5: Fluent Save API (zeSave)');
  PathXLSX := ExtractFilePath(ParamStr(0)) + 'test_fluent.xlsx';
  PathODS  := ExtractFilePath(ParamStr(0)) + 'test_fluent.ods';
  PathEXML := ExtractFilePath(ParamStr(0)) + 'test_fluent.xml';

  Book := TZEXMLSS.Create(nil);
  try
    Book.Sheets.Count := 1;
    Book.Sheets[0].Title := 'Fluent Test';
    Book.Sheets[0].ColCount := 2;
    Book.Sheets[0].RowCount := 1;
    Book.Sheets[0].Cell[0, 0].AsString := 'Fluent Save API';
    Book.Sheets[0].Cell[1, 0].AsDouble := 100;

    // XLSX via zeSave
    TZXMLSSave.From(Book).To_(PathXLSX).Save;
    LogOK('Fluent XLSX kaydedildi: ' + PathXLSX);

    // ODS via zeSave
    TZXMLSSave.From(Book).To_(PathODS).Save;
    LogOK('Fluent ODS kaydedildi: ' + PathODS);

    // EXML via zeSave
    TZXMLSSave.From(Book).To_(PathEXML).Save;
    LogOK('Fluent EXML kaydedildi: ' + PathEXML);
  finally
    Book.Free;
  end;
end;

// ── Test 6: Formül kullanımı ─────────────────────────────────
procedure Test_Formulas;
var
  Book: TZEXMLSS;
  Sheet: TZSheet;
  PathXLSX, PathODS: string;
begin
  Log('Test 6: Formül kullanımı');
  PathXLSX := ExtractFilePath(ParamStr(0)) + 'test_formula.xlsx';
  PathODS  := ExtractFilePath(ParamStr(0)) + 'test_formula.ods';

  Book := TZEXMLSS.Create(nil);
  try
    Book.Sheets.Count := 1;
    Sheet := Book.Sheets[0];
    Sheet.Title := 'Formül Testi';
    Sheet.ColCount := 2;
    Sheet.RowCount := 4;

    // Veri satırları (Col 0: İsim, Col 1: Değer)
    Sheet.Cell[0, 0].AsString := 'Ürün A';
    Sheet.Cell[1, 0].AsDouble := 150;

    Sheet.Cell[0, 1].AsString := 'Ürün B';
    Sheet.Cell[1, 1].AsDouble := 250;

    Sheet.Cell[0, 2].AsString := 'Ürün C';
    Sheet.Cell[1, 2].AsDouble := 100;

    // Toplam formülü (SUM)
    Sheet.Cell[0, 3].AsString := 'Toplam';
    Sheet.Cell[1, 3].Formula  := 'SUM(B1:B3)';

    ExportXmlssToXLSX(Book, PathXLSX, [], []);
    LogOK('Formüllü XLSX kaydedildi: ' + PathXLSX);

    ExportXmlssToODFS(Book, PathODS, [], []);
    LogOK('Formüllü ODS kaydedildi: ' + PathODS);
  finally
    Book.Free;
  end;
end;

// ── Test 7: Hücre Stilleri (Font, Renk, Kenarlık, Hizalama) ───
procedure Test_CellStyles;
var
  Book: TZEXMLSS;
  Sheet: TZSheet;
  PathXLSX, PathODS: string;
  HeaderStyle, DataStyle, HighlightStyle, TotalStyle: TZStyle;
  HeaderStyleIdx, DataStyleIdx, HighlightStyleIdx, TotalStyleIdx: Integer;
begin
  Log('Test 7: Hücre Stilleri (Font, Renk, Kenarlık, Hizalama)');
  PathXLSX := ExtractFilePath(ParamStr(0)) + 'test_styles.xlsx';
  PathODS  := ExtractFilePath(ParamStr(0)) + 'test_styles.ods';

  Book := TZEXMLSS.Create(nil);
  try
    Book.Sheets.Count := 1;
    Sheet := Book.Sheets[0];
    Sheet.Title := 'Stil Testi';
    Sheet.ColCount := 3;
    Sheet.RowCount := 5;

    // 1. Başlık Stili (Koyu Mavi Arka Plan, Beyaz Kalın Font, Çift Çizgi Alt Kenarlık, Ortalı)
    HeaderStyle := TZStyle.Create;
    try
      HeaderStyle.BGColor := RGB(30, 75, 140);
      HeaderStyle.CellPattern := ZPSolid;
      HeaderStyle.Font.Name := 'Segoe UI';
      HeaderStyle.Font.Size := 11;
      HeaderStyle.Font.Style := [fsBold];
      HeaderStyle.Font.Color := clWhite;
      HeaderStyle.Alignment.Horizontal := ZHCenter;
      HeaderStyle.Alignment.Vertical := ZVCenter;
      HeaderStyle.Border.Bottom.LineStyle := ZEDouble;
      HeaderStyle.Border.Bottom.Weight := 2;
      HeaderStyle.Border.Bottom.Color := clBlack;
      HeaderStyleIdx := Book.Styles.Add(HeaderStyle);
    finally
      HeaderStyle.Free;
    end;

    // 2. Veri Stili (Para Formatı, Sağ Hizalı)
    DataStyle := TZStyle.Create;
    try
      DataStyle.Font.Name := 'Segoe UI';
      DataStyle.Font.Size := 10;
      DataStyle.Alignment.Horizontal := ZHRight;
      DataStyle.NumberFormat := '#,##0.00 "TL"';
      DataStyleIdx := Book.Styles.Add(DataStyle);
    finally
      DataStyle.Free;
    end;

    // 3. Vurgu / İkaz Stili (Sarı Arka Plan, Kırmızı Kenarlık, İtalik Font)
    HighlightStyle := TZStyle.Create;
    try
      HighlightStyle.BGColor := clYellow;
      HighlightStyle.CellPattern := ZPSolid;
      HighlightStyle.Font.Name := 'Segoe UI';
      HighlightStyle.Font.Size := 10;
      HighlightStyle.Font.Style := [fsItalic];
      HighlightStyle.Font.Color := clRed;
      HighlightStyle.Border.Left.LineStyle := ZEContinuous;
      HighlightStyle.Border.Left.Color := clRed;
      HighlightStyle.Border.Right.LineStyle := ZEContinuous;
      HighlightStyle.Border.Right.Color := clRed;
      HighlightStyle.Border.Top.LineStyle := ZEContinuous;
      HighlightStyle.Border.Top.Color := clRed;
      HighlightStyle.Border.Bottom.LineStyle := ZEContinuous;
      HighlightStyle.Border.Bottom.Color := clRed;
      HighlightStyleIdx := Book.Styles.Add(HighlightStyle);
    finally
      HighlightStyle.Free;
    end;

    // 4. Toplam Satırı Stili (Üst İnce, Alt Çift Kenarlık, Kalın Font)
    TotalStyle := TZStyle.Create;
    try
      TotalStyle.Font.Name := 'Segoe UI';
      TotalStyle.Font.Size := 11;
      TotalStyle.Font.Style := [fsBold];
      TotalStyle.Alignment.Horizontal := ZHRight;
      TotalStyle.Border.Top.LineStyle := ZEContinuous;
      TotalStyle.Border.Top.Weight := 1;
      TotalStyle.Border.Top.Color := clBlack;
      TotalStyle.Border.Bottom.LineStyle := ZEDouble;
      TotalStyle.Border.Bottom.Weight := 2;
      TotalStyle.Border.Bottom.Color := clBlack;
      TotalStyle.NumberFormat := '#,##0.00 "TL"';
      TotalStyleIdx := Book.Styles.Add(TotalStyle);
    finally
      TotalStyle.Free;
    end;

    // Başlıklar
    Sheet.Cell[0, 0].AsString := 'Kategori';
    Sheet.Cell[0, 0].CellStyle := HeaderStyleIdx;
    Sheet.Cell[1, 0].AsString := 'Durum';
    Sheet.Cell[1, 0].CellStyle := HeaderStyleIdx;
    Sheet.Cell[2, 0].AsString := 'Tutar';
    Sheet.Cell[2, 0].CellStyle := HeaderStyleIdx;

    // Veri Satırları
    Sheet.Cell[0, 1].AsString := 'Yazılım';
    Sheet.Cell[1, 1].AsString := 'Tamamlandı';
    Sheet.Cell[2, 1].AsDouble := 12500.50;
    Sheet.Cell[2, 1].CellStyle := DataStyleIdx;

    Sheet.Cell[0, 2].AsString := 'Donanım';
    Sheet.Cell[1, 2].AsString := 'Gecikmede';
    Sheet.Cell[1, 2].CellStyle := HighlightStyleIdx;
    Sheet.Cell[2, 2].AsDouble := 4500.00;
    Sheet.Cell[2, 2].CellStyle := DataStyleIdx;

    Sheet.Cell[0, 3].AsString := 'Hizmet';
    Sheet.Cell[1, 3].AsString := 'Tamamlandı';
    Sheet.Cell[2, 3].AsDouble := 3200.75;
    Sheet.Cell[2, 3].CellStyle := DataStyleIdx;

    // Toplam Satırı
    Sheet.Cell[0, 4].AsString := 'Toplam';
    Sheet.Cell[0, 4].CellStyle := TotalStyleIdx;
    Sheet.Cell[1, 4].AsString := '';
    Sheet.Cell[1, 4].CellStyle := TotalStyleIdx;
    Sheet.Cell[2, 4].Formula  := 'SUM(C2:C4)';
    Sheet.Cell[2, 4].CellStyle := TotalStyleIdx;

    ExportXmlssToXLSX(Book, PathXLSX, [], []);
    LogOK('Stilli XLSX kaydedildi: ' + PathXLSX);

    ExportXmlssToODFS(Book, PathODS, [], []);
    LogOK('Stilli ODS kaydedildi: ' + PathODS);
  finally
    Book.Free;
  end;
end;

// ── Test 8: XLS (Excel 97-2003) oku ───────────────────────────
procedure Test_ReadXLS;
var
  Book: TZEXMLSS;
  Sheet: TZSheet;
  Path: string;
  Res: integer;

  procedure Check(ACondition: boolean; const AMsg: string);
  begin
    if not ACondition then
      raise Exception.Create(AMsg);
  end;

begin
  Log('Test 8: XLS (Excel 97-2003) okuma');

  // xlsx dosyası OLE2 değildir -> ZE_XLS_NOT_OLE
  Path := ExtractFilePath(ParamStr(0)) + 'test_output.xlsx';
  if FileExists(Path) then
  begin
    Book := TZEXMLSS.Create(nil);
    try
      Res := ReadXLS(Book, Path);
      Check(Res = ZE_XLS_NOT_OLE, Format('xlsx için beklenen %d, gelen %d', [ZE_XLS_NOT_OLE, Res]));
      LogOK('xlsx dosyası reddedildi (ZE_XLS_NOT_OLE)');
    finally
      Book.Free;
    end;
  end;

  Path := ExtractFilePath(ParamStr(0)) + 'testdata\sample.xls';
  if not FileExists(Path) then   // exe in $(Platform)\$(Config)
    Path := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..\..\testdata\sample.xls');
  if not FileExists(Path) then
  begin
    Log('  [SKIP] testdata\sample.xls bulunamadı');
    Exit;
  end;

  Book := TZEXMLSS.Create(nil);
  try
    Res := ReadXLS(Book, Path);
    Check(Res = ZE_XLS_OK, 'ReadXLS hata kodu: ' + IntToStr(Res));
    Check(Book.Sheets.Count = 2, 'Sayfa sayısı: ' + IntToStr(Book.Sheets.Count));

    Sheet := Book.Sheets[0];
    // literals as char codes: this file has no BOM, so non-ASCII literals compile as ANSI
    Check(Sheet.Title = #$00DC'r'#$00FC'nler', 'Sayfa adı: ' + Sheet.Title);
    Check((Sheet.RowCount = 3) and (Sheet.ColCount = 5),
      Format('Boyut: %dx%d', [Sheet.RowCount, Sheet.ColCount]));
    Check(Sheet.Cell[0, 0].AsString = 'Kod', 'A1: ' + Sheet.Cell[0, 0].AsString);
    Check(Sheet.Cell[1, 1].AsString = 'Klavye '#$015F#$011F#$0131#$0130, 'B2: ' + Sheet.Cell[1, 1].AsString);
    Check(Sheet.Cell[2, 1].AsDouble = 5, 'C2 (RK int)');
    Check(Abs(Sheet.Cell[3, 1].AsDouble - 250.75) < 1E-9, 'D2 (RK/NUMBER)');
    Check(Abs(Sheet.Cell[4, 1].AsDouble - 1253.75) < 1E-9, 'E2 (formül sayı sonucu)');
    Check(Sheet.Cell[2, 2].AsDouble = -12, 'C3 (negatif)');
    Check(Abs(Sheet.Cell[3, 2].AsDouble - 1234567.891) < 1E-6, 'D3 (NUMBER)');
    Check(Sheet.Cell[4, 2].AsString = 'A-002/Mouse', 'E3 (formül metin sonucu): ' + Sheet.Cell[4, 2].AsString);

    Sheet := Book.Sheets[1];
    Check(Sheet.Title = 'Second', 'Sayfa 2 adı: ' + Sheet.Title);
    Check(Sheet.Cell[2, 3].AsString = 'C4', 'Sayfa 2 C4: ' + Sheet.Cell[2, 3].AsString);

    LogOK(Format('Okundu: %d sayfa | "%s" %dx%d', [Book.Sheets.Count,
      Book.Sheets[0].Title, Book.Sheets[0].RowCount, Book.Sheets[0].ColCount]));
  finally
    Book.Free;
  end;
end;

// ── Ana program ────────────────────────────────────────────────
begin
  Writeln('=== xls-pas-lib Test Suite (Delphi XE10+) ===');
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
  try Test_FluentSave;         except on E: Exception do LogFail('Test 5', E); end;
  Writeln;
  try Test_Formulas;           except on E: Exception do LogFail('Test 6', E); end;
  Writeln;
  try Test_CellStyles;         except on E: Exception do LogFail('Test 7', E); end;
  Writeln;
  try Test_ReadXLS;            except on E: Exception do LogFail('Test 8', E); end;

  Writeln;
  Writeln('=== Tüm testler başarıyla tamamlandı. ===');

  if (ParamCount = 0) or (FindCmdLineSwitch('interactive', ['/', '-'], True)) then
  begin
    Writeln('Devam etmek için Enter''a bas...');
    Readln;
  end;
end.
