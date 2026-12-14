import 'dart:convert';

const _caseJson = r'''
[{"title":"La última función","size":4,"rooms":[0,0,1,1,0,0,1,1,2,2,3,3,2,2,3,3],"roomNames":["Vestíbulo","Camerino","Escenario","Cabina"],"objects":["telón","piano","espejo","proyector","silla","silla","sofá"],"objectCells":[0,2,9,10,6,7,8],"names":["Víctima","Alma","Beatriz","Bruno"],"solution":[3,13,6,8],"killer":2,"rules":[[],[["room",2],["nearType","espejo"]],[["nearType","piano"],["onlySeat","silla"]],[["nearType","espejo"],["onlySeat","sofá"]]]},{"title":"El hotel de la niebla","size":4,"rooms":[0,0,1,1,0,0,1,1,2,2,3,3,2,2,3,3],"roomNames":["Recepción","Habitación 101","Comedor","Habitación 102"],"objects":["maleta","sofá","reloj","mostrador","cama","banco"],"objectCells":[4,3,12,15,2,13],"names":["Víctima","Alma","Beatriz","Bruno"],"solution":[7,2,13,8],"killer":1,"rules":[[],[["room",1],["nearType","sofá"],["onlySeat","cama"]],[["nearType","reloj"],["onlySeat","banco"]],[["room",2],["nearType","reloj"]]]},{"title":"Silencio en el museo","size":4,"rooms":[0,0,1,1,0,0,1,1,2,2,3,3,2,2,3,3],"roomNames":["Galería","Archivo","Taller","Patio"],"objects":["estatua","vitrina","cuadro","banco","banco","silla","sillón"],"objectCells":[1,2,12,14,15,0,10],"names":["Víctima","Alma","Beatriz","Bruno"],"solution":[5,10,15,0],"killer":3,"rules":[[],[["nearType","banco"],["onlySeat","sillón"]],[["room",3],["nearType","banco"]],[["nearType","estatua"],["onlySeat","silla"]]]},{"title":"La cena de invierno","size":5,"rooms":[0,0,0,1,1,0,0,0,1,1,0,0,0,1,1,2,2,2,3,3,2,2,2,3,3],"roomNames":["Cocina","Comedor","Biblioteca","Terraza"],"objects":["horno","mesa","librero","maceta","silla","silla","lámpara","lámpara","sillón","sofá"],"objectCells":[0,9,20,23,14,8,17,11,22,3],"names":["Víctima","Alma","Beatriz","Bruno","Carmen"],"solution":[15,22,3,14,6],"killer":1,"rules":[[],[["room",2],["nearType","lámpara"]],[["nearType","silla"],["onlySeat","sofá"]],[["room",1]],[["aloneRoom",0],["nearType","lámpara"]]]},{"title":"El tren nocturno","size":5,"rooms":[0,0,0,1,1,0,0,2,2,1,2,2,2,3,3,2,2,2,3,3,2,2,2,3,3],"roomNames":["Vestíbulo","Cafetería","Compartimento de equipaje","Camarote"],"objects":["baúl","carrito","reloj","sillón","cama","maceta","banco"],"objectCells":[6,4,11,19,18,1,10],"names":["Víctima","Alma","Beatriz","Bruno","Carmen"],"solution":[21,2,10,9,18],"killer":2,"rules":[[],[["aloneRoom",0]],[["nearType","reloj"],["onlySeat","banco"]],[["aloneRoom",1],["nearType","carrito"]],[["aloneRoom",3],["nearType","sillón"]]]},{"title":"El laboratorio cerrado","size":5,"rooms":[0,0,1,1,1,0,0,1,1,1,0,0,1,1,1,2,0,3,3,3,2,2,3,3,3],"roomNames":["Sala de control","Almacén","Laboratorio","Dormitorio"],"objects":["microscopio","armario","monitor","mesa","silla","silla","cama","maceta"],"objectCells":[11,9,21,17,24,14,18,13],"names":["Víctima","Alma","Beatriz","Bruno","Carmen"],"solution":[0,18,24,6,12],"killer":3,"rules":[[],[["nearType","mesa"],["onlySeat","cama"]],[["room",3],["onlySeat","silla"]],[["room",0],["nearType","microscopio"]],[["aloneRoom",1],["nearType","maceta"]]]},{"title":"El club de ajedrez","size":5,"rooms":[0,0,0,1,1,0,0,0,1,1,0,0,0,1,1,2,2,2,3,3,2,2,2,3,3],"roomNames":["Sala de torneo","Bar","Archivo","Recepción"],"objects":["tablero","mostrador","librero","reloj","silla","silla","banco","sofá"],"objectCells":[1,8,16,23,12,5,21,3],"names":["Víctima","Alma","Beatriz","Bruno","Carmen"],"solution":[15,9,3,12,21],"killer":4,"rules":[[],[["room",1],["nearType","mostrador"]],[["nearType","mostrador"],["onlySeat","sofá"]],[["onlySeat","silla"]],[["nearType","librero"],["onlySeat","banco"]]]},{"title":"El faro apagado","size":5,"rooms":[0,0,1,1,1,0,2,2,1,1,2,2,3,3,3,2,2,3,3,3,2,2,3,3,3],"roomNames":["Taller","Almacén","Sala de control","Mirador"],"objects":["caja","radio","lámpara","banco","banco","maceta","caja"],"objectCells":[1,3,10,12,21,6,13],"names":["Víctima","Alma","Beatriz","Bruno","Carmen"],"solution":[18,7,14,0,21],"killer":2,"rules":[[],[["room",2]],[["room",3],["nearType","caja"],["wall",0]],[["aloneRoom",0],["nearType","caja"]],[["room",2],["onlySeat","banco"]]]},{"title":"La mansión del lago","size":6,"rooms":[0,0,0,1,1,1,0,0,0,1,1,1,2,2,0,3,3,3,2,2,2,3,3,3,2,2,2,3,3,3,2,2,2,3,3,3],"roomNames":["Salón","Dormitorio","Cocina","Invernadero"],"objects":["chimenea","escritorio","mesa","maceta","silla","silla","cama","caja","maceta","sofá","sillón","banco"],"objectCells":[1,10,18,17,25,32,3,7,29,6,16,35],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana"],"solution":[20,16,6,3,35,25],"killer":5,"rules":[[],[["room",3],["nearType","maceta"]],[["nearType","caja"],["onlySeat","sofá"]],[["aloneRoom",1],["seat","cama"]],[["nearType","maceta"],["onlySeat","banco"]],[["onlySeat","silla"]]]},{"title":"El último concierto","size":6,"rooms":[0,0,0,1,1,1,0,0,0,1,1,1,0,0,0,1,1,1,2,2,2,3,3,3,2,2,2,3,3,3,2,2,2,3,3,3],"roomNames":["Escenario","Bodega","Camerino","Vestíbulo"],"objects":["piano","altavoz","espejo","maleta","silla","silla","mesa","lámpara","sofá","sillón"],"objectCells":[6,3,18,28,33,15,8,16,2,24],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana"],"solution":[19,2,24,33,17,10],"killer":2,"rules":[[],[["nearType","mesa"],["onlySeat","sofá"]],[["nearType","espejo"],["onlySeat","sillón"]],[["room",3],["onlySeat","silla"]],[["room",1],["nearType","lámpara"],["wall",0]],[["room",1]]]},{"title":"El secreto de la editorial","size":6,"rooms":[0,0,1,1,1,1,0,0,1,1,1,1,0,2,2,1,1,1,2,2,3,3,3,3,2,2,3,3,3,3,2,2,3,3,3,3],"roomNames":["Redacción","Archivo","Sala de juntas","Recepción"],"objects":["librero","impresora","mesa","sofá","sofá","mesa","reloj","banco","sillón","silla","sofá"],"objectCells":[0,16,14,28,30,22,20,23,1,26,10],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana"],"solution":[15,23,26,30,1,10],"killer":5,"rules":[[],[["nearType","mesa"],["onlySeat","banco"]],[["room",3],["nearType","reloj"]],[["aloneRoom",2]],[["nearType","librero"],["onlySeat","sillón"]],[["seat","sofá"]]]},{"title":"Medianoche en el puerto","size":6,"rooms":[0,0,1,1,1,1,0,0,1,1,1,1,0,0,1,1,1,1,2,0,3,3,3,3,2,2,3,3,3,3,2,2,3,3,3,3],"roomNames":["Oficina","Muelle","Almacén","Sala de control"],"objects":["radio","caja","escritorio","carrito","silla","silla","maceta","maceta","caja","sillón"],"objectCells":[19,9,24,35,5,17,26,8,30,14],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana"],"solution":[18,5,10,27,14,31],"killer":5,"rules":[[],[["room",1]],[["room",1],["nearType","caja"]],[["nearType","maceta"]],[["nearType","maceta"],["onlySeat","sillón"]],[["room",2],["nearType","caja"]]]},{"title":"La carta perdida · La última función","size":6,"rooms":[0,0,0,0,1,1,0,0,0,0,1,1,0,0,0,0,1,1,2,2,2,2,3,3,2,2,2,2,3,3,2,2,2,2,3,3],"roomNames":["Vestíbulo","Camerino","Escenario","Cabina"],"objects":["telón","piano","espejo","proyector","silla","silla","caja","caja","reloj"],"objectCells":[3,11,31,28,7,19,29,5,26],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana"],"solution":[12,23,4,32,7,27],"killer":4,"rules":[[],[["aloneRoom",3]],[["aloneRoom",1],["nearType","caja"]],[["room",2],["nearType","espejo"],["nearType","reloj"]],[["room",0],["onlySeat","silla"]],[["nearType","reloj"]]]},{"title":"El testigo ausente · El hotel de la niebla","size":6,"rooms":[0,0,0,1,1,1,0,0,0,1,1,1,0,0,0,1,1,1,0,0,2,2,1,1,2,2,2,3,3,3,2,2,2,3,3,3],"roomNames":["Recepción","Habitación 101","Comedor","Habitación 102"],"objects":["maleta","sofá","reloj","mostrador","sofá","cama","mesa","lámpara","mesa"],"objectCells":[2,5,30,28,1,34,13,32,22],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana"],"solution":[9,12,26,23,1,34],"killer":3,"rules":[[],[["room",0],["nearType","mesa"]],[["aloneRoom",2],["nearType","lámpara"]],[["room",1],["nearType","mesa"]],[["nearType","maleta"],["onlySeat","sofá"]],[["aloneRoom",3],["nearType","mostrador"],["seat","cama"]]]},{"title":"El reloj detenido · Silencio en el museo","size":7,"rooms":[0,0,0,0,1,1,1,0,0,0,0,1,1,1,0,0,0,0,1,1,1,2,2,2,0,3,3,3,2,2,2,2,3,3,3,2,2,2,2,3,3,3,2,2,2,2,3,3,3],"roomNames":["Galería","Archivo","Taller","Patio"],"objects":["estatua","vitrina","cuadro","banco","banco","silla","lámpara","mesa","caja","mesa"],"objectCells":[15,20,43,32,7,44,33,19,34,0],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena"],"solution":[31,7,26,44,18,41,1],"killer":3,"rules":[[],[["nearType","mesa"],["onlySeat","banco"]],[["room",3],["nearType","lámpara"],["wall",0]],[["nearType","cuadro"]],[["aloneRoom",1]],[["room",3]],[["room",0],["nearType","mesa"]]]},{"title":"La llamada final · La cena de invierno","size":7,"rooms":[0,0,0,1,1,1,1,0,0,0,1,1,1,1,0,0,0,1,1,1,1,0,0,0,1,1,1,1,2,2,2,3,3,3,3,2,2,2,3,3,3,3,2,2,2,3,3,3,3],"roomNames":["Cocina","Comedor","Biblioteca","Terraza"],"objects":["horno","mesa","librero","maceta","silla","banco","silla","caja","maceta","mesa","sofá","sillón","sillón"],"objectCells":[1,19,28,31,45,22,3,5,29,15,14,12,6],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena"],"solution":[39,6,22,30,45,14,12],"killer":4,"rules":[[],[["nearType","caja"],["seat","sillón"]],[["nearType","mesa"],["onlySeat","banco"]],[["aloneRoom",2],["nearType","maceta"]],[["onlySeat","silla"]],[["room",0],["nearType","mesa"]],[["room",1],["nearType","mesa"]]]},{"title":"La llave olvidada · El tren nocturno","size":7,"rooms":[0,0,1,1,1,1,1,0,0,1,1,1,1,1,0,0,1,1,1,1,1,0,2,2,1,1,1,1,2,2,3,3,3,3,3,2,2,3,3,3,3,3,2,2,3,3,3,3,3],"roomNames":["Vestíbulo","Cafetería","Compartimento de equipaje","Camarote"],"objects":["baúl","carrito","reloj","sillón","sillón","silla","cama","mesa","maceta","caja"],"objectCells":[8,19,29,47,35,22,45,17,18,6],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena"],"solution":[34,16,35,11,45,5,22],"killer":4,"rules":[[],[["room",1],["nearType","mesa"]],[["onlySeat","sillón"]],[["nearType","maceta"]],[["onlySeat","cama"]],[["room",1]],[["room",2]]]},{"title":"La visita imprevista · El laboratorio cerrado","size":7,"rooms":[0,0,0,0,1,1,1,0,0,0,0,1,1,1,0,0,0,0,1,1,1,2,2,2,0,3,3,3,2,2,2,2,3,3,3,2,2,2,2,3,3,3,2,2,2,2,3,3,3],"roomNames":["Sala de control","Almacén","Laboratorio","Dormitorio"],"objects":["microscopio","armario","monitor","mesa","silla","banco","silla","cama","reloj","mesa"],"objectCells":[14,18,45,40,8,31,25,41,35,5],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena"],"solution":[16,42,8,31,41,26,4],"killer":2,"rules":[[],[["nearType","reloj"]],[["onlySeat","silla"]],[["onlySeat","banco"]],[["nearType","mesa"],["onlySeat","cama"]],[["room",3]],[["room",1],["nearType","mesa"],["wall",0]]]},{"title":"El mensaje oculto · El club de ajedrez","size":7,"rooms":[0,0,0,0,1,1,1,0,0,0,0,1,1,1,2,2,2,2,3,3,3,2,2,2,2,3,3,3,2,2,2,2,3,3,3,2,2,2,2,3,3,3,2,2,2,2,3,3,3],"roomNames":["Sala de torneo","Bar","Archivo","Recepción"],"objects":["tablero","mostrador","librero","reloj","silla","banco","silla","reloj","lámpara","caja","mesa"],"objectCells":[8,5,31,39,9,47,6,40,35,18,22],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena"],"solution":[3,41,47,28,25,9,15],"killer":5,"rules":[[],[["nearType","reloj"]],[["nearType","reloj"],["onlySeat","banco"]],[["nearType","lámpara"]],[["nearType","caja"]],[["room",0],["nearType","tablero"]],[["nearType","mesa"]]]},{"title":"La puerta cerrada · El faro apagado","size":7,"rooms":[0,0,1,1,1,1,1,0,0,1,1,1,1,1,0,2,2,1,1,1,1,2,2,3,3,3,3,3,2,2,3,3,3,3,3,2,2,3,3,3,3,3,2,2,3,3,3,3,3],"roomNames":["Taller","Almacén","Sala de control","Mirador"],"objects":["caja","radio","lámpara","banco","banco","silla","mesa","mesa","lámpara"],"objectCells":[8,11,21,37,6,39,7,36,24],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena"],"solution":[12,14,43,6,31,23,39],"killer":3,"rules":[[],[["aloneRoom",0]],[["aloneRoom",2]],[["onlySeat","banco"]],[["room",3],["nearType","lámpara"]],[["room",3],["nearType","lámpara"],["wall",0]],[["onlySeat","silla"]]]},{"title":"El sobre sellado · La mansión del lago","size":8,"rooms":[0,0,0,0,1,1,1,1,0,0,0,0,1,1,1,1,0,0,0,0,1,1,1,1,2,2,2,0,3,3,3,3,2,2,2,2,3,3,3,3,2,2,2,2,3,3,3,3,2,2,2,2,3,3,3,3,2,2,2,2,3,3,3,3],"roomNames":["Salón","Dormitorio","Cocina","Invernadero"],"objects":["chimenea","escritorio","mesa","maceta","silla","banco","silla","cama","maceta","maceta"],"objectCells":[27,4,50,62,41,51,9,7,21,31],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena","Fernanda"],"solution":[37,7,51,58,20,30,41,8],"killer":5,"rules":[[],[["onlySeat","cama"]],[["nearType","mesa"],["onlySeat","banco"]],[["room",2],["nearType","mesa"]],[["room",1]],[["room",3],["nearType","maceta"]],[["room",2],["onlySeat","silla"]],[["nearType","silla"]]]},{"title":"La sombra en el pasillo · El último concierto","size":8,"rooms":[0,0,0,0,0,1,1,1,0,0,0,0,0,1,1,1,0,0,0,0,0,1,1,1,2,2,2,2,2,3,3,3,2,2,2,2,2,3,3,3,2,2,2,2,2,3,3,3,2,2,2,2,2,3,3,3,2,2,2,2,2,3,3,3],"roomNames":["Escenario","Bodega","Camerino","Vestíbulo"],"objects":["piano","altavoz","espejo","maleta","silla","banco","silla","reloj","mesa","sofá","sillón","sillón","sillón","sofá"],"objectCells":[11,23,40,53,41,15,38,3,57,30,19,4,58,48],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena","Fernanda"],"solution":[37,4,48,19,58,30,15,41],"killer":5,"rules":[[],[["room",0]],[["seat","sofá"]],[["room",0],["nearType","piano"]],[["nearType","mesa"]],[["nearType","silla"],["seat","sofá"]],[["nearType","altavoz"],["onlySeat","banco"]],[["nearType","espejo"],["onlySeat","silla"]]]},{"title":"El registro borrado · El secreto de la editorial","size":8,"rooms":[0,0,0,0,1,1,1,1,0,0,0,0,1,1,1,1,0,0,0,0,1,1,1,1,0,0,0,2,2,1,1,1,2,2,2,2,3,3,3,3,2,2,2,2,3,3,3,3,2,2,2,2,3,3,3,3,2,2,2,2,3,3,3,3],"roomNames":["Redacción","Archivo","Sala de juntas","Recepción"],"objects":["librero","impresora","mesa","sofá","sofá","silla","caja","reloj","lámpara","maceta","mesa","sillón","banco","sofá","banco"],"objectCells":[24,5,57,52,25,45,31,37,8,22,59,0,36,14,51],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena","Fernanda"],"solution":[58,45,23,36,0,14,25,51],"killer":7,"rules":[[],[["nearType","reloj"],["onlySeat","silla"]],[["nearType","caja"]],[["nearType","reloj"]],[["nearType","lámpara"],["onlySeat","sillón"]],[["room",1],["nearType","maceta"]],[["nearType","librero"]],[["seat","banco"]]]},{"title":"La última cita · Medianoche en el puerto","size":8,"rooms":[0,0,0,1,1,1,1,1,0,0,0,1,1,1,1,1,0,0,0,1,1,1,1,1,2,2,0,3,3,3,3,3,2,2,2,3,3,3,3,3,2,2,2,3,3,3,3,3,2,2,2,3,3,3,3,3,2,2,2,3,3,3,3,3],"roomNames":["Oficina","Muelle","Almacén","Sala de control"],"objects":["radio","caja","escritorio","carrito","silla","banco","silla","caja","maceta","maceta","mesa","maceta"],"objectCells":[2,20,40,53,13,34,11,61,59,17,47,24],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena","Fernanda"],"solution":[7,60,51,16,13,46,25,34],"killer":4,"rules":[[],[["nearType","caja"],["nearType","maceta"]],[["room",3],["nearType","maceta"]],[["aloneRoom",0],["nearType","maceta"]],[["onlySeat","silla"]],[["room",3]],[["room",2],["nearType","maceta"]],[["onlySeat","banco"]]]},{"title":"El brindis de medianoche","size":8,"rooms":[0,0,0,0,1,2,2,2,0,0,0,0,1,1,2,2,3,0,0,1,1,1,1,2,3,3,0,4,1,1,5,5,3,3,4,4,4,5,5,5,3,6,4,4,4,5,5,7,6,6,6,4,4,7,7,7,6,6,6,4,4,7,7,7],"roomNames":["Invernadero","Patio","Mirador","Jardín","Paseo","Terraza","Plaza","Pradera"],"objects":["maceta","banco","estatua","mesa","lámpara","banco","maceta","mesa","estatua","banco","maceta","carrito","mesa","lámpara","maceta","banco","silla","banco","silla","mesa","reloj","sofá","sillón","banco","banco","banco"],"objectCells":[57,28,42,43,22,44,9,46,31,26,23,25,3,60,37,54,45,36,30,35,15,27,55,14,56,17],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena","Fernanda"],"solution":[2,27,45,36,55,14,17,56],"killer":6,"story":"Una recepción privada terminó con una muerte inexplicable. Reconstruye dónde estaba cada invitado cuando se apagaron las luces.","rules":[[],[["room",4],["nearType","mesa"]],[["aloneRoom",5]],[["room",4],["nearType","banco"]],[["nearType","banco"],["onlySeat","sillón"]],[["aloneRoom",2],["nearType","reloj"]],[["seat","banco"]],[["aloneRoom",6],["nearType","maceta"],["seat","banco"]]]},{"title":"El museo de las sombras","size":9,"rooms":[0,0,0,0,1,1,1,2,2,0,0,0,0,1,1,1,2,2,0,0,0,0,1,1,1,2,2,0,0,3,3,1,1,5,2,2,0,0,3,3,4,5,5,5,2,0,0,3,4,4,4,5,5,2,6,6,6,4,4,4,5,5,2,6,6,6,6,4,7,7,7,7,6,6,6,6,6,7,7,7,7],"roomNames":["Galería","Archivo","Vestíbulo","Taller de restauración","Patio","Exposición","Sala privada","Oficina"],"objects":["estatua","vitrina","cuadro","banco","librero","escritorio","lámpara","reloj","estatua","vitrina","cuadro","maceta","caja","armario","sofá","espejo","banco","cuadro","vitrina","lámpara","banco","silla","lámpara"],"objectCells":[24,48,39,79,14,35,64,58,73,0,46,66,29,54,6,76,20,9,43,3,45,80,49],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena","Fernanda","Hugo"],"solution":[1,57,65,23,80,40,34,45,15],"killer":7,"story":"La inauguración acabó antes de lo previsto. Los invitados dejaron versiones distintas de sus movimientos.","rules":[[],[["room",4]],[["aloneRoom",6],["nearType","maceta"]],[["nearType","estatua"]],[["nearType","banco"],["onlySeat","silla"]],[["room",4],["nearType","lámpara"]],[["aloneRoom",2],["nearType","escritorio"]],[["onlySeat","banco"]],[["nearType","estatua"],["wall",0]]]},{"title":"La herencia del invernadero","size":10,"rooms":[0,0,0,0,0,1,2,2,2,2,0,0,0,0,0,1,1,2,2,2,0,0,0,0,1,1,1,1,2,2,3,0,0,0,1,1,1,5,5,5,3,3,0,0,1,1,5,5,5,5,3,3,3,4,4,4,4,5,5,5,3,3,3,4,4,4,4,4,5,7,3,3,3,4,4,4,4,4,7,7,6,6,6,6,4,4,4,7,7,7,6,6,6,6,4,4,4,7,7,7],"roomNames":["Biblioteca","Salón","Estudio","Cocina","Invernadero","Terraza","Comedor","Patio"],"objects":["librero","chimenea","mesa","horno","maceta","banco","reloj","escritorio","sillón","sofá","estatua","cuadro","maceta","mesa","carrito","banco","armario","lámpara","maceta","espejo","baúl","estatua","mesa","banco","banco","silla","maceta","sillón","sofá","banco","sillón","silla"],"objectCells":[46,32,20,95,84,23,61,21,33,25,59,17,15,58,87,67,69,89,5,75,3,38,53,63,79,57,40,22,30,96,43,65],"names":["Víctima","Alma","Beatriz","Bruno","Carmen","Diana","Elena","Fernanda","Hugo","Iván"],"solution":[88,57,96,79,30,11,65,22,4,43],"killer":3,"story":"Durante la lectura del testamento, una tormenta dejó la mansión incomunicada. Nadie admite haber estado con la víctima.","rules":[[],[["aloneRoom",5]],[["nearType","horno"]],[["nearType","armario"]],[["room",3],["nearType","maceta"],["onlySeat","sofá"]],[["room",0],["nearType","escritorio"]],[["nearType","espejo"],["seat","silla"]],[["nearType","banco"],["seat","sillón"]],[["room",0]],[["nearType","sillón"]]]}]
''';

