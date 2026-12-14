import 'package:flutter/material.dart';
import 'room_art.dart';
import 'room_scene.dart';

const _ink = Color(0xff18223b);
const _card = Color(0xff303f62);
const _white = Color(0xfff5f7ff);
const _mint = Color(0xff80efda);
const _gold = Color(0xffffd276);

class RoomCatalogEntry {
  const RoomCatalogEntry(
    this.key,
    this.title,
    this.category,
    this.description,
    this.status,
    this.action, {
    this.art,
    this.icon,
    this.enabled = true,
    this.accent = _mint,
  });
  final String key, title, category, description, status, action;
  final String? art;
  final IconData? icon;
  final bool enabled;
  final Color accent;
}

class RoomPreview extends StatelessWidget {
  const RoomPreview({super.key, this.art, this.icon, this.accent = _mint});
  final String? art;
  final IconData? icon;
  final Color accent;
  @override
  Widget build(BuildContext context) {
    final keyName = art;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: .25), const Color(0xff192741)],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: keyName == null
              ? Icon(icon ?? Icons.inventory_2, size: 40, color: accent)
              : roomArtKeys.contains(keyName)
              ? Image.asset(
                  roomArtPath(keyName),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.none,
                  errorBuilder: (_, __, ___) => CustomPaint(
                    painter: RoomItemPreview(keyName),
                    size: Size.infinite,
                  ),
                )
              : CustomPaint(
                  painter: RoomItemPreview(keyName),
                  size: Size.infinite,
                ),
        ),
      ),
    );
  }
}

class RoomCatalogPage extends StatefulWidget {
  const RoomCatalogPage({
    super.key,
    required this.entries,
    required this.shopping,
    required this.coins,
    this.collection = false,
  });
  final List<RoomCatalogEntry> entries;
  final bool shopping;
  final int coins;
  final bool collection;
  @override
  State<RoomCatalogPage> createState() => _RoomCatalogPageState();
}

class _RoomCatalogPageState extends State<RoomCatalogPage> {
  String _category = 'Todo';
  String _query = '';
  String _sort = 'Catálogo';
  final _search = TextEditingController();
  RoomCatalogEntry? _selected;
  final _scroll = ScrollController();
  static const _categories = [
    'Todo',
    'Trofeos',
    'Meowdoku',
    'Gota a Gota',
    'Escuela',
    'Hospital',
    'Canicas',
    'Pintura Pop',
    'Sillas y sofás',
    'Mesas y escritorios',
    'Dormitorio',
    'Almacenamiento',
    'Muebles',
    'Decoración',
    'Iluminación',
    'Plantas',
    'Tecnología',
    'Consolas',
    'Cocina',
    'Baño',
    'Pisos',
    'Paredes',
    'Espacio',
    'Ajustes',
  ];
  static const _icons = [
    Icons.apps,
    Icons.emoji_events,
    Icons.pets,
    Icons.water_drop,
    Icons.school,
    Icons.local_hospital,
    Icons.circle,
    Icons.palette,
    Icons.chair,
    Icons.table_restaurant,
    Icons.bed,
    Icons.inventory_2,
    Icons.weekend,
    Icons.auto_awesome,
    Icons.lightbulb_outline,
    Icons.local_florist,
    Icons.computer,
    Icons.sports_esports,
    Icons.kitchen,
    Icons.bathtub,
    Icons.grid_on,
    Icons.wallpaper,
    Icons.open_in_full,
    Icons.settings,
  ];
  String _normalize(String value) {
    var result = value.toLowerCase();
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    for (var i = 0; i < from.length; i++) {
      result = result.replaceAll(from[i], to[i]);
    }
    return result;
  }

