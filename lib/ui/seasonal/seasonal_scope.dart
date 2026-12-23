import 'package:flutter/widgets.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

class SeasonalScope extends InheritedWidget {
  const SeasonalScope({super.key, required this.scene, required super.child});

  final SnowScene? scene;

  static SnowScene? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeasonalScope>()?.scene;

  static bool covers(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeasonalScope>() != null;

  @override
  bool updateShouldNotify(SeasonalScope oldWidget) =>
      !identical(oldWidget.scene, scene);
}