final List<Map<String, dynamic>> _coartadaBaseData =
    (jsonDecode(_caseJson) as List)
        .map((c) => Map<String, dynamic>.from(c as Map))
        .toList(growable: false);

const List<bool> _femaleSpriteSlots = <bool>[
  false,
  true,
  true,
  false,
  true,
  true,
  true,
  true,
  false,
  false,
  true,
];

const List<String> _femaleNames = <String>[
  'Alma',
  'Ana',
  'Alicia',
  'Amelia',
  'Beatriz',
  'Camila',
  'Clara',
  'Daniela',
  'Diana',
  'Elena',
  'Eva',
  'Fernanda',
  'Gabriela',
  'Inés',
  'Julia',
  'Laura',
  'Lucía',
  'Marina',
  'Natalia',
  'Paula',
  'Sofía',
  'Valeria',
];

const List<String> _maleNames = <String>[
  'Bruno',
  'Daniel',
  'Diego',
  'Emilio',
  'Felipe',
  'Gabriel',
  'Hugo',
  'Iván',
  'Javier',
  'Leo',
  'Manuel',
  'Mateo',
  'Nicolás',
  'Pablo',
  'Rafael',
  'Samuel',
];

int _lcgStep(int state) => (state * 1103515245 + 12345) & 0x7fffffff;

