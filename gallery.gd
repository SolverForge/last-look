extends Node2D
const FLOOR=Rect2(36,108,700,460)
const EXIT=Vector2(385,550)
const POSTS=[Vector2(130,185),Vector2(385,185),Vector2(638,185),Vector2(638,325),Vector2(638,460),Vector2(385,460),Vector2(130,460),Vector2(130,325)]
const WALLS=[Rect2(237,242,22,148),Rect2(493,242,22,148),Rect2(304,306,150,24)]
const CASES=[Vector2(288,494),Vector2(78,265),Vector2(537,157)]
const NAMES=["Moonstone", "Fire opal", "Black diamond"]
const VALUES=[1,2,4]
const COLORS=[Color("8cdbd6"),Color("f49175"),Color("b9a2ef")]
const BEAT=2.8
var watch=NightWatch.new()
var status="ready"
var prev="play"
var p=EXIT
var facing=-PI/2
var gait=0.0
var moving=false
var starts=[0,2,5]
var ends=[0,2,5]
var future=[]
var waiting=false
var serial=0
var requested=-1
var t=0.0
var age=[5,12,4,8,2,5,11,7]
var known_empty=[false,false,false]
var guards=[]
var angles=[0.0,PI,PI]
var old_angles=[0.0,PI,PI]
var exposed=[0.0,0.0,0.0]
var taken=[false,false,false]
var coins=2
var sound_post=-1
var ttl=0
var lift=0.0
var lifting=-1
var elapsed=0.0
var hint="Case 01 is closest. Learn the way out."
var best=0
var best_time=0.0
var aim=5
var muted=false
var phase=0
var cfg=ConfigFile.new()
var audio=AudioStreamPlayer.new()
func _ready():
 add_child(audio)
 if cfg.load("user://record.cfg")==OK:
  best=int(cfg.get_value("record","haul",0)); best_time=float(cfg.get_value("record","seconds",0)); muted=bool(cfg.get_value("sound","mute",false))
 reset_run()
func reset_run():
 watch=NightWatch.new(); status="ready";p=EXIT;facing=-PI/2;t=0;elapsed=0;starts=[0,2,5];ends=starts.duplicate();future=[];waiting=false;serial=0;requested=-1;age=[5,12,4,8,2,5,11,7];known_empty=[false,false,false];guards=[POSTS[0],POSTS[2],POSTS[5]];angles=[0.0,PI,PI];old_angles=angles.duplicate();exposed=[0.0,0.0,0.0];taken=[false,false,false];coins=2;sound_post=-1;ttl=0;lift=0;lifting=-1;hint="Approach the moonstone. Hold E to lift.";aim=5;phase=0;submit()
func submit():
 var weights=PackedInt32Array(age)
 for i in 3:
  if !known_empty[i]: weights[[5,7,2][i]]+=5
 if ttl>0: weights[sound_post]+=100
 requested=serial;waiting=watch.request(PackedInt32Array(ends),weights)
func poll():
 if waiting:
  var result=watch.poll()
  if result.size()==6:
   waiting=false
   if requested==serial: future=Array(result)
 if !waiting and requested!=serial: submit()
func advance():
 starts=ends.duplicate();old_angles=angles.duplicate();t=0;phase+=1
 for n in 8: age[n]=mini(age[n]+3,40)
 for n in starts: age[n]=0
 for i in 3:
  if starts.has([5,7,2][i]) and taken[i]: known_empty[i]=true
 if future.size()==6: ends=[future[0],future[2],future[4]]
 else: ends=starts.duplicate()
 future=[];ttl=maxi(0,ttl-1);serial+=1;poll()
func haul():
 var n=0
 for i in 3:
  if taken[i]: n+=VALUES[i]
 return n
func save_settings():
 cfg.set_value("sound","mute",muted);cfg.set_value("record","haul",best);cfg.set_value("record","seconds",best_time);cfg.save("user://record.cfg")
