class RoomAchievement {
  const RoomAchievement(
    this.id,
    this.game,
    this.gameName,
    this.target,
    this.rank,
  );
  final String id, game, gameName, rank;
  final int target;

  int progress(Map<String, int> marks) {
    if (game == 'cat' || game == 'water') {
      var best = 0;
      for (final entry in marks.entries) {
        if (entry.key.startsWith('${game}_') && entry.value > best) {
          best = entry.value;
        }
      }
      return best;
    }
    return marks[game] ?? 0;
  }

  bool unlocked(Map<String, int> marks) => progress(marks) >= target;
}

const roomAchievements = <RoomAchievement>[
  RoomAchievement('award_resin_1', 'resin', 'Taller de Resina', 1, 'Cristal'),
  RoomAchievement('award_resin_2', 'resin', 'Taller de Resina', 2, 'Cristal'),
  RoomAchievement('award_resin_3', 'resin', 'Taller de Resina', 3, 'Cristal'),
  RoomAchievement('award_resin_4', 'resin', 'Taller de Resina', 4, 'Cristal'),
  RoomAchievement('award_cat_10', 'cat', 'Meowdoku', 10, 'Bronce'),
  RoomAchievement('award_cat_50', 'cat', 'Meowdoku', 50, 'Plata'),
  RoomAchievement('award_cat_100', 'cat', 'Meowdoku', 100, 'Oro'),
  RoomAchievement('award_cat_500', 'cat', 'Meowdoku', 500, 'Cristal'),
  RoomAchievement('award_cat_1000', 'cat', 'Meowdoku', 1000, 'Real'),
  RoomAchievement('award_cat_5000', 'cat', 'Meowdoku', 5000, 'Cósmico'),
  RoomAchievement('award_cat_10000', 'cat', 'Meowdoku', 10000, 'Legendario'),
  RoomAchievement('award_water_10', 'water', 'Gota a Gota', 10, 'Bronce'),
  RoomAchievement('award_water_50', 'water', 'Gota a Gota', 50, 'Plata'),
  RoomAchievement('award_water_100', 'water', 'Gota a Gota', 100, 'Oro'),
  RoomAchievement('award_water_500', 'water', 'Gota a Gota', 500, 'Cristal'),
  RoomAchievement('award_water_1000', 'water', 'Gota a Gota', 1000, 'Real'),
  RoomAchievement('award_water_5000', 'water', 'Gota a Gota', 5000, 'Cósmico'),
  RoomAchievement(
    'award_water_10000',
    'water',
    'Gota a Gota',
    10000,
    'Legendario',
  ),
  RoomAchievement('award_school_10', 'school', 'Escuela', 10, 'Bronce'),
  RoomAchievement('award_school_50', 'school', 'Escuela', 50, 'Plata'),
  RoomAchievement('award_school_100', 'school', 'Escuela', 100, 'Oro'),
  RoomAchievement('award_school_500', 'school', 'Escuela', 500, 'Cristal'),
  RoomAchievement('award_school_1000', 'school', 'Escuela', 1000, 'Real'),
  RoomAchievement('award_school_5000', 'school', 'Escuela', 5000, 'Cósmico'),
  RoomAchievement(
    'award_school_10000',
    'school',
    'Escuela',
    10000,
    'Legendario',
  ),
  RoomAchievement('award_hospital_10', 'hospital', 'Hospital', 10, 'Bronce'),
  RoomAchievement('award_hospital_50', 'hospital', 'Hospital', 50, 'Plata'),
  RoomAchievement('award_hospital_100', 'hospital', 'Hospital', 100, 'Oro'),
  RoomAchievement('award_hospital_500', 'hospital', 'Hospital', 500, 'Cristal'),
  RoomAchievement('award_hospital_1000', 'hospital', 'Hospital', 1000, 'Real'),
  RoomAchievement(
    'award_hospital_5000',
    'hospital',
    'Hospital',
    5000,
    'Cósmico',
  ),
  RoomAchievement(
    'award_hospital_10000',
    'hospital',
    'Hospital',
    10000,
    'Legendario',
  ),
  RoomAchievement('award_marbles_10', 'marbles', 'Canicas', 10, 'Bronce'),
  RoomAchievement('award_marbles_50', 'marbles', 'Canicas', 50, 'Plata'),
  RoomAchievement('award_marbles_100', 'marbles', 'Canicas', 100, 'Oro'),
  RoomAchievement('award_marbles_500', 'marbles', 'Canicas', 500, 'Cristal'),
  RoomAchievement('award_marbles_1000', 'marbles', 'Canicas', 1000, 'Real'),
  RoomAchievement('award_marbles_5000', 'marbles', 'Canicas', 5000, 'Cósmico'),
  RoomAchievement(
    'award_marbles_10000',
    'marbles',
    'Canicas',
    10000,
    'Legendario',
  ),
  RoomAchievement('award_paint_10', 'paint', 'Pintura Pop', 10, 'Bronce'),
  RoomAchievement('award_paint_50', 'paint', 'Pintura Pop', 50, 'Plata'),
  RoomAchievement('award_paint_100', 'paint', 'Pintura Pop', 100, 'Oro'),
  RoomAchievement('award_paint_500', 'paint', 'Pintura Pop', 500, 'Cristal'),
  RoomAchievement('award_paint_1000', 'paint', 'Pintura Pop', 1000, 'Real'),
  RoomAchievement('award_paint_5000', 'paint', 'Pintura Pop', 5000, 'Cósmico'),
  RoomAchievement(
    'award_paint_10000',
    'paint',
    'Pintura Pop',
    10000,
    'Legendario',
  ),
  RoomAchievement('award_crowd_10', 'crowd', 'Legión Rush', 10, 'Bronce'),
  RoomAchievement('award_crowd_50', 'crowd', 'Legión Rush', 50, 'Plata'),
  RoomAchievement('award_crowd_100', 'crowd', 'Legión Rush', 100, 'Oro'),
  RoomAchievement('award_crowd_500', 'crowd', 'Legión Rush', 500, 'Cristal'),
  RoomAchievement('award_crowd_1000', 'crowd', 'Legión Rush', 1000, 'Real'),
  RoomAchievement('award_crowd_5000', 'crowd', 'Legión Rush', 5000, 'Cósmico'),
  RoomAchievement(
    'award_crowd_10000',
    'crowd',
    'Legión Rush',
    10000,
    'Legendario',
  ),
  RoomAchievement('award_ocean_10', 'ocean', 'Océano voraz', 10, 'Bronce'),
  RoomAchievement('award_ocean_50', 'ocean', 'Océano voraz', 50, 'Plata'),
  RoomAchievement('award_ocean_100', 'ocean', 'Océano voraz', 100, 'Oro'),
  RoomAchievement('award_ocean_500', 'ocean', 'Océano voraz', 500, 'Cristal'),
  RoomAchievement('award_ocean_1000', 'ocean', 'Océano voraz', 1000, 'Real'),
  RoomAchievement('award_ocean_5000', 'ocean', 'Océano voraz', 5000, 'Cósmico'),
  RoomAchievement(
    'award_ocean_10000',
    'ocean',
    'Océano voraz',
    10000,
    'Legendario',
  ),
];

final roomAchievementById = Map<String, RoomAchievement>.unmodifiable({
  for (final award in roomAchievements) award.id: award,
});