List<int> _suspectPermutation(int size, int seed) {
  final suspects = <int>[for (var i = 1; i < size; i++) i];
  var state = (seed + size * 7919) & 0x7fffffff;
  for (var i = suspects.length - 1; i > 0; i--) {
    state = _lcgStep(state);
    final j = state % (i + 1);
    final tmp = suspects[i];
    suspects[i] = suspects[j];
    suspects[j] = tmp;
  }
  return <int>[0, ...suspects];
}

List<String> _infiniteNames(int size, int seed) {
  final names = <String>['Víctima'];
  final used = <String>{'Víctima'};
  var femaleState = (seed * 9173 + 19) & 0x7fffffff;
  var maleState = (seed * 3257 + 11) & 0x7fffffff;
  for (var i = 1; i < size; i++) {
    final pool = _femaleSpriteSlots[i] ? _femaleNames : _maleNames;
    var state = _femaleSpriteSlots[i] ? femaleState : maleState;
    String pick = pool[state % pool.length];
    while (used.contains(pick)) {
      state = _lcgStep(state);
      pick = pool[state % pool.length];
    }
    used.add(pick);
    names.add(pick);
    if (_femaleSpriteSlots[i]) {
      femaleState = _lcgStep(state);
    } else {
      maleState = _lcgStep(state);
    }
  }
  return names;
}