func finish(win:bool):
 status="escaped" if win else "caught"
 if win and (haul()>best or (haul()==best and elapsed<best_time)):
  best=haul();best_time=elapsed;save_settings()
 chirp(720 if win else 120,0.25)
func chirp(hz:float,seconds:float):
 if muted:return
 var wav=AudioStreamWAV.new();wav.mix_rate=16000;wav.format=AudioStreamWAV.FORMAT_8_BITS
 var bytes=PackedByteArray();bytes.resize(int(seconds*16000))
 for i in bytes.size():bytes[i]=int(36*sin(TAU*hz*i/16000)*pow(1.0-float(i)/bytes.size(),2))&255
 wav.data=bytes;audio.stream=wav;audio.play()
func legal(v:Vector2):
 if !FLOOR.grow(-9).has_point(v):return false
 for r in WALLS:
  if r.grow(9).has_point(v):return false
 for c in CASES:
  if Rect2(c-Vector2(21,15),Vector2(42,30)).grow(8).has_point(v):return false
 return true
func ray_len(o:Vector2,dir:Vector2,reach:float)->float:
 var dist=reach
 for wall in WALLS:
  var a=wall.position;var b=wall.end
  var corners=[a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]
  for i in 4:
   var hit=Geometry2D.segment_intersects_segment(o,o+dir*dist,corners[i],corners[(i+1)%4]);if hit!=null:dist=o.distance_to(hit)
 return dist
func throw_coin(n:int):
 if coins<=0:hint="No coins left.";return
 if p.distance_to(POSTS[n])>250:hint="Aim at a closer brass floor stud.";return
 if ray_len(p,p.direction_to(POSTS[n]),p.distance_to(POSTS[n]))+1<p.distance_to(POSTS[n]):hint="The partition blocks that throw.";return
 coins-=1;aim=n;chirp(1350,0.12);hint="Coin landed. No guard heard it."
 for g in guards:
  if g.distance_to(POSTS[n])<=265:
   sound_post=n;ttl=3;serial+=1;future=[];hint="Coin heard. Watch the other guards.";poll();break
func nearest(v:Vector2):
 var n=0
 for i in 8:
  if POSTS[i].distance_to(v)<POSTS[n].distance_to(v):n=i
 return n
func _unhandled_input(e):
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and status=="play":throw_coin(nearest(get_local_mouse_position()))
 if !(e is InputEventKey) or !e.pressed or e.echo:return
 match e.keycode:
  KEY_ENTER, KEY_SPACE:
   if status=="ready" and future.size()==6:status="play";advance()
   elif status in ["caught","escaped"]:reset_run()
   elif status=="play":throw_coin(aim)
  KEY_TAB:aim=(aim+1)%8
  KEY_R:reset_run()
  KEY_M:muted=!muted;save_settings()
  KEY_ESCAPE:
   if status=="play":status="pause"
   elif status=="pause":status="play"
func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and status=="play":status="pause"
func _physics_process(dt):
 queue_redraw()
 if status=="pause":return
 poll()
 if status!="play":return
 var d=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
 step(dt,d,Input.is_key_pressed(KEY_E))
func step(dt:float,d:Vector2,interact:bool):
 elapsed+=dt;t+=dt
 if t>=BEAT:advance()
 moving=d.length_squared()>0
 if moving:
  d=d.normalized();facing=d.angle();gait+=dt*12
  var x=p+Vector2(d.x,0)*110*dt;if legal(x):p=x
  var y=p+Vector2(0,d.y)*110*dt;if legal(y):p=y
 for i in 3:
  var a:Vector2=POSTS[starts[i]];var b:Vector2=POSTS[ends[i]]
  guards[i]=a.lerp(b,clampf((t-0.42)/(BEAT-0.42),0,1));var angle=old_angles[i] if a==b else a.direction_to(b).angle();angles[i]=lerp_angle(old_angles[i],angle,minf(1,t/0.42))
  var g:Vector2=guards[i];var dist=g.distance_to(p);var seen=watch.in_cone(g,Vector2.from_angle(angles[i]),p,116.0,cos(0.52)) and ray_len(g,g.direction_to(p),dist)+0.01>=dist
  exposed[i]=exposed[i]+dt if seen else 0.0
  if exposed[i]>=0.35 or dist<16:hint="Watch %02d spotted you."%(i+1);finish(false);return
 if interact and p.distance_to(EXIT)<28 and haul()>0:finish(true);return
 var near=-1
 for i in 3:
  if !taken[i] and p.distance_to(CASES[i])<43:near=i
 if near!=lifting or moving or !interact:lift=0
 lifting=near
 if near>=0 and interact and !moving:
  lift+=dt
  if lift>=0.8:taken[near]=true;lift=0;hint="%s lifted. Bank it or go deeper."%NAMES[near];chirp(850,0.13)
