# xls-pas-lib

Modernized ZEXMLSS library for **Delphi 10.4 Sydney and above**.

Based on [ZEXMLSS by Ruslan V. Neborak](https://github.com/Avemey/zexmlss) (zLib license).

## What changed from original ZEXMLSS

| File | Lines before | Lines after | Key changes |
|---|---|---|---|
| `zexml.inc` | 80 | 40 | Single ZIP backend define (`SYSTEMZIP`), min version guard |
| `compver.inc` | 120 | 45 | Delphi 1–XE2 blocks removed; `DELPHI_104_UP/11_UP/12_UP` |
| `zeZipper.pas` | 988 | 447 | Rewritten: `System.Zip` only; full `TUnZipper` event API |
| `zexmlss.pas` | 6202 | 6197 | FPC blocks removed; uses cleaned; 317 Cyrillic comments → EN |
| `zsspxml.pas` | 4023 | 3815 | Preprocessor applied; 317 Cyrillic → EN; FPC/LConv removed |
| `zexlsx.pas` | 7588 | 7540 | ZIP backend unified; `sLineBreak`; Cyrillic → EN |
| `zeodfs.pas` | 7007 | 6263 | 62 ifdefs resolved; ODS ZIP via zeZipper; Cyrillic → EN |
| `zesavecommon.pas` | 742 | 713 | FPC blocks removed; Cyrillic → EN |
| `zeformula.pas` | 899 | 879 | FPC blocks removed; Cyrillic → EN |
| `zexmlssutils.pas` | 2791 | 2770 | FPC blocks removed; Cyrillic → EN |
| `zearchhelper.pas` | 130 | 126 | FPC blocks removed; Cyrillic → EN |
| `zenumberformats.pas` | 3627 | 3615 | Minor ifdef cleanup |
| `zeSave.pas` | 519 | 432 | Rewritten: `TAnsiToCPConverter`/`zeZippy` removed; UTF-8 only |
| `zeSaveXLSX.pas` | 47 | 46 | Rewritten: clean uses, no legacy params |
| `zeSaveEXML.pas` | 38 | 45 | Rewritten: clean uses |
| `zeSaveODS.pas` | 47 | 46 | Rewritten: clean uses |
| `duansistr.pas` | 49 | 49 | CRLF normalized |

## Requirements

- **Delphi 10.4 Sydney** or above (Win32/Win64)
- No external components or DLLs
- `System.Zip` (built-in since Delphi XE8)

## Removed / not supported

- FPC / Lazarus (use original ZEXMLSS)
- Delphi 5 / 6 / 7 / 2007 / XE / XE2
- Legacy ZIP backends: KAZip, JCL7z, Abbrevia, SciZip, Synzip
- `TAnsiToCPConverter` encoding API (UTF-8 only)
- `zeZippy.pas` / `zeZippyXE2.pas` / `zeZippyAB.pas` (replaced by `zeZipper.pas`)
- `odszipuses.inc` (ODS ZIP now uses `zeZipper`)

## Preserved

- Full XLSX read/write (`zexlsx.pas`)
- Full ODS read/write (`zeodfs.pas`)
- Excel XML SpreadSheet read/write (`zexmlssutils.pas`)
- Conditional formatting, charts, drawings
- Fluent save API (`zeSave` / `zeSaveXLSX` / `zeSaveODS` / `zeSaveEXML`)
- Formula support (`zeformula.pas`)
