//****************************************************************
// Read xls (Excel 97-2003, BIFF8) into TZEXMLSS
// Cell values only (text, numbers, cached formula results); no styles, merges or comments.
// OLE2 compound file -> "Workbook" stream -> worksheets (BOUNDSHEET) + shared strings (SST + CONTINUE).
// Added to this library for Ths ERP (same API style as ReadXLSX).
//****************************************************************
unit zexls;

{$I zexml.inc}
{$I compver.inc}

interface

uses
  {$IFDEF ZE_UNIT_SCOPE}
  System.SysUtils, System.Classes,
  {$ELSE}
  SysUtils, Classes, zecompat,
  {$ENDIF}
  zexmlss;

const
  ZE_XLS_OK = 0;
  ZE_XLS_NOT_OLE = 1;          // not an OLE2 compound file
  ZE_XLS_NO_WORKBOOK = 2;      // no "Workbook" stream
  ZE_XLS_NOT_BIFF8 = 3;        // BIFF5 or older
  ZE_XLS_ENCRYPTED = 4;        // password protected
  ZE_XLS_CORRUPT = 5;          // broken structure

// Reads every worksheet of an .xls file; Result = 0 on success (ZE_XLS_* otherwise)
function ReadXLS(var XMLSS: TZEXMLSS; FileName: string): integer;
function ReadXLSStream(var XMLSS: TZEXMLSS; Stream: TStream): integer;

implementation

uses
  {$IFDEF ZE_UNIT_SCOPE}
  System.Math, System.Generics.Collections;
  {$ELSE}
  Math;
  {$ENDIF}

const
  CFB_SIGNATURE: array[0..7] of Byte = ($D0, $CF, $11, $E0, $A1, $B1, $1A, $E1);
  CFB_END_OF_CHAIN = $FFFFFFFE;
  CFB_FREE = $FFFFFFFF;

  BIFF_BOF = $0809;
  BIFF_EOF = $000A;
  BIFF_FILEPASS = $002F;
  BIFF_BOUNDSHEET = $0085;
  BIFF_SST = $00FC;
  BIFF_CONTINUE = $003C;
  BIFF_LABELSST = $00FD;
  BIFF_LABEL = $0204;
  BIFF_NUMBER = $0203;
  BIFF_RK = $027E;
  BIFF_MULRK = $00BD;
  BIFF_FORMULA = $0006;
  BIFF_STRING = $0207;
  BIFF_BOOLERR = $0205;
  BIFF8_VERSION = $0600;

type
  EZEXls = class(Exception)
  public
    Code: integer;
    constructor CreateCode(ACode: integer; const AMessage: string);
  end;

  TZEXlsCell = record
    Row, Col: integer;
    Text: string;
    IsNumber: boolean;
    Number: double;
  end;

  TZEXlsSheetInfo = record
    Name: string;
    Position: Int64;
  end;

  {$IFDEF ZE_GENERICS}
  // SST + CONTINUE: string characters may be split at a record boundary (new part starts with an option byte)
  TZEXlsSegmentReader = record
    Segments: TList<TBytes>;
    Seg, Pos: integer;
    function AtSegmentEnd: boolean;
    procedure NextSegment;
    function ReadByte: Byte;
    function ReadU16: Word;
    function ReadU32: Cardinal;
    procedure Skip(ACount: integer);
    function ReadUnicodeString: string;
  end;
  {$ENDIF}

constructor EZEXls.CreateCode(ACode: integer; const AMessage: string);
begin
  inherited Create(AMessage);
  Code := ACode;
end;

{$IFDEF ZE_GENERICS}

function U16(const AData: TBytes; AOffset: Int64): Word; inline;
begin
  Result := AData[AOffset] or (Word(AData[AOffset + 1]) shl 8);
end;

function U32(const AData: TBytes; AOffset: Int64): Cardinal; inline;
begin
  Result := U16(AData, AOffset) or (Cardinal(U16(AData, AOffset + 2)) shl 16);
end;

procedure Corrupt(const AMessage: string);
begin
  raise EZEXls.CreateCode(ZE_XLS_CORRUPT, AMessage);
end;

function TZEXlsSegmentReader.AtSegmentEnd: boolean;
begin
  Result := Pos >= Length(Segments[Seg]);
end;

procedure TZEXlsSegmentReader.NextSegment;
begin
  Inc(Seg);
  Pos := 0;
  if Seg >= Segments.Count then
    Corrupt('SST: unexpected end of data');
end;

function TZEXlsSegmentReader.ReadByte: Byte;
begin
  while AtSegmentEnd do
    NextSegment;
  Result := Segments[Seg][Pos];
  Inc(Pos);
end;

function TZEXlsSegmentReader.ReadU16: Word;
begin
  Result := ReadByte;
  Result := Result or (Word(ReadByte) shl 8);
end;

function TZEXlsSegmentReader.ReadU32: Cardinal;
begin
  Result := ReadU16;
  Result := Result or (Cardinal(ReadU16) shl 16);
end;

procedure TZEXlsSegmentReader.Skip(ACount: integer);
var
  LStep: integer;
begin
  while ACount > 0 do
  begin
    while AtSegmentEnd do
      NextSegment;
    LStep := Min(ACount, Length(Segments[Seg]) - Pos);
    Inc(Pos, LStep);
    Dec(ACount, LStep);
  end;
end;