const THIEF=preload("res://assets/cordelia/overhead.svg")
const GUARD=preload("res://assets/kenney/hitman1_stand.png")
const PORTRAITS=[preload("res://assets/cordelia/cordelia-scrutiny.png"),preload("res://assets/cordelia/cordelia-resolve.png"),preload("res://assets/cordelia/cordelia-relief.png")]
const INK=Color("101e25")
const PAPER=Color("eae5d8")
const GOLD=Color("dcb773")
const MUTED=Color("acbcb6")
func label(at:Vector2,s:String,size:int,col:Color=PAPER):draw_string(ThemeDB.fallback_font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)
func rect(x,y,width,height,col):draw_rect(Rect2(x,y,width,height),col)
func _draw():
 rect(0,0,1024,640,INK);label(Vector2(36,48),"LAST LOOK",36);label(Vector2(37,76),"AFTER HOURS     /     THE GLASS WING",14,GOLD);label(Vector2(590,66),"FLOOR   01 / 01",15,MUTED)
 draw_rect(FLOOR.grow(6),Color("5b6969"));draw_rect(FLOOR,Color("cdc8b8"))
 for x in range(36,737,36):draw_line(Vector2(x,108),Vector2(x,568),Color("bcb9ac"))
 for y in range(108,569,36):draw_line(Vector2(36,y),Vector2(736,y),Color("bcb9ac"))
 for i in 8:
  draw_arc(POSTS[i],5,0,TAU,16,Color("8c8169"),1.5,true)
  if i==aim:draw_arc(POSTS[i],10,0,TAU,24,Color("79591e"),2,true)
 for i in 3:
  var g:Vector2=guards[i];var poly=PackedVector2Array([g]);for j in 27:
   var dir=Vector2.from_angle(angles[i]-0.52+j*1.04/26);poly.append(g+dir*ray_len(g,dir,116))
  draw_colored_polygon(poly,Color(0.86,0.42,0.11,0.27));draw_polyline(poly,Color(0.54,0.27,0.09,0.6),1,true);draw_line(g,poly[-1],Color(0.54,0.27,0.09,0.6),1,true)
  var end:Vector2=POSTS[ends[i]];var delta=end-g
  for j in range(15,int(delta.length()),14):
   var foot=g+delta.normalized()*j;draw_line(foot,foot+delta.normalized()*6,Color("565647"),3,true)
  if future.size()==6:
   var to:Vector2=POSTS[future[i*2]];for j in range(8,int(end.distance_to(to)),13):draw_circle(end+end.direction_to(to)*j,1.8,Color("837868"))
 for wall in WALLS:
  draw_rect(Rect2(wall.position+Vector2(4,6),wall.size),Color("98988b"));draw_rect(wall,Color("37494a"));draw_line(wall.position,wall.position+Vector2(wall.size.x,0),GOLD,3)
 label(Vector2(320,327),"G L A S S   W I N G",12,GOLD)
 for i in 3:
  var c:Vector2=CASES[i];rect(c.x-23,c.y-14,48,35,Color("8d9288"));rect(c.x-23,c.y-19,46,32,Color("415655"));rect(c.x-20,c.y-17,40,26,Color("688583"));draw_line(c+Vector2(-19,-15),c+Vector2(16,-15),PAPER,2)
  if !taken[i]:
   var jewel=PackedVector2Array([c+Vector2(-9,-4),c+Vector2(-4,-10),c+Vector2(5,-10),c+Vector2(10,-4),c+Vector2(0,6)]);draw_colored_polygon(jewel,COLORS[i]);draw_line(jewel[1],jewel[4],PAPER,1)
  label(c+Vector2(-18,34),"0%d   /   %d"%[i+1,VALUES[i]],12,INK)
 rect(EXIT.x-34,554,68,15,Color("284d49"));label(EXIT+Vector2(-23,16),"↓ EXIT",13,PAPER)
 if ttl>0:draw_arc(POSTS[sound_post],13+8*sin(elapsed*6),0,TAU,24,Color("bb681a"),2,true)
 for i in 3:
  var g:Vector2=guards[i];draw_set_transform(g,angles[i],Vector2.ONE);draw_texture_rect(GUARD,Rect2(-16,-20,32,40),false);draw_set_transform(Vector2.ZERO);label(g+Vector2(11,-15),"%02d"%(i+1),11,INK)
 draw_set_transform(p,facing,Vector2.ONE);var stride=sin(gait)*4 if moving else 0.0;draw_line(Vector2(-9+stride,-5),Vector2(1+stride,-5),INK,5,true);draw_line(Vector2(-9-stride,5),Vector2(1-stride,5),INK,5,true);draw_texture_rect(THIEF,Rect2(-22,-22,44,44),false);draw_set_transform(Vector2.ZERO)
 if exposed.max()>0:draw_arc(p,21,-PI/2,-PI/2+TAU*minf(1,exposed.max()/0.35),35,Color("b73426"),4,true)
 if lifting>=0:label(p+Vector2(-24,-24),"HOLD E",13,INK)
 if lift>0:rect(p.x-18,p.y+22,36*lift/0.8,3,GOLD)
 rect(760,0,264,640,Color("18292f"));label(Vector2(782,47),"FIELD DOSSIER   /   01",16,GOLD)
 var portrait=PORTRAITS[2 if status=="escaped" else (1 if status=="play" else 0)]
 draw_texture_rect(portrait,Rect2(811,63,156,156),false);label(Vector2(783,247),"CORDELIA",26);label(Vector2(783,273),"The Glass Wing job",15,MUTED)
 label(Vector2(783,320),"IN THE BAG     %d / 7"%haul(),18,GOLD)
 for i in 3:label(Vector2(783,352+i*29),("◆   " if taken[i] else "◇   ")+NAMES[i],17,COLORS[i])
 label(Vector2(783,464),"COINS    %d / 2"%coins,16);label(Vector2(783,495),"BEST     %d / 7"%best,16,MUTED);label(Vector2(783,550),"CLICK STUD   Toss coin",15);label(Vector2(783,576),"TAB + SPACE   Keyboard aim",14,MUTED);label(Vector2(783,605),"ESC   Pause     M   Sound",14,MUTED)
 label(Vector2(36,603),hint,17);label(Vector2(36,626),"WASD / ARROWS   Move      •      E   Lift or exit      •      R   Restart",14,MUTED)
 if status!="play":
  rect(117,217,540,184,Color("17272cf7"));rect(117,217,540,3,GOLD)
  var titles={"ready":"The Glass Wing","caught":"Under arrest.","escaped":"Out through the street.","pause":"Hold position."};var subs={"ready":"Lift a jewel. Reach the street. Or risk one more case.","caught":hint+"  The haul is lost.","escaped":"Banked %d / 7   ·   %.1f seconds"%[haul(),elapsed],"pause":"Your patrol clock is frozen."}
  label(Vector2(143,251),"MUSEUM SECURITY   /   NIGHT SHIFT",13,GOLD);label(Vector2(141,301),titles[status],36);label(Vector2(143,336),subs[status],16);label(Vector2(143,376),"ESC   RESUME" if status=="pause" else ("ENTER   BEGIN HEIST" if status=="ready" else "ENTER   NEW ATTEMPT"),15,GOLD)
