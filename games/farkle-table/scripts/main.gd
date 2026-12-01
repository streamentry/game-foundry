extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
const FACES=[preload("res://art/die-1.svg"),preload("res://art/die-2.svg"),preload("res://art/die-3.svg"),preload("res://art/die-4.svg"),preload("res://art/die-5.svg"),preload("res://art/die-6.svg")]
const PERSONALITIES=["Careful","Balanced","Bold"]
var rng=RandomNumberGenerator.new()
var scores=[0,0]
var cpu=true
var turn=0
var dice: Array=[]
var left=6
var mask=0
var points=0
var target=R.TARGET
var personality=1
var show_odds=false
var note="Roll six dice to begin."
var journal: Array=[]
var settings_open=false
var guide_open=false
var confirm_reset=false
var next_cpu=true
var next_target=10000
var next_personality=1
var next_odds=false
func _ready() -> void:
    setup()
    rng.randomize()
    var s=read_data()
    if R.valid_save(s):
        scores=[int(s["scores"][0]),int(s["scores"][1])]
        turn=int(s["turn"])
        cpu=s["cpu"]
        if s.get("target") in R.TARGETS:
            target=int(s["target"])
        if s.get("personality") in [0,1,2]:
            personality=int(s["personality"])
        show_odds=s.get("odds",false)==true
        if R.valid_round(s) and not (cpu and turn==1):
            left=int(s["left"])
            mask=int(s["mask"])
            points=int(s["points"])
            for v in s["dice"]:
                dice.append(int(v))
        if s.get("journal") is Array:
            for line in s["journal"].slice(-8):
                if line is String and line.length()<=240:
                    journal.append(line)
        if s.get("note") is String and s["note"].length()<500:
            note=s["note"]
    zoom=4 if s.get("large_text",false)==true else 0
    render()
func done() -> bool:
    return scores[0]>=target or scores[1]>=target
func persist() -> void:
    save_data({"scores":scores,"turn":turn,"cpu":cpu,"left":left,"dice":dice,"mask":mask,"points":points,"target":target,"personality":personality,"odds":show_odds,"journal":journal,"note":note,"large_text":zoom>0})
func restart(v: bool) -> void:
    scores=[0,0]
    cpu=v
    turn=0
    dice.clear()
    left=6
    mask=0
    points=0
    journal.clear()
    note="New table. Your first roll."
    persist()
    render()
func open_settings() -> void:
    next_cpu=cpu
    next_target=target
    next_personality=personality
    next_odds=show_odds
    settings_open=true
    confirm_reset=false
    render()
func close_settings() -> void:
    settings_open=false
    confirm_reset=false
    render()
func select_mode(v: bool) -> void:
    next_cpu=v
    confirm_reset=false
    render()
func select_target(v: int) -> void:
    next_target=v
    confirm_reset=false
    render()
func select_personality(v: int) -> void:
    next_personality=v
    render()
func toggle_next_odds() -> void:
    next_odds=not next_odds
    render()
func new_table() -> void:
    if not confirm_reset and not done() and (scores[0]+scores[1]+points>0 or not dice.is_empty()):
        confirm_reset=true
        render()
        return
    target=next_target
    personality=next_personality
    show_odds=next_odds
    settings_open=false
    confirm_reset=false
    restart(next_cpu)
func save_options() -> void:
    personality=next_personality
    show_odds=next_odds
    settings_open=false
    persist()
    render()
func toggle_guide() -> void:
    guide_open=not guide_open
    render()
func random_dice(n: int) -> Array:
    var a: Array=[]
    for i in range(n):
        a.append(rng.randi_range(1,6))
    return a
func end_turn(p: int,message: String) -> void:
    var name=player_name(turn)
    scores[turn]+=p
    note=message
    journal.append("%s · %s" % [name,("+"+str(p)) if p>0 else "Farkle"])
    if journal.size()>8:
        journal.pop_front()
    dice.clear()
    points=0
    mask=0
    left=6
    if done():
        note+=" "+name+" wins the table."
    else:
        turn=1-turn
    persist()
func player_name(i: int) -> String:
    if cpu:
        return "You" if i==0 else "Computer"
    return "Player %d" % (i+1)
func roll() -> void:
    if done() or not dice.is_empty() or (cpu and turn==1):
        return
    dice=random_dice(left)
    mask=0
    if not R.has_score(dice):
        end_turn(0,"Farkle! No scoring dice. The turn ends.")
    else:
        note="Choose scoring dice."
        persist()
    render()
func pick(i: int) -> void:
    if i<0 or i>=dice.size() or done() or (cpu and turn==1):
        return
    mask^=1<<i
    persist()
    render()
func keep(bank: bool) -> void:
    var a=R.subset(dice,mask)
    var p=R.score(a)
    if p==0 or done() or (cpu and turn==1):
        return
    points+=p
    if bank:
        end_turn(points,"Banked %d points." % points)
    else:
        left=R.remaining(dice.size(),a.size())
        dice.clear()
        mask=0
        note="Hot dice! All six are yours again." if left==6 else "Kept %d. Bank or roll %d." % [p,left]
        persist()
    render()
func bank_kept() -> void:
    if done() or (cpu and turn==1) or not dice.is_empty() or points<=0:
        return
    end_turn(points,"Banked %d points." % points)
    render()
func opponent() -> void:
    if not cpu or turn!=1 or done():
        return
    var p=0
    var n=6
    var log: Array[String]=[]
    for i in range(100):
        var d=random_dice(n)
        var b=R.best(d)
        log.append(str(d))
        if b["score"]==0:
            end_turn(0,"Computer rolled %s — Farkle." % ", ".join(log))
            render()
            return
        p+=b["score"]
        n=R.remaining(n,R.subset(d,b["mask"]).size())
        if p>=R.bank_threshold(personality,n,target-scores[1]):
            break
    end_turn(p,"Computer rolled %s — banked %d." % [", ".join(log),p])
    render()