// XLUnicodeRichExtendedString (SST item)
function TZEXlsSegmentReader.ReadUnicodeString: string;
var
  LLen, LRuns, LDone, LTake, i: integer;
  LFlags: Byte;
  LHigh: boolean;
  LExt: Cardinal;
  LBuf: TBytes;
begin
  LLen := ReadU16;
  LFlags := ReadByte;
  LHigh := (LFlags and $01) <> 0;
  LRuns := 0;
  LExt := 0;
  if (LFlags and $08) <> 0 then
    LRuns := ReadU16;
  if (LFlags and $04) <> 0 then
    LExt := ReadU32;

  SetLength(Result, LLen);
  LDone := 0;
  while LDone < LLen do
  begin
    if AtSegmentEnd then
    begin
      NextSegment;
      LHigh := (ReadByte and $01) <> 0;
    end;
    LBuf := Segments[Seg];
    if LHigh then
    begin
      LTake := Min(LLen - LDone, (Length(LBuf) - Pos) div 2);
      for i := 0 to LTake - 1 do
        Result[LDone + i + 1] := Char(LBuf[Pos + i * 2] or (Word(LBuf[Pos + i * 2 + 1]) shl 8));
      Inc(Pos, LTake * 2);
    end
    else
    begin
      LTake := Min(LLen - LDone, Length(LBuf) - Pos);
      for i := 0 to LTake - 1 do
        Result[LDone + i + 1] := Char(LBuf[Pos + i]);
      Inc(Pos, LTake);
    end;
    if LTake = 0 then
      Corrupt('SST: invalid string data');
    Inc(LDone, LTake);
  end;
  Skip(LRuns * 4 + integer(LExt));
end;

function RkValue(ARk: Cardinal): double;
var
  LBits: Int64;
begin
  if (ARk and $02) <> 0 then
    Result := integer(ARk and $FFFFFFFC) div 4    // 30 bit signed integer
  else
  begin
    LBits := Int64(ARk and $FFFFFFFC) shl 32;     // upper 30 bits of an IEEE double
    Result := PDouble(@LBits)^;
  end;
  if (ARk and $01) <> 0 then
    Result := Result / 100;
end;

// XLUnicodeString (LABEL / STRING record): cch u16 + flags + characters
function RecordString(const AData: TBytes; AOffset: integer): string;
var
  LLen, i: integer;
begin
  LLen := U16(AData, AOffset);
  if AOffset + 3 > Length(AData) then
    Corrupt('BIFF: invalid string');
  SetLength(Result, LLen);
  if (AData[AOffset + 2] and $01) <> 0 then
  begin
    if AOffset + 3 + LLen * 2 > Length(AData) then
      Corrupt('BIFF: invalid string');
    for i := 0 to LLen - 1 do
      Result[i + 1] := Char(U16(AData, AOffset + 3 + i * 2));
  end
  else
  begin
    if AOffset + 3 + LLen > Length(AData) then
      Corrupt('BIFF: invalid string');
    for i := 0 to LLen - 1 do
      Result[i + 1] := Char(AData[AOffset + 3 + i]);
  end;
end;

// ShortXLUnicodeString (BOUNDSHEET name): cch u8 + flags + characters
function ShortRecordString(const AData: TBytes; AOffset: integer): string;
var
  LLen, i: integer;
begin
  Result := '';
  if AOffset + 2 > Length(AData) then
    Exit;
  LLen := AData[AOffset];
  SetLength(Result, LLen);
  if (AData[AOffset + 1] and $01) <> 0 then
    for i := 0 to LLen - 1 do
      Result[i + 1] := Char(U16(AData, AOffset + 2 + i * 2))
  else
    for i := 0 to LLen - 1 do
      Result[i + 1] := Char(AData[AOffset + 2 + i]);
end;

// ---- OLE2 compound file: bytes of the workbook stream
function ReadWorkbookStream(const AFile: TBytes): TBytes;
var
  LSectorSize, LMiniSectorSize, LCutoff, LDirStart, LMiniFatStart, LDifatSector: Cardinal;
  LFatCount, LDifatCount, LPerSector: Cardinal;
  LFat, LMiniFat, LDifat: TList<Cardinal>;
  LDir, LMiniStream, LChain: TBytes;
  i, j, LEntries, LNameLen: integer;
  LName: string;
  LStart, LSize: Cardinal;

  function SectorOffset(ASector: Cardinal): Int64;
  begin
    Result := (Int64(ASector) + 1) * LSectorSize;
  end;

  function ReadChain(AStart: Cardinal; const ATable: TList<Cardinal>; AUnit: Cardinal;
    const ASource: TBytes; ASourceIsMini: boolean): TBytes;
  var
    LSector: Cardinal;
    LSectors: TList<Cardinal>;
    LOffset: Int64;
    k: integer;
  begin
    LSectors := TList<Cardinal>.Create;
    try
      LSector := AStart;
      while (LSector <> CFB_END_OF_CHAIN) and (LSector <> CFB_FREE) do
      begin
        if (Int64(LSector) >= ATable.Count) or (LSectors.Count > ATable.Count) then
          Corrupt('CFB: broken sector chain');
        LSectors.Add(LSector);
        LSector := ATable[LSector];
      end;
      SetLength(Result, Int64(LSectors.Count) * AUnit);
      for k := 0 to LSectors.Count - 1 do
      begin
        if ASourceIsMini then
          LOffset := Int64(LSectors[k]) * AUnit
        else
          LOffset := SectorOffset(LSectors[k]);
        if LOffset + AUnit > Length(ASource) then
          Corrupt('CFB: sector out of range');
        Move(ASource[LOffset], Result[Int64(k) * AUnit], AUnit);
      end;
    finally
      LSectors.Free;
    end;
  end;

  procedure AddTableSector(ATable: TList<Cardinal>; ASector: Cardinal);
  var
    k: integer;
    LOff: Int64;
  begin
    LOff := SectorOffset(ASector);
    if LOff + LSectorSize > Length(AFile) then
      Corrupt('CFB: table sector out of range');
    for k := 0 to integer(LSectorSize div 4) - 1 do
      ATable.Add(U32(AFile, LOff + k * 4));
  end;

