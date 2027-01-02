.pragma library
// Widgets for every design: one drawing each, in 7 looks and 11 colours. A
// drawing is a function that gives SVG. It cannot read files or go online: it
// only gets the time and the values that Values.qml reads from this PC.

// The design tells how this user writes the time and the date.
var hm = t => "", nm = (t, o) => "";
function setup(time, date) { hm = time; nm = date; }

const C=(x,y,r,a='')=>`<circle cx="${x}" cy="${y}" r="${r}" ${a}/>`,L=(d,a='')=>`<path d="${d}" ${a}/>`,T=(x,y,s,t,a='')=>`<text x="${x}" y="${y}" font-size="${s}" ${a}>${t}</text>`
const mid='text-anchor="middle"',bold='font-weight="700"',A='fill="var(--wa)"',Q='fill="var(--wq)"',F='fill="none"',R='stroke-linecap="round"'
const S='stroke="var(--wa)"',D='stroke="var(--wd)"',I='stroke="var(--wi)"',d2=n=>String(n).padStart(2,'0')
const ring=(x,y,r,p,w=10)=>C(x,y,r,`${F} ${D} stroke-width="${w}"`)+C(x,y,r,`${F} ${S} stroke-width="${w}" ${R} stroke-dasharray="${2*Math.PI*r*p} 999" transform="rotate(-90 ${x} ${y})"`)
const bar=(x,y,w,p,h=8)=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${h/2}" fill="var(--wd)"/><rect x="${x}" y="${y}" width="${Math.max(h,w*p)}" height="${h}" rx="${h/2}" ${A}/>`
const line=(v,x,y,w,h,fill)=>{const m=Math.max(...v),n=Math.min(...v),p=v.map((a,i)=>`${(x+i*w/(v.length-1)).toFixed(1)} ${(y+h-(a-n)/(m-n||1)*h).toFixed(1)}`).join('L');return(fill?L(`M${x} ${y+h}L${p}L${x+w} ${y+h}Z`,`${A} opacity=".22"`):'')+L('M'+p,`${F} ${S} stroke-width="4" ${R} stroke-linejoin="round"`)}
const cols=(v,x,y,w,h,hot=-1)=>v.map((a,i)=>{const b=w/v.length,k=Math.max(5,h*a/Math.max(...v));return`<rect x="${x+i*b+b*.14}" y="${y+h-k}" width="${b*.72}" height="${k}" rx="${Math.min(5,b*.3)}" ${i===hot||hot<0?A:'fill="var(--wd)"'}/>`}).join('')
const rows=(l,y=46,g=30,x=18)=>l.map(([a,b,on],i)=>(on===undefined?'':on?C(x+7,y+i*g-5,7,A):C(x+7,y+i*g-5,6,`${F} ${S} stroke-width="2"`))+T(on===undefined?x:x+24,y+i*g,16,a,on?'opacity=".55"':'')+(b?T(W_-18,y+i*g,15,b,`text-anchor="end" ${Q}`):'')).join('')
let W_=160
const cap=(t)=>T(18,30,14,t,Q)
const hand=(x,y,a,l,w,s=I)=>{const r=a*Math.PI*2;return L(`M${x} ${y}L${x+Math.sin(r)*l} ${y-Math.cos(r)*l}`,`${s} stroke-width="${w}" ${R}`)}
const ticks=(x,y,r,n,l,w)=>Array.from({length:n},(_,i)=>{const a=i/n*Math.PI*2,s=Math.sin(a),c=-Math.cos(a);return L(`M${x+s*r} ${y+c*r}L${x+s*(r-l)} ${y+c*(r-l)}`,`${I} stroke-width="${w}" opacity=".6"`)}).join('')
const part=t=>(t.getHours()*60+t.getMinutes())/1440
const doy=t=>Math.round((new Date(t.getFullYear(),t.getMonth(),t.getDate())-new Date(t.getFullYear(),0,1))/864e5),yl=t=>new Date(t.getFullYear(),1,29).getMonth()===1?366:365
const WORDS='Twelve One Two Three Four Five Six Seven Eight Nine Ten Eleven'.split(' ')
const moon=t=>((t/864e5-10962.76)/29.530588%1+1)%1
const week=t=>{const a=new Date(Date.UTC(t.getFullYear(),t.getMonth(),t.getDate()));a.setUTCDate(a.getUTCDate()+4-(a.getUTCDay()||7));return Math.ceil(((a-Date.UTC(a.getUTCFullYear(),0,1))/864e5+1)/7)}
const sky={sun:(x,y,s)=>C(x,y,s*.5,'fill="#ffb52e"')+Array.from({length:8},(_,i)=>{const a=i*Math.PI/4;return L(`M${x+Math.cos(a)*s*.7} ${y+Math.sin(a)*s*.7}L${x+Math.cos(a)*s*.95} ${y+Math.sin(a)*s*.95}`,`stroke="#ffb52e" stroke-width="${s*.13}" ${R}`)}).join(''),cloud:(x,y,s)=>L(`M${x-s} ${y+s*.5}a${s*.45} ${s*.45} 0 0 1 ${s*.15}-${s*.88}a${s*.62} ${s*.62} 0 0 1 ${s*1.18}-${s*.1}a${s*.5} ${s*.5} 0 0 1 ${s*.1} ${s*.98}Z`,'fill="var(--wi)" opacity=".8"'),rain:(x,y,s)=>sky.cloud(x,y-s*.2,s)+[-.5,0,.5].map(k=>L(`M${x+k*s} ${y+s*.55}l${-s*.15} ${s*.4}`,`${S} stroke-width="${s*.14}" ${R}`)).join('')}
const esc=t=>String(t).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;')
const cut=(t,n)=>esc(t.length>n?t.slice(0,n-1)+'…':t),last=l=>l.length?l[l.length-1]:0
const none=(t,x=80)=>T(x,86,16,t,`${mid} ${Q}`)
const clock=s=>Math.floor(s/60)+':'+d2(Math.floor(s%60))
// Our own cut letters, 40 high: how wide each is, and its strokes. Round ones are parts of
// one circle, and every letter is open in one place.
const LETTERS={A:[38,'M2 40L19 3L36 40'],B:[28,'M2 0V40M10 1.500H17a9 9 0 0 1 0 18H10M19 19.500a9.500 9.500 0 0 1 0 19H10'],C:[33,'M32 6.500A18.500 18.500 0 1 0 32 33.500'],D:[33,'M2 0V40M10 1.500H13a18.500 18.500 0 0 1 0 37H10'],E:[26,'M0 1.500H26M0 20H20M0 38.500H26'],F:[26,'M0 1.500H26M9 20H22M2 10V40'],G:[36,'M33 6.500A18.500 18.500 0 1 0 35 31V21H23'],H:[32,'M2 0V40M30 0V40M10 20H22'],I:[4,'M2 0V40'],J:[24,'M22 0V27.500a11 11 0 0 1-21 4.500'],K:[28,'M2 0V40M27 0L10 20L27 40'],L:[24,'M2 0V31M1 38.500H24'],M:[40,'M2 40V3L20 27L38 3V40'],N:[34,'M2 40V10M2 1L32 39V0'],O:[39,'M15 2A18.500 18.500 0 0 0 15 38M24 2A18.500 18.500 0 0 1 24 38'],P:[29,'M2 11V40M0 1.500H17a10.500 10.500 0 0 1 0 21H10'],Q:[39,'M15 2A18.500 18.500 0 0 0 15 38M24 2A18.500 18.500 0 0 1 24 38M26 28L38 40'],R:[30,'M2 11V40M0 1.500H18a10 10 0 0 1 0 20H11L29 40'],S:[28,'M27 1.500H11.500a9 9 0 0 0 0 18H13M16 20.500a9 9 0 0 1 0 18H1'],T:[30,'M0 1.500H30M15 10V40'],U:[32,'M2 0V24.500a14 14 0 0 0 28 0V0'],V:[36,'M2 0L18 37L34 0'],W:[48,'M2 0L14 37L24 9L34 37L46 0'],X:[32,'M2 0L30 40M30 0L20 14M12 26L2 40'],Y:[34,'M2 0L17 20L32 0M17 28V40'],Z:[30,'M0 1.500H28L2 38.500H30']}
// Left side and width of a word in these letters, or nothing for other alphabets.
const spell=(text,wide,gap,most)=>{const l=[...text.toUpperCase()];if(!l.every(c=>LETTERS[c]))return null
 const all=l.reduce((a,c)=>a+LETTERS[c][0]+gap,-gap),k=Math.min(most,wide/all);let at=0
 return{k,wide:all*k,d:l.map(c=>{const one=`<g transform="translate(${at} 0)">${L(LETTERS[c][1])}</g>`;at+=LETTERS[c][0]+gap;return one}).join('')}}
