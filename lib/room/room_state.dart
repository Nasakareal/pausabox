import 'dart:math' as math;
import 'room_achievements.dart';

class RoomCell {
  const RoomCell(this.x, this.y);
  final int x, y;
  @override
  bool operator ==(Object other) =>
      other is RoomCell && x == other.x && y == other.y;
  @override
  int get hashCode => Object.hash(x, y);
  List<int> toJson() => [x, y];
  static RoomCell fromJson(List<dynamic> value) =>
      RoomCell(value[0] as int, value[1] as int);
}

class RoomProduct {
  const RoomProduct(
    this.id,
    this.name,
    this.description,
    this.price, {
    this.long = false,
    this.category = "Muebles",
    this.walkable = false,
  });
  final String id, name, description;
  final int price;
  final bool long, walkable;
  final String category;
}

const roomCatalog = <RoomProduct>[
  RoomProduct(
    'plant',
    'Planta de interior',
    'Un poco de vida.',
    65,
    category: 'Plantas',
  ),
  RoomProduct(
    'rug',
    'Tapete tejido',
    'Color para tu suelo.',
    90,
    category: 'Decoración',
    walkable: true,
  ),
  RoomProduct(
    'lamp',
    'Lámpara de pie',
    'Luz cálida para las noches.',
    120,
    category: 'Iluminación',
  ),
  RoomProduct(
    'shelf',
    'Librero',
    'Libros y recuerdos.',
    160,
    category: 'Almacenamiento',
  ),
  RoomProduct(
    'crate',
    'Caja retro',
    'Un sitio para tus colecciones.',
    75,
    category: 'Decoración',
  ),
  RoomProduct(
    'chair',
    'Sillón individual',
    'Un descanso merecido.',
    200,
    category: 'Sillas y sofás',
  ),
  RoomProduct(
    'tv',
    'Televisión retro',
    'La pequeña pantalla.',
    300,
    category: 'Tecnología',
  ),
  RoomProduct(
    'sofa',
    'Sofá de dos plazas',
    'Para una sala acogedora.',
    420,
    long: true,
    category: 'Sillas y sofás',
  ),
  RoomProduct(
    'bed',
    'Cama sencilla',
    'Un lugar para descansar.',
    180,
    long: true,
    category: 'Dormitorio',
  ),
  RoomProduct(
    'arcade',
    'Máquina recreativa',
    'Acceso adicional a tus juegos.',
    650,
    category: 'Tecnología',
  ),
  RoomProduct(
    'aquarium',
    'Acuario',
    'Un rincón azul.',
    480,
    category: 'Decoración',
  ),
  RoomProduct(
    'trophy',
    'Trofeo dorado',
    'Una pieza de colección.',
    950,
    category: 'Decoración',
  ),
  RoomProduct(
    'desk',
    'Escritorio',
    'Una estación de trabajo.',
    140,
    category: 'Mesas y escritorios',
  ),
  RoomProduct(
    'fridge',
    'Refrigerador',
    'Para tu cocina.',
    220,
    category: 'Cocina',
  ),
  RoomProduct(
    'stove',
    'Estufa',
    'Cocina tus platillos favoritos.',
    260,
    category: 'Cocina',
  ),
  RoomProduct(
    'table',
    'Mesa de centro',
    'Para una sala de estar.',
    110,
    category: 'Mesas y escritorios',
  ),
  RoomProduct(
    'wardrobe',
    'Armario',
    'Guarda tus pertenencias.',
    250,
    category: 'Almacenamiento',
  ),
  RoomProduct(
    'speaker',
    'Bocina retro',
    'Un rincón musical.',
    170,
    category: 'Tecnología',
  ),
  RoomProduct(
    'computer',
    'Computadora CRT',
    'Tu puerta a PausaBox.',
    0,
    category: 'Tecnología',
  ),
  RoomProduct(
    'cactus',
    'Cactus',
    'Personaliza tu refugio.',
    55,
    category: 'Plantas',
  ),
  RoomProduct(
    'sunflower',
    'Girasol',
    'Personaliza tu refugio.',
    85,
    category: 'Plantas',
  ),
  RoomProduct(
    'plant_dark',
    'Planta tropical',
    'Personaliza tu refugio.',
    100,
    category: 'Plantas',
  ),
  RoomProduct(
    'purple_flower',
    'Flor violeta',
    'Personaliza tu refugio.',
    75,
    category: 'Plantas',
  ),
  RoomProduct(
    'rose',
    'Rosal',
    'Personaliza tu refugio.',
    110,
    category: 'Plantas',
  ),
  RoomProduct(
    'rug_red',
    'Tapete rojo',
    'Personaliza tu refugio.',
    100,
    category: 'Decoración',
    walkable: true,
  ),
  RoomProduct(
    'rug_yellow',
    'Tapete dorado',
    'Personaliza tu refugio.',
    125,
    category: 'Decoración',
    walkable: true,
  ),
  RoomProduct(
    'gaming_chair',
    'Silla gamer',
    'Personaliza tu refugio.',
    320,
    category: 'Sillas y sofás',
  ),
  RoomProduct(
    'office_chair',
    'Silla de oficina',
    'Personaliza tu refugio.',
    135,
    category: 'Sillas y sofás',
  ),
  RoomProduct(
    'wood_chair',
    'Silla de madera',
    'Personaliza tu refugio.',
    95,
    category: 'Sillas y sofás',
  ),
  RoomProduct(
    'sofa_gold',
    'Sofá amarillo',
    'Personaliza tu refugio.',
    460,
    category: 'Sillas y sofás',
    long: true,
  ),
  RoomProduct(
    'sofa_teal',
    'Sofá turquesa',
    'Personaliza tu refugio.',
    440,
    category: 'Sillas y sofás',
    long: true,
  ),
  RoomProduct(
    'red_sofa',
    'Sofá rojo',
    'Personaliza tu refugio.',
    390,
    category: 'Sillas y sofás',
    long: true,
  ),
  RoomProduct(
    'bed_blue',
    'Cama azul',
    'Personaliza tu refugio.',
    210,
    category: 'Dormitorio',
    long: true,
  ),
  RoomProduct(
    'bed_green',
    'Cama verde',
    'Personaliza tu refugio.',
    210,
    category: 'Dormitorio',
    long: true,
  ),
  RoomProduct(
    'bed_red',
    'Cama roja',
    'Personaliza tu refugio.',
    210,
    category: 'Dormitorio',
    long: true,
  ),
  RoomProduct(
    'nightstand',
    'Buró de madera',
    'Personaliza tu refugio.',
    100,
    category: 'Dormitorio',
  ),
  RoomProduct(
    'round_table',
    'Mesa redonda',
    'Personaliza tu refugio.',
    145,
    category: 'Mesas y escritorios',
  ),
  RoomProduct(
    'coffee_table',
    'Mesa baja',
    'Personaliza tu refugio.',
    150,
    category: 'Mesas y escritorios',
  ),
  RoomProduct(
    'studio_desk',
    'Escritorio moderno',
    'Personaliza tu refugio.',
    230,
    category: 'Mesas y escritorios',
  ),
  RoomProduct(
    'dresser',
    'Cómoda retro',
    'Personaliza tu refugio.',
    170,
    category: 'Almacenamiento',
  ),
  RoomProduct(
    'coffee_machine',
    'Cafetera roja',
    'Personaliza tu refugio.',
    135,
    category: 'Cocina',
  ),
  RoomProduct(
    'washer',
    'Lavadora',
    'Personaliza tu refugio.',
    275,
    category: 'Cocina',
  ),
  RoomProduct(
    'toaster',
    'Tostadora',
    'Personaliza tu refugio.',
    90,
    category: 'Cocina',
  ),
  RoomProduct(
    'robot',
    'Robot de limpieza',
    'Personaliza tu refugio.',
    300,
    category: 'Tecnología',
  ),
  RoomProduct(
    'console_retro',
    'Consola clásica',
    'Personaliza tu refugio.',
    180,
    category: 'Consolas',
  ),
  RoomProduct(
    'console_modern',
    'Consola moderna',
    'Personaliza tu refugio.',
    450,
    category: 'Consolas',
  ),
  RoomProduct(
    'console_handheld',
    'Consola portátil',
    'Personaliza tu refugio.',
    270,
    category: 'Consolas',
  ),
  RoomProduct(
    'gift',
    'Regalo sorpresa',
    'Personaliza tu refugio.',
    60,
    category: 'Decoración',
  ),
  RoomProduct(
    'lamp_green',
    'Lámpara verde',
    'Personaliza tu refugio.',
    90,
    category: 'Iluminación',
  ),
  RoomProduct(
    'lamp_orange',
    'Lámpara naranja',
    'Personaliza tu refugio.',
    90,
    category: 'Iluminación',
  ),
  RoomProduct(
    'floor_lamp',
    'Lámpara vintage',
    'Personaliza tu refugio.',
    120,
    category: 'Iluminación',
  ),
  RoomProduct(
    'stool',
    'Banco de cocina',
    'Personaliza tu refugio.',
    75,
    category: 'Cocina',
  ),
  RoomProduct(
    'box_white',
    'Caja blanca',
    'Personaliza tu refugio.',
    65,
    category: 'Decoración',
  ),
  RoomProduct(
    'piano',
    'Piano de cola',
    'Personaliza tu refugio.',
    720,
    category: 'Tecnología',
    long: true,
  ),
  RoomProduct(
    'keyboard',
    'Teclado musical',
    'Personaliza tu refugio.',
    280,
    category: 'Tecnología',
  ),
  RoomProduct(
    'th_049',
    'Colchón sencillo',
    'Colección dormitorio.',
    100,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_050',
    'Cama desarreglada roja',
    'Colección dormitorio.',
    145,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_051',
    'Cama con cobija roja',
    'Colección dormitorio.',
    160,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_056',
    'Cama multicolor',
    'Colección dormitorio.',
    310,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_057',
    'Cama clásica de cuadros',
    'Colección dormitorio.',
    260,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_059',
    'Cama rústica',
    'Colección dormitorio.',
    250,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_060',
    'Cama de barrotes naranja',
    'Colección dormitorio.',
    245,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_061',
    'Cama de barrotes roja',
    'Colección dormitorio.',
    245,
    category: 'Dormitorio',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_253',
    'Armario japonés',
    'Colección dormitorio.',
    330,
    category: 'Dormitorio',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_582',
    'Casillero metálico',
    'Colección dormitorio.',
    200,
    category: 'Dormitorio',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_108',
    'Silla de comedor',
    'Colección sillas y sofás.',
    105,
    category: 'Sillas y sofás',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_112',
    'Silla escolar azul',
    'Colección sillas y sofás.',
    95,
    category: 'Sillas y sofás',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_116',
    'Silla elegante roja',
    'Colección sillas y sofás.',
    150,
    category: 'Sillas y sofás',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_120',
    'Silla de jardín',
    'Colección sillas y sofás.',
    70,
    category: 'Sillas y sofás',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_124',
    'Silla violeta',
    'Colección sillas y sofás.',
    80,
    category: 'Sillas y sofás',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_130',
    'Silla ejecutiva',
    'Colección sillas y sofás.',
    230,
    category: 'Sillas y sofás',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_679',
    'Butaca modular turquesa',
    'Colección sillas y sofás.',
    185,
    category: 'Sillas y sofás',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_285',
    'Cojín japonés',
    'Accesorio de suelo.',
    65,
    category: 'Sillas y sofás',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_224',
    'Mesa con patas metálicas',
    'Colección mesas y escritorios.',
    160,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_226',
    'Escritorio ejecutivo',
    'Colección mesas y escritorios.',
    360,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_230',
    'Escritorio con archivador',
    'Colección mesas y escritorios.',
    285,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_287',
    'Mesa baja japonesa',
    'Colección mesas y escritorios.',
    210,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_700',
    'Mesa de dibujo',
    'Colección mesas y escritorios.',
    240,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_701',
    'Mesa rústica',
    'Colección mesas y escritorios.',
    175,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_702',
    'Mesa de oficina blanca',
    'Colección mesas y escritorios.',
    180,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_704',
    'Mesa rectangular',
    'Colección mesas y escritorios.',
    160,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_707',
    'Mesa con mantel',
    'Colección mesas y escritorios.',
    225,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_708',
    'Mesa de pasillo',
    'Colección mesas y escritorios.',
    130,
    category: 'Mesas y escritorios',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_145',
    'Monitor curvo',
    'Colección tecnología.',
    220,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_165',
    'Laptop abierta',
    'Colección tecnología.',
    175,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_177',
    'Computadora todo en uno',
    'Colección tecnología.',
    320,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_180',
    'Computadora azul retro',
    'Colección tecnología.',
    210,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_185',
    'Gabinete RGB',
    'Colección tecnología.',
    330,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_194',
    'Gabinete negro',
    'Colección tecnología.',
    180,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_195',
    'Monitor panorámico',
    'Colección tecnología.',
    180,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_198',
    'Monitor vertical',
    'Colección tecnología.',
    210,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_199',
    'Tableta digitalizadora',
    'Colección tecnología.',
    140,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_603',
    'Impresora de escritorio',
    'Colección tecnología.',
    170,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_532',
    'Fotocopiadora negra',
    'Colección tecnología.',
    300,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_551',
    'Fotocopiadora blanca',
    'Colección tecnología.',
    300,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_614',
    'Proyector',
    'Colección tecnología.',
    190,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_618',
    'Pantalla de proyección',
    'Colección tecnología.',
    240,
    category: 'Tecnología',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_640',
    'Teléfono de oficina',
    'Colección tecnología.',
    75,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_471',
    'Servidor compacto',
    'Colección tecnología.',
    280,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_468',
    'Servidor de cristal',
    'Colección tecnología.',
    450,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_455',
    'Microscopio',
    'Colección tecnología.',
    185,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_476',
    'Caja de herramientas',
    'Colección tecnología.',
    110,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_481',
    'Multímetro',
    'Colección tecnología.',
    90,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_482',
    'Soldadora',
    'Colección tecnología.',
    165,
    category: 'Tecnología',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_200',
    'Consola Atari',
    'Colección consolas.',
    180,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_201',
    'Consola Dreamcast',
    'Colección consolas.',
    220,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_202',
    'Portátil clásica',
    'Colección consolas.',
    130,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_203',
    'Portátil plegable',
    'Colección consolas.',
    160,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_204',
    'Consola cúbica morada',
    'Colección consolas.',
    270,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_205',
    'Consola gris de 8 bits',
    'Colección consolas.',
    190,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_206',
    'Consola verde de 8 bits',
    'Colección consolas.',
    200,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_208',
    'Consola de 64 bits',
    'Colección consolas.',
    230,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_210',
    'Portátil azul',
    'Colección consolas.',
    230,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_211',
    'Consola de discos gris',
    'Colección consolas.',
    220,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_212',
    'Consola negra slim',
    'Colección consolas.',
    260,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_213',
    'Consola negra clásica',
    'Colección consolas.',
    260,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_214',
    'Consola negra vertical',
    'Colección consolas.',
    350,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_217',
    'Consola retro negra',
    'Colección consolas.',
    220,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_218',
    'Consola blanca de movimiento',
    'Colección consolas.',
    270,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_219',
    'Consola negra y verde',
    'Colección consolas.',
    280,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_220',
    'Consola blanca 360',
    'Colección consolas.',
    300,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_221',
    'Consola torre negra',
    'Colección consolas.',
    480,
    category: 'Consolas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_305',
    'Lavavajillas',
    'Colección cocina.',
    270,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_319',
    'Refrigerador con imanes',
    'Colección cocina.',
    290,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_342',
    'Gabinete negro con puerta',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_343',
    'Cajonera negra',
    'Colección cocina.',
    165,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_349',
    'Gabinete verde',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_350',
    'Cajonera verde',
    'Colección cocina.',
    165,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_356',
    'Gabinete naranja',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_357',
    'Cajonera naranja',
    'Colección cocina.',
    165,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_363',
    'Gabinete rosa',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_364',
    'Cajonera rosa',
    'Colección cocina.',
    165,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_370',
    'Gabinete rojo',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_371',
    'Cajonera roja',
    'Colección cocina.',
    165,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_377',
    'Gabinete blanco',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_378',
    'Cajonera blanca',
    'Colección cocina.',
    165,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_384',
    'Gabinete de madera',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_385',
    'Cajonera de madera',
    'Colección cocina.',
    165,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_390',
    'Gabinete clásico',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_403',
    'Microondas blanco',
    'Colección cocina.',
    150,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_438',
    'Bote de basura',
    'Colección cocina.',
    65,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_645',
    'Dispensador de agua',
    'Colección cocina.',
    190,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_340',
    'Hervidor eléctrico',
    'Colección cocina.',
    65,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_430',
    'Tetera',
    'Colección cocina.',
    55,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_299',
    'Caja de cereal',
    'Colección cocina.',
    30,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_300',
    'Canasta de ropa',
    'Colección cocina.',
    65,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_407',
    'Taza blanca',
    'Colección cocina.',
    25,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_408',
    'Taza verde',
    'Colección cocina.',
    25,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_409',
    'Taza roja',
    'Colección cocina.',
    25,
    category: 'Cocina',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_001',
    'Bañera blanca',
    'Colección baño.',
    320,
    category: 'Baño',
    long: true,
    walkable: false,
  ),
  RoomProduct(
    'th_010',
    'Tapete de baño',
    'Accesorio de suelo.',
    55,
    category: 'Baño',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_020',
    'Base de ducha',
    'Colección baño.',
    140,
    category: 'Baño',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_032',
    'Inodoro',
    'Colección baño.',
    190,
    category: 'Baño',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_040',
    'Lavabo con cajones',
    'Colección baño.',
    230,
    category: 'Baño',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_043',
    'Gabinete de lavabo',
    'Colección baño.',
    155,
    category: 'Baño',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_012',
    'Patito de goma',
    'Colección baño.',
    25,
    category: 'Baño',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_017',
    'Papelera de baño',
    'Colección baño.',
    45,
    category: 'Baño',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_029',
    'Toalla azul',
    'Accesorio de suelo.',
    35,
    category: 'Baño',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_030',
    'Toalla verde',
    'Accesorio de suelo.',
    35,
    category: 'Baño',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_031',
    'Toalla roja',
    'Accesorio de suelo.',
    35,
    category: 'Baño',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_245',
    'Bonsái',
    'Colección plantas.',
    160,
    category: 'Plantas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_284',
    'Árbol japonés',
    'Colección plantas.',
    140,
    category: 'Plantas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_655',
    'Cactus de maceta gris',
    'Colección plantas.',
    55,
    category: 'Plantas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_657',
    'Planta verde pequeña',
    'Colección plantas.',
    65,
    category: 'Plantas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_660',
    'Planta de maceta rosa',
    'Colección plantas.',
    100,
    category: 'Plantas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_661',
    'Brote en maceta',
    'Colección plantas.',
    45,
    category: 'Plantas',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_246',
    'Vela encendida',
    'Colección iluminación.',
    40,
    category: 'Iluminación',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_283',
    'Farol japonés',
    'Colección iluminación.',
    130,
    category: 'Iluminación',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_483',
    'Lámpara de mesa beige',
    'Colección iluminación.',
    75,
    category: 'Iluminación',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_485',
    'Lámpara clásica',
    'Colección iluminación.',
    80,
    category: 'Iluminación',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_488',
    'Lámpara de mesa redonda',
    'Colección iluminación.',
    85,
    category: 'Iluminación',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_490',
    'Lámpara de lava',
    'Colección iluminación.',
    210,
    category: 'Iluminación',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_254',
    'Estantería japonesa',
    'Colección almacenamiento.',
    190,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_286',
    'Estantería baja japonesa',
    'Colección almacenamiento.',
    120,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_588',
    'Estantería de oficina',
    'Colección almacenamiento.',
    220,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_626',
    'Estante metálico',
    'Colección almacenamiento.',
    255,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_247',
    'Caja de cartón',
    'Colección almacenamiento.',
    55,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_567',
    'Trituradora de papel',
    'Colección almacenamiento.',
    130,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_461',
    'Caja de herramientas azul',
    'Colección almacenamiento.',
    60,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_463',
    'Caja pequeña azul',
    'Colección almacenamiento.',
    45,
    category: 'Almacenamiento',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_080',
    'Pila de libros',
    'Colección decoración.',
    45,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_082',
    'Cuadernos de colores',
    'Colección decoración.',
    45,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_083',
    'Carpeta azul',
    'Colección decoración.',
    30,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_084',
    'Carpeta negra',
    'Colección decoración.',
    30,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_085',
    'Carpeta turquesa',
    'Colección decoración.',
    30,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_086',
    'Carpeta roja',
    'Colección decoración.',
    30,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_088',
    'Carpeta naranja',
    'Colección decoración.',
    30,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_089',
    'Alfombra de cuadros',
    'Accesorio de suelo.',
    110,
    category: 'Decoración',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_090',
    'Alfombra de entrada',
    'Accesorio de suelo.',
    65,
    category: 'Decoración',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_091',
    'Alfombra roja larga',
    'Accesorio de suelo.',
    115,
    category: 'Decoración',
    long: true,
    walkable: true,
  ),
  RoomProduct(
    'th_092',
    'Tapete café',
    'Accesorio de suelo.',
    55,
    category: 'Decoración',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_093',
    'Alfombra peluda naranja',
    'Accesorio de suelo.',
    140,
    category: 'Decoración',
    long: true,
    walkable: true,
  ),
  RoomProduct(
    'th_290',
    'Jarrón japonés',
    'Colección decoración.',
    85,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_602',
    'Marco de fotos',
    'Colección decoración.',
    65,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_671',
    'Regalo rojo',
    'Colección decoración.',
    55,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_673',
    'Regalo rosa',
    'Colección decoración.',
    55,
    category: 'Decoración',
    long: false,
    walkable: false,
  ),
  RoomProduct(
    'th_675',
    'Cojines beige',
    'Accesorio de suelo.',
    45,
    category: 'Decoración',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_676',
    'Cojín turquesa',
    'Accesorio de suelo.',
    45,
    category: 'Decoración',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'th_677',
    'Cojín estampado',
    'Accesorio de suelo.',
    45,
    category: 'Decoración',
    long: false,
    walkable: true,
  ),
  RoomProduct(
    'inter_single_bed',
    'Cama blanca minimalista',
    'Colección clásica.',
    220,
    category: 'Dormitorio',
    long: true,
  ),
  RoomProduct(
    'inter_blue_bed',
    'Cama turquesa minimalista',
    'Colección clásica.',
    230,
    category: 'Dormitorio',
    long: true,
  ),
  RoomProduct(
    'inter_brown_drawers',
    'Cajonera nogal',
    'Colección clásica.',
    130,
    category: 'Almacenamiento',
    long: false,
  ),
  RoomProduct(
    'inter_small_drawer',
    'Buró nogal',
    'Colección clásica.',
    90,
    category: 'Dormitorio',
    long: false,
  ),
  RoomProduct(
    'inter_wood_table',
    'Mesa de nogal',
    'Colección clásica.',
    170,
    category: 'Mesas y escritorios',
    long: true,
  ),
  RoomProduct(
    'inter_round_stool',
    'Banco redondo nogal',
    'Colección clásica.',
    75,
    category: 'Sillas y sofás',
    long: false,
  ),
  RoomProduct(
    'inter_lamp_small',
    'Lámpara violeta de mesa',
    'Colección clásica.',
    70,
    category: 'Iluminación',
    long: false,
  ),
  RoomProduct(
    'inter_fern',
    'Helecho de maceta',
    'Colección clásica.',
    95,
    category: 'Plantas',
    long: false,
  ),
  RoomProduct(
    'inter_cypress',
    'Ciprés ornamental',
    'Colección clásica.',
    120,
    category: 'Plantas',
    long: false,
  ),
  RoomProduct(
    'inter_flower',
    'Flor amarilla',
    'Colección clásica.',
    45,
    category: 'Plantas',
    long: false,
  ),
  RoomProduct(
    'inter_stove',
    'Estufa negra moderna',
    'Colección clásica.',
    265,
    category: 'Cocina',
    long: false,
  ),
  RoomProduct(
    'award_resin_1',
    'Posavasos Aurora',
    'Taller de Resina · completa el encargo 1.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_resin_2',
    'Corazón Coral',
    'Taller de Resina · completa el encargo 2.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_resin_3',
    'Escultura Prisma',
    'Taller de Resina · completa el encargo 3.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_resin_4',
    'Concha Nácar',
    'Taller de Resina · completa el encargo 4.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_cat_10',
    'Insignia del gatito',
    'Bronce · Meowdoku · supera 10 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_cat_50',
    'Copa de las patitas',
    'Plata · Meowdoku · supera 50 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_cat_100',
    'Gato de oro',
    'Oro · Meowdoku · supera 100 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_cat_500',
    'Guardián felino de cristal',
    'Cristal · Meowdoku · supera 500 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_cat_1000',
    'Corona del rey gato',
    'Real · Meowdoku · supera 1000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_cat_5000',
    'Gato de las estrellas',
    'Cósmico · Meowdoku · supera 5000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_cat_10000',
    'Deidad felina',
    'Legendario · Meowdoku · supera 10000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_water_10',
    'Gota de bronce',
    'Bronce · Gota a Gota · supera 10 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_water_50',
    'Copa del alquimista',
    'Plata · Gota a Gota · supera 50 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_water_100',
    'Elixir dorado',
    'Oro · Gota a Gota · supera 100 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_water_500',
    'Gota de cristal',
    'Cristal · Gota a Gota · supera 500 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_water_1000',
    'Manantial real',
    'Real · Gota a Gota · supera 1000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_water_5000',
    'Núcleo de agua estelar',
    'Cósmico · Gota a Gota · supera 5000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_water_10000',
    'Cáliz del océano infinito',
    'Legendario · Gota a Gota · supera 10000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_school_10',
    'Insignia escolar',
    'Bronce · Escuela · supera 10 días.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_school_50',
    'Escudo de prefectura',
    'Plata · Escuela · supera 50 días.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_school_100',
    'Escudo de oro',
    'Oro · Escuela · supera 100 días.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_school_500',
    'Centinela de cristal',
    'Cristal · Escuela · supera 500 días.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_school_1000',
    'Escudo de honor real',
    'Real · Escuela · supera 1000 días.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_school_5000',
    'Portal del conocimiento',
    'Cósmico · Escuela · supera 5000 días.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_school_10000',
    'Monumento al guardián',
    'Legendario · Escuela · supera 10000 días.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_hospital_10',
    'Insignia médica',
    'Bronce · Hospital · supera 10 turnos.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_hospital_50',
    'Copa del cuidador',
    'Plata · Hospital · supera 50 turnos.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_hospital_100',
    'Cruz de oro',
    'Oro · Hospital · supera 100 turnos.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_hospital_500',
    'Santuario de cristal',
    'Cristal · Hospital · supera 500 turnos.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_hospital_1000',
    'Cruz de la guardia real',
    'Real · Hospital · supera 1000 turnos.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_hospital_5000',
    'Pulso cósmico',
    'Cósmico · Hospital · supera 5000 turnos.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_hospital_10000',
    'Monumento de la vida',
    'Legendario · Hospital · supera 10000 turnos.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_marbles_10',
    'Canica de bronce',
    'Bronce · Canicas · supera 10 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_marbles_50',
    'Copa de tres esferas',
    'Plata · Canicas · supera 50 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_marbles_100',
    'Esfera solar',
    'Oro · Canicas · supera 100 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_marbles_500',
    'Esfera de cristal',
    'Cristal · Canicas · supera 500 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_marbles_1000',
    'Corona de las canicas',
    'Real · Canicas · supera 1000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_marbles_5000',
    'Sistema planetario',
    'Cósmico · Canicas · supera 5000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_marbles_10000',
    'Orbe de la eternidad',
    'Legendario · Canicas · supera 10000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_paint_10',
    'Insignia del pintor',
    'Bronce · Pintura Pop · supera 10 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_paint_50',
    'Copa cromática',
    'Plata · Pintura Pop · supera 50 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_paint_100',
    'Cubeta de oro',
    'Oro · Pintura Pop · supera 100 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_paint_500',
    'Cubeta de cristal',
    'Cristal · Pintura Pop · supera 500 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_paint_1000',
    'Corona cromática',
    'Real · Pintura Pop · supera 1000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_paint_5000',
    'Nebulosa de color',
    'Cósmico · Pintura Pop · supera 5000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_paint_10000',
    'Cáliz cromático del infinito',
    'Legendario · Pintura Pop · supera 10000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_crowd_10',
    'Estandarte de bronce',
    'Bronce · Legión Rush · supera 10 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_crowd_50',
    'Guardia de plata',
    'Plata · Legión Rush · supera 50 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_crowd_100',
    'Legión dorada',
    'Oro · Legión Rush · supera 100 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_crowd_500',
    'Centinela de cristal',
    'Cristal · Legión Rush · supera 500 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_crowd_1000',
    'Trono del comandante',
    'Real · Legión Rush · supera 1000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_crowd_5000',
    'Legión estelar',
    'Cósmico · Legión Rush · supera 5000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_crowd_10000',
    'Monumento del ejército eterno',
    'Legendario · Legión Rush · supera 10000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_ocean_10',
    'Pez de bronce',
    'Bronce · Océano voraz · supera 10 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_ocean_50',
    'Perla de plata',
    'Plata · Océano voraz · supera 50 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_ocean_100',
    'Pez solar',
    'Oro · Océano voraz · supera 100 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_ocean_500',
    'Arrecife de cristal',
    'Cristal · Océano voraz · supera 500 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_ocean_1000',
    'Corona del océano',
    'Real · Océano voraz · supera 1000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_ocean_5000',
    'Criatura abisal',
    'Cósmico · Océano voraz · supera 5000 niveles.',
    0,
    category: 'Trofeos',
  ),
  RoomProduct(
    'award_ocean_10000',
    'Monumento del mar eterno',
    'Legendario · Océano voraz · supera 10000 niveles.',
    0,
    category: 'Trofeos',
  ),
];
RoomProduct roomProduct(String id) => roomCatalog.firstWhere((p) => p.id == id);

