extends "res://scripts/play.gd"
const EVENTS=["Balance beam","High knees","Side wind"]
func config():
	base=Color("122f46")
	pop=Color("ffc85a")
	steps=["Alternate left and right foot taps.","Repeated feet waste a step.","Each push tips your body to one side.","Keep the needle inside the band.","A fast correction can save a stumble.","Ten extra attempts are allowed.","Cross the finish before three falls."]
func fresh():
	d={"last":-1,"lean":0.0,"velocity":0.0,"meters":0,"falls":0,"attempts":0,"goal":12+stage*2,"running":false,"phase":0.0}
func move(id):
	if d.running and d.phase<d.get("ready",0.0):return
	d.running=true
	d.ready=d.phase+0.085
	d.attempts+=1
	var side=2*id-1
	d.velocity+=side*(0.75 if id!=d.last else 1.7)
	d.lean+=side*0.10
	if id!=d.last:
		d.meters+=1
		d.last=id
	else:message("Alternate feet")
	if d.meters>=d.goal:finish(true,"Finish · %d falls"%d.falls)
	elif d.attempts>=d.goal+10:finish(false,"Out of steps")
func tick(dt):
	if not d.running:return
	d.phase+=dt
	var force=[0.12,0.38,0.82][(stage-1)%3]
	var event=(stage-1)%3
	if event==1 and d.phase>d.ready+0.33:d.velocity+=0.15*dt
	if event==2:force*=1.0+stage*0.02
	d.velocity+=(d.lean*1.5+force*sin(d.phase*3))*dt
	d.velocity*=1-1.6*dt
	d.lean+=d.velocity*dt
	if abs(d.lean)>1:
		d.lean=0.0
		d.velocity=0.0
		d.running=false
		d.falls+=1
		d.meters=maxi(0,d.meters-2)
		d.last=-1
		if d.falls>=3:finish(false,"Three tumbles")
func show_board():
	txt(200,128,EVENTS[(stage-1)%3],23,pop)
	rect(47,176,306,14,RED)
	rect(70,176,260,14,MINT)
	dot(Vector2(200+clampf(d.lean,-1,1)*148,183),11,IVORY)
	for j in 8:
		var x=fposmod(j*60-d.meters*14,480)-20
		line(Vector2(x,471),Vector2(x-22,515),panel,9)
	line(Vector2(0,470),Vector2(400,470),pop,5)
	var hip=Vector2(200,381)
	var u=Vector2.UP.rotated(d.lean)
	var shoulder=hip+u*74
	line(hip,shoulder,pop,35)
	dot(shoulder+u*39,25,IVORY)
	dot(shoulder+u*41+Vector2(10,0),4,NIGHT)
	for i in 2:
		var signum=2*i-1
		var foot=hip+Vector2(signum*43,83-(36 if i==d.last else 0))
		var knee=hip+Vector2(signum*28+13,34-(21 if i==d.last else 0))
		var color=SKY if i==0 else RED
		line(hip,knee,color,14)
		line(knee,foot,color,12)
		line(foot-Vector2(5,0),foot+Vector2(15,0),ink,10)
		var elbow=shoulder+Vector2(49*signum,12)
		line(shoulder,elbow,color,12)
		line(elbow,elbow+Vector2(28*signum,-21*signum*d.lean-16),color,11)
	txt(200,531,"%d / %d steps   ·   %d falls"%[d.meters,d.goal,d.falls])
	for i in 2:btn(14+i*191,570,181,["Left","Right"][i],i,i!=d.last,60)
