extends SceneTree
# Same opening, same route, played twice: the only difference is Cordelia's coin.
var g
var failed=false
func check(ok,msg):
 if !ok:failed=true;push_error(msg)
func _initialize():call_deferred("exercise")
func key(k):
 var e=InputEventKey.new();e.keycode=k;e.pressed=true;g._unhandled_input(e)
func plan_ready():
 for i in 300:
  g.poll();if g.future.size()==6:return
  await process_frame
 check(false,"Watch produced no plan")
func travel(target):
 for i in 600:
  if g.status!="play" or g.p.distance_to(target)<2:return
  g.poll();g.step(1.0/60,g.p.direction_to(target),false)
func hold(frames,interact):
 for i in frames:
  if g.status!="play":return
  g.poll();g.step(1.0/60,Vector2.ZERO,interact)
func diamond_run():
 for r in [Vector2(470,500),Vector2(470,215),Vector2(537,192)]:travel(r)
 hold(60,true);travel(Vector2(385,132));hold(2,true)
func exercise():
 g=load("res://gallery.tscn").instantiate();root.add_child(g);g.set_physics_process(false)
 await plan_ready()
 key(KEY_SPACE);check(g.status=="predict","Lesson did not open")
 check(g.quiet[0]==7 and g.quiet[2]==1,"Quiet plan: A covers the west case, B the north door")
 key(KEY_2);check(g.status=="reveal" and g.coins==1,"Prediction did not throw the coin")
 await plan_ready()
 check(g.future[0]==5 and g.future[2]==7,"Coin plan: A investigates, B covers the west case")
 key(KEY_ENTER);check(g.status=="play" and g.ends[1]==7,"Handoff was not committed")
 diamond_run();print("with coin: ",g.status," haul=",g.haul())
 check(g.status=="escaped" and g.haul()==4,"The handoff should open the fire exit")
 key(KEY_ENTER);check(g.status=="ready" and g.coins==2 and g.haul()==0,"Retry kept state")
 await plan_ready();key(KEY_ENTER)
 diamond_run();print("without coin: ",g.status," ",g.hint)
 check(g.status=="caught","Without the coin, B must hold the north door")
 g.queue_free();await process_frame;await process_frame
 quit(1 if failed else 0)