class RoomFurniture {
  const RoomFurniture(this.id, this.kind, this.cell, {this.rotation = 0});
  final int id, rotation;
  final String kind;
  final RoomCell? cell;
  bool get walkable => roomProduct(kind).walkable;
  bool get playable => kind == 'computer' || kind == 'arcade';
  List<RoomCell> get footprint {
    final p = cell;
    if (p == null) return const [];
    return [
      p,
      if (roomProduct(kind).long)
        RoomCell(
          p.x + (rotation.isOdd ? 1 : 0),
          p.y + (rotation.isOdd ? 0 : 1),
        ),
    ];
  }

  RoomFurniture at(RoomCell? cell, {int? rotation}) =>
      RoomFurniture(id, kind, cell, rotation: rotation ?? this.rotation);
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'cell': cell?.toJson(),
    'rotation': rotation,
  };
  factory RoomFurniture.fromJson(Map<String, dynamic> json) => RoomFurniture(
    json['id'] as int,
    json['kind'] as String,
    json['cell'] == null ? null : RoomCell.fromJson(json['cell'] as List),
    rotation: json['rotation'] as int,
  );
}

const roomSizes = [4, 5, 6, 8, 10];
const roomExpansionPrices = [0, 350, 900, 2200, 4800];
const roomNames = [
  'El rincón',
  'Mi habitación',
  'Mi estudio',
  'Mi loft',
  'Mi arcade',
];
const roomFloorPrices = [
  0,
  180,
  280,
  420,
  120,
  180,
  240,
  300,
  350,
  450,
  500,
  550,
  125,
  150,
  175,
  200,
  225,
  125,
  150,
  175,
  200,
  225,
  125,
  150,
  175,
  200,
  225,
  125,
  150,
  175,
  200,
  225,
  125,
  150,
  175,
  200,
  225,
  125,
  150,
  175,
  200,
  225,
  125,
  150,
  175,
  200,
];
const roomWallPrices = [
  0,
  150,
  250,
  380,
  100,
  180,
  220,
  300,
  420,
  500,
  180,
  150,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
  140,
  170,
  200,
  230,
  260,
];
const roomFloorNames = [
  'Madera gastada',
  'Roble claro',
  'Baldosa gris',
  'Mosaico nocturno',
  'Césped',
  'Terracota',
  'Mármol',
  'Ajedrez',
  'Alfombra roja',
  'Madera oscura',
  'Neón',
  'Terrazo',
  'Verde militar',
  'Beige arena',
  'Negro',
  'Blue',
  'Azul claro',
  'Azul marino',
  'Azul eléctrico',
  'Blanco antiguo',
  'BrownDark',
  'CheckBoardBig',
  'Azul clásico',
  'Oscuro',
  'Japonés claro',
  'Japonés oscuro',
  'Lab_1',
  'Lab_2',
  'Lab_3',
  'Lab_4',
  'Lab_5',
  'Corazones',
  'Natural',
  'Envejecido',
  'Naranja',
  'Morado',
  'Aguamarina',
  'Grafito',
  'Celeste',
  'Tradicional',
  'Rojo suave',
  'Violeta',
  'Blanco',
  'Cuadros blancos',
  'Madera dorada',
  'Amarillo',
];
const roomWallNames = [
  'Yeso viejo',
  'Verde salvia',
  'Ladrillo rojizo',
  'Azul profundo',
  'Blanco',
  'Rosa pastel',
  'Hormigón',
  'Madera',
  'Ladrillo blanco',
  'Neón',
  'Ventana',
  'Puerta abierta',
  'Verde militar',
  'Beige arena',
  'Negro',
  'Azul claro',
  'Azul marino',
  'Hueso',
  'Azul eléctrico',
  'Café claro',
  'Cuadros',
  'Azul clásico',
  'Rojo clásico',
  'Oscuro',
  'Japonés claro',
  'Japonés oscuro',
  'Natural',
  'Naranja',
  'Morado',
  'Rojo',
  'Aguamarina',
  'Grafito',
  'Celeste',
  'Piedra',
  'Tradicional',
  'Rojo suave',
  'Violeta',
  'Cuadros blancos',
  'Madera dorada',
  'Madera oscura',
  'Amarillo',
  'Mural de gato',
  'Cuadro abstracto I',
  'Cuadro abstracto II',
  'Póster gamer',
  'Póster de música',
  'Cuadro gráfico',
  'Póster de iconos',
  'Mapa de pared',
  'Ventana pequeña',
  'Ventana con persiana',
  'Ventana de madera',
  'Ventana panorámica',
  'Tablero de corcho',
  'Diploma',
  'Galería de fotografías',
  'Cuadro japonés',
];

