const assert=require('node:assert/strict'),vm=require('node:vm'),fs=require('node:fs')
const html=fs.readFileSync(__dirname+'/index.html','utf8'),storage=new Map(),app={innerHTML:''}
const context=vm.createContext({TextEncoder,document:{getElementById:()=>app},window:{scrollTo(){}},localStorage:{setItem:(k,v)=>storage.set(k,v),getItem:k=>storage.get(k)},clearInterval(){},setInterval(){return 1},confirm:()=>true})
const run=s=>vm.runInContext(s,context,{timeout:2000})
run(html.split('<script>')[1].split('</script>')[0])
assert.equal(run('new Set(items.map(x=>x.id)).size'),25)
for(const id of run('items.map(i=>i.id)')){
 run('openItem('+id+',true)')
 assert.match(app.innerHTML,/onclick="play\(/)
 const first=run('JSON.stringify(s)')
 run('openItem('+id+')')
 assert.equal(run('JSON.stringify(s)'),first)
}
const checked=new Set()
function round(id,steps,condition){
 run('openItem('+id+',true);'+steps)
 assert.ok(run(condition),id+' '+condition)
 checked.add(id)
}
round(104,'s={trees:[1,3,8,14],target:counts([0,2,9,15]),placed:[]};[0,2,9,15].forEach(play)','s.end')
for(const id of [108,109,125]){
 round(id,'s={clues:cells.map(()=>-1),trail:[0]};[1,2,3,7,6,5,4,8,9,10,11,15,14,13,12].forEach(play)','s.end')
}
assert.ok(run('adjacent(0,5,108)&&!adjacent(0,5,109)&&!adjacent(0,5,125)&&adjacent(1,4,125)'))
round(116,'s.v=cells.map(i=>1+(row(i)+col(i))%4);s.t=skyline(s.v);s.v[0]=0;play(0)','s.end')
round(122,'s.t=poles([1,-1,...Array(14).fill(0)]);play(0)','s.end')
round(132,'s.a=[0,13];play(1);play(0)','s.end&&s.a[0]===13')
round(133,'for(let i=0;i<52&&!s.end;i++)play(s.next)','s.end&&s.seen>=4&&s.seen<=52')
round(143,'s={p:[[0],[13],[26],[39,1]],a:[]};play(3)','s.end==="Four aces!"')
round(144,'range(25).forEach(play)','s.end&&score([0,9,10,11,12])===100&&score([0,13,26,1,14])===25')
round(145,'s={a:[],v:[0,13],sel:-1};play(0);play(1)','s.end==="Deck cleared"')
round(204,'s={tiles:[6],roll:[6],chosen:[]};play(6);play(0)','s.end==="Box shut!"')
round(205,'s.scores[0]=96;s.turn=4;play(0)','s.end&&s.scores[0]===100')
round(219,'s.held=[6,5,4];s.a=[5,6];play(0)','s.end==="Cargo · 11"')
round(222,'s.a=[3,3,5,1,3];range(5).forEach(play);play(-1)','s.end==="6 points"')
round(267,'s.letters=[..."LEVEL"];range(5).forEach(play)','s.end')
round(503,'range(25).forEach(play)','s.end&&!s.miss')
round(508,'s.goal=truth([1,0,0]);if(s.goal.join()===truth(s.v).join()){s.goal=truth([0,0,2]);play(2);play(2)}else play(0)','s.end')
round(509,'s.goal=129;play(7);play(0)','s.end&&s.v===129')
round(525,'play(0);range(10).forEach(()=>play(s.correct))','s.end&&s.score===10&&roman(1994)==="MCMXCIV"')
round(538,'range(10).forEach(()=>play(s.correct))','s.end&&s.score===10')
round(574,'s.a=cells.map(()=>0);toggle(s.a,5);play(5)','s.end')
round(575,'s.a=cells.slice();slide(s.a,5);[5,5,5].forEach(play)','s.end')
round(582,'s.a=[1];play(0)','s.end==="Player 2 wins"')
round(589,'range(10).forEach(()=>play(s.q[0].a.indexOf(s.q[0].v)))','s.end==="Player 1 wins"')
assert.equal(checked.size,25)
console.log('25 game renders, resumes and end states passed')
// Drive the first enabled action from the actual markup on fresh games.
for(const id of run('items.map(i=>i.id)')){
 run('openItem('+id+',true)')
 if(run('!s.end')){
 const action=[...app.innerHTML.matchAll(/<button (?!disabled)[^>]*onclick="(play\(-?\d+\))"/g)][0]
 assert.ok(action,id)
 run(action[1])
 assert.ok(app.innerHTML.includes('New round'))
 }
}
for(let i=0;i<50;i++){
 assert.ok(run('tents().trees.length===4'))
 assert.ok(run('[108,109,125].every(id=>pathBoard(id).clues.length===16)'))
}
console.log('Rendered actions and randomized generation passed')
