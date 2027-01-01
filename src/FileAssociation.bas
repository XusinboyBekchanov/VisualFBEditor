'#########################################################
'#  FileAssociation.bas                                  #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'The opening of the projects (*.vfp) with this IDE from the Explorer of Windows: Options > General. The keys are the ones of
'the installer (Installer/VisualFBEditor.iss), only for the current user (#688)

#ifdef __USE_WINAPI__
	#include once "win/shlobj.bi"
	
	Const VfpProgID = "VisualFBEditor.Project"
	
	Private Function GetClassesValue(RootKey As HKEY, ByRef SubKey As WString) As UString
		Dim As HKEY Key
		Dim As UString Result
		If RegOpenKeyExW(RootKey, SubKey, 0, KEY_QUERY_VALUE, @Key) <> ERROR_SUCCESS Then Return ""
		Dim As WString * 2048 Buff
		Dim As DWORD ValueType, Size = SizeOf(Buff) - SizeOf(WString)
		If RegQueryValueExW(Key, 0, 0, @ValueType, Cast(Any Ptr, @Buff), @Size) = ERROR_SUCCESS AndAlso ValueType = REG_SZ Then Result = Buff
		RegCloseKey Key
		Return Result
	End Function
	
	Private Function SetClassesValue(ByRef SubKey As WString, ByRef Value As WString) As Boolean
		Dim As HKEY Key
		If RegCreateKeyExW(HKEY_CURRENT_USER, "Software\Classes\" & SubKey, 0, 0, 0, KEY_SET_VALUE, 0, @Key, 0) <> ERROR_SUCCESS Then Return False
		Function = RegSetValueExW(Key, 0, 0, REG_SZ, Cast(Any Ptr, @Value), (Len(Value) + 1) * SizeOf(WString)) = ERROR_SUCCESS
		RegCloseKey Key
	End Function
	
	Private Function VfpOpenCommand As UString
		Return """" & pApp->FileName & """ ""%1"""
	End Function
	
	'*.vfp is opened with this program
	Function IsVfpAssociated As Boolean
		Return GetClassesValue(HKEY_CLASSES_ROOT, ".vfp") = VfpProgID AndAlso _
			LCase(GetClassesValue(HKEY_CLASSES_ROOT, VfpProgID & "\shell\open\command")) = LCase(VfpOpenCommand())
	End Function
	
	Function AssociateVfp(bAssociate As Boolean) As Boolean
		Dim As Boolean Result
		If bAssociate Then
			Result = SetClassesValue(VfpProgID, "Visual FB Editor Project") AndAlso _
				SetClassesValue(VfpProgID & "\DefaultIcon", ExePath & "\Resources\VisualFBEditor.ico") AndAlso _
				SetClassesValue(VfpProgID & "\shell\open\command", VfpOpenCommand()) AndAlso _
				SetClassesValue(".vfp", VfpProgID)
		Else
			'Only the keys which this function makes: .vfp can have other values, another program can be there
			If GetClassesValue(HKEY_CURRENT_USER, "Software\Classes\.vfp") = VfpProgID Then
				Dim As HKEY Key
				If RegOpenKeyExW(HKEY_CURRENT_USER, "Software\Classes\.vfp", 0, KEY_SET_VALUE, @Key) = ERROR_SUCCESS Then
					RegDeleteValueW Key, 0
					RegCloseKey Key
				End If
			End If
			RegDeleteKeyW HKEY_CURRENT_USER, "Software\Classes\" & VfpProgID & "\shell\open\command"
			RegDeleteKeyW HKEY_CURRENT_USER, "Software\Classes\" & VfpProgID & "\shell\open"
			RegDeleteKeyW HKEY_CURRENT_USER, "Software\Classes\" & VfpProgID & "\shell"
			RegDeleteKeyW HKEY_CURRENT_USER, "Software\Classes\" & VfpProgID & "\DefaultIcon"
			RegDeleteKeyW HKEY_CURRENT_USER, "Software\Classes\" & VfpProgID
			Result = Not IsVfpAssociated()
		End If
		SHChangeNotify SHCNE_ASSOCCHANGED, SHCNF_IDLIST, 0, 0
		Return Result
	End Function
#endif
