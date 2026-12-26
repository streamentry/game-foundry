extends RefCounted
## First-board coach: three short steps that advance only on real player actions.
## Pure state (no nodes, no timers). Events that do not fit the current step are ignored.
const STEPS:Array=["Tap an empty bottom stone.","Tap a number 1–9 to carve it.","Make every carved clue match its sum."]
var step:int=0
var done:bool=false

## Applies one player event ("select", "enter" or "solve"). Returns true if the state changed.
func advance(event:String)->bool:
    if done:return false
    if event=="solve":
        done=true
        return true
    if step==0 and event=="select":
        step=1
        return true
    if event=="enter" and step<2:   # a stone is chosen from the start, so a number may come first
        step=2
        return true
    return false

## The current instruction for the player, or "" once the coach is finished.
func text()->String:
    if done:return ""
    var step_text:String=TranslationServer.translate(STEPS[step])
    return TranslationServer.translate("Step %d of 3: %s")%[step+1,step_text]

## The player dismissed the coach.
func skip()->void:
    done=true
