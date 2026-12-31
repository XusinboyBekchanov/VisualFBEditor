'#########################################################
'#  LineDiff.bas                                         #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'The differences of two texts: the deleted, added and changed lines and the changed words of the lines. There is no access to
'the editor here, frmHistory.frm shows the result.

'The numbers of equal strings (lines or words) are equal
Type DiffKeys
	Slots(Any) As Long
	Keys(Any) As WString Ptr
	Lens(Any) As Long
	Count As Integer
	Mask As ULong
	Declare Sub Init(nMax As Integer)
	Declare Function IdOf(p As WString Ptr, n As Long) As Long
End Type

'The shortest list of changes between two sequences of numbers (the algorithm of Myers in linear space)
Type SequenceDiff
	A(Any) As Long
	B(Any) As Long
	CountA As Integer
	CountB As Integer
	ChangedA(Any) As Boolean
	ChangedB(Any) As Boolean
	MaxCost As Integer = 1000 'very different sequences: the search stops, the list is not the shortest one then
	Declare Sub Init(nA As Integer, nB As Integer)
	Declare Sub Run(IdCount As Integer)
	Declare Sub Slide
	Private:
	'The numbers that are in both sequences and their places
	SA(Any) As Long
	SB(Any) As Long
	MapA(Any) As Long
	MapB(Any) As Long
	Forward(Any) As Long
	Backward(Any) As Long
	Offset As Integer
	Declare Sub Compare(ByVal a0 As Integer, ByVal a1 As Integer, ByVal b0 As Integer, ByVal b1 As Integer)
	Declare Sub Middle(a0 As Integer, a1 As Integer, b0 As Integer, b1 As Integer, ByRef MidA As Integer, ByRef MidB As Integer)
End Type

'A text with the pointers of its lines (the ends of the lines are zeros)
Type DiffText
	Buffer As WString Ptr
	Lines(Any) As WString Ptr
	Lens(Any) As Long
	Count As Integer
	Declare Sub Take(p As WString Ptr) 'the text belongs to the object then
	Declare Destructor
End Type

Enum DiffRowKinds
	drContext
	drDeleted
	drAdded
	drHeader 'the lines that are not shown before it
End Enum

Type DiffRow
	Kind As Long
	OldLine As Long 'from 0, -1 - none
	NewLine As Long
	FirstMark As Long 'the changed words of the line
	MarkCount As Long
	Pair As Long 'the line of the other text that is like the changed line, -1 - none
End Type

'A row of the split view: the rows of the unified one, -1 - none
Type DiffSplitRow
	OldRow As Long
	NewRow As Long
End Type

Type DiffMark
	StartChar As Long
	EndChar As Long
End Type

Type LineDiff
	OldText As DiffText
	NewText As DiffText
	Rows(Any) As DiffRow
	RowCount As Integer
	Marks(Any) As DiffMark
	MarkCount As Integer
	SplitRows(Any) As DiffSplitRow
	SplitCount As Integer
	'The changed lines are not in the deleted and the added ones
	Added As Integer
	Deleted As Integer
	Changed As Integer
	HideSpaces As Boolean 'the lines that differ only in spaces and tabs are equal
	Declare Sub Run(pOld As WString Ptr, pNew As WString Ptr, ContextLines As Integer) 'ContextLines = -1: all lines
	Declare Function RowText(iRow As Integer, bOld As Boolean = False) As WString Ptr 'bOld: a line without changes from the old text
	Private:
	Declare Sub SetLineIds(ByRef Text As DiffText, ByRef Ids As DiffKeys, Keys() As Long, pKeys As WString Ptr, ByRef iPos As Integer)
	Declare Sub AddRow(Kind As Long, OldLine As Long, NewLine As Long)
	Declare Function CompareWords(iOld As Integer, iNew As Integer, bMark As Boolean) As Double
	Declare Sub AddMarks(iRow As Integer, iStarts() As Long, bChanged() As Boolean, n As Integer, p As WString Ptr)
	Declare Sub PairLines(iFirst As Integer, nDeleted As Integer, nAdded As Integer)
	Declare Sub HideContext(ContextLines As Integer)
	Declare Sub AddSplitRow(OldRow As Long, NewRow As Long)
	Declare Sub MakeSplitRows
End Type

