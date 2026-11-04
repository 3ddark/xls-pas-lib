# Projeye Entegrasyon Rehberi

## Yöntem 1 — Search Path (Önerilen, en basit)

Kütüphaneyi kurulum gerektirmeden doğrudan projeye ekle.

**Adımlar:**

1. `src/` klasörünü bir yere kopyala (örnek: `C:\Libs\xls-pas-lib\src`)

2. Delphi IDE'de projeyi aç

3. `Project → Options → Delphi Compiler → Search Path` bölümüne ekle:
   ```
   C:\Libs\xls-pas-lib\src
   ```

4. İhtiyaç duyduğun unit'leri `uses` bloğuna ekle:
   ```delphi
   uses
     zexmlss,    // Ana veri modeli
     zexlsx,     // XLSX okuma/yazma
     zexls,      // XLS (Excel 97-2003) okuma
     zeodfs,     // ODS okuma/yazma
     zeSaveXLSX, // Fluent API
     zeSave;     // Fluent API base
   ```

---

## Yöntem 2 — Runtime Package (.dpk)

Birden fazla proje aynı kütüphaneyi kullanıyorsa pakete derle.

**Adımlar:**

1. Delphi'de `File → Open → xlspaslib.dpk` dosyasını aç

2. Package Manager'da `Compile` butonuna tıkla  
   → `xlspaslib.bpl` ve `xlspaslib.dcp` oluşur

3. Ana projeye bağla:
   `Project → Options → Packages → Runtime Packages`:
   ```
   xlspaslib
   ```

4. `.bpl` dosyasını `$(BDS)\bin` veya EXE'nin yanına kopyala

---

## Yöntem 3 — Mevcut Projeye .pas Dosyası Ekle

En basit, bağımlılık yok, her şey tek EXE'de.

1. Kullandığın unit'lerin `.pas` dosyalarını proje klasörüne kopyala
2. `Project → Add to Project` ile ekle
3. `uses` bloğuna ekle

**Not:** Bu yöntemde tüm kütüphaneyi eklemek zorunda değilsin.  
Sadece ihtiyaç duyduklarını al:

| İhtiyaç | Gerekli unit'ler |
|---|---|
| Sadece XLSX yaz | `zexmlss`, `zexlsx`, `zeZipper`, `zsspxml`, `zesavecommon`, `zenumberformats`, `zeformula`, `duansistr`, `zearchhelper` |
| XLSX + oku | + `zexmlssutils` |
| XLS (97-2003) oku | `zexmlss`, `zexls` (+ `zexmlss` bağımlılıkları) |
| ODS yaz/oku | + `zeodfs` |
| Fluent API | + `zeSave`, `zeSaveXLSX`, `zeSaveODS`, `zeSaveEXML` |

---

## Mevcut Koduna Entegrasyon

Daha önce konuştuğumuz `TfrmGrid` export kısmına entegrasyon:

```delphi
// frmGrid.pas
uses
  zexmlss,
  zexlsx;

procedure TfrmGrid<TE, TS>.mniExportExcelClick(Sender: TObject);
var
  VisibleIds: TArray<Int64>;
  ExportQry:  TFDQuery;
  XlsPath:    string;
  Book:       TZEXMLSS;
begin
  XlsPath := GetExportFilePath; // .xlsx uzantılı
  if XlsPath = '' then Exit;

  VisibleIds := CollectVisibleIds;
  if Length(VisibleIds) = 0 then Exit;

  ExportQry := nil;
  Book      := nil;
  Screen.Cursor := crHourGlass;
  try
    ExportQry := BuildExportQuery(VisibleIds);
    ExportQry.Open;

    Book := DatasetToXlss(ExportQry);  // aşağıda
    ExportXmlssToXLSX(Book, XlsPath, nil, nil);

    ShellExecute(0, 'open', PChar(XlsPath), nil, nil, SW_SHOWNORMAL);
  finally
    FreeAndNil(Book);
    FreeAndNil(ExportQry);
    Screen.Cursor := crDefault;
  end;
end;

// TDataSet → TZEXMLSS dönüşümü
function TfrmGrid<TE, TS>.DatasetToXlss(ADs: TDataSet): TZEXMLSS;
var
  Sheet: TZSheet;
  Field: TField;
  Row, Col: integer;
begin
  Result := TZEXMLSS.Create(nil);
  Result.Sheets.Count := 1;
  Sheet := Result.Sheets[0];
  Sheet.Title := Self.Caption;

  // Başlık satırı
  Col := 0;
  for Field in ADs.Fields do
  begin
    Sheet.Cell[0, Col].AsString := Field.DisplayLabel;
    Inc(Col);
  end;

  // Veri satırları
  Row := 1;
  ADs.First;
  while not ADs.Eof do
  begin
    Col := 0;
    for Field in ADs.Fields do
    begin
      case Field.DataType of
        ftInteger, ftLargeint, ftSmallint:
          begin
            Sheet.Cell[Row, Col].AsDouble  := Field.AsFloat;
            Sheet.Cell[Row, Col].CellType  := ZENumber;
          end;
        ftFloat, ftCurrency, ftBCD, ftFMTBcd:
          begin
            Sheet.Cell[Row, Col].AsDouble  := Field.AsFloat;
            Sheet.Cell[Row, Col].CellType  := ZENumber;
          end;
        ftDate, ftDateTime, ftTimeStamp:
          begin
            Sheet.Cell[Row, Col].AsDateTime := Field.AsDateTime;
            Sheet.Cell[Row, Col].CellType   := ZEDateTime;
          end;
        ftBoolean:
          begin
            Sheet.Cell[Row, Col].AsBoolean := Field.AsBoolean;
            Sheet.Cell[Row, Col].CellType  := ZEBoolean;
          end;
      else
        Sheet.Cell[Row, Col].AsString := Field.AsString;
        Sheet.Cell[Row, Col].CellType := ZEString;
      end;
      Inc(Col);
    end;
    Inc(Row);
    ADs.Next;
  end;
end;
```

---

## Test Projesi

`test/XlsLibTest.dpr` konsol uygulamasını aç:

```
test/
  XlsLibTest.dpr    ← bunu Delphi'de aç
  XlsLibTest.dproj
```

`Project Options → Search Path` → `..\src` ekle → `Run (F9)`

Başarılı çıktı:
```
=== xls-pas-lib Test Suite ===
Test 1: XLSX oluşturma ve kaydetme
  [OK] Kaydedildi: ...\test_output.xlsx
Test 2: XLSX okuma
  [OK] Sayfa: "Test Sayfası" | Satır: 5 | Kolon: 3
...
```
