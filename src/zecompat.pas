//****************************************************************
// zecompat.pas - Delphi 7 compatibility shims
//
// Provides RTL routines/types that exist in modern Delphi (2009+)
// but are missing in Delphi 7. Every declaration is compiled only
// when ZE_DELPHI7 is defined (see compver.inc); on modern Delphi
// this unit is empty and is not referenced by the library units.
//****************************************************************
unit zecompat;

{$I zexml.inc}
{$I compver.inc}

interface

{$IFDEF ZE_DELPHI7}
uses
  SysUtils, Types;

type
  TBytes = TByteDynArray;
  NativeInt = Integer;

// SysUtils.CharInSet (Delphi 2009+)
function CharInSet(C: Char; const CharSet: TSysCharSet): Boolean;

// Global FormatSettings record (Delphi XE+). Returns a snapshot of the
// current Delphi 7 global format variables (DecimalSeparator etc.).
function FormatSettings: TFormatSettings;

// UTF-8 -> local (ANSI code page) string
function UTF8ToString(const S: AnsiString): string;

// StrUtils.SplitString (Delphi 2010+)
function SplitString(const S, Delimiters: string): TStringDynArray;

// StrUtils.ReplaceStr (Delphi 2009+)
function ReplaceStr(const AText, AFromText, AToText: string): string;
{$ENDIF}

implementation

{$IFDEF ZE_DELPHI7}

function CharInSet(C: Char; const CharSet: TSysCharSet): Boolean;
begin
  Result := C in CharSet;
end;

function FormatSettings: TFormatSettings;
var
  i: Integer;
begin
  Result.CurrencyFormat := CurrencyFormat;
  Result.NegCurrFormat := NegCurrFormat;
  Result.ThousandSeparator := ThousandSeparator;
  Result.DecimalSeparator := DecimalSeparator;
  Result.CurrencyDecimals := CurrencyDecimals;
  Result.DateSeparator := DateSeparator;
  Result.TimeSeparator := TimeSeparator;
  Result.ListSeparator := ListSeparator;
  Result.CurrencyString := CurrencyString;
  Result.ShortDateFormat := ShortDateFormat;
  Result.LongDateFormat := LongDateFormat;
  Result.TimeAMString := TimeAMString;
  Result.TimePMString := TimePMString;
  Result.ShortTimeFormat := ShortTimeFormat;
  Result.LongTimeFormat := LongTimeFormat;
  for i := 1 to 12 do
  begin
    Result.ShortMonthNames[i] := ShortMonthNames[i];
    Result.LongMonthNames[i] := LongMonthNames[i];
  end;
  for i := 1 to 7 do
  begin
    Result.ShortDayNames[i] := ShortDayNames[i];
    Result.LongDayNames[i] := LongDayNames[i];
  end;
  Result.TwoDigitYearCenturyWindow := TwoDigitYearCenturyWindow;
end;

function UTF8ToString(const S: AnsiString): string;
begin
  Result := Utf8ToAnsi(S);
end;

function SplitString(const S, Delimiters: string): TStringDynArray;
var
  i, StartIdx, Cnt: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  // count parts
  Cnt := 1;
  for i := 1 to Length(S) do
    if IsDelimiter(Delimiters, S, i) then
      Inc(Cnt);
  SetLength(Result, Cnt);
  Cnt := 0;
  StartIdx := 1;
  for i := 1 to Length(S) do
    if IsDelimiter(Delimiters, S, i) then
    begin
      Result[Cnt] := Copy(S, StartIdx, i - StartIdx);
      Inc(Cnt);
      StartIdx := i + 1;
    end;
  Result[Cnt] := Copy(S, StartIdx, MaxInt);
end;

function ReplaceStr(const AText, AFromText, AToText: string): string;
begin
  Result := StringReplace(AText, AFromText, AToText, [rfReplaceAll]);
end;

{$ENDIF}

end.
