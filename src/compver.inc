//****************************************************************
// compver.inc - Compiler version definitions
// Supported targets:
//   * Delphi 7 (CompilerVersion 15)      - ANSI strings, ZLib based zipper
//   * Delphi XE8 (CompilerVersion 29)+   - Unicode strings, System.Zip
//
// Symbols defined here:
//   ZE_DELPHI7            - Delphi 7 (non-Unicode, no unit scope names)
//   ZE_UNIT_SCOPE         - unit scope names available (System.SysUtils ...)
//   ZE_GENERICS           - generics / inline / for-in available
//   DELPHI_UNICODE        - string = UnicodeString
//   FPC_OR_DELPHI_UNICODE - shared define for Unicode-capable compilers
//   USE_DEPRECATED_STRING - deprecated 'message' syntax available
//   Z_USE_FORMAT_SETTINGS - TFormatSettings record (available in Delphi 7 too)
//****************************************************************

{$IFDEF CONDITIONALEXPRESSIONS}

  {$IF CompilerVersion < 16.0}
    {$DEFINE ZE_DELPHI7}     // Delphi 7 and older
  {$IFEND}

  {$IF CompilerVersion >= 20.0}
    // Delphi 2009+ have full Unicode string support
    {$DEFINE DELPHI_UNICODE}
    // Deprecated string type aliases available
    {$DEFINE USE_DEPRECATED_STRING}
    // Shared define for Unicode-capable compilers
    {$DEFINE FPC_OR_DELPHI_UNICODE}
    // Generics, inline, for-in
    {$DEFINE ZE_GENERICS}
  {$IFEND}

  {$IF CompilerVersion >= 23.0}
    {$DEFINE ZE_UNIT_SCOPE}  // Delphi XE2+: System.*, Vcl.*, Winapi.*
  {$IFEND}

  // Version-specific defines
  {$IF CompilerVersion >= 29.0}
    {$DEFINE DELPHI_XE8_UP}    // System.Zip available
  {$IFEND}

  {$IF CompilerVersion >= 30.0}
    {$DEFINE DELPHI_100_UP}    // Delphi 10 Seattle (XE10)
  {$IFEND}

  {$IF CompilerVersion >= 31.0}
    {$DEFINE DELPHI_101_UP}    // Delphi 10.1 Berlin
  {$IFEND}

  {$IF CompilerVersion >= 32.0}
    {$DEFINE DELPHI_102_UP}    // Delphi 10.2 Tokyo
  {$IFEND}

  {$IF CompilerVersion >= 33.0}
    {$DEFINE DELPHI_103_UP}    // Delphi 10.3 Rio
  {$IFEND}

  {$IF CompilerVersion >= 34.0}
    {$DEFINE DELPHI_104_UP}    // Delphi 10.4 Sydney
  {$IFEND}

  {$IF CompilerVersion >= 35.0}
    {$DEFINE DELPHI_11_UP}     // Delphi 11 Alexandria
  {$IFEND}

  {$IF CompilerVersion >= 36.0}
    {$DEFINE DELPHI_12_UP}     // Delphi 12 Athens
  {$IFEND}

{$ELSE}
  // Compilers without $IF support (older than Delphi 6) are not supported
  {$DEFINE ZE_DELPHI7}
{$ENDIF}

// FormatSettings record (Delphi 7 already has TFormatSettings)
{$DEFINE Z_USE_FORMAT_SETTINGS}