const put=(w,x,y,ink,thick)=>`<g transform="translate(${x.toFixed(1)} ${y}) scale(${w.k.toFixed(3)})" ${F} ${ink} stroke-width="${thick}">${w.d}</g>`
// Light from above: each line of a letter gets a little quieter towards its foot.
const shade=(id,stops)=>`<defs><linearGradient id="${id}" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="40">${stops.map(([at,ink,see])=>`<stop offset="${at}" stop-color="${ink}" stop-opacity="${see}"/>`).join('')}</linearGradient></defs>`
// A soft shadow behind everything, so that it can be read on any picture.
const calm=(w,h)=>`<defs><radialGradient id="ca"><stop offset="0" stop-color="var(--wh)" stop-opacity=".42"/><stop offset=".55" stop-color="var(--wh)" stop-opacity=".22"/><stop offset="1" stop-color="var(--wh)" stop-opacity="0"/></radialGradient></defs><ellipse cx="${w/2}" cy="${h/2}" rx="${w/2}" ry="${h/2}" fill="url(#ca)"/>`
const dark='stroke="var(--wh)" stroke-opacity=".16" stroke-linejoin="round"',full=t=>esc(nm(t,{day:'numeric',month:'long',year:'numeric'}).toUpperCase())
const open=t=>{const w=spell(nm(t,{weekday:'long'}),640,22,1.75),wide=w?w.wide:420,x=350,half=Math.max(118,full(t).length*7.3),rule=(a,b)=>b-a>12?L(`M${a} 128H${b}`,`${I} stroke-width="1.600" opacity=".7"`):''
 return calm(700,186)+shade('la',[[0,'var(--wi)',1],[1,'var(--wi)',.86]])+(w?put(w,x-wide/2,20,dark,8)+put(w,x-wide/2,20,'stroke="url(#la)"',4):T(x,82,66,cut(nm(t,{weekday:'long'}).toUpperCase(),16),`${mid} letter-spacing="12"`))
 +rule(x-wide/2,x-half)+rule(x+half,x+wide/2)+T(x+2,134,18,full(t),`${mid} letter-spacing="4"`)+T(x+1,169,25,hm(t),`${mid} letter-spacing="2" ${bold}`)}
