extends SceneTree
var g
var failed=false
func check(ok,msg):
 if !ok:failed=true;push_error(msg)
func _initialize():call_deferred("exercise")
func travel(target):
 for i in 200:
  if g.status!="play" or g.p.distance_to(target)<2:return
  g.poll();g.step(1.0/60,g.p.direction_to(target),false)
  if i%10==0:await process_frame
func exercise():
 g=load("res://gallery.tscn").instantiate();root.add_child(g);g.set_physics_process(false)
 for i in 300:
  g.poll();if g.future.size()==6:break
  await process_frame
 check(g.future.size()==6,"No live opening solve")
 var enter=InputEventKey.new();enter.keycode=KEY_ENTER;enter.pressed=true;g._unhandled_input(enter)
 check(g.status=="play","Could not enter the gallery")
 await travel(Vector2(289,545));await travel(Vector2(289,524))
 for i in 55:g.poll();g.step(1.0/60,Vector2.ZERO,true)
 check(g.haul()==1,"First jewel was not lifted")
 await travel(Vector2(385,542));g.step(1.0/60,Vector2.ZERO,true);check(g.status=="escaped","Could not bank the moonstone")
 print("escape: ",g.status," haul=",g.haul());g.reset_run();check(g.coins==2 and g.haul()==0,"Restart retained the bag")
 for i in 300:
  g.poll();if g.future.size()==6:break
  await process_frame
 g._unhandled_input(enter);var leg=g.ends.duplicate();g.throw_coin(5);check(g.coins==1 and g.ttl>0 and leg==g.ends,"Coin changed a committed route or went unheard")
 await travel(Vector2(385,460));for i in 300:
  if g.status!="play":break
  await travel(g.guards[2])
  g.step(1.0/60,Vector2.ZERO,false)
 check(g.status=="caught","Watch failed to catch exposed thief");print("contact: ",g.status);g.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
