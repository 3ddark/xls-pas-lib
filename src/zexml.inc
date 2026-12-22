//****************************************************************
// zexml.inc - Global compiler directives
// Modernized: System.Zip backend, UTF-8, base RTL libraries only
// Targets: Delphi 7 (ZLib based zipper) and Delphi XE8 / XE10 and above (System.Zip)
//****************************************************************

// ZColorStringGrid component - not needed for pure library use
{$DEFINE NOZCOLORSTRINGGRID}

// Conditional formatting support
{$DEFINE ZUSE_CONDITIONAL_FORMATTING}

// Compact XML output (no indents/newlines) - smaller file size
{$DEFINE NOXMLINDENTS}

// Chart support
{$DEFINE ZUSE_CHARTS}

// Drawing/image support
{$DEFINE ZUSE_DRAWINGS}

// ZIP backend:
//   SYSTEMZIP  - System.Zip (built-in in Delphi XE8+ / XE10+)
//   otherwise  - built-in ZLib based implementation in zeZipper.pas (Delphi 7)
{$IFDEF CONDITIONALEXPRESSIONS}
  {$IF CompilerVersion >= 29.0}
    {$DEFINE SYSTEMZIP}
  {$IFEND}
{$ENDIF}

// FPC / Lazarus not supported in this modernized version
{$IFDEF FPC}
  {$MESSAGE FATAL 'This modernized version targets Delphi only. Use original ZEXMLSS for FPC/Lazarus.'}
{$ENDIF}

// Supported: Delphi 7 (CompilerVersion 15) or Delphi XE8 / 10 Seattle and above
// (CompilerVersion 29+, System.Zip). Versions in between are not tested.
{$IFDEF CONDITIONALEXPRESSIONS}
  {$IF (CompilerVersion >= 16.0) and (CompilerVersion < 29.0)}
    {$MESSAGE FATAL 'Delphi 7 or Delphi XE8 / XE10 and above required.'}
  {$IFEND}
{$ENDIF}