Sub DiffKeys.Init(nMax As Integer)
	Dim As Integer n = 16
	While n < nMax * 2
		n *= 2
	Wend
	ReDim Slots(n - 1)
	ReDim Keys(nMax), Lens(nMax)
	Mask = n - 1
	Count = 0
End Sub

Function DiffKeys.IdOf(p As WString Ptr, n As Long) As Long
	Dim As ULong h = 2166136261UL
	For i As Integer = 0 To n - 1
		h = CULng((h Xor CULng((*p)[i])) * 16777619UL)
	Next
	h = (h Xor (h Shr 15)) And Mask
	Do
		Dim As Long k = Slots(h) - 1
		If k < 0 Then
			Keys(Count) = p
			Lens(Count) = n
			Count += 1
			Slots(h) = Count
			Return Count - 1
		End If
		If Lens(k) = n Then
			Dim As WString Ptr q = Keys(k)
			Dim As Integer i
			While i < n AndAlso (*p)[i] = (*q)[i]
				i += 1
			Wend
			If i = n Then Return k
		End If
		h = (h + 1) And Mask
	Loop
End Function

Sub SequenceDiff.Init(nA As Integer, nB As Integer)
	CountA = nA
	CountB = nB
	ReDim A(nA), B(nB), ChangedA(nA), ChangedB(nB)
End Sub

Sub SequenceDiff.Run(IdCount As Integer)
	Dim As Integer nA, nB
	Dim As Boolean InA(Any), InB(Any)
	ReDim InA(IdCount), InB(IdCount), SA(CountA), SB(CountB), MapA(CountA), MapB(CountB)
	For i As Integer = 0 To CountA - 1
		InA(A(i)) = True
	Next
	For i As Integer = 0 To CountB - 1
		InB(B(i)) = True
	Next
	'What is only on one side is changed, it is not searched
	For i As Integer = 0 To CountA - 1
		If InB(A(i)) Then
			SA(nA) = A(i): MapA(nA) = i: nA += 1
		Else
			ChangedA(i) = True
		End If
	Next
	For i As Integer = 0 To CountB - 1
		If InA(B(i)) Then
			SB(nB) = B(i): MapB(nB) = i: nB += 1
		Else
			ChangedB(i) = True
		End If
	Next
	Offset = nB + 1
	ReDim Forward(nA + nB + 3), Backward(nA + nB + 3)
	Compare 0, nA, 0, nB
End Sub

Sub SequenceDiff.Compare(ByVal a0 As Integer, ByVal a1 As Integer, ByVal b0 As Integer, ByVal b1 As Integer)
	Dim As Integer MidA, MidB
	Do
		While a0 < a1 AndAlso b0 < b1 AndAlso SA(a0) = SB(b0)
			a0 += 1: b0 += 1
		Wend
		While a0 < a1 AndAlso b0 < b1 AndAlso SA(a1 - 1) = SB(b1 - 1)
			a1 -= 1: b1 -= 1
		Wend
		If a0 = a1 Then
			For i As Integer = b0 To b1 - 1
				ChangedB(MapB(i)) = True
			Next
			Exit Sub
		ElseIf b0 = b1 Then
			For i As Integer = a0 To a1 - 1
				ChangedA(MapA(i)) = True
			Next
			Exit Sub
		End If
		Middle a0, a1, b0, b1, MidA, MidB
		Compare a0, MidA, b0, MidB
		a0 = MidA: b0 = MidB
	Loop
End Sub