const tide=t=>{const w=spell(nm(t,{weekday:'long'}),620,15,2.2),x=350,name=cut(nm(t,{weekday:'long'}),16),wide=w?w.wide:480,a=x-wide/2-26,b=x+wide/2+26,n=Math.round((b-a)/48),s=(b-a)/n/2
 const y=w?22+w.k*24.2:80,wave=`M${a.toFixed(1)} ${y.toFixed(1)}`+Array.from({length:n},()=>`q${(s/2).toFixed(1)}-5 ${s.toFixed(1)} 0t${s.toFixed(1)} 0`).join('')
 return calm(700,176)+shade('ti',[[0,'var(--wi)',1],[.6,'var(--wi)',1],[.61,'var(--wi)',.5],[1,'var(--wi)',.16]])+(w?put(w,x-wide/2,22,'stroke="url(#ti)"',7):T(x,104,84,name,`${mid} ${bold}`))
 +L(wave,`${F} ${I} stroke-width="3" ${R}`)+T(a+26,152,20,esc(nm(t,{day:'numeric',month:'long',year:'numeric'})))+T(b-26,152,20,hm(t),`text-anchor="end" ${bold}`)}
const pebble=t=>{const n=String(t.getDate()),x=n.length>1?222:150;return calm(540,180)+T(x-22,150,160,n,`text-anchor="end" ${bold} letter-spacing="-8"`)+`<rect x="${x}" y="38" width="5" height="112" rx="2.500" ${A}/>`
 +T(x+26,76,48,cut(nm(t,{weekday:'long'}),13),bold)+T(x+26,112,25,esc(nm(t,{month:'long',year:'numeric'})))+T(x+26,148,28,hm(t),bold)}