class CoartadaCase {
  CoartadaCase({
    required this.title,
    required this.story,
    required this.size,
    required this.rooms,
    required this.roomNames,
    required this.objects,
    required this.objectCells,
    required this.names,
    required this.rules,
    required this.solution,
    required this.killer,
    this.infinite = false,
    this.infiniteNumber = 0,
  });

  factory CoartadaCase.fromMap(Map<String, dynamic> data) => CoartadaCase(
    title: data['title'] as String,
    story: data['story'] as String? ?? '',
    size: data['size'] as int,
    rooms: List<int>.from(data['rooms'] as List),
    roomNames: List<String>.from(data['roomNames'] as List),
    objects: List<String>.from(data['objects'] as List),
    objectCells: List<int>.from(data['objectCells'] as List),
    names: List<String>.from(data['names'] as List),
    rules: (data['rules'] as List)
        .map(
          (list) => (list as List)
              .map((raw) => (raw[0] as String, raw[1] as Object))
              .toList(),
        )
        .toList(),
    solution: List<int>.from(data['solution'] as List),
    killer: data['killer'] as int,
  );

  static const seatTypes = <String>{'silla', 'banco', 'sofá', 'sillón', 'cama'};
  final String title, story;
  final int size, killer;
  final List<int> rooms, objectCells, solution;
  final List<String> roomNames, objects, names;
  final List<List<(String, Object)>> rules;
  final bool infinite;
  final int infiniteNumber;