class RoomState {
  RoomState({
    required this.coins,
    required this.tier,
    required this.player,
    required List<RoomFurniture> furniture,
    required this.nextId,
    required Map<String, int> marks,
    required this.earned,
    required this.pendingBonus,
    required this.floor,
    required this.wall,
    required Set<int> floors,
    required Set<int> walls,
    required this.avatar,
    Set<RoomCell>? tiles,
    Map<RoomCell, int>? tileFloors,
    Map<String, int>? wallPanels,
    this.lastDailyRewardDay,
    this.streakDay,
    this.streakCount = 0,
    this.bestStreak = 0,
  }) : furniture = List.unmodifiable(furniture),
       marks = Map.unmodifiable(marks),
       floors = Set.unmodifiable(floors),
       walls = Set.unmodifiable(walls),
       tiles = Set.unmodifiable(
         tiles ??
             {
               for (var x = 0; x < roomSizes[tier]; x++)
                 for (var y = 0; y < roomSizes[tier]; y++) RoomCell(x, y),
             },
       ),
       tileFloors = Map.unmodifiable(tileFloors ?? {}),
       wallPanels = Map.unmodifiable(wallPanels ?? {});
  final int coins, tier, nextId, earned, pendingBonus, floor, wall, avatar;
  final RoomCell player;
  final List<RoomFurniture> furniture;
  final Map<String, int> marks;
  final Set<int> floors, walls;
  final Set<RoomCell> tiles;
  final Map<RoomCell, int> tileFloors;
  final Map<String, int> wallPanels;
  final String? lastDailyRewardDay, streakDay;
  final int streakCount, bestStreak;
  int get minX => tiles.map((c) => c.x).reduce(math.min);
  int get minY => tiles.map((c) => c.y).reduce(math.min);
  int get size => math.max(
    tiles.map((c) => c.x).reduce(math.max) - minX + 1,
    tiles.map((c) => c.y).reduce(math.max) - minY + 1,
  );
  int get expansionPrice => 75 + math.max(0, tiles.length - 16) * 15;
  static const directions = [
    RoomCell(0, -1),
    RoomCell(1, 0),
    RoomCell(0, 1),
    RoomCell(-1, 0),
  ];
  RoomCell adjacent(RoomCell c, int side) =>
      RoomCell(c.x + directions[side].x, c.y + directions[side].y);
  bool get canExpand => tiles.length < 144;
  Set<RoomCell> get expansionCells {
    if (!canExpand) return {};
    final result = <RoomCell>{};
    for (final c in tiles) {
      if (!free(c)) continue;
      for (var side = 0; side < 4; side++) {
        final next = adjacent(c, side);
        if (!inside(next) &&
            fits(next) &&
            ((wallPanels[edgeKey(c, side)] ?? -1) < 0 ||
                wallPanels[edgeKey(c, side)] == 11)) {
          result.add(next);
        }
      }
    }
    return result;
  }

