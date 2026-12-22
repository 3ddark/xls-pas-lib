//****************************************************************
// zeZipper.pas - ZIP archive support
// Modernized: uses System.Zip (Delphi built-in, XE10+)
// All legacy backends removed: KAZip, JCL7Z, Abbrevia, SciZip, Synzip
// Target: Delphi XE10 (10 Seattle) and above
// Delphi 7: System.Zip is not available; a minimal TZipFile replacement
//           based on the Delphi 7 ZLib unit is compiled instead
//           (see {$IFNDEF SYSTEMZIP} sections).
//
// TUnZipper is API-compatible with FPC zipper unit so that
// zexlsx.pas and zeodfs.pas require minimal changes.
//****************************************************************
unit zeZipper;

{$I zexml.inc}
{$I compver.inc}

interface

uses
  {$IFDEF ZE_UNIT_SCOPE}
  System.Classes, System.SysUtils, System.Zip;
  {$ELSE}
  Classes, SysUtils, zecompat;
  {$ENDIF}

type
  EZipError = class(Exception);

  TCompressionLevel = (clNone, clFastest, clDefault, clMax);

  {$IFNDEF SYSTEMZIP}
  //--------------------------------------------------------------
  // Delphi 7 backend: minimal ZIP reader/writer (stored + deflate)
  // built on the ZLib unit shipped with Delphi 7. Mirrors the parts
  // of System.Zip.TZipFile used by TZipper / TUnZipper below.
  // Not supported: ZIP64, encryption, multi-volume archives.
  //--------------------------------------------------------------
  TZipMode = (zmClosed, zmRead, zmReadWrite, zmWrite);
  TZipCompression = (zcStored, zcDeflate);

  TZipHeader = record
    MadeByVersion: Word;
    RequiredVersion: Word;
    Flag: Word;
    CompressionMethod: Word;
    ModifiedDateTime: Cardinal;
    CRC32: Cardinal;
    CompressedSize: Cardinal;
    UncompressedSize: Cardinal;
    LocalHeaderOffset: Cardinal;
    FileName: string;      // name in local (ANSI) code page, '/' separated
    RawFileName: AnsiString; // name as stored in archive
  end;

  TZipFile = class
  private
    FStream: TStream;
    FMode: TZipMode;
    FFiles: array of TZipHeader;
    FCount: Integer;
    function GetFileCount: Integer;
    function GetFileName(Index: Integer): string;
    function GetFileInfo(Index: Integer): TZipHeader;
    procedure CheckIndex(Index: Integer);
    procedure ReadCentralDirectory;
    procedure WriteCentralDirectory;
  public
    destructor Destroy; override;
    procedure Open(const ZipFileName: string; OpenMode: TZipMode);
    procedure Close;
    procedure Add(Data: TStream; const ArchiveFileName: string; Compression: TZipCompression = zcDeflate);
    procedure Read(Index: Integer; out Bytes: TBytes);
    procedure Extract(Index: Integer; const Path: string);
    class procedure ExtractZipFile(const ZipFileName: string; const Path: string);
    property FileCount: Integer read GetFileCount;
    property FileName[Index: Integer]: string read GetFileName;
    property FileInfo[Index: Integer]: TZipHeader read GetFileInfo;
    property Mode: TZipMode read FMode;
  end;
  {$ENDIF}

  //--------------------------------------------------------------
  // TZipFileEntry - one entry in a ZIP (write side)
  //--------------------------------------------------------------
  TZipFileEntry = class(TCollectionItem)
  private
    FArchiveFileName: string;
    FDiskFileName: string;
    FDateTime: TDateTime;
    FSize: Int64;
    FStream: TStream;
    FCompressionLevel: TCompressionLevel;
    function GetArchiveFileName: string;
    procedure SetArchiveFileName(const AValue: string);
    procedure SetDiskFileName(const AValue: string);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(Source: TPersistent); override;
    property Stream: TStream read FStream write FStream;
  published
    property ArchiveFileName: string read GetArchiveFileName write SetArchiveFileName;
    property DiskFileName: string read FDiskFileName write SetDiskFileName;
    property Size: Int64 read FSize write FSize;
    property DateTime: TDateTime read FDateTime write FDateTime;
    property CompressionLevel: TCompressionLevel read FCompressionLevel write FCompressionLevel;
  end;

  TZipFileEntries = class(TCollection)
  private
    function GetZ(AIndex: Integer): TZipFileEntry;
  public
    function AddFileEntry(const ADiskFileName: string): TZipFileEntry; overload;
    function AddFileEntry(const ADiskFileName, AArchiveFileName: string): TZipFileEntry; overload;
    function AddFileEntry(const AStream: TStream; const AArchiveFileName: string): TZipFileEntry; overload;
    property Entries[AIndex: Integer]: TZipFileEntry read GetZ; default;
  end;

  //--------------------------------------------------------------
  // TFullZipFileEntry - entry used during extraction (read side)
  // Compatible with FPC zipper TFullZipFileEntry for event signatures
  //--------------------------------------------------------------
  TFullZipFileEntry = class(TCollectionItem)
  private
    FArchiveFileName: string;
    FSize: Int64;
    FCompressedSize: Int64;
    procedure SetArchiveFileName(const AValue: string);
  public
    property ArchiveFileName: string read FArchiveFileName write SetArchiveFileName;
    property Size: Int64 read FSize write FSize;
    property CompressedSize: Int64 read FCompressedSize write FCompressedSize;
  end;

  TFullZipFileEntries = class(TCollection)
  private
    function GetZ(AIndex: Integer): TFullZipFileEntry;
  public
    constructor Create;
    function Add: TFullZipFileEntry;
    property Entries[AIndex: Integer]: TFullZipFileEntry read GetZ; default;
  end;

  // Event type - same signature as FPC zipper TStreamEvent
  TStreamEvent = procedure(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry) of object;

  //--------------------------------------------------------------
  // TZipper - creates ZIP archives
  //--------------------------------------------------------------
  TZipper = class
  private
    FFileName: string;
    FEntries: TZipFileEntries;
  public
    constructor Create;
    destructor Destroy; override;
    procedure ZipAllFiles;
    property FileName: string read FFileName write FFileName;
    property Entries: TZipFileEntries read FEntries;
  end;

  //--------------------------------------------------------------
  // TUnZipper - extracts ZIP archives
  // Fully compatible with FPC zipper TUnZipper
  //--------------------------------------------------------------
  TUnZipper = class
  private
    FFileName: string;
    FOutputPath: string;
    FEntries: TFullZipFileEntries;
    FOnCreateStream: TStreamEvent;
    FOnDoneStream: TStreamEvent;
    procedure ExtractOne(AZipFile: TZipFile; const AArchiveName: string; AEntry: TFullZipFileEntry);
    function FindInZip(AZipFile: TZipFile; const AArchiveName: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;

    // Populate Entries from ZIP central directory (no extraction)
    procedure Examine;

    // Extract all files to OutputPath
    procedure UnZipAllFiles;

    // Extract named files; fires OnCreateStream / OnDoneStream per file
    procedure UnZipFiles(AFiles: TStrings);

    // Extract one file directly into AStream (no events)
    procedure UnZipFileToStream(const AArchiveName: string; AStream: TStream);

    property FileName: string read FFileName write FFileName;
    property OutputPath: string read FOutputPath write FOutputPath;
    property Entries: TFullZipFileEntries read FEntries;
    property OnCreateStream: TStreamEvent read FOnCreateStream write FOnCreateStream;
    property OnDoneStream: TStreamEvent read FOnDoneStream write FOnDoneStream;
  end;

implementation

{$IFNDEF SYSTEMZIP}
uses
  ZLib;
{$ENDIF}

//==============================================================
// TZipFileEntry
//==============================================================

constructor TZipFileEntry.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FCompressionLevel := clDefault;
  FDateTime := Now;
end;

procedure TZipFileEntry.Assign(Source: TPersistent);
var
  Src: TZipFileEntry;
begin
  if Source is TZipFileEntry then
  begin
    Src := TZipFileEntry(Source);
    FArchiveFileName := Src.FArchiveFileName;
    FDiskFileName := Src.FDiskFileName;
    FDateTime := Src.FDateTime;
    FSize := Src.FSize;
    FStream := Src.FStream;
    FCompressionLevel := Src.FCompressionLevel;
  end
  else
    inherited Assign(Source);
end;

function TZipFileEntry.GetArchiveFileName: string;
begin
  if FArchiveFileName <> '' then
    Result := FArchiveFileName
  else
    Result := ExtractFileName(FDiskFileName);
end;

procedure TZipFileEntry.SetArchiveFileName(const AValue: string);
begin
  FArchiveFileName := StringReplace(AValue, '\', '/', [rfReplaceAll]);
end;

procedure TZipFileEntry.SetDiskFileName(const AValue: string);
begin
  FDiskFileName := AValue;
  if FArchiveFileName = '' then
    FArchiveFileName := ExtractFileName(AValue);
end;

//==============================================================
// TZipFileEntries
//==============================================================

function TZipFileEntries.GetZ(AIndex: Integer): TZipFileEntry;
begin
  Result := TZipFileEntry(Items[AIndex]);
end;

function TZipFileEntries.AddFileEntry(const ADiskFileName: string): TZipFileEntry;
begin
  Result := TZipFileEntry(Add);
  Result.DiskFileName := ADiskFileName;
end;

function TZipFileEntries.AddFileEntry(const ADiskFileName, AArchiveFileName: string): TZipFileEntry;
begin
  Result := TZipFileEntry(Add);
  Result.DiskFileName := ADiskFileName;
  Result.ArchiveFileName := AArchiveFileName;
end;

function TZipFileEntries.AddFileEntry(const AStream: TStream; const AArchiveFileName: string): TZipFileEntry;
begin
  Result := TZipFileEntry(Add);
  Result.Stream := AStream;
  Result.ArchiveFileName := AArchiveFileName;
end;

//==============================================================
// TFullZipFileEntry / TFullZipFileEntries
//==============================================================

procedure TFullZipFileEntry.SetArchiveFileName(const AValue: string);
begin
  FArchiveFileName := StringReplace(AValue, '\', '/', [rfReplaceAll]);
end;

constructor TFullZipFileEntries.Create;
begin
  inherited Create(TFullZipFileEntry);
end;

function TFullZipFileEntries.GetZ(AIndex: Integer): TFullZipFileEntry;
begin
  Result := TFullZipFileEntry(Items[AIndex]);
end;

function TFullZipFileEntries.Add: TFullZipFileEntry;
begin
  Result := TFullZipFileEntry(inherited Add);
end;

//==============================================================
// TZipper
//==============================================================

constructor TZipper.Create;
begin
  inherited Create;
  FEntries := TZipFileEntries.Create(TZipFileEntry);
end;

destructor TZipper.Destroy;
begin
  FreeAndNil(FEntries);
  inherited Destroy;
end;

procedure TZipper.ZipAllFiles;
var
  ZF: TZipFile;
  i: Integer;
  E: TZipFileEntry;
  FS: TFileStream;
begin
  if FFileName = '' then
    raise EZipError.Create('TZipper.FileName is not set');
  ZF := TZipFile.Create;
  try
    ZF.Open(FFileName, zmWrite);
    for i := 0 to FEntries.Count - 1 do
    begin
      E := FEntries[i];
      if Assigned(E.Stream) then
      begin
        E.Stream.Position := 0;
        ZF.Add(E.Stream, E.ArchiveFileName, zcDeflate);
      end
      else if E.DiskFileName <> '' then
      begin
        FS := TFileStream.Create(E.DiskFileName, fmOpenRead or fmShareDenyWrite);
        try
          ZF.Add(FS, E.ArchiveFileName, zcDeflate);
        finally
          FS.Free;
        end;
      end;
    end;
  finally
    ZF.Free;
  end;
end;

//==============================================================
// TUnZipper
//==============================================================

constructor TUnZipper.Create;
begin
  inherited Create;
  FEntries := TFullZipFileEntries.Create;
  FOutputPath := '';
end;

destructor TUnZipper.Destroy;
begin
  FreeAndNil(FEntries);
  inherited Destroy;
end;

// Case-insensitive file name lookup in ZIP
function TUnZipper.FindInZip(AZipFile: TZipFile; const AArchiveName: string): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to AZipFile.FileCount - 1 do
    if SameText(AZipFile.FileName[i], AArchiveName) then
    begin
      Result := i;
      Exit;
    end;
end;

procedure TUnZipper.Examine;
var
  ZF: TZipFile;
  i: Integer;
  E: TFullZipFileEntry;
  Hdr: TZipHeader;
begin
  FEntries.Clear;
  ZF := TZipFile.Create;
  try
    ZF.Open(FFileName, zmRead);
    for i := 0 to ZF.FileCount - 1 do
    begin
      Hdr := ZF.FileInfo[i];
      E := FEntries.Add;
      E.ArchiveFileName := ZF.FileName[i];
      E.Size := Hdr.UncompressedSize;
      E.CompressedSize := Hdr.CompressedSize;
    end;
  finally
    ZF.Free;
  end;
end;

procedure TUnZipper.UnZipAllFiles;
begin
  if FOutputPath = '' then
    FOutputPath := ExtractFilePath(FFileName);
  TZipFile.ExtractZipFile(FFileName, FOutputPath);
end;

procedure TUnZipper.UnZipFileToStream(const AArchiveName: string; AStream: TStream);
var
  ZF: TZipFile;
  Bytes: TBytes;
  Idx: Integer;
begin
  ZF := TZipFile.Create;
  try
    ZF.Open(FFileName, zmRead);
    Idx := FindInZip(ZF, AArchiveName);
    if Idx >= 0 then
    begin
      ZF.Read(Idx, Bytes);
      if Length(Bytes) > 0 then
        AStream.WriteBuffer(Bytes[0], Length(Bytes));
    end;
  finally
    ZF.Free;
  end;
end;

procedure TUnZipper.ExtractOne(AZipFile: TZipFile; const AArchiveName: string; AEntry: TFullZipFileEntry);
var
  OutStream: TStream;
  Bytes: TBytes;
  Idx: Integer;
begin
  OutStream := nil;

  // 1. Caller allocates the output stream
  if Assigned(FOnCreateStream) then
    FOnCreateStream(Self, OutStream, AEntry);
  if OutStream = nil then
    OutStream := TMemoryStream.Create;

  try
    // 2. Decompress into stream using index-based Read (avoids overload ambiguity)
    Idx := FindInZip(AZipFile, AArchiveName);
    if Idx >= 0 then
    begin
      AZipFile.Read(Idx, Bytes);
      if Length(Bytes) > 0 then
        OutStream.WriteBuffer(Bytes[0], Length(Bytes));
    end;

    // 3. Caller processes the stream
    if Assigned(FOnDoneStream) then
      FOnDoneStream(Self, OutStream, AEntry)
    else
      FreeAndNil(OutStream);
  except
    FreeAndNil(OutStream);
    raise;
  end;
end;

procedure TUnZipper.UnZipFiles(AFiles: TStrings);
var
  ZF: TZipFile;
  i, j: Integer;
  Name: string;
  Entry: TFullZipFileEntry;
  Dummy: TFullZipFileEntry;
begin
  if (AFiles = nil) or (AFiles.Count = 0) then
    Exit;
  ZF := TZipFile.Create;
  try
    ZF.Open(FFileName, zmRead);
    for i := 0 to AFiles.Count - 1 do
    begin
      Name := AFiles[i];
      Entry := nil;
      for j := 0 to FEntries.Count - 1 do
        if SameText(FEntries[j].ArchiveFileName, Name) then
        begin
          Entry := FEntries[j];
          Break;
        end;

      if Entry <> nil then
        ExtractOne(ZF, Name, Entry)
      else
      begin
        Dummy := TFullZipFileEntry.Create(nil);
        try
          Dummy.ArchiveFileName := Name;
          ExtractOne(ZF, Name, Dummy);
        finally
          Dummy.Free;
        end;
      end;
    end;
  finally
    ZF.Free;
  end;
end;

{$IFNDEF SYSTEMZIP}
//==============================================================
// Delphi 7 backend: TZipFile (ZLib based)
//==============================================================

const
  ZIP_SIG_LOCAL   = $04034B50;
  ZIP_SIG_CENTRAL = $02014B50;
  ZIP_SIG_EOCD    = $06054B50;
  ZIP_VERSION     = 20;       // 2.0 - deflate
  ZIP_FLAG_ENCRYPTED = $0001;
  ZIP_FLAG_UTF8   = $0800;
  ZIP_METHOD_STORED  = 0;
  ZIP_METHOD_DEFLATE = 8;

type
  TZipLocalHeader = packed record
    Signature: Cardinal;
    RequiredVersion: Word;
    Flag: Word;
    CompressionMethod: Word;
    ModifiedDateTime: Cardinal;
    CRC32: Cardinal;
    CompressedSize: Cardinal;
    UncompressedSize: Cardinal;
    FileNameLength: Word;
    ExtraFieldLength: Word;
  end;

  TZipCentralHeader = packed record
    Signature: Cardinal;
    MadeByVersion: Word;
    RequiredVersion: Word;
    Flag: Word;
    CompressionMethod: Word;
    ModifiedDateTime: Cardinal;
    CRC32: Cardinal;
    CompressedSize: Cardinal;
    UncompressedSize: Cardinal;
    FileNameLength: Word;
    ExtraFieldLength: Word;
    FileCommentLength: Word;
    DiskNumberStart: Word;
    InternalAttributes: Word;
    ExternalAttributes: Cardinal;
    LocalHeaderOffset: Cardinal;
  end;

  TZipEndOfCentralDir = packed record
    Signature: Cardinal;
    DiskNumber: Word;
    CentralDirStartDisk: Word;
    EntriesOnDisk: Word;
    EntriesTotal: Word;
    CentralDirSize: Cardinal;
    CentralDirOffset: Cardinal;
    CommentLength: Word;
  end;

var
  ZECRC32Table: array[0..255] of Cardinal;

procedure ZEInitCRC32Table;
var
  i, j: Integer;
  c: Cardinal;
begin
  for i := 0 to 255 do
  begin
    c := Cardinal(i);
    for j := 0 to 7 do
      if (c and 1) <> 0 then
        c := $EDB88320 xor (c shr 1)
      else
        c := c shr 1;
    ZECRC32Table[i] := c;
  end;
end;

function ZECRC32(const Data: Pointer; Len: Integer): Cardinal;
var
  i: Integer;
  p: PByte;
begin
  Result := $FFFFFFFF;
  p := Data;
  for i := 0 to Len - 1 do
  begin
    Result := ZECRC32Table[(Result xor p^) and $FF] xor (Result shr 8);
    Inc(p);
  end;
  Result := not Result;
end;

// Raw deflate (no zlib header / trailer), as required by ZIP
procedure ZEDeflateRaw(const Src: Pointer; SrcLen: Integer; out Dst: TBytes);
var
  strm: TZStreamRec;
  buf: TBytes;
  bufLen, ret, rawLen: Integer;
begin
  FillChar(strm, SizeOf(strm), 0);
  strm.zalloc := zlibAllocMem;
  strm.zfree := zlibFreeMem;
  bufLen := SrcLen + (SrcLen div 10) + 64;
  SetLength(buf, bufLen);
  strm.next_in := Src;
  strm.avail_in := SrcLen;
  strm.next_out := PChar(@buf[0]);
  strm.avail_out := bufLen;
  if deflateInit_(strm, Z_DEFAULT_COMPRESSION, zlib_Version, SizeOf(strm)) <> Z_OK then
    raise EZipError.Create('ZIP: deflateInit failed');
  try
    repeat
      ret := deflate(strm, Z_FINISH);
      if (ret <> Z_OK) and (ret <> Z_STREAM_END) then
        raise EZipError.CreateFmt('ZIP: deflate error %d', [ret]);
      if (ret = Z_OK) and (strm.avail_out = 0) then
      begin
        SetLength(buf, bufLen + 65536);
        strm.next_out := PChar(@buf[bufLen]);
        strm.avail_out := 65536;
        Inc(bufLen, 65536);
      end;
    until ret = Z_STREAM_END;
  finally
    deflateEnd(strm);
  end;
  // strip zlib header (2 bytes) and adler32 trailer (4 bytes)
  rawLen := strm.total_out - 6;
  if rawLen < 0 then
    raise EZipError.Create('ZIP: deflate output too short');
  SetLength(Dst, rawLen);
  if rawLen > 0 then
    Move(buf[2], Dst[0], rawLen);
end;

// Raw inflate; DstLen = expected uncompressed size (from central directory)
procedure ZEInflateRaw(const Src: TBytes; DstLen: Integer; out Dst: TBytes);
var
  strm: TZStreamRec;
  buf: TBytes;
  ret: Integer;
begin
  SetLength(Dst, DstLen);
  if DstLen = 0 then
    Exit;
  // ZLib unit of Delphi 7 exposes only inflateInit_ (zlib format), so a zlib
  // header is prepended. The missing adler32 trailer is irrelevant: decoding
  // stops once DstLen bytes are produced; integrity is verified with CRC32.
  SetLength(buf, Length(Src) + 2);
  buf[0] := $78;
  buf[1] := $9C;
  if Length(Src) > 0 then
    Move(Src[0], buf[2], Length(Src));
  FillChar(strm, SizeOf(strm), 0);
  strm.zalloc := zlibAllocMem;
  strm.zfree := zlibFreeMem;
  strm.next_in := PChar(@buf[0]);
  strm.avail_in := Length(buf);
  strm.next_out := PChar(@Dst[0]);
  strm.avail_out := DstLen;
  if inflateInit_(strm, zlib_Version, SizeOf(strm)) <> Z_OK then
    raise EZipError.Create('ZIP: inflateInit failed');
  try
    repeat
      ret := inflate(strm, Z_NO_FLUSH);
    until (ret <> Z_OK) or (strm.avail_out = 0);
  finally
    inflateEnd(strm);
  end;
  if strm.total_out <> DstLen then
    raise EZipError.CreateFmt('ZIP: inflate error %d', [ret]);
end;

destructor TZipFile.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TZipFile.CheckIndex(Index: Integer);
begin
  if (Index < 0) or (Index >= FCount) then
    raise EZipError.CreateFmt('ZIP: index out of bounds (%d)', [Index]);
end;

function TZipFile.GetFileCount: Integer;
begin
  Result := FCount;
end;

function TZipFile.GetFileName(Index: Integer): string;
begin
  CheckIndex(Index);
  Result := FFiles[Index].FileName;
end;

function TZipFile.GetFileInfo(Index: Integer): TZipHeader;
begin
  CheckIndex(Index);
  Result := FFiles[Index];
end;

procedure TZipFile.Open(const ZipFileName: string; OpenMode: TZipMode);
begin
  Close;
  case OpenMode of
    zmRead:
      begin
        FStream := TFileStream.Create(ZipFileName, fmOpenRead or fmShareDenyWrite);
        FMode := zmRead;
        try
          ReadCentralDirectory;
        except
          Close;
          raise;
        end;
      end;
    zmWrite:
      begin
        FStream := TFileStream.Create(ZipFileName, fmCreate);
        FMode := zmWrite;
      end;
  else
    raise EZipError.Create('ZIP: unsupported open mode');
  end;
end;

procedure TZipFile.Close;
begin
  try
    if (FMode = zmWrite) and Assigned(FStream) then
      WriteCentralDirectory;
  finally
    FreeAndNil(FStream);
    FMode := zmClosed;
    FFiles := nil;
    FCount := 0;
  end;
end;

procedure TZipFile.ReadCentralDirectory;
var
  fileSize, scanStart, i, pos: Integer;
  tail: TBytes;
  eocd: TZipEndOfCentralDir;
  ch: TZipCentralHeader;
  found: Boolean;
  name: AnsiString;
begin
  FCount := 0;
  FFiles := nil;
  fileSize := FStream.Size;
  if fileSize < SizeOf(TZipEndOfCentralDir) then
    raise EZipError.Create('ZIP: invalid archive');
  // End of central directory record is in the last 22 + 65535 bytes
  scanStart := fileSize - SizeOf(TZipEndOfCentralDir) - $FFFF;
  if scanStart < 0 then
    scanStart := 0;
  SetLength(tail, fileSize - scanStart);
  FStream.Position := scanStart;
  FStream.ReadBuffer(tail[0], Length(tail));
  found := False;
  pos := 0;
  for i := Length(tail) - SizeOf(TZipEndOfCentralDir) downto 0 do
    if PCardinal(@tail[i])^ = ZIP_SIG_EOCD then
    begin
      pos := i;
      found := True;
      Break;
    end;
  if not found then
    raise EZipError.Create('ZIP: end of central directory not found');
  Move(tail[pos], eocd, SizeOf(eocd));
  tail := nil;

  SetLength(FFiles, eocd.EntriesTotal);
  FStream.Position := eocd.CentralDirOffset;
  for i := 0 to eocd.EntriesTotal - 1 do
  begin
    FStream.ReadBuffer(ch, SizeOf(ch));
    if ch.Signature <> ZIP_SIG_CENTRAL then
      raise EZipError.Create('ZIP: invalid central directory');
    SetLength(name, ch.FileNameLength);
    if ch.FileNameLength > 0 then
      FStream.ReadBuffer(name[1], ch.FileNameLength);
    FStream.Seek(ch.ExtraFieldLength + ch.FileCommentLength, soFromCurrent);
    with FFiles[i] do
    begin
      MadeByVersion := ch.MadeByVersion;
      RequiredVersion := ch.RequiredVersion;
      Flag := ch.Flag;
      CompressionMethod := ch.CompressionMethod;
      ModifiedDateTime := ch.ModifiedDateTime;
      CRC32 := ch.CRC32;
      CompressedSize := ch.CompressedSize;
      UncompressedSize := ch.UncompressedSize;
      LocalHeaderOffset := ch.LocalHeaderOffset;
      RawFileName := name;
      if (ch.Flag and ZIP_FLAG_UTF8) <> 0 then
        FileName := Utf8ToAnsi(name)
      else
        FileName := name;
    end;
  end;
  FCount := eocd.EntriesTotal;
end;

procedure TZipFile.WriteCentralDirectory;
var
  i: Integer;
  ch: TZipCentralHeader;
  eocd: TZipEndOfCentralDir;
  cdStart: Integer;
begin
  cdStart := FStream.Position;
  for i := 0 to FCount - 1 do
  begin
    FillChar(ch, SizeOf(ch), 0);
    ch.Signature := ZIP_SIG_CENTRAL;
    ch.MadeByVersion := FFiles[i].MadeByVersion;
    ch.RequiredVersion := FFiles[i].RequiredVersion;
    ch.Flag := FFiles[i].Flag;
    ch.CompressionMethod := FFiles[i].CompressionMethod;
    ch.ModifiedDateTime := FFiles[i].ModifiedDateTime;
    ch.CRC32 := FFiles[i].CRC32;
    ch.CompressedSize := FFiles[i].CompressedSize;
    ch.UncompressedSize := FFiles[i].UncompressedSize;
    ch.FileNameLength := Length(FFiles[i].RawFileName);
    ch.LocalHeaderOffset := FFiles[i].LocalHeaderOffset;
    FStream.WriteBuffer(ch, SizeOf(ch));
    if ch.FileNameLength > 0 then
      FStream.WriteBuffer(FFiles[i].RawFileName[1], ch.FileNameLength);
  end;
  FillChar(eocd, SizeOf(eocd), 0);
  eocd.Signature := ZIP_SIG_EOCD;
  eocd.EntriesOnDisk := FCount;
  eocd.EntriesTotal := FCount;
  eocd.CentralDirSize := FStream.Position - cdStart;
  eocd.CentralDirOffset := cdStart;
  FStream.WriteBuffer(eocd, SizeOf(eocd));
end;

procedure TZipFile.Add(Data: TStream; const ArchiveFileName: string; Compression: TZipCompression = zcDeflate);
var
  src, packed_: TBytes;
  srcLen: Integer;
  lh: TZipLocalHeader;
  hdr: TZipHeader;
  rawName: AnsiString;
begin
  if FMode <> zmWrite then
    raise EZipError.Create('ZIP: archive is not open for writing');
  if FCount >= $FFFF then
    raise EZipError.Create('ZIP: too many entries');

  srcLen := Data.Size - Data.Position;
  SetLength(src, srcLen);
  if srcLen > 0 then
    Data.ReadBuffer(src[0], srcLen);

  FillChar(hdr, SizeOf(hdr), 0);
  hdr.FileName := StringReplace(ArchiveFileName, '\', '/', [rfReplaceAll]);
  rawName := AnsiToUtf8(hdr.FileName);
  hdr.RawFileName := rawName;
  if rawName <> hdr.FileName then
    hdr.Flag := ZIP_FLAG_UTF8;
  hdr.MadeByVersion := ZIP_VERSION;
  hdr.RequiredVersion := ZIP_VERSION;
  hdr.ModifiedDateTime := Cardinal(DateTimeToFileDate(Now));
  hdr.UncompressedSize := srcLen;
  if srcLen > 0 then
    hdr.CRC32 := ZECRC32(@src[0], srcLen)
  else
    hdr.CRC32 := 0;

  if (Compression = zcDeflate) and (srcLen > 0) then
  begin
    ZEDeflateRaw(@src[0], srcLen, packed_);
    hdr.CompressionMethod := ZIP_METHOD_DEFLATE;
  end
  else
  begin
    packed_ := src;
    hdr.CompressionMethod := ZIP_METHOD_STORED;
  end;
  src := nil;
  hdr.CompressedSize := Length(packed_);
  hdr.LocalHeaderOffset := FStream.Position;

  FillChar(lh, SizeOf(lh), 0);
  lh.Signature := ZIP_SIG_LOCAL;
  lh.RequiredVersion := hdr.RequiredVersion;
  lh.Flag := hdr.Flag;
  lh.CompressionMethod := hdr.CompressionMethod;
  lh.ModifiedDateTime := hdr.ModifiedDateTime;
  lh.CRC32 := hdr.CRC32;
  lh.CompressedSize := hdr.CompressedSize;
  lh.UncompressedSize := hdr.UncompressedSize;
  lh.FileNameLength := Length(rawName);
  FStream.WriteBuffer(lh, SizeOf(lh));
  if Length(rawName) > 0 then
    FStream.WriteBuffer(rawName[1], Length(rawName));
  if Length(packed_) > 0 then
    FStream.WriteBuffer(packed_[0], Length(packed_));

  if FCount >= Length(FFiles) then
    SetLength(FFiles, FCount + 16);
  FFiles[FCount] := hdr;
  Inc(FCount);
end;

procedure TZipFile.Read(Index: Integer; out Bytes: TBytes);
var
  lh: TZipLocalHeader;
  packed_: TBytes;
  hdr: TZipHeader;
begin
  Bytes := nil;
  if FMode <> zmRead then
    raise EZipError.Create('ZIP: archive is not open for reading');
  CheckIndex(Index);
  hdr := FFiles[Index];
  if (hdr.Flag and ZIP_FLAG_ENCRYPTED) <> 0 then
    raise EZipError.CreateFmt('ZIP: encrypted entries are not supported (%s)', [hdr.FileName]);

  FStream.Position := hdr.LocalHeaderOffset;
  FStream.ReadBuffer(lh, SizeOf(lh));
  if lh.Signature <> ZIP_SIG_LOCAL then
    raise EZipError.Create('ZIP: invalid local header');
  FStream.Seek(lh.FileNameLength + lh.ExtraFieldLength, soFromCurrent);

  // sizes are taken from the central directory (local header may hold zeros
  // when a data descriptor is used)
  SetLength(packed_, hdr.CompressedSize);
  if hdr.CompressedSize > 0 then
    FStream.ReadBuffer(packed_[0], hdr.CompressedSize);

  case hdr.CompressionMethod of
    ZIP_METHOD_STORED:
      Bytes := packed_;
    ZIP_METHOD_DEFLATE:
      ZEInflateRaw(packed_, hdr.UncompressedSize, Bytes);
  else
    raise EZipError.CreateFmt('ZIP: unsupported compression method %d (%s)',
      [hdr.CompressionMethod, hdr.FileName]);
  end;

  if Length(Bytes) <> Integer(hdr.UncompressedSize) then
    raise EZipError.CreateFmt('ZIP: size mismatch (%s)', [hdr.FileName]);
  if (Length(Bytes) > 0) and (ZECRC32(@Bytes[0], Length(Bytes)) <> hdr.CRC32) then
    raise EZipError.CreateFmt('ZIP: CRC error (%s)', [hdr.FileName]);
end;

procedure TZipFile.Extract(Index: Integer; const Path: string);
var
  name, dest: string;
  bytes: TBytes;
  fs: TFileStream;
begin
  name := GetFileName(Index);
  // protect against "zip slip" (paths leaving the target directory)
  if (Pos('..', name) > 0) or (Pos(':', name) > 0) or ((name <> '') and (name[1] = '/')) then
    Exit;
  dest := IncludeTrailingPathDelimiter(Path) + StringReplace(name, '/', PathDelim, [rfReplaceAll]);
  if (name <> '') and (name[Length(name)] = '/') then
  begin
    ForceDirectories(dest);
    Exit;
  end;
  ForceDirectories(ExtractFilePath(dest));
  Read(Index, bytes);
  fs := TFileStream.Create(dest, fmCreate);
  try
    if Length(bytes) > 0 then
      fs.WriteBuffer(bytes[0], Length(bytes));
  finally
    fs.Free;
  end;
end;

class procedure TZipFile.ExtractZipFile(const ZipFileName: string; const Path: string);
var
  zf: TZipFile;
  i: Integer;
begin
  zf := TZipFile.Create;
  try
    zf.Open(ZipFileName, zmRead);
    for i := 0 to zf.FileCount - 1 do
      zf.Extract(i, Path);
  finally
    zf.Free;
  end;
end;

{$ENDIF} // not SYSTEMZIP

{$IFNDEF SYSTEMZIP}
initialization
  ZEInitCRC32Table;
{$ENDIF}

end.