  int get victim => 0;
  String get victimStatement => 'Yo estaba a solas con mi asesino.';
  String roomNameAtCell(int cell) => roomNames[rooms[cell]];
  String? objectAt(int cell) {
    final index = objectCells.indexOf(cell);
    return index < 0 ? null : objects[index];
  }

  bool isSeat(int cell) => seatTypes.contains(objectAt(cell));
  bool canOccupy(int cell) =>
      cell >= 0 &&
      cell < size * size &&
      (objectAt(cell) == null || isSeat(cell));
  bool sameLine(int a, int b) => a ~/ size == b ~/ size || a % size == b % size;
  bool beside(int a, int b) =>
      rooms[a] == rooms[b] &&
      ((a ~/ size - b ~/ size).abs() + (a % size - b % size).abs() == 1);

  bool besideWall(int cell) {
    final r = cell ~/ size, c = cell % size;
    return r == 0 ||
        c == 0 ||
        r == size - 1 ||
        c == size - 1 ||
        rooms[cell - size] != rooms[cell] ||
        rooms[cell + size] != rooms[cell] ||
        rooms[cell - 1] != rooms[cell] ||
        rooms[cell + 1] != rooms[cell];
  }

  bool matches(int cell, (String, Object) rule) {
    final (type, value) = rule;
    switch (type) {
      case 'room':
      case 'aloneRoom':
        return rooms[cell] == value;
      case 'seat':
      case 'onlySeat':
        return isSeat(cell) && objectAt(cell) == value;
      case 'floor':
        return objectAt(cell) == null;
      case 'wall':
        return besideWall(cell);
      case 'nearType':
        return List.generate(objects.length, (i) => i).any(
          (i) => objects[i] == value && beside(cell, objectCells[i]),
        );
      default:
        throw StateError('Regla desconocida: $type');
    }
  }

