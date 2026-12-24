import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/utils/category_icons.dart';
import 'package:mobile/widgets/ui/app_icons.dart';

void main() {
  group('categoryIcon (unified vocabulary)', () {
    test('maps every event preset', () {
      expect(categoryIcon('Music'), AppIcons.music);
      expect(categoryIcon('Technology'), AppIcons.tech);
      expect(categoryIcon('Comedy'), AppIcons.comedy);
      expect(categoryIcon('Workshops'), AppIcons.workshop);
      expect(categoryIcon('Wellness'), AppIcons.wellness);
      expect(categoryIcon('Art & Culture'), AppIcons.arts);
      expect(categoryIcon('Sports & Fitness'), AppIcons.sports);
      expect(categoryIcon('Food & Drink'), AppIcons.dine);
      expect(categoryIcon('Business & Finance'), AppIcons.business);
      expect(categoryIcon('Education'), AppIcons.education);
      expect(categoryIcon('Social & Community'), AppIcons.people);
      expect(categoryIcon('Other'), AppIcons.ticket);
    });

    test('maps every community preset', () {
      expect(categoryIcon('Music & Arts'), AppIcons.music);
      expect(categoryIcon('Health & Wellness'), AppIcons.wellness);
      expect(categoryIcon('Travel & Outdoors'), AppIcons.outdoors);
      expect(categoryIcon('Gaming'), AppIcons.gaming);
      expect(categoryIcon('Photography'), AppIcons.camera);
    });

    test('is case-insensitive and tolerant of spelling', () {
      expect(categoryIcon('music'), AppIcons.music);
      expect(categoryIcon('HIKE'), AppIcons.outdoors);
      expect(categoryIcon('photography club'), AppIcons.camera);
    });

    test('falls back for unknown categories', () {
      expect(categoryIcon('Something Random'), AppIcons.ticket);
      expect(categoryIcon(''), AppIcons.ticket);
    });

    test('exposes an All icon', () {
      expect(kAllCategoriesIcon, AppIcons.grid);
    });
  });
}
