Scriptname MMEArmorNames Hidden

; Built-in, global compatibility: every copy of these two chest names qualifies.
; Accessories deliberately have no match. Callers inspecting equipment use slot32.
Bool Function IsMoraChestName(String armorName) Global
    Return armorName == "C5Kev's Herme Mora Cuirass Bikini" || armorName == "C5Kev's Herme Mora Cuirass 1-Pc"
EndFunction
