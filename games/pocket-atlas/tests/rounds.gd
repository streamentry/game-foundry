extends SceneTree
var g
var errors=0
var passed=0

func _initialize():
	call_deferred("run")

func check(ok,what):
	if not ok:
		errors+=1
		printerr("FAIL ",g.title," ",g.stage," ",what)

func run():
	var entry=int(OS.get_cmdline_user_args()[0])
	var shell=load("res://main.tscn").instantiate()
	shell.solo=entry-4
	if not ProjectSettings.has_setting("application/atlas/entry"):
		ProjectSettings.set_setting("application/atlas/entry",entry-4)
	root.add_child(shell)
	g=shell.current
	g.set_process(false)
	check(shell.solo==entry-4,"wrong game")
	if OS.get_cmdline_user_args().has("pack"):
		var path=ProjectSettings.get_setting("application/config/icon","")
		var icon=load(path)
		check(icon is Texture2D and icon.get_width()==512,"icon")
	g.file="user://checks-%02d.dat"%entry
	g.silent=true
	g.wins={}
	for n in range(1,g.total+1):
		g.reset(n)
		await render()
		check(g.hit.size()>=5,"controls")
		g.press(Vector2(30,38))
		await render()
		check(g.sheet=="Help","help")
		g.press(Vector2(203,553))
		check(g.sheet=="","resume")
		solve(entry,n)
		if g.sheet=="Win":passed+=1
		else:
			check(false,["stage",g.sheet,g.outcome])
			print(str(g.d).left(280))
		await render()
		if g.sheet=="Win":
			g.press(Vector2(180,388))
			check(g.stage==n%g.total+1,"advance")
		g.save()
		var f=FileAccess.open(g.file,FileAccess.READ)
		check(f!=null and f.get_length()>8,"save")
	g.reset(1)
	g.save()
	var data=g.d.duplicate(true)
	g.d={}
	g.load_progress()
	check(g.d==data or entry==12,"restored")
	check(g.wins.size()==12,"all victories saved")
	var random=RandomNumberGenerator.new()
	random.seed=4100+entry
	for i in 300:
		if i%30==0:
			g.reset(random.randi_range(1,g.total))
			g.large=not g.large
		g._process(0.08)
		await process_frame
		var rects=[]
		for cell in g.hit:
			check(Rect2(0,0,400,720).encloses(cell[0]),"clipped control")
			check(not rects.any(func(v):return v.intersects(cell[0])),"button overlap")
			rects.append(cell[0])
		var point=Vector2(random.randf_range(0,400),random.randf_range(0,720))
		g.press(point)
		if g.hold:
			g.drag(point+Vector2(5,7))
			g.hold=false
			g.up(point)
	DirAccess.remove_absolute(g.file)
	print(g.title," / ",passed," stages / ",errors," failures")
	shell.free()
	quit(int(errors>0))

func render():
	g.queue_redraw()
	await process_frame
	await process_frame

func advance(n):
	for i in n:
		if g.sheet!="":break
		g.t+=1.0/60
		g.tick(1.0/60)

func solve(id,n):
	match id:
		4:
			for turn in 8:
				if g.sheet!="":break
				var aim=0
				var best=9999.0
				var initial=g.d.power
				for power in range(225,456,10):
					g.d.power=power
					for i in range(1,96):
						var pos=g.arc(i/60.0)
						var dist=pos.distance_to(g.pos(1))
						if dist<best:
							best=dist
							aim=power
				g.d.power=initial
				while g.d.power<aim:g.move(3)
				while g.d.power>aim:g.move(2)
				g.move(4)
				advance(300)
		5:
			for v in g.RECIPES[n-1]:g.move(v)
		6:
			for turn in 60:
				if g.sheet!="":break
				var high=-1
				var choice=Vector2i.ZERO
				var r=g.d.rings
				for a in 8:
					for b in 8:
						var value=0
						for i in 8:
							var x=r[0][i]
							var y=r[1][posmod(i-a,8)]
							var z=r[2][posmod(i-b,8)]
							if x==y and x>0:value+=x*x+6
							elif y==z and y>0:value+=y*y+6
							elif y==0 and x==z and x>0:value+=x*x+6
						if value>high:
							high=value
							choice=Vector2i(a,b)
				if high<=0:
					g.move(7)
					g.move(3)
					continue
				for j in choice.x:g.move(3)
				for j in choice.y:g.move(5)
				g.move(6)
		7:
			g.move(0)
			g.move(2)
			g.move(4)
			advance(3)
			g.down(Vector2.ZERO)
			advance(10)
			g.down(Vector2.ZERO)
			advance(600)
		8:
			for k in 4:
				var first=-1
				for j in 16:
					var idx=g.d.order[j]/4
					if idx in g.d.found:continue
					if first<0:first=idx
					if idx==first:g.move(j)
				g.move(98)
		9:
			for q in g.d.gates:g.down(Vector2(20+q.x*30,q.y))
			g.move(1)
			advance(720)
		10:
			for i in 12:
				if g.sheet!="":break
				g.move(0 if g.d.oil<=1 else (1 if g.d.food<=1 else 2))
		11:
			for letter in g.CASES[n-1][0]:
				for j in 12:
					if g.d.keys[j]==letter and j not in g.d.used:
						g.move(j)
						break
			g.move(14)
		12:
			for i in 200:
				if g.sheet!="":break
				if i<6:g.move(i%3)
				g.move(3)
		13:
			for k in 4:
				for j in 4:g.down(g.pos(g.d.order[k*4+j]))
		14:
			for j in 3:
				if g.sheet!="":break
				for k in [2,3,4,5,0,1]:
					if g.d.beds[k]<0 and g.money()>0:g.down(g.PLOTS[k])
				g.move(3)
				advance(1800)
		15:
			var row=g.PLACES[n-1]
			g.down(g.project(row[2],row[1]))
			g.move(1)
		16:
			if n==10:
				g.down(g.d.p)
				g.drag(Vector2(200,511))
				g.up(Vector2.ZERO)
			else:
				if n==8:g.move(1)
				g.move(g.CHALLENGES[n-1][2])
		17:
			g.move(2)
			for i in 2300:
				if g.sheet!="":break
				if g.d.lane!=g.d.walls[g.d.next] and i%8==0:g.move(int(posmod(g.d.walls[g.d.next]-g.d.lane,8)<5))
				advance(1)
		18:
			for i in 5:
				for j in 300:
					if abs(g.hazard(i).x-200)>115:break
					advance(1)
				g.hold=true
				advance(33)
				g.hold=false
			g.hold=true
			advance(16)
		19:
			g.move(0)
			for i in 2200:
				if g.sheet!="":break
				for r in g.d.roofs:
					if r[1]-g.d.x>0 and r[1]-g.d.x<26 and g.d.y==0:g.move(0)
				advance(1)
		20:
			for i in 60:
				if g.sheet!="":break
				g.move(i%2)
				advance(7)