begin
  if (Length(AFile) < 512) or not CompareMem(@AFile[0], @CFB_SIGNATURE[0], 8) then
    raise EZEXls.CreateCode(ZE_XLS_NOT_OLE, 'Not an Excel 97-2003 (.xls) file');

  LSectorSize := Cardinal(1) shl U16(AFile, $1E);
  LMiniSectorSize := Cardinal(1) shl U16(AFile, $20);
  LFatCount := U32(AFile, $2C);
  LDirStart := U32(AFile, $30);
  LCutoff := U32(AFile, $38);
  LMiniFatStart := U32(AFile, $3C);
  LDifatSector := U32(AFile, $44);
  LDifatCount := U32(AFile, $48);
  LPerSector := LSectorSize div 4;

  LFat := TList<Cardinal>.Create;
  LMiniFat := TList<Cardinal>.Create;
  LDifat := TList<Cardinal>.Create;
  try
    // DIFAT: 109 entries in the header + chained DIFAT sectors
    for i := 0 to 108 do
      LDifat.Add(U32(AFile, $4C + i * 4));
    for i := 1 to integer(LDifatCount) do
    begin
      if (LDifatSector = CFB_END_OF_CHAIN) or (LDifatSector = CFB_FREE) or
         (SectorOffset(LDifatSector) + LSectorSize > Length(AFile)) then
        Break;
      for j := 0 to integer(LPerSector) - 2 do
        LDifat.Add(U32(AFile, SectorOffset(LDifatSector) + j * 4));
      LDifatSector := U32(AFile, SectorOffset(LDifatSector) + (LPerSector - 1) * 4);
    end;
    for i := 0 to Min(integer(LFatCount), LDifat.Count) - 1 do
      AddTableSector(LFat, LDifat[i]);

    LDir := ReadChain(LDirStart, LFat, LSectorSize, AFile, false);

    LChain := ReadChain(LMiniFatStart, LFat, LSectorSize, AFile, false);
    for i := 0 to Length(LChain) div 4 - 1 do
      LMiniFat.Add(U32(LChain, i * 4));

    // root entry (0) holds the mini stream
    LMiniStream := nil;
    if Length(LDir) >= 128 then
      LMiniStream := ReadChain(U32(LDir, 116), LFat, LSectorSize, AFile, false);

    LEntries := Length(LDir) div 128;
    for i := 0 to LEntries - 1 do
    begin
      if LDir[i * 128 + 66] <> 2 then   // stream entries only
        Continue;
      LNameLen := U16(LDir, i * 128 + 64) div 2 - 1;
      if (LNameLen <= 0) or (LNameLen > 31) then
        Continue;
      SetLength(LName, LNameLen);
      for j := 0 to LNameLen - 1 do
        LName[j + 1] := Char(U16(LDir, i * 128 + j * 2));
      if SameText(LName, 'Book') then
        raise EZEXls.CreateCode(ZE_XLS_NOT_BIFF8, 'Only Excel 97-2003 (BIFF8) .xls files are supported');
      if not SameText(LName, 'Workbook') then
        Continue;

      LStart := U32(LDir, i * 128 + 116);
      LSize := U32(LDir, i * 128 + 120);
      if LSize < LCutoff then
        Result := ReadChain(LStart, LMiniFat, LMiniSectorSize, LMiniStream, true)
      else
        Result := ReadChain(LStart, LFat, LSectorSize, AFile, false);
      if Cardinal(Length(Result)) < LSize then
        Corrupt('CFB: stream is truncated');
      SetLength(Result, LSize);
      Exit;
    end;
    raise EZEXls.CreateCode(ZE_XLS_NO_WORKBOOK, 'Workbook stream not found');
  finally
    LDifat.Free;
    LMiniFat.Free;
    LFat.Free;
  end;
end;

// ---- BIFF8 workbook stream -> XMLSS sheets
procedure ReadBiff(var XMLSS: TZEXMLSS; const AStream: TBytes);
var
  LPos, LLen, LCount, LSheetNo, i: integer;
  LId: Word;
  LData: TBytes;
  LSst: TArray<string>;
  LSheets: TList<TZEXlsSheetInfo>;
  LSheetInfo: TZEXlsSheetInfo;
  LSegments: TList<TBytes>;
  LReader: TZEXlsSegmentReader;
  LCells: TList<TZEXlsCell>;
  LCell: TZEXlsCell;
  LBits: Int64;
  LPendingRow, LPendingCol, LMaxRow, LMaxCol: integer;
  LSheet: TZSheet;

  function NextRecord: boolean;
  begin
    Result := LPos + 4 <= Length(AStream);
    if not Result then
      Exit;
    LId := U16(AStream, LPos);
    LLen := U16(AStream, LPos + 2);
    if LPos + 4 + LLen > Length(AStream) then
      Corrupt('BIFF: record out of range');
    LData := Copy(AStream, LPos + 4, LLen);
    Inc(LPos, 4 + LLen);
  end;

  procedure AddText(ARow, ACol: integer; const AText: string);
  var
    C: TZEXlsCell;
  begin
    C.Row := ARow;
    C.Col := ACol;
    C.Text := AText;
    C.IsNumber := false;
    C.Number := 0;
    LCells.Add(C);
  end;

  procedure AddNumber(ARow, ACol: integer; AValue: double);
  var
    C: TZEXlsCell;
  begin
    C.Row := ARow;
    C.Col := ACol;
    C.Text := '';
    C.IsNumber := true;
    C.Number := AValue;
    LCells.Add(C);
  end;

