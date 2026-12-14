import 'package:flutter/material.dart';
import 'room_catalog_page.dart';
import 'room_state.dart';

class StreakBanner extends StatelessWidget {
  const StreakBanner({super.key, required this.room, this.dark = false});

  final RoomState room;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final count = room.activeStreak(now);
    final played = room.streakPlayedToday(now);
    final reward = RoomState.streakReward(room.nextStreakDay(now));
    final ink = dark ? const Color(0xfff5f7ff) : const Color(0xff293143);
    final muted = dark ? const Color(0xffc6d4ed) : const Color(0xff626d80);
    return Material(
      color: dark ? const Color(0xff303f62) : const Color(0xfffff5e5),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text('Racha diaria · $count ${count == 1 ? 'día' : 'días'}'),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Récord: ${room.bestStreak} días'),
                  const SizedBox(height: 8),
                  const Text('Haz una jugada real en cualquier minijuego cada día. No necesitas ganar. Si faltas un día, la racha vuelve a empezar, pero conservas todos tus regalos.'),
                  const SizedBox(height: 12),
                  if (played) ...[
                    Text('Hoy ganaste: ${RoomState.streakReward(count).name}'),
                    const SizedBox(height: 8),
                  ],
                  Text(played ? 'Próximo regalo (mañana)' : 'Regalo de hoy'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(width: 64, height: 64, child: RoomPreview(art: reward.id)),
                      const SizedBox(width: 12),
                      Expanded(child: Text('${reward.name} · Día ${count + 1}', style: const TextStyle(fontWeight: FontWeight.bold))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('Los objetos se guardan en tu inventario. Si está lleno, recibes su valor en monedas. A partir del día 15 recibes el regalo de mayor valor.'),
                ],
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido'))],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.local_fire_department_rounded, color: count > 0 ? const Color(0xfff39a38) : muted, size: 25),
              const SizedBox(width: 8),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Racha: $count ${count == 1 ? 'día' : 'días'}${played ? ' · Hoy listo' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w900)),
                  Text('${played ? 'Mañana' : 'Juega hoy'}: ${reward.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 11)),
                ],
              )),
              Icon(played ? Icons.check_circle_outline : Icons.chevron_right_rounded, color: played ? const Color(0xff45a980) : muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
