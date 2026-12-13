extends Control

var tier := -1
var earned := true

func _draw() -> void:
	var s := minf(size.x,size.y)/100.0
	draw_set_transform(size/2-Vector2(50,50)*s,0,Vector2.ONE*s)
	var gold := Color("ffc32d") if earned else Color("8291ad")
	var shine := Color("fff3ac") if earned else Color("bfcee8")
	var edge := Color("a74e16") if earned else Color("384669")
	if tier < 0:
		for x in [25,75]:
			draw_arc(Vector2(x,36),17,0,TAU,32,edge,10,true)
			draw_arc(Vector2(x,34),17,0,TAU,32,gold,6,true)
		draw_rect(Rect2(44,55,12,24),gold)
		draw_rect(Rect2(25,76,50,16),edge)
		draw_rect(Rect2(29,76,42,12),gold)
		draw_rect(Rect2(37,79,26,6),shine)
		draw_circle(Vector2(50,41),25,edge)
		draw_circle(Vector2(50,38),25,gold)
		draw_rect(Rect2(25,14,50,26),gold)
		draw_line(Vector2(22,14),Vector2(78,14),shine,7)
		draw_line(Vector2(30,20),Vector2(30,38),shine,4)
	else:
		for x in [34,52]:
			draw_rect(Rect2(x,3,14,39),Color("e75556") if earned else edge)
			draw_rect(Rect2(x+4,3,5,39),shine)
		draw_circle(Vector2(50,56),34,edge)
		draw_circle(Vector2(50,54),31,gold)
		draw_arc(Vector2(50,54),26,0,TAU,48,shine,3,true)
		for j in tier+1:
			draw_circle(Vector2(50+(j-tier*0.5)*11,94),4,gold)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2(50,54 if tier>=0 else 37)+Vector2.UP.rotated(i*PI/5)*(19 if i%2==0 else 9))
	draw_colored_polygon(star,edge)
	draw_colored_polygon(star*Transform2D(0,Vector2(0,2)),shine)