begin
  LPos := 0;
  if not NextRecord or (LId <> BIFF_BOF) or (LLen < 2) or (U16(LData, 0) <> BIFF8_VERSION) then
    raise EZEXls.CreateCode(ZE_XLS_NOT_BIFF8, 'Only Excel 97-2003 (BIFF8) .xls files are supported');

  LSheets := TList<TZEXlsSheetInfo>.Create;
  LCells := TList<TZEXlsCell>.Create;
  try
    // globals: worksheet positions + shared string table
    LSst := nil;
    while NextRecord and (LId <> BIFF_EOF) do
      case LId of
        BIFF_FILEPASS:
          raise EZEXls.CreateCode(ZE_XLS_ENCRYPTED, 'The Excel file is password protected');
        BIFF_BOUNDSHEET:
          if (LLen >= 8) and (LData[5] = 0) then   // worksheet (not chart / macro sheet)
          begin
            LSheetInfo.Position := U32(LData, 0);
            LSheetInfo.Name := ShortRecordString(LData, 6);
            LSheets.Add(LSheetInfo);
          end;
        BIFF_SST:
          begin
            if LLen < 8 then
              Corrupt('SST: invalid record');
            LSegments := TList<TBytes>.Create;
            try
              LSegments.Add(Copy(LData, 8, LLen - 8));
              LCount := U32(LData, 4);
              while (LPos + 4 <= Length(AStream)) and (U16(AStream, LPos) = BIFF_CONTINUE) do
              begin
                NextRecord;
                LSegments.Add(LData);
              end;
              LReader.Segments := LSegments;
              LReader.Seg := 0;
              LReader.Pos := 0;
              SetLength(LSst, LCount);
              for i := 0 to LCount - 1 do
                LSst[i] := LReader.ReadUnicodeString;
            finally
              LSegments.Free;
            end;
          end;
      end;

    XMLSS.Sheets.Count := 0;
    for LSheetNo := 0 to LSheets.Count - 1 do
    begin
      LCells.Clear;
      LPos := LSheets[LSheetNo].Position;
      LPendingRow := -1;
      LPendingCol := -1;
      while NextRecord and (LId <> BIFF_EOF) do
        case LId of
          BIFF_LABELSST:
            if (LLen >= 10) and (Int64(U32(LData, 6)) < Length(LSst)) then
              AddText(U16(LData, 0), U16(LData, 2), LSst[U32(LData, 6)]);
          BIFF_LABEL:
            if LLen >= 9 then
              AddText(U16(LData, 0), U16(LData, 2), RecordString(LData, 6));
          BIFF_NUMBER:
            if LLen >= 14 then
            begin
              Move(LData[6], LBits, 8);
              AddNumber(U16(LData, 0), U16(LData, 2), PDouble(@LBits)^);
            end;
          BIFF_RK:
            if LLen >= 10 then
              AddNumber(U16(LData, 0), U16(LData, 2), RkValue(U32(LData, 6)));
          BIFF_MULRK:
            for i := 0 to (LLen - 6) div 6 - 1 do
              AddNumber(U16(LData, 0), U16(LData, 2) + i, RkValue(U32(LData, 4 + i * 6 + 2)));
          BIFF_BOOLERR:
            if (LLen >= 8) and (LData[7] = 0) then
              AddNumber(U16(LData, 0), U16(LData, 2), LData[6]);
          BIFF_FORMULA:
            if LLen >= 14 then
            begin
              LPendingRow := -1;
              if U16(LData, 12) <> $FFFF then
              begin
                Move(LData[6], LBits, 8);
                AddNumber(U16(LData, 0), U16(LData, 2), PDouble(@LBits)^);
              end
              else if LData[6] = 0 then   // text result follows in a STRING record
              begin
                LPendingRow := U16(LData, 0);
                LPendingCol := U16(LData, 2);
              end;
            end;
          BIFF_STRING:
            if (LPendingRow >= 0) and (LLen >= 3) then
            begin
              AddText(LPendingRow, LPendingCol, RecordString(LData, 0));
              LPendingRow := -1;
            end;
        end;

      XMLSS.Sheets.Count := XMLSS.Sheets.Count + 1;
      LSheet := XMLSS.Sheets[XMLSS.Sheets.Count - 1];
      LSheet.Title := LSheets[LSheetNo].Name;
      LMaxRow := 0;
      LMaxCol := 0;
      for LCell in LCells do
      begin
        LMaxRow := Max(LMaxRow, LCell.Row + 1);
        LMaxCol := Max(LMaxCol, LCell.Col + 1);
      end;
      LSheet.RowCount := LMaxRow;
      LSheet.ColCount := LMaxCol;
      for LCell in LCells do
        if LCell.IsNumber then
          LSheet.Cell[LCell.Col, LCell.Row].AsDouble := LCell.Number
        else
          LSheet.Cell[LCell.Col, LCell.Row].AsString := LCell.Text;
    end;
  finally
    LCells.Free;
    LSheets.Free;
  end;