  bool fits(RoomCell c) =>
      c.x >= -12 &&
      c.y >= -12 &&
      c.x <= 15 &&
      c.y <= 15 &&
      tiles.every((t) => (t.x - c.x).abs() < 16 && (t.y - c.y).abs() < 16);
  int floorAt(RoomCell c) => tileFloors[c] ?? floor;
  String edgeKey(RoomCell c, int side) {
    if (side == 2 || side == 1) {
      return edgeKey(adjacent(c, side), (side + 2) % 4);
    }
    return '${c.x},${c.y},$side';
  }

  int? wallAt(RoomCell c, int side) {
    final custom = wallPanels[edgeKey(c, side)];
    if (custom != null) return custom < 0 ? null : custom;
    return (side == 0 || side == 3) && !inside(adjacent(c, side)) ? wall : null;
  }

  RoomState? buyTile(RoomCell c) {
    if (coins < expansionPrice || !expansionCells.contains(c)) return null;
    final result = copy(coins: coins - expansionPrice, tiles: {...tiles, c});
    return result.valid ? result : null;
  }

  RoomState? paintFloor(RoomCell c, int index) {
    if (!inside(c) || !floors.contains(index)) return null;
    return copy(tileFloors: {...tileFloors, c: index});
  }

  RoomState? paintWall(RoomCell c, int side, int index) {
    if (!inside(c) ||
        side < 0 ||
        side > 3 ||
        (index != -1 && !walls.contains(index))) {
      return null;
    }
    final result = copy(wallPanels: {...wallPanels, edgeKey(c, side): index});
    return result.valid ? result : null;
  }