  bool _allowsOther(int person, int otherCell) {
    for (final (kind, value) in rules[person]) {
      if (kind == 'aloneRoom' && rooms[otherCell] == value) return false;
      if (kind == 'onlySeat' && objectAt(otherCell) == value) return false;
    }
    return true;
  }

  bool compatible(int person, int cell, int other, int otherCell) =>
      !sameLine(cell, otherCell) &&
      _allowsOther(person, otherCell) && _allowsOther(other, cell);

  List<int> candidatesFor(int person, List<int> positions) => domains[person]
      .where((cell) {
        for (var other = 0; other < size; other++) {
          if (other == person || positions[other] < 0) continue;
          if (!compatible(person, cell, other, positions[other])) return false;
        }
        return true;
      }).toList(growable: false);

  String _withArticle(String object) {
    switch (object) {
      case 'silla':
        return 'una silla';
      case 'mesa':
        return 'una mesa';
      case 'lámpara':
        return 'una lámpara';
      case 'maceta':
        return 'una maceta';
      case 'estatua':
        return 'una estatua';
      case 'vitrina':
        return 'una vitrina';
      case 'maleta':
        return 'una maleta';
      case 'caja':
        return 'una caja';
      case 'radio':
        return 'una radio';
      case 'chimenea':
        return 'una chimenea';
      case 'impresora':
        return 'una impresora';
      case 'cama':
        return 'una cama';
      case 'sofá':
        return 'un sofá';
      case 'sillón':
        return 'un sillón';
      case 'banco':
        return 'un banco';
      case 'carrito':
        return 'un carrito';
      case 'espejo':
        return 'un espejo';
      case 'horno':
        return 'un horno';
      case 'monitor':
        return 'un monitor';
      case 'armario':
        return 'un armario';
      case 'escritorio':
        return 'un escritorio';
      case 'cuadro':
        return 'un cuadro';
      case 'mostrador':
        return 'un mostrador';
      case 'reloj':
        return 'un reloj';
      case 'librero':
        return 'un librero';
      case 'microscopio':
        return 'un microscopio';
      case 'telón':
        return 'un telón';
      case 'piano':
        return 'un piano';
      case 'tablero':
        return 'un tablero';
      case 'baúl':
        return 'un baúl';
      case 'proyector':
        return 'un proyector';
      case 'altavoz':
        return 'un altavoz';
      default:
        return object;
    }
  }