end;

{$ELSE} // Delphi 7: no generics, record methods, inline or for-in

type
  TZEBytesArray = array of TBytes;

  TZECardinalList = class
  private
    FItems: array of Cardinal;
    FCount: integer;
    function GetItem(Index: integer): Cardinal;
  public
    procedure Add(AValue: Cardinal);
    property Count: integer read FCount;
    property Items[Index: integer]: Cardinal read GetItem; default;
  end;

  // SST + CONTINUE: string characters may be split at a record boundary (new part starts with an option byte)
  TZEXlsSegmentReader = class
  public
    Segments: TZEBytesArray;
    SegCount: integer;
    Seg, Pos: integer;
    function AtSegmentEnd: boolean;
    procedure NextSegment;
    function ReadByte: Byte;
    function ReadU16: Word;
    function ReadU32: Cardinal;
    procedure Skip(ACount: integer);
    function ReadUnicodeString: string;
  end;

function TZECardinalList.GetItem(Index: integer): Cardinal;
begin
  Result := FItems[Index];
end;

procedure TZECardinalList.Add(AValue: Cardinal);
begin
  if FCount >= Length(FItems) then
    SetLength(FItems, FCount + 64 + FCount div 2);
  FItems[FCount] := AValue;
  Inc(FCount);
end;

function U16(const AData: TBytes; AOffset: integer): Word;
begin
  Result := AData[AOffset] or (Word(AData[AOffset + 1]) shl 8);
end;

function U32(const AData: TBytes; AOffset: integer): Cardinal;
begin
  Result := U16(AData, AOffset) or (Cardinal(U16(AData, AOffset + 2)) shl 16);
end;

procedure Corrupt(const AMessage: string);
begin
  raise EZEXls.CreateCode(ZE_XLS_CORRUPT, AMessage);
end;

function TZEXlsSegmentReader.AtSegmentEnd: boolean;
begin
  Result := Pos >= Length(Segments[Seg]);
end;

procedure TZEXlsSegmentReader.NextSegment;
begin
  Inc(Seg);
  Pos := 0;
  if Seg >= SegCount then
    Corrupt('SST: unexpected end of data');
end;

function TZEXlsSegmentReader.ReadByte: Byte;
begin
  while AtSegmentEnd do
    NextSegment;
  Result := Segments[Seg][Pos];
  Inc(Pos);
end;

function TZEXlsSegmentReader.ReadU16: Word;
begin
  Result := ReadByte;
  Result := Result or (Word(ReadByte) shl 8);
end;

function TZEXlsSegmentReader.ReadU32: Cardinal;
begin
  Result := ReadU16;
  Result := Result or (Cardinal(ReadU16) shl 16);
end;

procedure TZEXlsSegmentReader.Skip(ACount: integer);
var
  LStep: integer;
begin
  while ACount > 0 do
  begin
    while AtSegmentEnd do
      NextSegment;
    LStep := Min(ACount, Length(Segments[Seg]) - Pos);
    Inc(Pos, LStep);
    Dec(ACount, LStep);
  end;
end;

// XLUnicodeRichExtendedString (SST item); UTF-16 -> local ANSI code page
function TZEXlsSegmentReader.ReadUnicodeString: string;
var
  LLen, LRuns, LDone, LTake, i: integer;
  LFlags: Byte;
  LHigh: boolean;
  LExt: Cardinal;
  LBuf: TBytes;
  LWide: WideString;
begin
  LBuf := nil;
  LLen := ReadU16;
  LFlags := ReadByte;
  LHigh := (LFlags and $01) <> 0;
  LRuns := 0;
  LExt := 0;
  if (LFlags and $08) <> 0 then
    LRuns := ReadU16;
  if (LFlags and $04) <> 0 then
    LExt := ReadU32;

  SetLength(LWide, LLen);
  LDone := 0;
  while LDone < LLen do
  begin
    if AtSegmentEnd then
    begin
      NextSegment;
      LHigh := (ReadByte and $01) <> 0;
    end;
    LBuf := Segments[Seg];
    if LHigh then
    begin
      LTake := Min(LLen - LDone, (Length(LBuf) - Pos) div 2);
      for i := 0 to LTake - 1 do
        LWide[LDone + i + 1] := WideChar(LBuf[Pos + i * 2] or (Word(LBuf[Pos + i * 2 + 1]) shl 8));
      Inc(Pos, LTake * 2);
    end
    else
    begin
      LTake := Min(LLen - LDone, Length(LBuf) - Pos);
      for i := 0 to LTake - 1 do
        LWide[LDone + i + 1] := WideChar(LBuf[Pos + i]);
      Inc(Pos, LTake);
    end;
    if LTake = 0 then
      Corrupt('SST: invalid string data');
    Inc(LDone, LTake);
  end;
  Skip(LRuns * 4 + integer(LExt));
  Result := LWide;
end;

function RkValue(ARk: Cardinal): double;
var
  LBits: Int64;
begin
  if (ARk and $02) <> 0 then
    Result := integer(ARk and $FFFFFFFC) div 4    // 30 bit signed integer
  else
  begin
    LBits := Int64(ARk and $FFFFFFFC) shl 32;     // upper 30 bits of an IEEE double
    Result := PDouble(@LBits)^;
  end;
  if (ARk and $01) <> 0 then
    Result := Result / 100;
