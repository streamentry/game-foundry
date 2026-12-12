extends RefCounted
## Pure cursor rules for keyboard-driven entry. No UI or scene dependencies.

## Index of the first empty entry strictly after `from`, wrapping to the start.
## Returns `from` when no entry is empty (including when `from` is the only empty one).
static func next_empty(entries:Array,from:int)->int:
    var size:int=entries.size()
    if size==0:return from
    for offset in range(1,size+1):
        var index:int=posmod(from+offset,size)
        if int(entries[index])==0:return index
    return from

## Moves the cursor by `dir` (usually -1 or +1), clamped to 0..size-1 with no wrap.
static func step(size:int,from:int,dir:int)->int:
    if size<=0:return 0
    return clampi(from+dir,0,size-1)