// [category, name, wide?, draw(now, values), what it needs: s each second, b battery, p processor and so on, m music,
//  t how far the song is, more: "bare" has a shape of its own, "keys" are places to click, "cover" is where the picture goes, "size" when it is neither small nor wide]
const list=[
['Clocks','Digits',0,t=>T(80,98,58,hm(t),`${mid} ${bold} letter-spacing="-3"`)],
['Clocks','Stacked',0,t=>T(80,78,74,d2(t.getHours()),`${mid} ${bold}`)+T(80,142,74,d2(t.getMinutes()),`${mid} ${bold} ${A}`)],
['Clocks','Hands',0,t=>ticks(80,80,66,12,8,3)+hand(80,80,(t.getHours()%12+t.getMinutes()/60)/12,36,7)+hand(80,80,t.getMinutes()/60,54,5)+C(80,80,6,A)],
['Clocks','Hands with seconds',0,t=>ticks(80,80,68,60,4,1.5)+hand(80,80,(t.getHours()%12+t.getMinutes()/60)/12,34,6)+hand(80,80,t.getMinutes()/60,54,4)+hand(80,80,t.getSeconds()/60,60,2,S)+C(80,80,4,A),'s'],
['Clocks','Day ring',0,t=>ring(80,80,58,part(t),12)+T(80,90,30,hm(t),`${mid} ${bold}`)],
['Clocks','In words',0,t=>{const m=Math.round(t.getMinutes()/5)*5,h=(t.getHours()+(m>30?1:0))%12,w={0:'o’clock',5:'five past',10:'ten past',15:'quarter past',20:'twenty past',25:'twenty-five past',30:'half past',35:'twenty-five to',40:'twenty to',45:'quarter to',50:'ten to',55:'five to',60:'o’clock'}[m];return m%60?T(18,66,16,w[0].toUpperCase()+w.slice(1),Q)+T(18,108,38,WORDS[h],bold):T(18,76,38,WORDS[h],bold)+T(18,106,22,w,Q)}],
['Clocks','Orbits',0,t=>[[62,t.getMinutes()/60,7],[42,(t.getHours()%12)/12,10]].map(([r,p,s])=>C(80,80,r,`${F} ${D} stroke-width="2"`)+C(80+Math.sin(p*6.283)*r,80-Math.cos(p*6.283)*r,s,A)).join('')+C(80,80,9,'fill="var(--wi)"')],
['Clocks','Dots',0,t=>{const b=[...d2(t.getHours())+d2(t.getMinutes())].map(Number);return b.map((n,i)=>[8,4,2,1].map((k,j)=>C(31+i*33,31+j*33,11,n&k?A:'fill="var(--wd)"')).join('')).join('')}],
['Clocks','Time and date',1,t=>T(18,98,74,hm(t),`${bold} letter-spacing="-4"`)+T(18,134,18,nm(t,{weekday:'long',day:'numeric',month:'long'}),Q)],
['Calendar','Large date',1,t=>open(t),'',{size:[700,186]}],
['Calendar','Tide date',1,t=>tide(t),'',{size:[700,176]}],
['Calendar','Day and number',1,t=>pebble(t),'',{size:[540,180]}],
['Calendar','Big day',0,t=>T(80,38,18,nm(t,{weekday:'long'}),`${mid} ${A} ${bold}`)+T(80,118,88,t.getDate(),`${mid} ${bold}`)+T(80,145,15,nm(t,{month:'long'}),`${mid} ${Q}`)],
['Calendar','Month',0,t=>{const l=(new Date(t.getFullYear(),t.getMonth(),1).getDay()+6)%7,n=new Date(t.getFullYear(),t.getMonth()+1,0).getDate();return T(16,27,14,nm(t,{month:'long'}),`${bold} ${A}`)+Array.from({length:n},(_,i)=>{const k=i+l,x=22+k%7*19.5,y=49+Math.floor(k/7)*20;return(i+1===t.getDate()?C(x,y-4,9.5,A):'')+T(x,y,11.5,i+1,mid+(i+1===t.getDate()?' fill="var(--wb)" font-weight="700"':''))}).join('')}],
['Calendar','This week',1,t=>{const a=(t.getDay()+6)%7;return T(18,32,15,nm(t,{month:'long',year:'numeric'}),Q)+[...'MTWTFSS'].map((c,i)=>{const x=34+i*45.5,d=new Date(t);d.setDate(t.getDate()+i-a);return(i===a?`<rect x="${x-19}" y="48" width="38" height="88" rx="14" ${A}/>`:'')+T(x,76,15,c,mid+(i===a?' fill="var(--wb)"':' '+Q))+T(x,116,24,d.getDate(),`${mid} ${bold}`+(i===a?' fill="var(--wb)"':''))}).join('')}],
['Calendar','Year in dots',1,t=>{const n=yl(t),k=doy(t);return Array.from({length:n},(_,i)=>C(14+i%37*8.7,24+Math.floor(i/37)*11.5,3,i<k?A:i===k?'fill="var(--wi)"':'fill="var(--wd)"')).join('')+T(326,152,13,`${n-k-1} days left`,`text-anchor="end" ${Q}`)}],
['Calendar','Year so far',0,t=>{const p=(doy(t)+1)/yl(t);return ring(80,80,56,p,14)+T(80,82,32,Math.round(p*100)+' %',`${mid} ${bold}`)+T(80,104,14,t.getFullYear(),`${mid} ${Q}`)}],
['Calendar','Week number',0,t=>T(18,38,16,'Week',Q)+T(18,122,86,week(t),`${bold} ${A}`)],
['Calendar','Torn page',0,t=>`<rect x="26" y="20" width="108" height="120" rx="10" fill="var(--wd)"/><path d="M26 50V30q0-10 10-10h88q10 0 10 10v20Z" ${A}/>`+T(80,42,15,nm(t,{month:'long'}),`${mid} fill="var(--wb)" ${bold}`)+T(80,116,60,t.getDate(),`${mid} ${bold}`)],
['Sky','Moon',0,t=>{const p=moon(t),k=Math.cos(p*2*Math.PI),w=p<.5;return C(80,70,46,'fill="var(--wd)"')+L(`M80 24A46 46 0 0 ${w?1:0} 80 116A${Math.abs(46*k)} 46 0 0 ${(k>0)===w?0:1} 80 24Z`,'fill="#f2e6bd"')+T(80,144,14,['New moon','Growing','Half','Nearly full','Full moon','Shrinking','Half','Nearly new'][Math.round(p*8)%8],`${mid} ${Q}`)}],
['Sky','Light of the day',1,t=>{const g='lg'+Math.random().toString(36).slice(2);return`<defs><linearGradient id="${g}"><stop stop-color="#1b2050"/><stop offset=".26" stop-color="#e88a7a"/><stop offset=".36" stop-color="#8cc4f5"/><stop offset=".68" stop-color="#8cc4f5"/><stop offset=".77" stop-color="#f08a5f"/><stop offset=".88" stop-color="#1b2050"/></linearGradient></defs><rect x="18" y="52" width="304" height="52" rx="26" fill="url(#${g})"/>`+C(44+part(t)*252,78,20,'fill="#fff"')+T(18,34,15,'Now '+hm(t),Q)+T(18,136,14,'Midnight',Q)+T(170,136,14,'Noon',`${mid} ${Q}`)+T(322,136,14,'Midnight',`text-anchor="end" ${Q}`)}],
['Focus','Breathe',0,()=>[62,48,34].map((r,i)=>C(80,80,r,`${A} opacity="${.18+i*.14}"`)).join('')+T(80,86,17,'Breathe in',`${mid} ${bold}`)],
['Notes','Saying',1,()=>T(14,70,80,'“',`${A} ${bold}`)+T(54,60,21,'Many hands make',bold)+T(54,88,21,'light work.',bold)+T(54,124,15,'English saying',Q)],
['Fun','Dice',0,()=>`<g transform="rotate(-10 80 80)"><rect x="34" y="34" width="92" height="92" rx="20" ${A}/>${[[56,56],[104,56],[80,80],[56,104],[104,104]].map(([x,y])=>C(x,y,9,'fill="var(--wb)"')).join('')}</g>`],
['Fun','Small garden',0,()=>L('M80 124V66M80 92q-30 0-34-28q30 0 34 28ZM80 76q26-2 30-30q-30 2-30 30Z',`${A} ${S} stroke-width="4"`)+L('M50 120h60l-8 26h-44Z','fill="var(--wi)" opacity=".75"')],
['Fun','Fish tank',1,()=>L('M0 44q42-14 85 0t85 0t85 0t85 0V160H0Z',`${A} opacity=".25"`)+[[90,90,1],[210,116,.8],[262,78,.6]].map(([x,y,s])=>`<g transform="translate(${x} ${y}) scale(${s})"><path d="M-32 0Q0-28 30 0Q0 28-32 0ZM-26 0L-50-16V16Z" ${A}/>${C(14,-4,3,'fill="var(--wb)"')}</g>`).join('')],
['Fun','Cat',0,()=>L('M36 140V62L48 30L68 50H92L112 30L124 62V140Z',`${A} ${S} stroke-width="8" stroke-linejoin="round"`)+L('M56 78q6 6 12 0M92 78q6 6 12 0M74 94h12l-6 6ZM80 100v8',`${F} stroke="var(--wb)" stroke-width="4" ${R}`)],
['This PC','Battery ring',0,(t,V)=>V.battery<0?none('No battery'):ring(80,80,56,V.battery/100,14)+T(80,90,32,V.battery+' %',`${mid} ${bold}`),'b'],
['This PC','Battery cell',0,(t,V)=>V.battery<0?none('No battery'):`<rect x="22" y="46" width="108" height="60" rx="14" ${F} ${I} stroke-width="5"/><rect x="134" y="64" width="8" height="24" rx="4" fill="var(--wi)"/><rect x="31" y="55" width="${Math.max(8,90*V.battery/100)}" height="42" rx="7" ${A}/>`+T(22,138,16,V.charging?'Charging':V.battery+' % left',Q),'b'],
['This PC','Processor',1,(t,V)=>cap('Processor')+T(322,34,22,last(V.cpu)+' %',`text-anchor="end" ${bold}`)+line(V.cpu.length>1?V.cpu:[0,0],18,54,304,86,1),'p'],
['This PC','Memory',0,(t,V)=>cap('Memory')+T(18,88,42,V.used.toFixed(1),bold)+T(18,108,15,'of '+V.memory.toFixed(0)+' GB',Q)+bar(18,122,124,V.used/(V.memory||1),12),'p'],
['This PC','Disk',0,(t,V)=>ring(80,70,46,1-V.free/(V.disk||1),14)+T(80,78,22,Math.round(100-100*V.free/(V.disk||1))+' %',`${mid} ${bold}`)+T(80,146,15,Math.round(V.free)+' GB free',`${mid} ${Q}`),'p'],
['This PC','Everything',1,(t,V)=>[['Processor',last(V.cpu)/100],['Memory',V.used/(V.memory||1)],['Disk',1-V.free/(V.disk||1)]].map(([n,p],i)=>ring(62+i*108,68,36,p,10)+T(62+i*108,75,19,Math.round(p*100),`${mid} ${bold}`)+T(62+i*108,134,15,n,`${mid} ${Q}`)).join(''),'p'],
['Music','Now playing',1,(t,V)=>V.title?`<rect x="18" y="38" width="84" height="84" rx="14" ${A}/>`+L('M50 62v36l30-18Z','fill="var(--wb)"')+T(118,76,20,cut(V.title,20),bold)+T(118,102,15,cut(V.artist,26),Q):none('Nothing playing',170),'m'],
['Music','Record',0,(t,V)=>C(80,80,64,'fill="#15181f"')+[54,44,34].map(r=>C(80,80,r,`${F} stroke="#3a404e" stroke-width="1.5"`)).join('')+C(80,80,23,A)+(V.playing?L('M74 70v20l16-10Z','fill="#ffffff"'):C(80,80,4,'fill="#ffffff"')),'m'],
['Music','Music folder',1,(t,V)=>{const on=!!V.title,g=V.length>0?Math.min(1,V.at/V.length):0;return L('M150 9H316q22 0 22 22V80H150Z',A)+T(264,28,15,hm(t),`${mid} ${bold} fill="var(--wb)"`)
+L('M2 26Q2 4 24 4H150q14 0 22 11l6 9q7 10 19 10H316q22 0 22 22V136q0 22-22 22H24Q2 158 2 136Z','fill="var(--wb)" stroke="var(--we)" stroke-width="2"')
+T(20,29,15,cut(V.player||'Music',18),`${bold} ${A}`)+`<rect x="18" y="42" width="56" height="56" rx="12" fill="var(--wd)"/>`+L('M40 84V60l16-4v22',`${F} ${S} stroke-width="3.5" ${R} stroke-linejoin="round"`)+C(36,84,4.5,A)+C(52,78,4.5,A)
+T(88,66,19,on?cut(V.title,23):'Nothing playing',bold)+T(88,88,15,on?cut(V.artist,30):'Start a song in any player',Q)+bar(18,107,304,g,6)
+T(18,142,13,V.length>0?clock(V.at):'',Q)+T(322,142,13,V.length>0?clock(V.length):'',`text-anchor="end" ${Q}`)
+`<g opacity="${on?1:.35}">`+C(170,136,17,A)+(V.playing?L('M164.500 129v14M175.500 129v14',`stroke="var(--wb)" stroke-width="4.500" ${R}`):L('M165 127.500v17l14-8.500Z','fill="var(--wb)"'))
+L('M128 128v16l-13-8ZM111 128h3.500v16h-3.500Z','fill="var(--wi)"')+L('M212 128v16l13-8ZM225.500 128h3.500v16h-3.500Z','fill="var(--wi)"')+'</g>'},'t',{bare:1,cover:[18,42,56],keys:[['play',150,116,40,40,'Play or pause'],['previous',100,116,44,40,'Song before'],['next',198,116,44,40,'Next song'],['seek',18,100,304,15,'Go to a place in the song']]}],
]