  int _price(RoomCatalogEntry e) =>
      int.tryParse(e.status.split(' ').first) ?? 0;
  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.entries
        .where(
          (e) =>
              (_category == 'Todo' || e.category == _category) &&
              (_query.isEmpty ||
                  _normalize(
                    '${e.title} ${e.category} ${e.description}',
                  ).contains(_normalize(_query))),
        )
        .toList();
    if (_sort == 'Nombre') {
      items.sort((a, b) => a.title.compareTo(b.title));
    }
    if (_sort == 'Menor precio') {
      items.sort((a, b) => _price(a).compareTo(_price(b)));
    }
    if (_sort == 'Mayor precio') {
      items.sort((a, b) => _price(b).compareTo(_price(a)));
    }
    final selected = _selected;
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .94,
        child: Container(
          decoration: const BoxDecoration(
            color: _ink,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white38,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: _mint.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      widget.collection
                          ? Icons.emoji_events
                          : widget.shopping
                          ? Icons.storefront
                          : Icons.inventory_2,
                      color: _mint,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.collection
                              ? 'Colección de trofeos'
                              : widget.shopping
                              ? 'Tienda'
                              : 'Inventario',
                          style: const TextStyle(
                            color: _white,
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          widget.collection
                              ? '${widget.entries.where((e) => e.enabled).length} de ${widget.entries.length} desbloqueados'
                              : widget.shopping
                              ? 'Dale vida a tu refugio'
                              : 'Tu refugio, tu estilo',
                          style: const TextStyle(
                            color: Color(0xffacbce2),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.collection)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _gold.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.toll, color: _gold, size: 18),
                          const SizedBox(width: 5),
                          Text(
                            '${widget.coins}',
                            style: const TextStyle(
                              color: _gold,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: _white),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      style: const TextStyle(color: _white, fontSize: 13),
                      onChanged: (value) {
                        setState(() {
                          _query = value;
                          _selected = null;
                        });
                        if (_scroll.hasClients) {
                          _scroll.jumpTo(0);
                        }
                      },
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Buscar objetos...',
                        hintStyle: const TextStyle(color: Color(0xffacbce2)),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: _mint,
                          size: 20,
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: _white,
                                  size: 18,
                                ),
                                onPressed: () {
                                  _search.clear();
                                  setState(() {
                                    _query = '';
                                    _selected = null;
                                  });
                                },
                              ),
                        filled: true,
                        fillColor: _card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'Ordenar',
                    initialValue: _sort,
                    onSelected: (value) {
                      setState(() {
                        _sort = value;
                      });
                    },
                    icon: const Icon(Icons.sort, color: _mint),
                    itemBuilder: (_) => [
                      for (final value in [
                        'Catálogo',
                        'Nombre',
                        if (widget.shopping) ...[
                          'Menor precio',
                          'Mayor precio',
                        ],
                      ])
                        PopupMenuItem(value: value, child: Text(value)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 45,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < _categories.length; i++)
                      if (i == 0 ||
                          widget.entries.any(
                            (e) => e.category == _categories[i],
                          ))
                        Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: ChoiceChip(
                            avatar: Icon(
                              _icons[i],
                              size: 17,
                              color: _category == _categories[i] ? _ink : _mint,
                            ),
                            label: Text(
                              i == 0
                                  ? 'Todo (${widget.entries.length})'
                                  : '${_categories[i]} (${widget.entries.where((e) => e.category == _categories[i]).length})',
                            ),
                            selected: _category == _categories[i],
                            showCheckmark: false,
                            backgroundColor: _card,
                            selectedColor: _mint,
                            side: BorderSide.none,
                            labelStyle: TextStyle(
                              color: _category == _categories[i]
                                  ? _ink
                                  : _white,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (_) {
                              setState(() {
                                _category = _categories[i];
                                _selected = null;
                              });
                              if (_scroll.hasClients) {
                                _scroll.jumpTo(0);
                              }
                            },
                          ),
                        ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  '${items.length} artículos · Toca uno para ver sus detalles',
                  style: const TextStyle(
                    color: Color(0xffacbce2),
                    fontSize: 12,
                  ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text(
                          'No se encontraron objetos.',
                          style: TextStyle(color: _white),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, box) {
                          final columns = box.maxWidth >= 650
                              ? 5
                              : box.maxWidth >= 345
                              ? 3
                              : 2;
                          return GridView.builder(
                            controller: _scroll,
                            itemCount: items.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisExtent: 154,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                            itemBuilder: (context, i) {
                              final entry = items[i];
                              final active = selected?.key == entry.key;
                              return Material(
                                color: _card,
                                borderRadius: BorderRadius.circular(15),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () {
                                    FocusScope.of(context).unfocus();
                                    setState(() => _selected = entry);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(15),
                                      border: Border.all(
                                        color: active ? _mint : Colors.white12,
                                        width: active ? 2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              Opacity(
                                                opacity:
                                                    widget.collection &&
                                                        !entry.enabled
                                                    ? .52
                                                    : 1,
                                                child: RoomPreview(
                                                  art: entry.art,
                                                  icon: entry.icon,
                                                  accent: entry.accent,
                                                ),
                                              ),
                                              if (widget.collection &&
                                                  !entry.enabled)
                                                const Positioned(
                                                  top: 4,
                                                  right: 4,
                                                  child: Icon(
                                                    Icons.lock,
                                                    color: Colors.white70,
                                                    size: 15,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          entry.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            height: 1.1,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          entry.status,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: entry.enabled
                                                ? _gold
                                                : const Color(0xffb7c0d9),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              if (selected != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: _mint.withValues(alpha: .4)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 88,
                        height: 88,
                        child: RoomPreview(
                          art: selected.art,
                          icon: selected.icon,
                          accent: selected.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selected.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _white,
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              selected.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xffc2cce5),
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              selected.status,
                              style: const TextStyle(
                                color: _gold,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 5),
                            SizedBox(
                              width: double.infinity,
                              height: 36,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: _mint,
                                  foregroundColor: _ink,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  disabledBackgroundColor: Colors.white12,
                                  disabledForegroundColor: Colors.white54,
                                ),
                                onPressed: selected.enabled
                                    ? () => Navigator.pop(context, selected.key)
                                    : null,
                                child: Text(
                                  selected.action,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Center(
                    child: Text(
                      'Selecciona un artículo para previsualizarlo.',
                      style: TextStyle(color: Color(0xffacbce2), fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
