import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import '../home_page.dart';
import '../services/music_service.dart';
import '../services/rewarded_ads.dart';
import '../premium_page.dart';
import '../services/premium_service.dart';
import '../services/ios_release_config.dart';
import '../services/ios_ad_consent.dart';
import '../services/product_analytics.dart';
import '../analytics_dashboard_page.dart';
import 'room_scene.dart';
import 'room_art.dart';
import 'room_catalog_page.dart';
import 'room_state.dart';
import 'room_achievements.dart';
import 'room_store.dart';
import 'streak_banner.dart';

const _bg = Color(0xff18223b);
const _panel = Color(0xff303f62);
const _cream = Color(0xfff5f7ff);
const _mint = Color(0xff80efda);
const _gold = Color(0xffffd276);

class RoomPage extends StatefulWidget {
  const RoomPage({super.key, this.store, this.rewardedAd});
  final RoomStore? store;
  final Future<bool> Function()? rewardedAd;
  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage>
    with SingleTickerProviderStateMixin {
  late final RoomStore _store = widget.store ?? RoomStore();
  late final AnimationController _walk;

  Future<void> _openOwnerDashboard() async {
    if (!ProductAnalytics.instance.ownerDashboardEnabled) return;
    final controller = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Acceso privado'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'PIN del propietario',
            prefixIcon: Icon(Icons.lock_outline_rounded),
          ),
          onSubmitted: (_) => Navigator.pop(
            dialogContext,
            controller.text == ProductAnalytics.ownerPin,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              controller.text == ProductAnalytics.ownerPin,
            ),
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || accepted != true) {
      if (accepted == false && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('PIN incorrecto.')));
      }
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AnalyticsDashboardPage()),
    );
  }

  RoomState? _state;
  Map<String, ui.Image> _art = const {};
  bool _busy = false, _walking = false, _editing = false, _failed = false;
  Offset _visual = Offset.zero, _from = Offset.zero, _to = Offset.zero;
  RoomCell? _target;
  int? _selected;
  String _tool = "furniture";
  int _finish = 0, _wallSide = 0;
  RoomFurniture? _dragged;
  RoomCell? _dragCell;
  RoomState? _dragResult;
  Offset _grabOffset = Offset.zero, _dragVisualOffset = Offset.zero;
  RoomFurniture? get _selection => _selected == null
      ? null
      : room.furniture.firstWhere((f) => f.id == _selected);
  int _rotation = 0, _facing = 0;
  String _notice = 'Toca el suelo para caminar o elige una opción.';
  RoomState get room => _state!;
  @override
  void initState() {
    super.initState();
    _walk =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 185),
        )..addListener(() {
          if (!mounted) {
            return;
          }
          setState(() => _visual = Offset.lerp(_from, _to, _walk.value)!);
        });
    _load();
    RoomArt.load().then((value) {
      if (mounted) {
        setState(() => _art = value);
      }
    });
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  Offset _offset(RoomCell c) => Offset(c.x.toDouble(), c.y.toDouble());
  Future<void> _load() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final value = await _store.load();
      if (!mounted) {
        return;
      }
      final gained = _state == null ? 0 : value.coins - room.coins;
      final previousAwards =
          _state?.furniture.map((f) => f.kind).toSet() ?? <String>{};
      final newAwards = value.furniture
          .where(
            (f) =>
                roomAchievementById.containsKey(f.kind) &&
                !previousAwards.contains(f.kind),
          )
          .toList();
      final returning = _state != null;
      final streakGained = returning && value.streakDay != null && value.streakDay != _state?.streakDay;
      setState(() {
        _state = value;
        _visual = _offset(value.player);
        if (gained > 0) {
          _notice = '¡Ganaste $gained monedas jugando!';
        }
        if (streakGained) {
          final reward = RoomState.streakReward(value.streakCount);
          _notice = '¡Racha de ${value.streakCount} días! Regalo: ${reward.name}.';
        }
        if (newAwards.isNotEmpty) {
          _notice =
              '¡${newAwards.length} trofeo(s) desbloqueado(s)! Encuéntralos en tu colección.';
        }
      });
      if (returning && newAwards.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _celebrateAwards(newAwards);
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _notice =
              'No se pudo cargar o guardar tu habitación. Tu progreso anterior no se borró.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _message(String value) {
    if (mounted) {
      setState(() => _notice = value);
    }
  }

  Future<bool> _commit(
    RoomState? value,
    String success, {
    String failure = 'No tienes suficientes monedas o no hay espacio.',
  }) async {
    if (_busy || _walking || _failed) {
      return false;
    }
    if (value == null) {
      _message(failure);
      return false;
    }
    setState(() => _busy = true);
    try {
      await _store.save(value);
      if (!mounted) {
        return false;
      }
      setState(() {
        _state = value;
        _notice = success;
        _visual = _offset(value.player);
      });
      return true;
    } catch (_) {
      _message('No se pudo guardar. Inténtalo de nuevo.');
      return false;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openGames() async {
    if (_busy || _walking || _failed) {
      return;
    }
    setState(() {
      _editing = false;
      _selected = null;
      _tool = "furniture";
      _busy = true;
    });
    try {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const HomePage()));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
    if (mounted) {
      await _load();
    }
  }

  Future<void> _claimDailyReward() async {
    final now = DateTime.now();
    if (!room.dailyRewardAvailable(now)) {
      _message('Ya reclamaste el regalo de hoy. Vuelve mañana.');
      return;
    }
    await _commit(
      room.claimDailyReward(now),
      '¡Regalo diario reclamado: +100 monedas!',
    );
  }

  Future<void> _move(List<RoomCell>? path, {bool play = false}) async {
    if (_busy || _walking || _editing || _failed) {
      return;
    }
    if (path == null) {
      _message('No hay un camino libre hasta ahí.');
      return;
    }
    if (path.isEmpty) {
      if (play) {
        await _openGames();
      }
      return;
    }
    setState(() {
      _walking = true;
      _target = path.last;
      _notice = play ? 'Acercándote a la computadora…' : 'Caminando…';
    });
    try {
      for (final cell in path) {
        if (!mounted) {
          return;
        }
        _from = _visual;
        _to = _offset(cell);
        final delta = _to - _from;
        _facing = delta.dx > 0
            ? 0
            : delta.dy > 0
            ? 1
            : delta.dx < 0
            ? 2
            : 3;
        await _walk.forward(from: 0).orCancel;
      }
    } on TickerCanceled {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _walking = false;
      _target = null;
    });
    final saved = await _commit(
      room.copy(player: path.last),
      play ? 'Computadora lista.' : 'Toca el suelo o un objeto.',
    );
    if (!saved && mounted) {
      setState(() => _visual = _offset(room.player));
    }
    if (saved && play && mounted) {
      await _openGames();
    }
  }

  Future<void> _tap(Offset offset, Size size) async {
    if (_busy || _walking || _failed || size.isEmpty) {
      return;
    }
    final projection = RoomProjection.forRoom(
      size,
      room,
      expanding: _editing && _tool == "expand",
    );
    final c = projection.cellAt(offset);
    if (_editing) {
      if (_tool == 'expand') {
        if (c != null && room.expansionCells.contains(c)) {
          await _commit(
            room.buyTile(c),
            'Casilla comprada. Puedes seguir ampliando o terminar.',
            failure: 'No se puede comprar esa casilla. Revisa saldo y acceso.',
          );
        } else {
          _message('Toca una casilla verde con +.');
        }
        return;
      }
      if (_tool == 'floor' || _tool == 'wall') {
        if (c == null || !room.inside(c)) {
          _message('Elige una casilla de tu habitación.');
          return;
        }
        await _commit(
          _tool == 'floor'
              ? room.paintFloor(c, _finish)
              : room.paintWall(c, _wallSide, _finish),
          'Acabado aplicado. Puedes seguir decorando.',
          failure: 'No puedes cerrar el paso. Deja una entrada libre.',
        );
        return;
      }
      final selected = _selection;
      final item = _hit(projection, offset);
      if (selected != null && selected.cell == null && c != null) {
        await _placeSelected(c);
      } else if (item != null) {
        _select(item);
      } else if (selected != null && c != null) {
        await _placeSelected(c);
      } else {
        _message('Arrastra un mueble o elige uno del inventario.');
      }
      return;
    }
    final item =
        projection.furnitureAt(room, offset) ?? (c == null ? null : _itemAt(c));
    if (item != null && item.playable) {
      await _move(room.approach(item), play: true);
      return;
    }
    if (c != null && room.free(c)) {
      await _move(room.path(room.player, c));
      return;
    }
    if (item != null) {
      _message(roomProduct(item.kind).name);
      await _move(room.approach(item));
      return;
    }
    if (c != null) {
      _message('Esa casilla está ocupada.');
    }
  }

  RoomFurniture? _itemAt(RoomCell c) {
    for (final f in room.furniture.reversed) {
      if (f.footprint.contains(c)) {
        return f;
      }
    }
    return null;
  }

  RoomFurniture? _hit(RoomProjection projection, Offset offset) {
    final cell = projection.cellAt(offset);
    return projection.furnitureAt(room, offset) ??
        (cell == null ? null : _itemAt(cell));
  }

  void _select(RoomFurniture f) {
    setState(() {
      _editing = true;
      _tool = "furniture";
      _selected = f.id;
      _rotation = f.rotation;
      _notice = f.cell == null
          ? 'Toca el suelo para colocar ${roomProduct(f.kind).name.toLowerCase()}.'
          : 'Arrastra ${roomProduct(f.kind).name.toLowerCase()} o pulsa Girar.';
    });
  }

  Future<void> _placeSelected(RoomCell cell) async {
    final f = _selection;
    if (f == null) {
      return;
    }
    await _commit(
      room.place(f.id, cell, _rotation),
      'Mueble colocado. Arrastra o gira para ajustarlo.',
      failure: 'No cabe ahí o bloquea el paso. Prueba otra casilla.',
    );
  }

  void _startDrag(Offset pointer, Size size) {
    if (_busy ||
        _walking ||
        _failed ||
        size.isEmpty ||
        (_editing && _tool != "furniture")) {
      return;
    }
    final projection = RoomProjection.forRoom(
      size,
      room,
      expanding: _editing && _tool == "expand",
    );
    final item = _hit(projection, pointer);
    if (item == null || item.cell == null) {
      return;
    }
    final cell = item.cell!;
    final anchor = projection.point(cell.x + .5, cell.y + .5);
    setState(() {
      _editing = true;
      _tool = "furniture";
      _selected = item.id;
      _rotation = item.rotation;
      _dragged = item;
      _grabOffset = pointer - anchor;
      _dragCell = cell;
      _dragVisualOffset = Offset.zero;
      _dragResult = room;
      _notice = 'Arrastra y suelta en una casilla verde.';
    });
  }

  void _updateDrag(Offset pointer, Size size) {
    final item = _dragged;
    if (item == null || size.isEmpty) {
      return;
    }
    final projection = RoomProjection.forRoom(
      size,
      room,
      expanding: _editing && _tool == "expand",
    );
    final anchor = pointer - _grabOffset;
    final cell = projection.unboundedCellAt(anchor);
    final result = cell == _dragCell
        ? _dragResult
        : room.inside(cell)
        ? room.place(item.id, cell, item.rotation)
        : null;
    setState(() {
      _dragCell = cell;
      _dragVisualOffset = anchor - projection.point(cell.x + .5, cell.y + .5);
      _dragResult = result;
      _notice = result == null
          ? 'No cabe aquí o bloquea el paso.'
          : 'Suelta para colocar el mueble.';
    });
  }

  Future<void> _endDrag() async {
    if (_dragged == null) {
      return;
    }
    final result = _dragResult;
    setState(() {
      _dragged = null;
      _dragCell = null;
      _dragResult = null;
    });
    await _commit(
      result,
      'Mueble colocado. Puedes girarlo o seguir moviéndolo.',
      failure: 'Posición no válida. El mueble volvió a su lugar.',
    );
  }

  void _cancelDrag() {
    if (_dragged == null) {
      return;
    }
    setState(() {
      _dragged = null;
      _dragCell = null;
      _dragResult = null;
      _notice = 'Movimiento cancelado.';
    });
  }

  Future<void> _rotateSelected() async {
    final f = _selection;
    if (f == null || _dragged != null) {
      return;
    }
    final next = (_rotation + 1) % 4;
    if (f.cell == null) {
      setState(() {
        _rotation = next;
        _notice = 'Rotación de ${next * 90}°. Toca el suelo para colocarlo.';
      });
      return;
    }
    if (await _commit(
          room.place(f.id, f.cell, next),
          'Mueble girado 90°.',
          failure:
              'No hay espacio para girar aquí. Arrastra el mueble a otra casilla.',
        ) &&
        mounted) {
      setState(() => _rotation = next);
    }
  }

  void _mode(String tool, {int finish = 0}) {
    setState(() {
      _editing = true;
      _tool = tool;
      _finish = finish;
      _selected = null;
      _notice = switch (tool) {
        'expand' =>
          'Toca una casilla verde para comprarla por ${room.expansionPrice} monedas.',
        'floor' => 'Toca las casillas que quieras pintar.',
        'wall' => 'Elige el lado de la casilla y toca el suelo.',
        _ => 'Arrastra un mueble para moverlo o tócalo para seleccionarlo.',
      };
    });
  }

  void _finishEditing() {
    setState(() {
      _editing = false;
      _selected = null;
      _tool = 'furniture';
      _notice = 'Tu refugio, a tu manera.';
    });
  }

  Future<T?> _sheet<T>(
    String title,
    String description,
    List<Widget> children,
  ) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: _panel,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .74,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _cream,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                description,
                style: const TextStyle(color: Color(0xffb6c0ba)),
              ),
              const SizedBox(height: 14),
              Flexible(child: ListView(shrinkWrap: true, children: children)),
            ],
          ),
        ),
      ),
    ),
  );
  Future<String?> _catalog(
    bool shopping,
    List<RoomCatalogEntry> entries, {
    bool collection = false,
  }) => showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RoomCatalogPage(
      entries: entries,
      shopping: shopping,
      coins: room.coins,
      collection: collection,
    ),
  );

  Color _categoryColor(String name) => switch (name) {
    'Muebles' ||
    'Sillas y sofás' ||
    'Mesas y escritorios' ||
    'Dormitorio' ||
    'Almacenamiento' => const Color(0xffffad83),
    'Baño' => const Color(0xffa6e4f2),
    'Iluminación' => const Color(0xffffe49a),
    'Consolas' => const Color(0xffc3a3ff),
    'Decoración' => const Color(0xffdf9fff),
    'Plantas' => const Color(0xff99e3a0),
    'Tecnología' => const Color(0xff91b8ff),
    'Cocina' => const Color(0xffffd276),
    'Pisos' => const Color(0xffe3b58a),
    'Paredes' => const Color(0xffadacff),
    'Trofeos' => _gold,
    _ => _mint,
  };

  List<RoomCatalogEntry> _finishes(bool shopping) => [
    for (final isFloor in [true, false])
      for (
        var i = 0;
        i < (isFloor ? roomFloorNames : roomWallNames).length;
        i++
      )
        if (shopping || (isFloor ? room.floors : room.walls).contains(i))
          RoomCatalogEntry(
            '${isFloor ? 'floor' : 'wall'}:$i',
            (isFloor ? roomFloorNames : roomWallNames)[i],
            isFloor ? 'Pisos' : 'Paredes',
            shopping
                ? 'Compra una vez y aplica en cualquier casilla.'
                : 'Elige dónde aplicar este acabado.',
            (isFloor ? room.floors : room.walls).contains(i)
                ? (shopping ? 'Comprado' : 'Disponible')
                : '${(isFloor ? roomFloorPrices : roomWallPrices)[i]} ◈',
            shopping
                ? ((isFloor ? room.floors : room.walls).contains(i)
                      ? 'Ya comprado'
                      : room.coins <
                            (isFloor ? roomFloorPrices : roomWallPrices)[i]
                      ? 'Saldo insuficiente'
                      : 'Comprar')
                : 'Aplicar',
            art: isFloor ? 'floor_$i' : 'wall_${i}_l',
            accent: _categoryColor(isFloor ? 'Pisos' : 'Paredes'),
            enabled:
                !shopping ||
                (!(isFloor ? room.floors : room.walls).contains(i) &&
                    room.coins >=
                        (isFloor ? roomFloorPrices : roomWallPrices)[i]),
          ),
    if (!shopping)
      const RoomCatalogEntry(
        'wall:-1',
        'Quitar pared',
        'Paredes',
        'Abre un paso o elimina una división.',
        'Gratis',
        'Aplicar',
        icon: Icons.remove_circle_outline,
      ),
  ];

  Future<void> _shop() async {
    final chosen = await _catalog(true, [
      for (final p in roomCatalog.where(
        (p) => p.id != 'computer' && !roomAchievementById.containsKey(p.id),
      ))
        RoomCatalogEntry(
          'buy:${p.id}',
          p.name,
          p.category,
          '${p.description} · ${p.long ? '2 casillas' : '1 casilla'}',
          '${p.price} ◈',
          room.coins >= p.price ? 'Comprar' : 'Saldo insuficiente',
          art: p.id,
          accent: _categoryColor(p.category),
          enabled: room.coins >= p.price && room.regularFurnitureCount < 180,
        ),
      ..._finishes(true),
      RoomCatalogEntry(
        'expand',
        'Ampliar habitación',
        'Espacio',
        'Compra una casilla y elige dónde agregarla.',
        '${room.expansionPrice} ◈',
        'Ampliar',
        icon: Icons.open_in_full,
        enabled:
            room.canExpand &&
            room.expansionCells.isNotEmpty &&
            room.coins >= room.expansionPrice,
      ),
      if (room.pendingBonus > 0)
        RoomCatalogEntry(
          'bonus',
          'Monedas extra',
          'Espacio',
          RewardedAds.instance.isPremium
              ? 'Beneficio incluido con Premium.'
              : 'Anuncio opcional.',
          '+${room.pendingBonus} ◈',
          RewardedAds.instance.isPremium ? 'Reclamar' : 'Ver anuncio',
          icon: RewardedAds.instance.isPremium
              ? Icons.workspace_premium
              : Icons.ondemand_video,
        ),
    ]);
    if (chosen == null || !mounted) {
      return;
    }
    if (chosen == 'expand') {
      _mode('expand');
      return;
    }
    if (chosen == 'bonus') {
      await _bonus();
      return;
    }
    final parts = chosen.split(':');
    if (parts[0] == 'buy') {
      final id = room.nextId;
      if (await _commit(
            room.buy(parts[1]),
            'Compra realizada. Toca una casilla para colocarla.',
          ) &&
          mounted) {
        _select(room.furniture.firstWhere((f) => f.id == id));
      }
    } else {
      final isFloor = parts[0] == 'floor';
      final index = int.parse(parts[1]);
      if (await _commit(
            room.unlockStyle(isFloor, index),
            'Material comprado. Elige dónde aplicarlo.',
          ) &&
          mounted) {
        _mode(isFloor ? 'floor' : 'wall', finish: index);
      }
    }
  }

  Color _awardColor(RoomAchievement award) => switch (award.rank) {
    'Bronce' => const Color(0xffe7a15d),
    'Plata' => const Color(0xffc5d7ea),
    'Oro' => const Color(0xfff5c343),
    'Cristal' => const Color(0xff7bdfee),
    'Real' => const Color(0xffd99aff),
    'Cósmico' => const Color(0xff999cff),
    _ => const Color(0xffffcb52),
  };

  Future<void> _collection() async {
    if (_busy || _walking || _failed) {
      return;
    }
    final owned = {for (final f in room.furniture) f.kind: f};
    final choice = await _catalog(false, [
      for (final award in roomAchievements)
        RoomCatalogEntry(
          owned.containsKey(award.id)
              ? 'item:${owned[award.id]!.id}'
              : award.id,
          roomProduct(award.id).name,
          award.gameName,
          '${award.rank} · ${award.target} ${award.game == 'school'
              ? 'días'
              : award.game == 'hospital'
              ? 'turnos'
              : 'niveles'} superados',
          owned.containsKey(award.id)
              ? (owned[award.id]!.cell == null
                    ? 'Desbloqueado'
                    : 'En habitación')
              : '${award.progress(room.marks)} / ${award.target}',
          owned.containsKey(award.id)
              ? (owned[award.id]!.cell == null ? 'Colocar' : 'Mover')
              : 'Sigue jugando',
          art: award.id,
          accent: _awardColor(award),
          enabled: owned.containsKey(award.id),
        ),
    ], collection: true);
    if (!mounted || choice == null || !choice.startsWith('item:')) {
      return;
    }
    final id = int.parse(choice.substring(5));
    _select(room.furniture.firstWhere((f) => f.id == id));
  }

  Future<void> _celebrateAwards(List<RoomFurniture> awards) async {
    final open = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Column(
          children: [
            Icon(Icons.emoji_events, color: _gold, size: 48),
            SizedBox(height: 8),
            Text(
              '¡Nuevos trofeos!',
              textAlign: TextAlign.center,
              style: TextStyle(color: _cream, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        content: SizedBox(
          width: 340,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Tus victorias se convierten en recuerdos únicos para tu refugio.',
                      style: TextStyle(color: _cream),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  for (final f in awards)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 64,
                            height: 76,
                            child: RoomPreview(
                              art: f.kind,
                              accent: _awardColor(roomAchievementById[f.kind]!),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  roomProduct(f.kind).name,
                                  style: const TextStyle(
                                    color: _cream,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  '${roomAchievementById[f.kind]!.gameName} · ${roomAchievementById[f.kind]!.target}',
                                  style: const TextStyle(color: _gold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Después', style: TextStyle(color: _cream)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ver colección'),
          ),
        ],
      ),
    );
    if (mounted && open == true) {
      await _collection();
    }
  }

  Future<void> _inventory() async {
    final chosen = await _catalog(false, [
      for (final f in room.furniture)
        RoomCatalogEntry(
          'item:${f.id}',
          roomProduct(f.kind).name,
          roomProduct(f.kind).category,
          roomProduct(f.kind).description,
          f.cell == null ? 'Guardado' : 'En habitación',
          f.cell == null ? 'Colocar' : 'Mover',
          art: f.kind,
          accent: _categoryColor(roomProduct(f.kind).category),
        ),
      RoomCatalogEntry(
        'collection',
        'Colección de trofeos',
        'Trofeos',
        'Revisa tus logros y los próximos premios.',
        '${room.achievementCount} / ${roomAchievements.length}',
        'Ver colección',
        icon: Icons.emoji_events,
        accent: _gold,
      ),
      ..._finishes(false),
      const RoomCatalogEntry(
        'move',
        'Mover muebles',
        'Ajustes',
        'Arrastra, gira o guarda objetos.',
        'Editar',
        'Editar',
        icon: Icons.open_with,
      ),
      const RoomCatalogEntry(
        'avatar',
        'Personaje',
        'Ajustes',
        'Personaliza el color de tu camiseta.',
        'Gratis',
        'Personalizar',
        icon: Icons.person,
      ),
      RoomCatalogEntry(
        'premium',
        'PausaBox Premium',
        'Ajustes',
        'Quita anuncios y usa potenciadores directamente.',
        PremiumService.instance.active ? 'Activo' : 'Plan mensual',
        PremiumService.instance.active ? 'Ver estado' : 'Contratar',
        icon: Icons.workspace_premium,
        accent: _gold,
      ),
      if (IosReleaseConfig.isIOS) ...[
        const RoomCatalogEntry('ad_privacy', 'Privacidad de anuncios', 'Ajustes', 'Administra tus preferencias de anuncios.', '', 'Abrir', icon: Icons.privacy_tip_outlined),
        if (IosReleaseConfig.legalConfigured)
          const RoomCatalogEntry('privacy_policy', 'Política de privacidad', 'Ajustes', 'Consulta el tratamiento de tus datos.', '', 'Abrir', icon: Icons.policy_outlined),
      ],
      RoomCatalogEntry(
        'music',
        'Música',
        'Ajustes',
        'Activa o desactiva la música.',
        MusicService.instance.enabled.value ? 'Activada' : 'Desactivada',
        'Cambiar',
        icon: Icons.music_note,
      ),
    ]);
    if (chosen == null || !mounted) {
      return;
    }
    if (chosen == 'collection') {
      await _collection();
      return;
    }
    if (chosen == 'move') {
      _mode('furniture');
      return;
    }
    if (chosen == 'avatar') {
      await _avatar();
      return;
    }
    if (chosen == 'music') {
      try {
        await MusicService.instance.toggle();
      } catch (_) {
        _message('No se pudo cambiar la música.');
      }
      return;
    }
    if (chosen == 'ad_privacy') {
      final message = await IosAdConsent.privacyOptions();
      if (mounted) _message(message);
      RewardedAds.instance.preload();
      RewardedAds.instance.preloadLegionInterstitial();
      return;
    }
    if (chosen == 'privacy_policy') {
      final opened = await IosReleaseConfig.openLink(IosReleaseConfig.privacyUrl);
      if (!opened && mounted) _message('No se pudo abrir la política de privacidad.');
      return;
    }
    if (chosen == 'premium') {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const PremiumPage()));
      if (mounted) setState(() {});
      return;
    }
    final parts = chosen.split(':');
    final index = int.parse(parts[1]);
    if (parts[0] == 'item') {
      _select(room.furniture.firstWhere((f) => f.id == index));
    } else {
      _mode(parts[0] == 'floor' ? 'floor' : 'wall', finish: index);
    }
  }

  Future<void> _avatar() async {
    final chosen = await _sheet<int>(
      'Tu personaje',
      'Elige una camiseta. Todos los colores son gratuitos.',
      [
        for (var i = 0; i < roomAvatarColors.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              tileColor: const Color(0xff374449),
              leading: CircleAvatar(
                backgroundColor: roomAvatarColors[i],
                child: const Icon(Icons.person, color: _cream),
              ),
              title: Text(
                ['Verde petróleo', 'Rojo ladrillo', 'Violeta', 'Ocre'][i],
                style: const TextStyle(color: _cream),
              ),
              trailing: room.avatar == i
                  ? const Icon(Icons.check, color: _mint)
                  : null,
              onTap: () => Navigator.pop(context, i),
            ),
          ),
      ],
    );
    if (chosen != null && mounted) {
      await _commit(room.copy(avatar: chosen), 'Personaje actualizado.');
    }
  }

  Future<void> _bonus() async {
    if (_busy || _walking || _failed || room.pendingBonus == 0) {
      return;
    }
    setState(() => _busy = true);
    var rewarded = false;
    try {
      rewarded =
          await (widget.rewardedAd ?? RewardedAds.instance.showRewarded)();
    } catch (_) {
      rewarded = false;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
    if (!mounted) {
      return;
    }
    if (rewarded) {
      final amount = room.pendingBonus;
      await _commit(room.claimBonus(), '¡+$amount monedas extra!');
    } else {
      _message(
        'Anuncio no disponible o incompleto. Conservas tu bonificación.',
      );
    }
  }

  Widget _action(
    String label,
    IconData icon,
    VoidCallback? onTap, {
    bool active = false,
  }) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: active ? const Color(0xff286e79) : _panel,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: onTap == null ? const Color(0xff6f7e79) : _mint,
                  size: 23,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onTap == null ? const Color(0xff6f7e79) : _cream,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final r = _state;
    if (r == null) {
      return Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: _failed
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _notice,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _cream),
                        ),
                        const SizedBox(height: 15),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    )
                  : const CircularProgressIndicator(color: _mint),
            ),
          ),
        ),
      );
    }
    final enabled = !_busy && !_walking && !_failed && _dragged == null;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.cottage_outlined,
                        color: _mint,
                        size: 29,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onLongPress: _openOwnerDashboard,
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PausaBox',
                                style: TextStyle(
                                  color: _cream,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.8,
                                ),
                              ),
                              Text(
                                'MI REFUGIO',
                                style: TextStyle(
                                  color: _mint,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _panel,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.toll, color: _gold, size: 20),
                            const SizedBox(width: 6),
                            Text(
                              '${r.coins}',
                              style: const TextStyle(
                                color: _gold,
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: StreakBanner(room: r, dark: true)),
                      if (r.dailyRewardAvailable(DateTime.now())) ...[
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: enabled ? _claimDailyReward : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: _gold,
                            foregroundColor: _bg,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          ),
                          child: const Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.card_giftcard_rounded, size: 20),
                            Text('+100', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Mi refugio · ${r.tiles.length} casillas',
                          style: const TextStyle(
                            color: _cream,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Text(
                        'Nivel ${r.level}  /  ${r.earned} victorias',
                        style: const TextStyle(color: _mint, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: (r.earned % 10) / 10,
                          backgroundColor: _panel,
                          color: _mint,
                          minHeight: 3,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: enabled ? _collection : null,
                        icon: const Icon(
                          Icons.emoji_events,
                          color: _gold,
                          size: 18,
                        ),
                        label: Text(
                          'Trofeos ${r.achievementCount}/${roomAchievements.length}',
                          style: const TextStyle(
                            color: _gold,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        gradient: const RadialGradient(
                          colors: [
                            Color(0xff7698be),
                            Color(0xff344966),
                            Color(0xff202b44),
                          ],
                          stops: [0, .65, 1],
                          radius: 1.0,
                        ),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: const Color(0xff586f9e)),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: LayoutBuilder(
                              builder: (context, c) {
                                final size = Size(c.maxWidth, c.maxHeight);
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  dragStartBehavior: DragStartBehavior.down,
                                  onTapUp: (d) => _tap(d.localPosition, size),
                                  onPanStart: (d) =>
                                      _startDrag(d.localPosition, size),
                                  onPanUpdate: (d) =>
                                      _updateDrag(d.localPosition, size),
                                  onPanEnd: (_) => _endDrag(),
                                  onPanCancel: _cancelDrag,
                                  child: CustomPaint(
                                    painter: RoomScene(
                                      state: r,
                                      art: _art,
                                      player: _visual,
                                      walking: _walking,
                                      step: _walk.value,
                                      facing: _facing,
                                      editing: _editing,
                                      expanding: _editing && _tool == 'expand',
                                      wallSide: _editing && _tool == 'wall'
                                          ? _wallSide
                                          : null,
                                      target: _target,
                                      selected: _selected,
                                      dragged: _dragged,
                                      dragCell: _dragCell,
                                      dragValid: _dragResult != null,
                                      dragOffset: _dragVisualOffset,
                                    ),
                                    child: const SizedBox.expand(),
                                  ),
                                );
                              },
                            ),
                          ),
                          Positioned(
                            left: 12,
                            top: 10,
                            child: IgnorePointer(
                              child: Text(
                                _editing
                                    ? (_tool == 'expand'
                                          ? 'AMPLIAR'
                                          : _tool == 'floor'
                                          ? 'PINTAR PISO'
                                          : _tool == 'wall'
                                          ? 'EDITAR PARED'
                                          : 'MODO DECORAR')
                                    : 'HOGAR / ${r.tiles.length} CASILLAS',
                                style: const TextStyle(
                                  color: Color(0xff9daea7),
                                  fontSize: 10,
                                  letterSpacing: 1.4,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          if (_busy)
                            const Positioned(
                              right: 12,
                              top: 12,
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _mint,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        if (_editing && _selection != null) ...[
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: RoomPreview(
                              art: _selection!.kind,
                              accent: _categoryColor(
                                roomProduct(_selection!.kind).category,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ] else if (_editing &&
                            (_tool == 'floor' || _tool == 'wall') &&
                            _finish >= 0) ...[
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: RoomPreview(
                              art: _tool == 'floor'
                                  ? 'floor_$_finish'
                                  : 'wall_${_finish}_l',
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Center(
                            child: Text(
                              _notice,
                              maxLines: 3,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _cream,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_failed)
                    TextButton(
                      onPressed: _load,
                      child: const Text(
                        'Reintentar',
                        style: TextStyle(color: _mint),
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 66,
                    child: _editing
                        ? Row(
                            children: [
                              if (_tool == 'furniture' &&
                                  _selected != null) ...[
                                _action(
                                  'Girar',
                                  Icons.rotate_right,
                                  enabled ? _rotateSelected : null,
                                ),
                                _action(
                                  'Guardar',
                                  Icons.inventory_2_outlined,
                                  enabled && _selection?.kind != 'computer'
                                      ? () async {
                                          if (await _commit(
                                                room.place(
                                                  _selected!,
                                                  null,
                                                  _rotation,
                                                ),
                                                'Mueble guardado.',
                                              ) &&
                                              mounted) {
                                            setState(() => _selected = null);
                                          }
                                        }
                                      : null,
                                ),
                              ],
                              if (_tool == 'wall')
                                _action(
                                  ['Norte', 'Este', 'Sur', 'Oeste'][_wallSide],
                                  Icons.rotate_right,
                                  enabled
                                      ? () => setState(
                                          () => _wallSide = (_wallSide + 1) % 4,
                                        )
                                      : null,
                                ),
                              if (_tool == 'expand')
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '${r.expansionPrice} ◈ / casilla',
                                      style: const TextStyle(
                                        color: _gold,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              _action(
                                'Terminar',
                                Icons.check,
                                enabled ? _finishEditing : null,
                                active: true,
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _action(
                        'Tienda',
                        Icons.storefront,
                        enabled ? _shop : null,
                      ),
                      _action(
                        'Jugar',
                        Icons.sports_esports,
                        enabled ? _openGames : null,
                        active: true,
                      ),
                      _action(
                        'Inventario',
                        Icons.inventory_2_outlined,
                        enabled ? _inventory : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