end;

// XLUnicodeString (LABEL / STRING record): cch u16 + flags + characters
function RecordString(const AData: TBytes; AOffset: integer): string;
var
  LLen, i: integer;
  LWide: WideString;
begin
  LLen := U16(AData, AOffset);
  if AOffset + 3 > Length(AData) then
    Corrupt('BIFF: invalid string');
  SetLength(LWide, LLen);
  if (AData[AOffset + 2] and $01) <> 0 then
  begin
    if AOffset + 3 + LLen * 2 > Length(AData) then
      Corrupt('BIFF: invalid string');
    for i := 0 to LLen - 1 do
      LWide[i + 1] := WideChar(U16(AData, AOffset + 3 + i * 2));
  end
  else
  begin
    if AOffset + 3 + LLen > Length(AData) then
      Corrupt('BIFF: invalid string');
    for i := 0 to LLen - 1 do
      LWide[i + 1] := WideChar(AData[AOffset + 3 + i]);
  end;
  Result := LWide;
end;

// ShortXLUnicodeString (BOUNDSHEET name): cch u8 + flags + characters
function ShortRecordString(const AData: TBytes; AOffset: integer): string;
var
  LLen, i: integer;
  LWide: WideString;
begin
  Result := '';
  if AOffset + 2 > Length(AData) then
    Exit;
  LLen := AData[AOffset];
  SetLength(LWide, LLen);
  if (AData[AOffset + 1] and $01) <> 0 then
    for i := 0 to LLen - 1 do
      LWide[i + 1] := WideChar(U16(AData, AOffset + 2 + i * 2))
  else
    for i := 0 to LLen - 1 do
      LWide[i + 1] := WideChar(AData[AOffset + 2 + i]);
  Result := LWide;
end;

// ---- OLE2 compound file: bytes of the workbook stream
function ReadWorkbookStream(const AFile: TBytes): TBytes;
var
  LSectorSize, LMiniSectorSize, LCutoff, LDirStart, LMiniFatStart, LDifatSector: Cardinal;
  LFatCount, LDifatCount, LPerSector: Cardinal;
  LFat, LMiniFat, LDifat: TZECardinalList;
  LDir, LMiniStream, LChain: TBytes;
  i, j, LEntries, LNameLen: integer;
  LName: WideString;
  LStart, LSize: Cardinal;

  function SectorOffset(ASector: Cardinal): Int64;
  begin
    Result := (Int64(ASector) + 1) * LSectorSize;
  end;

  function ReadChain(AStart: Cardinal; ATable: TZECardinalList; AUnit: Cardinal;
    const ASource: TBytes; ASourceIsMini: boolean): TBytes;
  var
    LSector: Cardinal;
    LSectors: TZECardinalList;
    LOffset, LTotal: Int64;
    k: integer;
  begin
    LSectors := TZECardinalList.Create;
    try
      LSector := AStart;
      while (LSector <> CFB_END_OF_CHAIN) and (LSector <> CFB_FREE) do
      begin
        if (Int64(LSector) >= ATable.Count) or (LSectors.Count > ATable.Count) then
          Corrupt('CFB: broken sector chain');
        LSectors.Add(LSector);
        LSector := ATable[integer(LSector)];
      end;
      LTotal := Int64(LSectors.Count) * AUnit;
      if LTotal > MaxInt then
        Corrupt('CFB: stream too large');
      SetLength(Result, integer(LTotal));
      for k := 0 to LSectors.Count - 1 do
      begin
        if ASourceIsMini then
          LOffset := Int64(LSectors[k]) * AUnit
        else
          LOffset := SectorOffset(LSectors[k]);
        if LOffset + AUnit > Length(ASource) then
          Corrupt('CFB: sector out of range');
        Move(ASource[integer(LOffset)], Result[k * integer(AUnit)], AUnit);
      end;
    finally
      LSectors.Free;
    end;
  end;

  procedure AddTableSector(ATable: TZECardinalList; ASector: Cardinal);
  var
    k: integer;
    LOff: Int64;
  begin
    LOff := SectorOffset(ASector);
    if LOff + LSectorSize > Length(AFile) then
      Corrupt('CFB: table sector out of range');
    for k := 0 to integer(LSectorSize div 4) - 1 do
      ATable.Add(U32(AFile, integer(LOff) + k * 4));
  end;

  function DifatSectorValid(ASector: Cardinal): boolean;
  begin
    Result := (ASector <> CFB_END_OF_CHAIN) and (ASector <> CFB_FREE) and
      (SectorOffset(ASector) + LSectorSize <= Length(AFile));
  end;