  RoomState? unlockStyle(bool isFloor, int index) {
    final prices = isFloor ? roomFloorPrices : roomWallPrices;
    final owned = isFloor ? floors : walls;
    if (index < 0 || index >= prices.length) return null;
    if (owned.contains(index)) return this;
    if (coins < prices[index]) return null;
    return isFloor
        ? copy(coins: coins - prices[index], floors: {...floors, index})
        : copy(coins: coins - prices[index], walls: {...walls, index});
  }

  int get regularFurnitureCount =>
      furniture.where((f) => !roomAchievementById.containsKey(f.kind)).length;
  int get achievementCount => furniture.length - regularFurnitureCount;
  int get level => 1 + earned ~/ 10;
  static int _initialCoins(Map<String, int> marks) {
    var normal = 0;
    var special = 0;
    for (final entry in marks.entries) {
      if (entry.key == 'resin' ||
          entry.key == 'resin_bonus' ||
          entry.key == 'crowd_bonus') {
        special += entry.value;
      } else {
        normal += entry.value;
      }
    }
    return 120 + math.min(500, normal * 10).toInt() + special * 25;
  }

  factory RoomState.initial(Map<String, int> marks) => RoomState(
    coins: _initialCoins(marks),
    tier: 0,
    player: const RoomCell(1, 2),
    furniture: const [
      RoomFurniture(0, 'computer', RoomCell(0, 0)),
      RoomFurniture(1, 'bed', RoomCell(3, 0)),
      RoomFurniture(2, 'crate', RoomCell(0, 3)),
    ],
    nextId: 3,
    marks: marks,
    earned: 0,
    pendingBonus: 0,
    floor: 0,
    wall: 0,
    floors: {0},
    walls: {0},
    avatar: 0,
  ).grantAchievements();
  RoomState copy({
    int? coins,
    int? tier,
    RoomCell? player,
    List<RoomFurniture>? furniture,
    int? nextId,
    Map<String, int>? marks,
    int? earned,
    int? pendingBonus,
    int? floor,
    int? wall,
    Set<int>? floors,
    Set<int>? walls,
    int? avatar,
    Set<RoomCell>? tiles,
    Map<RoomCell, int>? tileFloors,
    Map<String, int>? wallPanels,
    String? lastDailyRewardDay,
    String? streakDay,
    int? streakCount,
    int? bestStreak,
  }) => RoomState(
    coins: coins ?? this.coins,
    tier: tier ?? this.tier,
    player: player ?? this.player,
    furniture: furniture ?? this.furniture,
    nextId: nextId ?? this.nextId,
    marks: marks ?? this.marks,
    earned: earned ?? this.earned,
    pendingBonus: pendingBonus ?? this.pendingBonus,
    floor: floor ?? this.floor,
    wall: wall ?? this.wall,
    floors: floors ?? this.floors,
    walls: walls ?? this.walls,
    avatar: avatar ?? this.avatar,
    tiles: tiles ?? this.tiles,
    tileFloors: tileFloors ?? this.tileFloors,
    wallPanels: wallPanels ?? this.wallPanels,
    lastDailyRewardDay: lastDailyRewardDay ?? this.lastDailyRewardDay,
    streakDay: streakDay ?? this.streakDay,
    streakCount: streakCount ?? this.streakCount,
    bestStreak: bestStreak ?? this.bestStreak,
  );
  bool inside(RoomCell c) => tiles.contains(c);
  bool free(RoomCell c) =>
      inside(c) &&
      !furniture.any((f) => !f.walkable && f.footprint.contains(c));
  Iterable<RoomCell> neighbors(RoomCell c) sync* {
    for (var i = 0; i < 4; i++) {
      final n = adjacent(c, i);
      if (free(n) && (wallAt(c, i) == null || wallAt(c, i) == 11)) yield n;
    }
  }

