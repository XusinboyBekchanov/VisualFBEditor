'A native application of Windows (Project Properties > Subsystem: Native (application)), like autochk.exe. The IDE
'compiles it with fbc -c and links it with ld of the compiler (ntdll.dll, the entry point NtProcessStartup).
'It runs before Win32 at boot: there is no runtime of FreeBASIC and no kernel32: no String, Print, Open, ReDim...,
'no -e, -ex, -exx. The functions are the ones of ntdll.dll, declared here.
'
'Start (as Administrator): copy NativeApp.exe to C:\Windows\System32 and add its name after "autocheck autochk *" in
'HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\BootExecute (REG_MULTI_SZ), then restart Windows.
'It writes its text on the screen of the boot. Remove the name from BootExecute after the test.

Type UNICODE_STRING
	Length As UShort
	MaximumLength As UShort
	Buffer As WString Ptr
End Type

Declare Sub RtlInitUnicodeString Alias "RtlInitUnicodeString" (ByVal DestinationString As UNICODE_STRING Ptr, ByVal SourceString As Const WString Ptr)
Declare Function NtDisplayString Alias "NtDisplayString" (ByVal Text As UNICODE_STRING Ptr) As Long
Declare Function NtTerminateProcess Alias "NtTerminateProcess" (ByVal ProcessHandle As Any Ptr, ByVal ExitStatus As Long) As Long

Declare Sub NtProcessStartup Alias "NtProcessStartup" (ByVal Peb As Any Ptr)

Static Shared As WString Ptr Message = @WStr(!"Hello from FreeBASIC!\n")

Sub NtProcessStartup(ByVal Peb As Any Ptr)
	Dim As UNICODE_STRING Text
	RtlInitUnicodeString @Text, Message
	NtDisplayString @Text
	'-1: the current process
	NtTerminateProcess Cast(Any Ptr, -1), 0
End Sub
