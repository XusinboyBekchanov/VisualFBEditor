'A kernel-mode driver of Windows (Project Properties > Subsystem: Native (driver)). The IDE compiles it with fbc -c
'and links it with ld of the compiler into Driver.sys (ntoskrnl.exe, the entry point DriverEntry).
'There is no runtime of FreeBASIC in the kernel: no String, Print, Open, ReDim, ThreadCreate..., no -e, -ex, -exx.
'The functions of the kernel are the ones of ntoskrnl.exe, declared here.
'
'Start (as Administrator). Windows loads a driver without a signature only after F8 at boot > Disable driver signature
'enforcement, or a test signature with: bcdedit /set testsigning on
'  sc create FBDriver type= kernel binPath= "<the full path>\Driver.sys"
'  sc start FBDriver
'  sc stop FBDriver
'  sc delete FBDriver
'The messages of DbgPrint: DebugView (Capture Kernel, Enable Verbose Kernel Output)

Type UNICODE_STRING
	Length As UShort
	MaximumLength As UShort
	Buffer As WString Ptr
End Type

Type DRIVER_OBJECT
	Type_ As Short
	Size As Short
	DeviceObject As Any Ptr
	Flags As ULong
	DriverStart As Any Ptr
	DriverSize As ULong
	DriverSection As Any Ptr
	DriverExtension As Any Ptr
	DriverName As UNICODE_STRING
	HardwareDatabase As UNICODE_STRING Ptr
	FastIoDispatch As Any Ptr
	DriverInit As Any Ptr
	DriverStartIo As Any Ptr
	DriverUnload As Sub(ByVal DriverObject As Any Ptr)
	MajorFunction(0 To 27) As Any Ptr
End Type

Const STATUS_SUCCESS = 0

Declare Function DbgPrint Cdecl Alias "DbgPrint" (ByVal Format As Const ZString Ptr, ...) As Long

Declare Function DriverEntry Alias "DriverEntry" (ByVal DriverObject As DRIVER_OBJECT Ptr, ByVal RegistryPath As UNICODE_STRING Ptr) As Long
Declare Sub DriverUnload(ByVal DriverObject As Any Ptr)

Function DriverEntry(ByVal DriverObject As DRIVER_OBJECT Ptr, ByVal RegistryPath As UNICODE_STRING Ptr) As Long
	DbgPrint(!"FBDriver: DriverEntry\n")
	DriverObject->DriverUnload = @DriverUnload
	Return STATUS_SUCCESS
End Function

Sub DriverUnload(ByVal DriverObject As Any Ptr)
	DbgPrint(!"FBDriver: DriverUnload\n")
End Sub
