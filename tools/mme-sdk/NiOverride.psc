Scriptname NiOverride Hidden
; Compile-time RaceMenu declarations. Never package as a runtime script.
Function AddNodeOverrideFloat(ObjectReference ref, bool isFemale, string node, int key, int index, float value, bool persist) native global
Function AddNodeOverrideString(ObjectReference ref, bool isFemale, string node, int key, int index, string value, bool persist) native global
string Function GetNodePropertyString(ObjectReference ref, bool firstPerson, string node, int key, int index) native global
string Function GetNodeOverrideString(ObjectReference ref, bool isFemale, string node, int key, int index) native global
Function ApplyNodeOverrides(ObjectReference ref) native global
Function RemoveNodeOverride(ObjectReference ref, bool isFemale, string node, int key, int index) native global
int Function GetNumBodyOverlays() native global
Function AddOverlays(ObjectReference ref) native global
bool Function HasOverlays(ObjectReference ref) native global

Function SetBodyMorph(ObjectReference ref, String morphName, String morphKey, Float value) native global
Float Function GetBodyMorph(ObjectReference ref, String morphName, String morphKey) native global
Function ClearBodyMorph(ObjectReference ref, String morphName, String morphKey) native global
Function UpdateModelWeight(ObjectReference ref) native global