// News: three shapes for each category. "about" is how long ago it was written.
const about=(w,t)=>{const h=Math.floor((t.getTime()/1000-w)/3600);return!w||h<0?'':h<1?'now':h<24?h+' h':Math.floor(h/24)+' d'}
const wrap=(text,n,most)=>{const l=[''];for(const w of String(text).split(' ')){const i=l.length-1;if(!l[i])l[i]=w;else if(l[i].length+1+w.length<=n)l[i]+=' '+w;else l.push(w)}
 return l.length>most?[...l.slice(0,most-1).map(a=>cut(a,n)),cut(l.slice(most-1).join(' ').slice(0,n-1)+'…',n)]:l.map(a=>cut(a,n))}
const some=(V,name)=>(V.news?.all?.[name]||[]).slice(V.news?.turned?.[name]||0)
const from=(one,t)=>esc([one.site,about(one.when,t)].filter(a=>a).join(', '))
const more=(x,y)=>C(x,y,13,'fill="var(--wd)"')+L(`M${x-3} ${y-5}l5 5l-5 5`,`${F} ${I} stroke-width="2.600" ${R} stroke-linejoin="round"`)
const noNews=(name,x)=>none(name==='My feeds'?'Add a feed in the gallery':'No headlines yet',x)
for(const name of['World','Technology','AI','Science','Business','Health','My feeds']){
const head=T(18,31,16,name,`${bold} ${A}`),next=many=>['news',300,8,36,34,'More headlines',name,-many],to=(i,x,y,w,h)=>['news',x,y,w,h,'Open headline '+(i+1),name,i]
list.push(['News',name+' headlines',1,(t,V)=>{const l=some(V,name);return head+(l.length?l.slice(0,3).map((one,i)=>T(18,62+i*35,14.5,cut(one.title,38))+T(18,77+i*35,11,from(one,t),Q)).join('')+more(318,25):noNews(name,170))},'',{news:name,keys:[next(3),...[0,1,2].map(i=>to(i,12,46+i*35,316,35))]}],
['News',name+' top story',1,(t,V)=>{const l=some(V,name);return head+(l.length?wrap(l[0].title,26,3).map((a,i)=>T(18,62+i*25,20,a,bold)).join('')+T(18,143,13,from(l[0],t),Q)+more(318,25):noNews(name,170))},'',{news:name,keys:[next(1),to(0,12,44,316,108)]}],
['News',name+' page',1,(t,V)=>{const l=some(V,name);return head+(l.length?l.slice(0,5).map((one,i)=>wrap(one.title,36,2).map((a,k)=>T(18,62+i*58+k*18,15,a)).join('')+T(18,62+i*58+(wrap(one.title,36,2).length)*18-1,11.5,from(one,t),Q)).join('')+more(318,25):noNews(name,170))},'',{news:name,size:[340,344],keys:[next(5),...[0,1,2,3,4].map(i=>to(i,12,46+i*58,316,56))]}])}