  String _roomPhrase(int room) {
    final name = roomNames[room].toLowerCase();
    if (name.startsWith('habitación') || name.startsWith('sala ')) return 'la $name';
    const feminine = {'recepción', 'cabina', 'galería', 'cocina', 'biblioteca',
      'terraza', 'cafetería', 'bodega', 'sala de juntas', 'redacción', 'oficina',
      'sala privada', 'exposición', 'restauración', 'plaza', 'pradera'};
    return '${feminine.contains(name) ? 'la' : 'el'} $name';
  }

  String describe((String, Object) rule) {
    final (type, value) = rule;
    switch (type) {
      case 'room':
        return 'Estaba en ${_roomPhrase(value as int)}.';
      case 'aloneRoom':
        return 'Era la única persona en ${_roomPhrase(value as int)}.';
      case 'seat':
        return 'Estaba sobre ${_withArticle(value as String)}.';
      case 'onlySeat':
        return 'Era la única persona sobre ${_withArticle(value as String)} en todo el lugar.';
      case 'floor':
        return 'Estaba de pie, sin ocupar ningún mueble.';
      case 'wall':
        return 'Estaba junto a una pared.';
      case 'nearType':
        return 'Estaba junto a ${_withArticle(value as String)}.';
      default:
        throw StateError('Regla desconocida: $type');
    }
  }

  String _statement(List<(String, Object)> person) {
    String? location, occupation;
    final nearby = <String>[];
    var wall = false;
    for (final (kind, value) in person) {
      switch (kind) {
        case 'room':
          location = 'Estaba en ${_roomPhrase(value as int)}';
          break;
        case 'aloneRoom':
          location = 'Era la única persona en ${_roomPhrase(value as int)}';
          break;
        case 'seat':
          occupation = value == 'cama' ? 'estaba sobre una cama' : 'estaba sobre ${_withArticle(value as String)}';
          break;
        case 'onlySeat':
          occupation = 'era la única persona sobre ${_withArticle(value as String)} en todo el lugar';
          break;
        case 'floor':
          occupation = 'estaba de pie';
          break;
        case 'nearType':
          nearby.add(_withArticle(value as String));
          break;
        case 'wall':
          wall = true;
          break;
      }
    }
    if (wall) nearby.add('una pared');
    final near = nearby.isEmpty ? '' : nearby.length == 1 ? nearby.single : '${nearby.take(nearby.length - 1).join(', ')} y ${nearby.last}';
    final parts = <String>[
      if (location != null) location,
      if (occupation != null) occupation,
    ];
    if (near.isNotEmpty) {
      if (parts.isEmpty) {
        parts.add('estaba junto a $near');
      } else if (occupation?.startsWith('era la única') == true) {
        parts.add('también estaba junto a $near');
      } else {
        parts[parts.length - 1] += ', junto a $near';
      }
    }
    final text = parts.join('. ');
    return text.split('. ').map((part) => '${part[0].toUpperCase()}${part.substring(1)}').join('. ') + '.';
  }

  late final List<String> clues = <String>[
    victimStatement,
    for (final person in rules.skip(1)) _statement(person),
  ];

  late final List<List<int>> domains = <List<int>>[
    for (final person in rules)
      <int>[
        for (var cell = 0; cell < size * size; cell++)
          if (canOccupy(cell) && person.every((rule) => matches(cell, rule)))
            cell,
      ],
  ];

  String coordinateOf(int cell) =>
      '${String.fromCharCode(65 + cell % size)}${cell ~/ size + 1}';