begin
  if (Length(AFile) < 512) or not CompareMem(@AFile[0], @CFB_SIGNATURE[0], 8) then
    raise EZEXls.CreateCode(ZE_XLS_NOT_OLE, 'Not an Excel 97-2003 (.xls) file');

  LSectorSize := Cardinal(1) shl U16(AFile, $1E);
  LMiniSectorSize := Cardinal(1) shl U16(AFile, $20);
  LFatCount := U32(AFile, $2C);
  LDirStart := U32(AFile, $30);
  LCutoff := U32(AFile, $38);
  LMiniFatStart := U32(AFile, $3C);
  LDifatSector := U32(AFile, $44);
  LDifatCount := U32(AFile, $48);
  LPerSector := LSectorSize div 4;

  Result := nil;
  LFat := TZECardinalList.Create;
  LMiniFat := TZECardinalList.Create;
  LDifat := TZECardinalList.Create;
  try
    // DIFAT: 109 entries in the header + chained DIFAT sectors
    for i := 0 to 108 do
      LDifat.Add(U32(AFile, $4C + i * 4));
    for i := 1 to integer(LDifatCount) do
    begin
      if not DifatSectorValid(LDifatSector) then
        Break;
      for j := 0 to integer(LPerSector) - 2 do
        LDifat.Add(U32(AFile, integer(SectorOffset(LDifatSector)) + j * 4));
      LDifatSector := U32(AFile, integer(SectorOffset(LDifatSector)) + (integer(LPerSector) - 1) * 4);
    end;
    for i := 0 to Min(integer(LFatCount), LDifat.Count) - 1 do
      AddTableSector(LFat, LDifat[i]);

    LDir := ReadChain(LDirStart, LFat, LSectorSize, AFile, false);

    LChain := ReadChain(LMiniFatStart, LFat, LSectorSize, AFile, false);
    for i := 0 to Length(LChain) div 4 - 1 do
      LMiniFat.Add(U32(LChain, i * 4));

    // root entry (0) holds the mini stream
    LMiniStream := nil;
    if Length(LDir) >= 128 then
      LMiniStream := ReadChain(U32(LDir, 116), LFat, LSectorSize, AFile, false);

    LEntries := Length(LDir) div 128;
    for i := 0 to LEntries - 1 do
    begin
      if LDir[i * 128 + 66] <> 2 then   // stream entries only
        Continue;
      LNameLen := U16(LDir, i * 128 + 64) div 2 - 1;
      if (LNameLen <= 0) or (LNameLen > 31) then
        Continue;
      SetLength(LName, LNameLen);
      for j := 0 to LNameLen - 1 do
        LName[j + 1] := WideChar(U16(LDir, i * 128 + j * 2));
      if SameText(LName, 'Book') then
        raise EZEXls.CreateCode(ZE_XLS_NOT_BIFF8, 'Only Excel 97-2003 (BIFF8) .xls files are supported');
      if not SameText(LName, 'Workbook') then
        Continue;

      LStart := U32(LDir, i * 128 + 116);
      LSize := U32(LDir, i * 128 + 120);
      if LSize < LCutoff then
        Result := ReadChain(LStart, LMiniFat, LMiniSectorSize, LMiniStream, true)
      else
        Result := ReadChain(LStart, LFat, LSectorSize, AFile, false);
      if Cardinal(Length(Result)) < LSize then
        Corrupt('CFB: stream is truncated');
      SetLength(Result, LSize);
      Exit;
    end;
    raise EZEXls.CreateCode(ZE_XLS_NO_WORKBOOK, 'Workbook stream not found');
  finally
    LDifat.Free;
    LMiniFat.Free;
    LFat.Free;
  end;
end;

// ---- BIFF8 workbook stream -> XMLSS sheets
procedure ReadBiff(var XMLSS: TZEXMLSS; const AStream: TBytes);
var
  LPos, LLen, LCount, LSheetNo, i: integer;
  LId: Word;
  LData: TBytes;
  LSst: array of string;
  LSheets: array of TZEXlsSheetInfo;
  LSheetCount: integer;
  LSheetInfo: TZEXlsSheetInfo;
  LReader: TZEXlsSegmentReader;
  LCells: array of TZEXlsCell;
  LCellCount: integer;
  LBits: Int64;
  LPendingRow, LPendingCol, LMaxRow, LMaxCol: integer;
  LSheet: TZSheet;

  function NextRecord: boolean;
  begin
    Result := LPos + 4 <= Length(AStream);
    if not Result then
      Exit;
    LId := U16(AStream, LPos);
    LLen := U16(AStream, LPos + 2);
    if LPos + 4 + LLen > Length(AStream) then
      Corrupt('BIFF: record out of range');
    LData := Copy(AStream, LPos + 4, LLen);
    Inc(LPos, 4 + LLen);
  end;

  procedure AddCell(ARow, ACol: integer; const AText: string; AIsNumber: boolean; AValue: double);
  begin
    if LCellCount >= Length(LCells) then
      SetLength(LCells, LCellCount + 256 + LCellCount div 2);
    LCells[LCellCount].Row := ARow;
    LCells[LCellCount].Col := ACol;
    LCells[LCellCount].Text := AText;
    LCells[LCellCount].IsNumber := AIsNumber;
    LCells[LCellCount].Number := AValue;
    Inc(LCellCount);
  end;

  procedure AddText(ARow, ACol: integer; const AText: string);
  begin
    AddCell(ARow, ACol, AText, false, 0);
  end;

  procedure AddNumber(ARow, ACol: integer; AValue: double);
  begin
    AddCell(ARow, ACol, '', true, AValue);
  end;

