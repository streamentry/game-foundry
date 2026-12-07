extends SceneTree
## Forge book: clean, on_board, merged, newly_found, recipes and the count line.
const Reactions=preload("res://scripts/reactions.gd")
const ForgeBook=preload("res://scripts/forge_book.gd")

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


## Board with one cell per id; "" means an empty cell.
func _board(ids:Array)->Dictionary:
	var cells:Array=[]
	for id in ids:
		cells.append({"id":id,"age":0} if id!="" else {})
	return {"cells":cells}


func _is_ascii(text:String)->bool:
	for i in range(text.length()):
		if text.unicode_at(i)>127:
			return false
	return true


func _initialize()->void:
	expect(var_to_str(ForgeBook.ORDER)==var_to_str(Reactions.IDS),"ORDER follows Reactions.IDS")
	expect(var_to_str(ForgeBook.clean(["fire","wood","wood","dragon",3,"steel",null]))==var_to_str(["wood","fire","steel"]),"clean keeps unique known ids in IDS order")
	expect(ForgeBook.clean("wood").is_empty() and ForgeBook.clean(null).is_empty(),"clean gives [] for non-arrays")

	var board:Dictionary=_board(["iron","","wood","iron"])
	expect(var_to_str(ForgeBook.on_board(board))==var_to_str(["wood","iron"]),"on_board lists board ids once in IDS order")
	expect(ForgeBook.on_board({}).is_empty(),"on_board of a state without cells is empty")

	var found_in:Array=["fire"]
	var found_copy:String=var_to_str(found_in)
	var board_copy:String=var_to_str(board)
	var merged:Array=ForgeBook.merged(found_in,board)
	expect(var_to_str(merged)==var_to_str(["wood","iron","fire"]),"merged combines found and board in IDS order")
	expect(var_to_str(found_in)==found_copy and var_to_str(board)==board_copy,"merged does not mutate its inputs")

	expect(var_to_str(ForgeBook.newly_found(["wood"],board))==var_to_str(["iron"]),"newly_found lists board ids not yet found")
	expect(ForgeBook.newly_found(["wood","iron"],board).is_empty(),"newly_found is empty when all board ids are known")
	expect(var_to_str(found_in)==found_copy,"newly_found does not mutate found")

	for id in Reactions.IDS:
		var text:String=ForgeBook.recipe(id)
		expect(not text.is_empty() and text.length()<=30 and _is_ascii(text),"recipe for %s is short ASCII text" % id)
	expect(ForgeBook.recipe("charcoal")=="Fire + Wood","recipe for charcoal is Fire + Wood")
	expect(ForgeBook.recipe("machine")=="Two Tools","recipe for machine is Two Tools")
	expect(ForgeBook.recipe("wood")=="Arrives on the board","recipe for a base element")
	expect(ForgeBook.recipe("dragon").is_empty(),"recipe for an unknown id is empty")

	expect(ForgeBook.count_text([])=="0 of 16 forged","count_text with nothing found")
	expect(ForgeBook.count_text(["wood","wood","fire","dragon"])=="2 of 16 forged","count_text counts unique known ids")

	print("test_forge_book: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