'The point in the middle of the shortest way, the searches from both ends meet there
Sub SequenceDiff.Middle(a0 As Integer, a1 As Integer, b0 As Integer, b1 As Integer, ByRef MidA As Integer, ByRef MidB As Integer)
	Dim As Integer dMin = a0 - b1, dMax = a1 - b0, fMid = a0 - b0, bMid = a1 - b1
	Dim As Integer fMin = fMid, fMax = fMid, bMin = bMid, bMax = bMid, x, y, iCost
	Dim As Boolean bOdd = ((fMid - bMid) And 1) <> 0
	Forward(Offset + fMid) = a0
	Backward(Offset + bMid) = a1
	Do
		iCost += 1
		If iCost > MaxCost Then
			'The farthest point of the search from the start
			Dim As Integer iBest = -1
			For d As Integer = fMax To fMin Step -2
				x = Min(Forward(Offset + d), a1)
				y = x - d
				If y > b1 Then y = b1: x = y + d
				If x >= a0 AndAlso y >= b0 AndAlso x + y > iBest Then iBest = x + y: MidA = x: MidB = y
			Next
			Exit Sub
		End If
		If fMin > dMin Then fMin -= 1: Forward(Offset + fMin - 1) = -1 Else fMin += 1
		If fMax < dMax Then fMax += 1: Forward(Offset + fMax + 1) = -1 Else fMax -= 1
		For d As Integer = fMax To fMin Step -2
			If Forward(Offset + d - 1) >= Forward(Offset + d + 1) Then x = Forward(Offset + d - 1) + 1 Else x = Forward(Offset + d + 1)
			y = x - d
			While x < a1 AndAlso y < b1 AndAlso SA(x) = SB(y)
				x += 1: y += 1
			Wend
			Forward(Offset + d) = x
			If bOdd AndAlso bMin <= d AndAlso d <= bMax AndAlso Backward(Offset + d) <= x Then MidA = x: MidB = y: Exit Sub
		Next
		If bMin > dMin Then bMin -= 1: Backward(Offset + bMin - 1) = &H7FFFFFFF Else bMin += 1
		If bMax < dMax Then bMax += 1: Backward(Offset + bMax + 1) = &H7FFFFFFF Else bMax -= 1
		For d As Integer = bMax To bMin Step -2
			If Backward(Offset + d - 1) < Backward(Offset + d + 1) Then x = Backward(Offset + d - 1) Else x = Backward(Offset + d + 1) - 1
			y = x - d
			While x > a0 AndAlso y > b0 AndAlso SA(x - 1) = SB(y - 1)
				x -= 1: y -= 1
			Wend
			Backward(Offset + d) = x
			If (Not bOdd) AndAlso fMin <= d AndAlso d <= fMax AndAlso x <= Forward(Offset + d) Then MidA = x: MidB = y: Exit Sub
		Next
	Loop
End Sub

'An added or deleted procedure is shown from its header to its end, not from the end of the procedure before it
Sub SequenceDiff.Slide
	Dim As Integer i, j, i0, j0
	While i < CountA OrElse j < CountB
		If CBool(i < CountA) AndAlso CBool(j < CountB) AndAlso (Not ChangedA(i)) AndAlso (Not ChangedB(j)) Then
			i += 1: j += 1
			Continue While
		End If
		i0 = i: j0 = j
		While i < CountA AndAlso ChangedA(i)
			i += 1
		Wend
		While j < CountB AndAlso ChangedB(j)
			j += 1
		Wend
		If i = i0 AndAlso j = j0 Then Exit While
		If i = i0 Then
			While CBool(i < CountA) AndAlso CBool(j < CountB) AndAlso (Not ChangedA(i)) AndAlso (Not ChangedB(j)) AndAlso CBool(B(j0) = B(j))
				ChangedB(j0) = False: ChangedB(j) = True
				j0 += 1: j += 1: i += 1
			Wend
		ElseIf j = j0 Then
			While CBool(i < CountA) AndAlso CBool(j < CountB) AndAlso (Not ChangedA(i)) AndAlso (Not ChangedB(j)) AndAlso CBool(A(i0) = A(i))
				ChangedA(i0) = False: ChangedA(i) = True
				i0 += 1: i += 1: j += 1
			Wend
		End If
	Wend
End Sub

Sub DiffText.Take(p As WString Ptr)
	If Buffer <> 0 AndAlso Buffer <> p Then _Deallocate(Buffer)
	Buffer = p
	Count = 0
	If p = 0 OrElse (*p)[0] = 0 Then Exit Sub
	Dim As Integer n = 1, i, iStart
	While (*p)[i] <> 0
		If (*p)[i] = 10 OrElse (*p)[i] = 13 Then n += 1
		i += 1
	Wend
	ReDim Lines(n), Lens(n)
	i = 0
	Do
		Dim As ULong c = (*p)[i]
		If c = 0 OrElse c = 10 OrElse c = 13 Then
			Lines(Count) = Cast(WString Ptr, @((*p)[iStart]))
			Lens(Count) = i - iStart
			Count += 1
			If c = 0 Then Exit Do
			Dim As Boolean bCrLf = (c = 13) AndAlso (*p)[i + 1] = 10
			(*p)[i] = 0
			If bCrLf Then i += 1
			iStart = i + 1
		End If
		i += 1
	Loop
End Sub

Destructor DiffText
	If Buffer <> 0 Then _Deallocate(Buffer)