begin
  LPos := 0;
  if not NextRecord or (LId <> BIFF_BOF) or (LLen < 2) or (U16(LData, 0) <> BIFF8_VERSION) then
    raise EZEXls.CreateCode(ZE_XLS_NOT_BIFF8, 'Only Excel 97-2003 (BIFF8) .xls files are supported');

  LSheetCount := 0;
  LCellCount := 0;
  // globals: worksheet positions + shared string table
  LSst := nil;
  while NextRecord and (LId <> BIFF_EOF) do
    case LId of
      BIFF_FILEPASS:
        raise EZEXls.CreateCode(ZE_XLS_ENCRYPTED, 'The Excel file is password protected');
      BIFF_BOUNDSHEET:
        if (LLen >= 8) and (LData[5] = 0) then   // worksheet (not chart / macro sheet)
        begin
          LSheetInfo.Position := U32(LData, 0);
          LSheetInfo.Name := ShortRecordString(LData, 6);
          SetLength(LSheets, LSheetCount + 1);
          LSheets[LSheetCount] := LSheetInfo;
          Inc(LSheetCount);
        end;
      BIFF_SST:
        begin
          if LLen < 8 then
            Corrupt('SST: invalid record');
          LReader := TZEXlsSegmentReader.Create;
          try
            LReader.SegCount := 1;
            SetLength(LReader.Segments, 1);
            LReader.Segments[0] := Copy(LData, 8, LLen - 8);
            LCount := U32(LData, 4);
            while (LPos + 4 <= Length(AStream)) and (U16(AStream, LPos) = BIFF_CONTINUE) do
            begin
              NextRecord;
              if LReader.SegCount >= Length(LReader.Segments) then
                SetLength(LReader.Segments, LReader.SegCount + 16);
              LReader.Segments[LReader.SegCount] := LData;
              Inc(LReader.SegCount);
            end;
            LReader.Seg := 0;
            LReader.Pos := 0;
            SetLength(LSst, LCount);
            for i := 0 to LCount - 1 do
              LSst[i] := LReader.ReadUnicodeString;
          finally
            LReader.Free;
          end;
        end;
    end;

  XMLSS.Sheets.Count := 0;
  for LSheetNo := 0 to LSheetCount - 1 do
  begin
    LCellCount := 0;
    LPos := integer(LSheets[LSheetNo].Position);
    LPendingRow := -1;
    LPendingCol := -1;
    while NextRecord and (LId <> BIFF_EOF) do
      case LId of
        BIFF_LABELSST:
          if (LLen >= 10) and (Int64(U32(LData, 6)) < Length(LSst)) then
            AddText(U16(LData, 0), U16(LData, 2), LSst[integer(U32(LData, 6))]);
        BIFF_LABEL:
          if LLen >= 9 then
            AddText(U16(LData, 0), U16(LData, 2), RecordString(LData, 6));
        BIFF_NUMBER:
          if LLen >= 14 then
          begin
            Move(LData[6], LBits, 8);
            AddNumber(U16(LData, 0), U16(LData, 2), PDouble(@LBits)^);
          end;
        BIFF_RK:
          if LLen >= 10 then
            AddNumber(U16(LData, 0), U16(LData, 2), RkValue(U32(LData, 6)));
        BIFF_MULRK:
          for i := 0 to (LLen - 6) div 6 - 1 do
            AddNumber(U16(LData, 0), U16(LData, 2) + i, RkValue(U32(LData, 4 + i * 6 + 2)));
        BIFF_BOOLERR:
          if (LLen >= 8) and (LData[7] = 0) then
            AddNumber(U16(LData, 0), U16(LData, 2), LData[6]);
        BIFF_FORMULA:
          if LLen >= 14 then
          begin
            LPendingRow := -1;
            if U16(LData, 12) <> $FFFF then
            begin
              Move(LData[6], LBits, 8);
              AddNumber(U16(LData, 0), U16(LData, 2), PDouble(@LBits)^);
            end
            else if LData[6] = 0 then   // text result follows in a STRING record
            begin
              LPendingRow := U16(LData, 0);
              LPendingCol := U16(LData, 2);
            end;
          end;
        BIFF_STRING:
          if (LPendingRow >= 0) and (LLen >= 3) then
          begin
            AddText(LPendingRow, LPendingCol, RecordString(LData, 0));
            LPendingRow := -1;
          end;
      end;

    XMLSS.Sheets.Count := XMLSS.Sheets.Count + 1;
    LSheet := XMLSS.Sheets[XMLSS.Sheets.Count - 1];
    LSheet.Title := LSheets[LSheetNo].Name;
    LMaxRow := 0;
    LMaxCol := 0;
    for i := 0 to LCellCount - 1 do
    begin
      LMaxRow := Max(LMaxRow, LCells[i].Row + 1);
      LMaxCol := Max(LMaxCol, LCells[i].Col + 1);
    end;
    LSheet.RowCount := LMaxRow;
    LSheet.ColCount := LMaxCol;
    for i := 0 to LCellCount - 1 do
      if LCells[i].IsNumber then
        LSheet.Cell[LCells[i].Col, LCells[i].Row].AsDouble := LCells[i].Number
      else
        LSheet.Cell[LCells[i].Col, LCells[i].Row].AsString := LCells[i].Text;
  end;
end;

{$ENDIF} // ZE_GENERICS

function ReadXLSStream(var XMLSS: TZEXMLSS; Stream: TStream): integer;
var
  LBytes: TBytes;
begin
  Result := ZE_XLS_OK;
  try
    SetLength(LBytes, Stream.Size - Stream.Position);
    if Length(LBytes) > 0 then
      Stream.ReadBuffer(LBytes[0], Length(LBytes));
    ReadBiff(XMLSS, ReadWorkbookStream(LBytes));
  except
    on E: EZEXls do
      Result := E.Code;
    on E: ERangeError do
      Result := ZE_XLS_CORRUPT;
  end;
end;

function ReadXLS(var XMLSS: TZEXMLSS; FileName: string): integer;
var
  LStream: TFileStream;
begin
  LStream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Result := ReadXLSStream(XMLSS, LStream);
  finally
    LStream.Free;
  end;
end;

end.