  List<RoomCell>? path(RoomCell from, RoomCell to) {
    if (!free(from) || !free(to)) return null;
    final queue = <RoomCell>[from];
    final previous = <RoomCell, RoomCell?>{from: null};
    for (var i = 0; i < queue.length; i++) {
      final here = queue[i];
      if (here == to) {
        final result = <RoomCell>[];
        RoomCell? cursor = to;
        while (cursor != null && cursor != from) {
          result.add(cursor);
          cursor = previous[cursor];
        }
        return result.reversed.toList();
      }
      for (final next in neighbors(here)) {
        if (!previous.containsKey(next)) {
          previous[next] = here;
          queue.add(next);
        }
      }
    }
    return null;
  }

  List<RoomCell>? approach(RoomFurniture f) {
    final targets = f.footprint.expand(neighbors).toSet();
    List<RoomCell>? best;
    for (final target in targets) {
      final route = path(player, target);
      if (route != null && (best == null || route.length < best.length)) {
        best = route;
      }
    }
    return best;
  }

  bool get valid {
    if (tiles.isEmpty ||
        tiles.length > 144 ||
        size > 16 ||
        tileFloors.entries.any(
          (e) => !inside(e.key) || !floors.contains(e.value),
        ) ||
        wallPanels.values.any((v) => v != -1 && !walls.contains(v)) ||
        nextId < 0 ||
        streakCount < 0 ||
        bestStreak < streakCount ||
        (streakCount > 0 && streakDay == null) ||
        regularFurnitureCount > 180 ||
        achievementCount > roomAchievements.length ||
        tier < 0 ||
        tier >= roomSizes.length ||
        coins < 0 ||
        earned < 0 ||
        pendingBonus < 0 ||
        pendingBonus > 500 ||
        avatar < 0 ||
        avatar > 3 ||
        !floors.contains(floor) ||
        !walls.contains(wall) ||
        floors.any((v) => v < 0 || v >= roomFloorPrices.length) ||
        walls.any((v) => v < 0 || v >= roomWallPrices.length) ||
        marks.values.any((v) => v < 0)) {
      return false;
    }
    final ids = <int>{};
    final awardKinds = <String>{};
    final solid = <RoomCell>{};
    final rugs = <RoomCell>{};
    for (final f in furniture) {
      if (!roomCatalog.any((p) => p.id == f.kind) ||
          (roomAchievementById.containsKey(f.kind) &&
              !awardKinds.add(f.kind)) ||
          f.id < 0 ||
          f.id >= nextId ||
          !ids.add(f.id) ||
          f.rotation < 0 ||
          f.rotation > 3) {
        return false;
      }
      if (f.footprint.length == 2 &&
          wallAt(f.footprint.first, f.rotation.isOdd ? 1 : 2) != null) {
        return false;
      }
      for (final c in f.footprint) {
        if (!inside(c) || !(f.walkable ? rugs : solid).add(c)) return false;
      }
    }
    final computers = furniture.where((f) => f.kind == 'computer').toList();
    if (computers.length != 1 ||
        computers.single.cell == null ||
        !free(player)) {
      return false;
    }
    final reached = <RoomCell>{player};
    final queue = <RoomCell>[player];
    for (var i = 0; i < queue.length; i++) {
      for (final n in neighbors(queue[i])) {
        if (reached.add(n)) queue.add(n);
      }
    }
    if (reached.length != tiles.length - solid.length) return false;
    return furniture
        .where((f) => f.playable && f.cell != null)
        .every((f) => f.footprint.expand(neighbors).any(reached.contains));
  }