End Destructor

Sub LineDiff.AddRow(Kind As Long, OldLine As Long, NewLine As Long)
	If RowCount > UBound(Rows) Then ReDim Preserve Rows(RowCount * 2 + 255)
	With Rows(RowCount)
		.Kind = Kind
		.OldLine = OldLine
		.NewLine = NewLine
		.FirstMark = 0
		.MarkCount = 0
		.Pair = -1
	End With
	RowCount += 1
End Sub

Function LineDiff.RowText(iRow As Integer, bOld As Boolean = False) As WString Ptr
	Select Case Rows(iRow).Kind
	Case drDeleted: Return OldText.Lines(Rows(iRow).OldLine)
	Case drHeader: Return 0
	Case drContext: Return IIf(bOld, OldText.Lines(Rows(iRow).OldLine), NewText.Lines(Rows(iRow).NewLine))
	Case Else: Return NewText.Lines(Rows(iRow).NewLine)
	End Select
End Function

'With HideSpaces the lines without their spaces are compared, pKeys has a place for them
Sub LineDiff.SetLineIds(ByRef Text As DiffText, ByRef Ids As DiffKeys, Keys() As Long, pKeys As WString Ptr, ByRef iPos As Integer)
	For i As Integer = 0 To Text.Count - 1
		If pKeys = 0 Then
			Keys(i) = Ids.IdOf(Text.Lines(i), Text.Lens(i))
			Continue For
		End If
		Dim As Integer iStart = iPos
		Dim As WString Ptr p = Text.Lines(i)
		For j As Integer = 0 To Text.Lens(i) - 1
			If (*p)[j] <> 9 AndAlso (*p)[j] <> 32 Then (*pKeys)[iPos] = (*p)[j]: iPos += 1
		Next
		Keys(i) = Ids.IdOf(Cast(WString Ptr, @((*pKeys)[iStart])), iPos - iStart)
	Next
End Sub

'The texts belong to the object then
Sub LineDiff.Run(pOld As WString Ptr, pNew As WString Ptr, ContextLines As Integer)
	OldText.Take pOld
	NewText.Take pNew
	RowCount = 0: MarkCount = 0: Added = 0: Deleted = 0: Changed = 0
	ReDim Rows(255), Marks(255)
	Dim As DiffKeys Ids
	Dim As SequenceDiff Diff
	Ids.Init OldText.Count + NewText.Count
	Diff.Init OldText.Count, NewText.Count
	Dim As WString Ptr pKeys
	Dim As Integer nKeys = 1, iPos
	If HideSpaces Then
		For i As Integer = 0 To OldText.Count - 1
			nKeys += OldText.Lens(i)
		Next
		For i As Integer = 0 To NewText.Count - 1
			nKeys += NewText.Lens(i)
		Next
		pKeys = _CAllocate(nKeys * SizeOf(WString))
	End If
	SetLineIds OldText, Ids, Diff.A(), pKeys, iPos
	SetLineIds NewText, Ids, Diff.B(), pKeys, iPos
	If pKeys <> 0 Then _Deallocate(pKeys)
	Diff.Run Ids.Count
	Diff.Slide
	Dim As Integer i, j, nDeleted, nAdded, iFirst
	While i < OldText.Count OrElse j < NewText.Count
		iFirst = RowCount
		nDeleted = 0: nAdded = 0
		While i < OldText.Count AndAlso Diff.ChangedA(i)
			AddRow drDeleted, i, -1
			i += 1: nDeleted += 1
		Wend
		While j < NewText.Count AndAlso Diff.ChangedB(j)
			AddRow drAdded, -1, j
			j += 1: nAdded += 1
		Wend
		Deleted += nDeleted
		Added += nAdded
		If nDeleted > 0 AndAlso nAdded > 0 Then PairLines iFirst, nDeleted, nAdded
		If i >= OldText.Count OrElse j >= NewText.Count Then
			If nDeleted = 0 AndAlso nAdded = 0 Then Exit While
			Continue While
		End If
		If (Not Diff.ChangedA(i)) AndAlso (Not Diff.ChangedB(j)) Then
			AddRow drContext, i, j
			i += 1: j += 1
		End If
	Wend
	Deleted -= Changed
	Added -= Changed
	If ContextLines >= 0 Then HideContext ContextLines
	MakeSplitRows
End Sub

