# Prepares the assembler code of the IDE for the NDK. The order of the constructors in the assembler code of fbc -gen gas64 / gasarm -dll (build-native.bat, see fbinitorder.h):
# the FB runtime first, then the shared objects (_GLOBAL__I), then the main code (__fb_DllMain_ctor)
param([string]$Path)
$Path = (Resolve-Path $Path).Path
$Encoding = [Text.Encoding]::GetEncoding(28591)
$Text = [IO.File]::ReadAllText($Path, $Encoding)
$Main = [regex]::Matches($Text, '(?m)^\t?\.(quad|long) __fb_DllMain_ctor\r?$')
$Objects = [regex]::Matches($Text, '(?m)^\t?\.(quad|long) _GLOBAL__I\r?$')
if ($Main.Count -ne 1 -or $Objects.Count -ne 1) { Write-Host "initorder.ps1: the constructors are not found in $Path"; exit 1 }
# The size of a pointer: .quad, .long in the code for 32 bits
$Ptr = "." + $Main[0].Groups[1].Value
$Text = $Text.Remove($Main[0].Index, $Main[0].Length).Insert($Main[0].Index, "`t$Ptr @1@")
$Text = $Text -replace '(?m)^\t?\.(quad|long) _GLOBAL__I(?=\r?$)', "`t$Ptr __fb_DllMain_ctor"
$Text = $Text.Replace("`t$Ptr @1@", "`t$Ptr fb_hRtInit`n`t$Ptr _GLOBAL__I")
# The address of a procedure which became Private after its use is loaded from the GOT, but the symbol is local:
# ld of the NDK ("relocation truncated to fit: R_AARCH64_LD64_GOT_LO12_NC") needs its address directly
$Global = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($m in [regex]::Matches($Text, '(?m)^\s*\.globl\s+(\S+)')) { [void]$Global.Add($m.Groups[1].Value) }
$Local = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($m in [regex]::Matches($Text, '(?m)^([A-Za-z_][\w$]*):')) { if (-not $Global.Contains($m.Groups[1].Value)) { [void]$Local.Add($m.Groups[1].Value) } }
$Text = [regex]::Replace($Text, '(?m)^\tadrp (x\d+), :got:([\w$.]+)(\r?\n)\tldr \1, \[\1, :got_lo12:\2\]', [Text.RegularExpressions.MatchEvaluator]{
	param($m)
	$r = $m.Groups[1].Value; $s = $m.Groups[2].Value
	if ($Local.Contains($s)) { "`tadrp $r, $s" + $m.Groups[3].Value + "`tadd $r, $r, :lo12:$s" } else { $m.Value }
})
# The Common variables are used only inside the library, x86_64 code addresses them directly: ld of the NDK
# ("relocation R_X86_64_PC32 ... can not be used when making a shared object") wants them hidden for this
$LocalCommon = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($m in [regex]::Matches($Text, '(?m)^\s*\.local\s+(\S+)')) { [void]$LocalCommon.Add($m.Groups[1].Value) }
$Hidden = New-Object Text.StringBuilder
foreach ($m in [regex]::Matches($Text, '(?m)^\s*\.comm\s+([^\s,]+)')) {
	if (-not $LocalCommon.Contains($m.Groups[1].Value)) { [void]$Hidden.Append("`t.hidden " + $m.Groups[1].Value + "`n") }
}
$Text = $Text.TrimEnd() + "`n" + $Hidden.ToString()
# The same error for the address of a global procedure: it is loaded from the GOT
$Text = [regex]::Replace($Text, '(?m)^(\s*)lea (r\w+), QWORD PTR ([A-Za-z_][\w$.]*)\[rip\+0\](?=\r?$)', [Text.RegularExpressions.MatchEvaluator]{
	param($m)
	if ($Global.Contains($m.Groups[3].Value)) { $m.Groups[1].Value + "mov " + $m.Groups[2].Value + ", QWORD PTR " + $m.Groups[3].Value + "@GOTPCREL[rip]" } else { $m.Value }
})
[IO.File]::WriteAllText($Path, $Text, $Encoding)