func score_card(parent: Node,i: int) -> void:
    var panel=PanelContainer.new()
    panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel",style(Color("#F9F6E8") if turn!=i else Color("#DBB975"),Color("#806B45")))
    parent.add_child(panel)
    var v=VBoxContainer.new()
    v.add_theme_constant_override("separation",4)
    panel.add_child(v)
    label(v,player_name(i)+(" · turn" if turn==i and not done() else ""),16)
    label(v,str(scores[i]),30)
    var bar=ProgressBar.new()
    bar.custom_minimum_size=Vector2(0,8)
    bar.max_value=target
    bar.value=mini(scores[i],target)
    bar.show_percentage=false
    bar.add_theme_stylebox_override("background",style(Color("#E1DBC7"),Color("#E1DBC7")))
    bar.add_theme_stylebox_override("fill",style(Color("#315C43"),Color("#315C43")))
    v.add_child(bar)
func render_settings() -> void:
    label(page,"Choose your table",24)
    var modes=row(page)
    btn(modes,"Solo",func(): select_mode(true),true,next_cpu)
    btn(modes,"Two players",func(): select_mode(false),true,not next_cpu)
    var lengths=row(page)
    btn(lengths,"Quick · 3K",func(): select_target(3000),true,next_target==3000)
    btn(lengths,"Classic · 10K",func(): select_target(10000),true,next_target==10000)
    label(page,"Computer temperament",18)
    var bots=grid(page,3)
    for i in range(3):
        btn(bots,PERSONALITIES[i],func(): select_personality(i),true,next_personality==i,16)
    btn(page,"Show roll odds: "+("On" if next_odds else "Off"),toggle_next_odds,true,next_odds)
    btn(page,"Apply guide & opponent settings",save_options,true,false,16)
    if confirm_reset:
        label(page,"Starting a new table will replace the current match. Confirm only if that is what you want.",18)
    btn(page,"Confirm new table" if confirm_reset else "Start new table",new_table,true,true)
    btn(page,"Return to match",close_settings)
func render() -> void:
    clear()
    header("Farkle Table","THE DICE ROOM · race to %s" % ("3,000" if target==3000 else "10,000"),render)
    var nav=row(page)
    btn(nav,"Table",open_settings,true,settings_open,17)
    btn(nav,"Score guide",toggle_guide,true,guide_open,17)
    if settings_open:
        render_settings()
        return
    if guide_open:
        label(page,"Scoring singles: 1 = 100; 5 = 50. Triples: ones = 1,000; others = face × 100. Four, five and six multiply triple value by 2, 3 and 4. Straight and three pairs = 1,500. A roll with no scoring combination loses only this turn's unbanked points. Keep all scoring dice for hot dice, or bank your points. First to target wins immediately.",17)
    var track=row(page)
    score_card(track,0)
    score_card(track,1)
    label(page,"%s's turn · %d unbanked" % [player_name(turn),points],23)
    var table=PanelContainer.new()
    table.add_theme_stylebox_override("panel",style(Color("#294B3A"),Color("#547458")))
    page.add_child(table)
    var felt=VBoxContainer.new()
    felt.add_theme_constant_override("separation",8)
    table.add_child(felt)
    var heading_text=label(felt,"THE TABLE",16)
    heading_text.add_theme_color_override("font_color",Color("#E8D9B8"))
    if dice.is_empty():
        var empty=label(felt,"Ready for %d dice" % left,24)
        empty.add_theme_color_override("font_color",Color("#FFFAEC"))
    else:
        var g=grid(felt,3)
        for i in range(dice.size()):
            var marked=(mask & (1<<i))!=0
            var d=btn(g,("✓ " if marked else "")+str(dice[i]),func(): pick(i),not done(),marked,18)
            d.icon=FACES[dice[i]-1]
            d.expand_icon=true
            d.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
            d.custom_minimum_size=Vector2(80,92)
            d.tooltip_text="Die %d shows %d%s" % [i+1,dice[i],", selected" if marked else ""]
    var chosen=R.subset(dice,mask)
    var pending=R.score(chosen)
    if not dice.is_empty():
        label(page,"Selected: %d points" % pending,22)
        label(page,R.explain(chosen),17)
    label(page,note,19)
    if done():
        label(page,"TABLE COMPLETE",23)
        btn(page,"Play another match",open_settings,true,true,22)
    elif cpu and turn==1:
        btn(page,"Watch computer turn",opponent,true,true,21)
    elif dice.is_empty():
        if show_odds:
            label(page,"Next roll: %.1f%% chance of no scoring dice." % (100*R.bust_probability(left)),17)
        btn(page,"Roll %d dice" % left,roll,true,true,24)
        if points>0:
            btn(page,"Bank %d" % points,bank_kept,true,false,21)
    else:
        if show_odds and pending>0:
            var n=R.remaining(dice.size(),chosen.size())
            label(page,"Keeping these leaves %d dice · %.1f%% no-score risk." % [n,100*R.bust_probability(n)],17)
        var actions=row(page)
        btn(actions,"Keep & roll",func(): keep(false),pending>0,false,18)
        btn(actions,"Bank %d" % (points+pending),func(): keep(true),pending>0,true,18)
    if not journal.is_empty():
        label(page,"Recent turns",18)
        for i in range(journal.size()-1,maxi(-1,journal.size()-5),-1):
            label(page,journal[i],17)
