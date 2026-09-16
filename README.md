# xls-pas-lib

Modernized ZEXMLSS library for **Delphi XE10 (10 Seattle) and above** (Win32/Win64).

Based on [ZEXMLSS by Ruslan V. Neborak](https://github.com/Avemey/zexmlss) (zLib license).

## Requirements

- **Delphi XE10 (10 Seattle) and above** (10.0, 10.1 Berlin, 10.2 Tokyo, 10.3 Rio, 10.4 Sydney, 11 Alexandria, 12 Athens)
- Pure Delphi base RTL/VCL libraries only (`System.Zip`, `System.Classes`, `System.SysUtils`, `Vcl.Graphics`)
- No external 3rd-party components, DLLs, or external zip tools

## Key Features & Modernizations

- **Pure Base Libraries**: Built on Embarcadero standard RTL `System.Zip` (`TZipFile`).
- **Zero External Dependencies**: All legacy 3rd-party ZIP components (KAZip, JCL7z, Abbrevia, SciZip, Synzip, zeZippy) removed.
- **Clean Delphi Compiler Output**: 0 compilation errors across 32-bit and 64-bit targets.
- **Native Unicode & UTF-8**: Direct modern Unicode string and stream handling.
- **Full Format Support**:
  - XLSX read and write (`zexlsx.pas`)
  - ODS read and write (`zeodfs.pas`)
  - Excel XML SpreadSheet read and write (`zexmlssutils.pas`)
- **Fluent Save API**: Convenient saving via `zeSave`, `zeSaveXLSX`, `zeSaveODS`, `zeSaveEXML`.

## What Changed from Original ZEXMLSS

| File | Key Changes |
|---|---|
| `zexml.inc` | Single ZIP backend define (`SYSTEMZIP`), minimum target guarded for Delphi XE10+ |
| `compver.inc` | Clean version defines (`DELPHI_100_UP`, `101`, `102`, `103`, `104`, `11`, `12`) |
| `zeZipper.pas` | Built on `System.Zip`, fixed path separators to standard ZIP forward slashes `/`, fixed `TZipHeader` cast memory corruption |
| `zexmlss.pas` | Removed residual FPC blocks, normalized unit scope references |
| `zsspxml.pas` | Preprocessor applied, FPC/LConv removed, UTF-8 clean |
| `zexlsx.pas` | ZIP backend unified, fixed relation array range checks, clean uses |
| `zeodfs.pas` | Ifdef cleanup, ODS ZIP via `zeZipper`, Cyrillic comments updated |
| `zexmlssutils.pas` | Eliminated all 17 implicit conversion warnings (typecasted enums, byte/word bounds) |
| `zearchhelper.pas` | Updated unit scope to `Winapi.Windows` |
| `zeSave.pas` | Modernized fluent interface, UTF-8 default |

## Quick Start

```delphi
uses
  zexmlss, zexlsx, zeSave, zeSaveXLSX;

procedure CreateAndSaveExcel;
var
  Book: TZEXMLSS;
  Sheet: TZSheet;
begin
  Book := TZEXMLSS.Create(nil);
  try
    Book.Sheets.Count := 1;
    Sheet := Book.Sheets[0];
    Sheet.Title := 'Satışlar';
    Sheet.ColCount := 3;
    Sheet.RowCount := 2;

    // Satır 0 (Başlık)
    Sheet.Cell[0, 0].AsString := 'Ürün';
    Sheet.Cell[1, 0].AsString := 'Miktar';
    Sheet.Cell[2, 0].AsString := 'Fiyat';

    // Satır 1 (Veri)
    Sheet.Cell[0, 1].AsString := 'Klavye';
    Sheet.Cell[1, 1].AsDouble := 5;
    Sheet.Cell[2, 1].AsDouble := 250.00;

    // Doğrudan export:
    ExportXmlssToXLSX(Book, 'satislar.xlsx', [], []);

    // veya Fluent API:
    // TZXMLSSave.From(Book).To_('satislar.xlsx').Save;
  finally
    Book.Free;
  end;
end;
```

## Running Tests

Open `src/XlsLibTest.dpr` in Delphi IDE or compile from command line:
```powershell
dcc32 -NSSystem;System.Win;Winapi;Vcl;Data;Xml XlsLibTest.dpr
.\XlsLibTest.exe -auto
```