  RoomState sync(Map<String, int> current) {
    final updated = Map<String, int>.of(marks);
    var wins = 0;
    var adBonus = 0;
    for (final entry in current.entries) {
      final old = updated[entry.key] ?? 0;
      if (entry.value > old) {
        if (entry.key == 'resin_bonus' || entry.key == 'crowd_bonus') {
          adBonus += entry.value - old;
        } else {
          wins += entry.value - old;
        }
        updated[entry.key] = entry.value;
      }
    }
    return copy(
      marks: updated,
      coins: coins + (wins + adBonus) * 25,
      earned: earned + wins,
      pendingBonus: math.min(500, pendingBonus + wins * 25),
    ).grantAchievements();
  }

  RoomState grantAchievements() {
    final owned = furniture.map((f) => f.kind).toSet();
    final unlocked = roomAchievements.where(
      (a) => a.unlocked(marks) && !owned.contains(a.id),
    );
    var id = nextId;
    final additions = [
      for (final a in unlocked) RoomFurniture(id++, a.id, null),
    ];
    if (additions.isEmpty) return this;
    return copy(nextId: id, furniture: [...furniture, ...additions]);
  }

  RoomState? buy(String kind) {
    final p = roomProduct(kind);
    if (p.id == 'computer' ||
        roomAchievementById.containsKey(kind) ||
        coins < p.price ||
        regularFurnitureCount >= 180) {
      return null;
    }
    return copy(
      coins: coins - p.price,
      nextId: nextId + 1,
      furniture: [...furniture, RoomFurniture(nextId, kind, null)],
    );
  }