'Finds for the deleted lines the added ones that are like them
Sub LineDiff.PairLines(iFirst As Integer, nDeleted As Integer, nAdded As Integer)
	Dim As Integer iNext, iLast
	'In big blocks only the lines at the same places are compared
	Dim As Boolean bSearch = nDeleted * nAdded <= 2500
	For i As Integer = 0 To nDeleted - 1
		If bSearch Then iLast = nAdded - 1 Else iNext = i: iLast = Min(i, nAdded - 1)
		For j As Integer = iNext To iLast
			If CompareWords(iFirst + i, iFirst + nDeleted + j, False) >= 0.5 Then
				CompareWords iFirst + i, iFirst + nDeleted + j, True
				Rows(iFirst + i).Pair = Rows(iFirst + nDeleted + j).NewLine
				Rows(iFirst + nDeleted + j).Pair = Rows(iFirst + i).OldLine
				Changed += 1
				iNext = j + 1
				Exit For
			End If
		Next
	Next
End Sub

Private Function DiffCharKind(c As ULong) As Integer
	Select Case c
	Case 9, 32: Return 1
	Case Asc("0") To Asc("9"), Asc("A") To Asc("Z"), Asc("a") To Asc("z"), Asc("_"), Is > 127: Return 2
	Case Else: Return 0 'each sign is a word
	End Select
End Function

'iStarts(n) is the end of the line
Private Function DiffSplitWords(p As WString Ptr, nLen As Integer, iStarts() As Long) As Integer
	Dim As Integer n, iKind, iKindOld = -1
	ReDim iStarts(nLen)
	For i As Integer = 0 To nLen - 1
		iKind = DiffCharKind((*p)[i])
		If iKind = 0 OrElse iKind <> iKindOld Then iStarts(n) = i: n += 1
		iKindOld = iKind
	Next
	iStarts(n) = nLen
	Return n
End Function

'How much of two lines is equal (0 - 1), with bMark the changed words are marked
Function LineDiff.CompareWords(iOld As Integer, iNew As Integer, bMark As Boolean) As Double
	Dim As WString Ptr pOld = RowText(iOld), pNew = RowText(iNew)
	Dim As Integer nOld = OldText.Lens(Rows(iOld).OldLine), nNew = NewText.Lens(Rows(iNew).NewLine), nAll, nEqual
	'Not in very long lines
	If nOld > 2000 OrElse nNew > 2000 Then Return 0
	Dim As Long OldStarts(Any), NewStarts(Any)
	Dim As Integer nA = DiffSplitWords(pOld, nOld, OldStarts()), nB = DiffSplitWords(pNew, nNew, NewStarts())
	Dim As DiffKeys Ids
	Dim As SequenceDiff Diff
	Ids.Init nA + nB
	Diff.Init nA, nB
	For i As Integer = 0 To nA - 1
		Diff.A(i) = Ids.IdOf(Cast(WString Ptr, @((*pOld)[OldStarts(i)])), OldStarts(i + 1) - OldStarts(i))
	Next
	For i As Integer = 0 To nB - 1
		Diff.B(i) = Ids.IdOf(Cast(WString Ptr, @((*pNew)[NewStarts(i)])), NewStarts(i + 1) - NewStarts(i))
	Next
	Diff.Run Ids.Count
	If bMark Then
		AddMarks iOld, OldStarts(), Diff.ChangedA(), nA, pOld
		AddMarks iNew, NewStarts(), Diff.ChangedB(), nB, pNew
		Return 1
	End If
	'The spaces do not make the lines alike
	For i As Integer = 0 To nA - 1
		If DiffCharKind((*pOld)[OldStarts(i)]) = 1 Then Continue For
		nAll += OldStarts(i + 1) - OldStarts(i)
		If Not Diff.ChangedA(i) Then nEqual += 2 * (OldStarts(i + 1) - OldStarts(i))
	Next
	For i As Integer = 0 To nB - 1
		If DiffCharKind((*pNew)[NewStarts(i)]) <> 1 Then nAll += NewStarts(i + 1) - NewStarts(i)
	Next
	If nAll = 0 Then Return 1
	Return nEqual / nAll
End Function

