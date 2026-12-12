' ---------------------------------------------------------------------------
' Handler for the custom "streamlink:" URI scheme.
'
' Registered in HKCU\Software\Classes\streamlink so that anything which opens
' a streamlink:<url> link (Chatterino's /openurl, a browser, Win+R) ends up
' here. Normalises the incoming URL and hands it to sl-open.cmd hidden.
'
' To watch it run in a visible console instead, change the 0 in sh.Run to 1.
' ---------------------------------------------------------------------------

Set sh = CreateObject("WScript.Shell")

If WScript.Arguments.Count = 0 Then WScript.Quit 1
raw = WScript.Arguments(0)

' Chatterino puts the argument through QUrl::fromUserInput() before handing it
' to Windows, so it can arrive as any of:
'     streamlink:https://youtu.be/xyz
'     streamlink://https://youtu.be/xyz
'     streamlink://youtu.be/xyz
'     streamlink:https%3A%2F%2Fyoutu.be%2Fxyz
' Peel all of those back to a bare URL.

If LCase(Left(raw, 11)) = "streamlink:" Then raw = Mid(raw, 12)

' Only percent-decode when the scheme separator itself got encoded, so that a
' URL legitimately containing %2F in a query string isn't corrupted.
If InStr(1, raw, "%3A", 1) > 0 Or InStr(1, raw, "%2F", 1) > 0 Then
  raw = Unescape(raw)
End If

Do While Left(raw, 1) = "/"
  raw = Mid(raw, 2)
Loop

' Trailing slash that fromUserInput() likes to append to bare hosts
If Right(raw, 1) = "/" Then raw = Left(raw, Len(raw) - 1)

If raw = "" Then WScript.Quit 1

If LCase(Left(raw, 7)) <> "http://" And LCase(Left(raw, 8)) <> "https://" Then
  raw = "https://" & raw
End If

' SECURITY: the URL is handed to cmd.exe inside double quotes below.
' A decoded " (e.g. from %22) would close the quote and let & run arbitrary
' commands from a single clicked link, so refuse quotes and line breaks.
If InStr(raw, Chr(34)) > 0 Or InStr(raw, vbCr) > 0 Or InStr(raw, vbLf) > 0 Then WScript.Quit 2

scriptDir = Left(WScript.ScriptFullName, InStrRev(WScript.ScriptFullName, "\") - 1)

sh.Run """" & scriptDir & "\sl-open.cmd"" """ & raw & """", 0, False