  RoomState? place(int id, RoomCell? at, int rotation) {
    final matches = furniture.where((f) => f.id == id);
    if (matches.isEmpty || (matches.single.kind == 'computer' && at == null)) {
      return null;
    }
    final result = copy(
      furniture: [
        for (final f in furniture)
          if (f.id == id) f.at(at, rotation: rotation % 4) else f,
      ],
    );
    return result.valid ? result : null;
  }

  RoomState? expand() =>
      expansionCells.isEmpty ? null : buyTile(expansionCells.first);
  RoomState? style(bool isFloor, int index) {
    final prices = isFloor ? roomFloorPrices : roomWallPrices;
    if (index < 0 || index >= prices.length) return null;
    final owned = isFloor ? floors : walls;
    final cost = owned.contains(index) ? 0 : prices[index];
    if (cost > coins) return null;
    return isFloor
        ? copy(coins: coins - cost, floor: index, floors: {...floors, index})
        : copy(coins: coins - cost, wall: index, walls: {...walls, index});
  }

  RoomState claimBonus() => copy(coins: coins + pendingBonus, pendingBonus: 0);

  static String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  bool dailyRewardAvailable(DateTime now) =>
      lastDailyRewardDay != _dayKey(now.toLocal());

  RoomState claimDailyReward(DateTime now) => dailyRewardAvailable(now)
      ? copy(coins: coins + 100, lastDailyRewardDay: _dayKey(now.toLocal()))
      : this;

  static const streakRewards = [
    'cactus', 'rug', 'lamp', 'shelf', 'bed', 'fridge', 'stove',
    'tv', 'gaming_chair', 'sofa', 'console_modern', 'aquarium',
    'arcade', 'piano', 'trophy',
  ];

  static RoomProduct streakReward(int day) => roomProduct(
    streakRewards[(day - 1).clamp(0, streakRewards.length - 1).toInt()],
  );

  static int? _dayNumber(String? key) {
    if (key == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) {
      return null;
    }
    final date = DateTime.tryParse('${key}T00:00:00Z');
    if (date == null || _dayKey(date) != key) return null;
    return date.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  }

  int activeStreak(DateTime now) {
    final last = _dayNumber(streakDay);
    final today = _dayNumber(_dayKey(now.toLocal()))!;
    return last != null && today >= last && today - last <= 1 ? streakCount : 0;
  }

  bool streakPlayedToday(DateTime now) =>
      streakDay == _dayKey(now.toLocal());

  int nextStreakDay(DateTime now) => activeStreak(now) + 1;

  RoomState syncStreak(Iterable<String> activity, DateTime now) {
    final today = _dayNumber(_dayKey(now.toLocal()))!;
    final days = activity.toSet().toList()..sort();
    var state = this;
    for (final day in days) {
      final number = _dayNumber(day);
      final previous = _dayNumber(state.streakDay);
      if (number == null || number > today ||
          (previous != null && number <= previous)) continue;
      final count = previous != null && number == previous + 1
          ? state.streakCount + 1
          : 1;
      final reward = streakReward(count);
      final full = state.regularFurnitureCount >= 180;
      state = state.copy(
        streakDay: day,
        streakCount: count,
        bestStreak: math.max(count, state.bestStreak),
        coins: full ? state.coins + reward.price : state.coins,
        nextId: full ? state.nextId : state.nextId + 1,
        furniture: full ? state.furniture : [
          ...state.furniture,
          RoomFurniture(state.nextId, reward.id, null),
        ],
      );
    }
    return state;
  }

  Map<String, dynamic> toJson() => {
    'version': 2,
    'tiles': tiles.map((c) => c.toJson()).toList(),
    'tileFloors': [
      for (final e in tileFloors.entries) [e.key.x, e.key.y, e.value],
    ],
    'wallPanels': wallPanels,
    'coins': coins,
    'tier': tier,
    'player': player.toJson(),
    'furniture': furniture.map((f) => f.toJson()).toList(),
    'nextId': nextId,
    'marks': marks,
    'earned': earned,
    'pendingBonus': pendingBonus,
    'floor': floor,
    'wall': wall,
    'floors': floors.toList(),
    'walls': walls.toList(),
    'avatar': avatar,
    'lastDailyRewardDay': lastDailyRewardDay,
    'streakDay': streakDay,
    'streakCount': streakCount,
    'bestStreak': bestStreak,
  };
  factory RoomState.fromJson(Map<String, dynamic> j) {
    if (j['version'] != 1 && j['version'] != 2) {
      throw const FormatException('Versión de habitación desconocida');
    }
    final state = RoomState(
      coins: j['coins'] as int,
      tier: j['tier'] as int,
      player: RoomCell.fromJson(j['player'] as List),
      furniture: (j['furniture'] as List)
          .map(
            (f) => RoomFurniture.fromJson(Map<String, dynamic>.from(f as Map)),
          )
          .toList(),
      nextId: j['nextId'] as int,
      marks: Map<String, int>.from(j['marks'] as Map),
      earned: j['earned'] as int,
      pendingBonus: j['pendingBonus'] as int,
      floor: j['floor'] as int,
      wall: j['wall'] as int,
      floors: Set<int>.from(j['floors'] as List),
      walls: Set<int>.from(j['walls'] as List),
      avatar: j['avatar'] as int,
      tiles: j['version'] == 2
          ? (j['tiles'] as List)
                .map((v) => RoomCell.fromJson(v as List))
                .toSet()
          : null,
      tileFloors: j['version'] == 2
          ? {
              for (final v in j['tileFloors'] as List)
                RoomCell(v[0] as int, v[1] as int): v[2] as int,
            }
          : null,
      wallPanels: j['version'] == 2
          ? Map<String, int>.from(j['wallPanels'] as Map)
          : null,
      lastDailyRewardDay: j['lastDailyRewardDay'] as String?,
      streakDay: j['streakDay'] as String?,
      streakCount: j['streakCount'] as int? ?? 0,
      bestStreak: j['bestStreak'] as int? ?? 0,
    );
    if (!state.valid) throw const FormatException('Habitación inválida');
    return state;
  }
}