Sub LineDiff.AddMarks(iRow As Integer, iStarts() As Long, bChanged() As Boolean, n As Integer, p As WString Ptr)
	Rows(iRow).FirstMark = MarkCount
	For i As Integer = 0 To n - 1
		If Not bChanged(i) Then Continue For
		If HideSpaces AndAlso DiffCharKind((*p)[iStarts(i)]) = 1 Then Continue For
		If Rows(iRow).MarkCount > 0 Then
			'The changed words with only a space between them are one mark
			With Marks(MarkCount - 1)
				If .EndChar = iStarts(i) OrElse (i > 0 AndAlso .EndChar = iStarts(i - 1) AndAlso DiffCharKind((*p)[iStarts(i - 1)]) = 1) Then
					.EndChar = iStarts(i + 1)
					Continue For
				End If
			End With
		End If
		If MarkCount > UBound(Marks) Then ReDim Preserve Marks(MarkCount * 2 + 255)
		Marks(MarkCount).StartChar = iStarts(i)
		Marks(MarkCount).EndChar = iStarts(i + 1)
		MarkCount += 1
		Rows(iRow).MarkCount += 1
	Next
End Sub

'Only the lines near the changes stay, a header is shown in the place of the others
Sub LineDiff.HideContext(ContextLines As Integer)
	Dim As Integer n = RowCount, iLast = -1, nNew
	Dim As Boolean bKeep(Any), bGap
	If n = 0 Then Exit Sub
	ReDim bKeep(n)
	For i As Integer = 0 To n - 1
		If Rows(i).Kind = drContext Then Continue For
		For k As Integer = Max(iLast + 1, i - ContextLines) To Min(n - 1, i + ContextLines)
			bKeep(k) = True
			iLast = k
		Next
	Next
	Dim As DiffRow OldRows(Any)
	ReDim OldRows(n - 1)
	For i As Integer = 0 To n - 1
		OldRows(i) = Rows(i)
	Next
	RowCount = 0
	For i As Integer = 0 To n - 1
		If Not bKeep(i) Then bGap = True: Continue For
		If bGap Then
			'The row is a context one here, or there are no context lines
			AddRow drHeader, OldRows(i).OldLine, OldRows(i).NewLine
			bGap = False
		End If
		AddRow OldRows(i).Kind, OldRows(i).OldLine, OldRows(i).NewLine
		Rows(RowCount - 1).FirstMark = OldRows(i).FirstMark
		Rows(RowCount - 1).MarkCount = OldRows(i).MarkCount
		Rows(RowCount - 1).Pair = OldRows(i).Pair
	Next
	If bGap AndAlso RowCount > 0 Then AddRow drHeader, -1, -1
End Sub

Sub LineDiff.AddSplitRow(OldRow As Long, NewRow As Long)
	If SplitCount > UBound(SplitRows) Then ReDim Preserve SplitRows(SplitCount * 2 + 255)
	SplitRows(SplitCount).OldRow = OldRow
	SplitRows(SplitCount).NewRow = NewRow
	SplitCount += 1
End Sub

'The deleted lines are beside the added ones: a changed line is beside its new text, the others go in their order
Sub LineDiff.MakeSplitRows
	Dim As Integer i, iOld, iNew, iOldEnd, iNewEnd, iOldPair, iNewPair
	SplitCount = 0
	ReDim SplitRows(255)
	While i < RowCount
		If Rows(i).Kind = drContext OrElse Rows(i).Kind = drHeader Then
			AddSplitRow i, i
			i += 1
			Continue While
		End If
		iOld = i
		While i < RowCount AndAlso Rows(i).Kind = drDeleted
			i += 1
		Wend
		iOldEnd = i: iNew = i
		While i < RowCount AndAlso Rows(i).Kind = drAdded
			i += 1
		Wend
		iNewEnd = i
		Do
			iOldPair = iOld
			While iOldPair < iOldEnd AndAlso Rows(iOldPair).Pair < 0
				iOldPair += 1
			Wend
			'The added lines of a block follow each other
			If iOldPair < iOldEnd Then iNewPair = iNew + Rows(iOldPair).Pair - Rows(iNew).NewLine Else iNewPair = iNewEnd
			While iOld < iOldPair OrElse iNew < iNewPair
				AddSplitRow IIf(iOld < iOldPair, iOld, -1), IIf(iNew < iNewPair, iNew, -1)
				If iOld < iOldPair Then iOld += 1
				If iNew < iNewPair Then iNew += 1
			Wend
			If iOldPair >= iOldEnd Then Exit Do
			AddSplitRow iOld, iNew
			iOld += 1: iNew += 1
		Loop
	Wend
End Sub