const looks=['Surface','Clear','Night','Colour','Tint','Frame','Paper']
const colours={Own:'',Lake:'#0b6bcb',Kelp:'#0f766e',Moss:'#55801f',Sun:'#b86a00',Coral:'#d2472f',Rose:'#c2356b',Plum:'#8a3ab9',Violet:'#5a45d6',Stone:'#5d6878',Ink:'#1c2433'}
const rgb=h=>[1,3,5].map(i=>parseInt(h.substr(i,2),16)),mix=(a,b,k)=>'#'+rgb(a).map((v,i)=>Math.round(v*k+rgb(b)[i]*(1-k)).toString(16).padStart(2,'0')).join('')
// The five colours of a drawing: ground, ink, soft ink, hollows, accent.
function paint(look,colour,own){
 const c=colours[colour]||own.accent,s=own.surface
 switch(look){
 case'Clear':return{b:'#101828',i:'#ffffff',q:'#e6ebf2',d:'#8b97a8',a:mix(c,'#ffffff',.45)}
 case'Night':return{b:'#121826',i:'#f0f4fb',q:'#a7b3c8',d:'#2f3544',a:mix(c,'#ffffff',.5)}
 case'Colour':return{b:c,i:'#ffffff',q:mix('#ffffff',c,.87),d:mix('#ffffff',c,.24),a:'#ffffff'}
 case'Tint':return{b:mix(c,'#ffffff',.16),i:mix(c,'#0c1220',.4),q:mix(c,'#3c4656',.45),d:mix(c,'#ffffff',.24),a:c}
 case'Paper':return{b:'#fbf7ec',i:'#2b2721',q:'#6a6253',d:'#e6dfcd',a:c}
 }
 return{b:s,i:own.ink,q:own.soft,d:mix(own.ink,s,.14),a:c}
}
// One finished drawing. Names are kept, not numbers: a new widget in the list must not change the user's.
const find=name=>list.find(one=>one[1]===name)
const size=one=>one[5]?.size||[one[2]?340:160,160]
function svg(name,look,colour,now,values,own){
 const one=find(name);if(!one)return''
 const[w,h]=size(one);W_=w;const p=paint(look,colour,own)
 // "Clear" has only a thin dark glass: without it, white letters are lost on a light picture.
 const back=one[5]?.bare?'':look==='Clear'?`<rect x="1.5" y="1.5" width="${W_-3}" height="${h-3}" rx="23" fill="${p.b}" fill-opacity=".45"/>`:`<rect x="1.5" y="1.5" width="${W_-3}" height="${h-3}" rx="23" fill="${p.b}"${look==='Frame'?` stroke="${p.a}" stroke-width="3"`:''}/>`
 return`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W_} ${h}" font-family="${esc(own.font)}" fill="${p.i}">${back}${one[3](now,values)}</svg>`.replace(/var\(--w([biqdaeh])\)/g,(_,k)=>k==='h'?p.b:k==='e'?(look==='Frame'?p.a:p.d):p[k])
}
const names=()=>list.map(one=>({name:one[1],group:one[0],wide:!!one[2],size:size(one),needs:one[4]||'',news:one[5]?.news||'',keys:one[5]?.keys||[],cover:one[5]?.cover||null}))