  CoartadaHint? nextHint(List<int> positions) {
    if (positions.length != size) return null;

    final suspectsReady = positions.skip(1).every((cell) => cell >= 0);
    final order = <int>[
      for (var person = 1; person < size; person++) person,
      if (suspectsReady) victim,
    ];

    for (final person in order) {
      final placed = positions[person];
      if (placed >= 0 && domains[person].contains(placed)) continue;
      if (placed < 0) continue;
      final target = solution[person];
      return CoartadaHint(
        person: person,
        cell: target,
        explanation:
            'La ficha en ${coordinateOf(placed)} contradice la declaración. '
            '${person == victim ? victimStatement : clues[person]} '
            'Al rehacer esa deducción, la casilla compatible es ${coordinateOf(target)}.',
      );
    }

    for (final person in order) {
      if (positions[person] >= 0) continue;
      final candidates = candidatesFor(person, positions);
      if (candidates.length != 1) continue;
      final target = candidates.single;
      final reason = person == victim
          ? 'Ya sólo queda una fila y una columna libres. '
                'La víctima debe ir en ${coordinateOf(target)}; después, la habitación que comparta a solas revela al culpable.'
          : '${clues[person]} Al combinar las declaraciones con las filas y columnas ocupadas, sólo queda ${coordinateOf(target)}.';
      return CoartadaHint(person: person, cell: target, explanation: reason);
    }

    // Una ficha puede cumplir su pista individual y aun bloquear la solución
    // global. La solución única validada permite señalar dónde revisar sin
    // inventar una pista adicional.
    for (final person in order) {
      if (positions[person] >= 0 && positions[person] != solution[person]) {
        return CoartadaHint(
          person: person,
          cell: solution[person],
          explanation:
              'La cuadrícula llegó a una contradicción. Revisa a ${names[person]}: '
              '${person == victim ? victimStatement : clues[person]} '
              'La colocación que mantiene todas las filas, columnas y declaraciones compatibles es ${coordinateOf(solution[person])}.',
        );
      }
    }
    return null;
  }

  int? murdererOf(List<int> positions) {
    if (positions.length != size || positions.any((p) => !canOccupy(p)))
      return null;
    final room = rooms[positions[victim]];
    final others = <int>[
      for (var i = 1; i < size; i++)
        if (rooms[positions[i]] == room) i,
    ];
    return others.length == 1 ? others.single : null;
  }

  bool isSolved(List<int> positions) {
    if (positions.length != size || positions.any((p) => !canOccupy(p)))
      return false;
    if (positions.map((p) => p ~/ size).toSet().length != size ||
        positions.map((p) => p % size).toSet().length != size) {
      return false;
    }
    for (var i = 0; i < size; i++) {
      if (!domains[i].contains(positions[i])) return false;
      for (var j = 0; j < i; j++) {
        if (!compatible(i, positions[i], j, positions[j])) return false;
      }
    }
    return murdererOf(positions) != null;
  }

  int countSolutions({int limit = 2}) {
    var count = 0;
    final positions = List<int>.filled(size, -1);
    void visit() {
      if (count >= limit) return;
      var next = -1;
      List<int> options = <int>[];
      for (var i = 0; i < size; i++) {
        if (positions[i] != -1) continue;
        final candidates = candidatesFor(i, positions);
        if (next == -1 || candidates.length < options.length) {
          next = i;
          options = candidates;
        }
      }
      if (next == -1) {
        if (isSolved(positions)) count++;
        return;
      }
      for (final p in options) {
        positions[next] = p;
        visit();
        positions[next] = -1;
        if (count >= limit) return;
      }
    }

    visit();
    return count;
  }
}

class CoartadaHint {
  const CoartadaHint({
    required this.person,
    required this.cell,
    required this.explanation,
  });

  final int person;
  final int cell;
  final String explanation;
}

const coartadaClassicCount = 24;
final coartadaCases = List<CoartadaCase>.unmodifiable(
  _coartadaBaseData.map(CoartadaCase.fromMap),
);

int get coartadaInfiniteStartIndex => coartadaCases.length;

CoartadaCase coartadaInfiniteCase(int infiniteNumber) {
  final safeNumber = infiniteNumber <= 0 ? 1 : infiniteNumber;
  final base = coartadaCases[(safeNumber - 1) % coartadaCases.length];
  final order = _suspectPermutation(base.size, safeNumber);
  final inverse = <int, int>{
    for (var i = 0; i < order.length; i++) order[i]: i,
  };
  final names = _infiniteNames(base.size, safeNumber);
  int transform(int cell) {
    final n = base.size;
    var row = cell ~/ n;
    var col = cell % n;
    final variant = ((safeNumber - 1) ~/ coartadaCases.length + safeNumber) % 8;
    if (variant >= 4) col = n - 1 - col;
    for (var i = 0; i < variant % 4; i++) {
      final oldRow = row;
      row = col;
      col = n - 1 - oldRow;
    }
    return row * n + col;
  }
  final rooms = List<int>.filled(base.rooms.length, 0);
  for (var i = 0; i < rooms.length; i++) {
    rooms[transform(i)] = base.rooms[i];
  }
  return CoartadaCase(
    title: 'Caso infinito #$safeNumber · ${base.title}',
    story: base.story.isEmpty ? 'Las declaraciones de los presentes son la clave del expediente.' : base.story,
    size: base.size,
    rooms: rooms,
    roomNames: List<String>.from(base.roomNames),
    objects: List<String>.from(base.objects),
    objectCells: base.objectCells.map(transform).toList(),
    names: names,
    rules: <List<(String, Object)>>[
      <(String, Object)>[],
      for (var i = 1; i < base.size; i++)
        List<(String, Object)>.from(base.rules[order[i]]),
    ],
    solution: <int>[
      transform(base.solution[0]),
      for (var i = 1; i < base.size; i++) transform(base.solution[order[i]]),
    ],
    killer: inverse[base.killer]!,
    infinite: true,
    infiniteNumber: safeNumber,
  );
}

CoartadaCase coartadaCaseAt(int index) {
  if (index < coartadaCases.length) return coartadaCases[index];
  return coartadaInfiniteCase(index - coartadaCases.length + 1);
}
