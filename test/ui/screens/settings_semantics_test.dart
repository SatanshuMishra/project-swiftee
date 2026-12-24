import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/state/covers.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/updater_controller.dart';
import 'package:swiftie_quiz/ui/screens/settings_screen.dart';
import 'package:swiftie_quiz/ui/theme/app_motion.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

import 'settings_screen_test.dart' show FakePersistence, FakeUpdater;

typedef SentNode = ({int id, String label, List<int> children});

final class SemanticsRecordingBinding
    extends AutomatedTestWidgetsFlutterBinding {
  final List<List<SentNode>> updates = [];

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() =>
      RecordingSemanticsUpdateBuilder(updates.add);
}

final class RecordingSemanticsUpdateBuilder extends Fake
    implements ui.SemanticsUpdateBuilder {
  RecordingSemanticsUpdateBuilder(this._onBuild);

  final void Function(List<SentNode> nodes) _onBuild;
  final ui.SemanticsUpdateBuilder _builder = ui.SemanticsUpdateBuilder();
  final List<SentNode> _nodes = [];

  @override
  void updateNode({
    required int id,
    required ui.SemanticsFlags flags,
    required int actions,
    required int maxValueLength,
    required int currentValueLength,
    required int textSelectionBase,
    required int textSelectionExtent,
    required int platformViewId,
    required int scrollChildren,
    required int scrollIndex,
    required int? traversalParent,
    required double scrollPosition,
    required double scrollExtentMax,
    required double scrollExtentMin,
    required Rect rect,
    required String identifier,
    required String label,
    List<ui.StringAttribute>? labelAttributes,
    required String value,
    List<ui.StringAttribute>? valueAttributes,
    required String increasedValue,
    List<ui.StringAttribute>? increasedValueAttributes,
    required String decreasedValue,
    List<ui.StringAttribute>? decreasedValueAttributes,
    required String hint,
    List<ui.StringAttribute>? hintAttributes,
    String? tooltip,
    TextDirection? textDirection,
    required Float64List transform,
    required Float64List hitTestTransform,
    required Int32List childrenInTraversalOrder,
    required Int32List childrenInHitTestOrder,
    required Int32List additionalActions,
    int headingLevel = 0,
    String? linkUrl,
    ui.SemanticsRole role = ui.SemanticsRole.none,
    required List<String>? controlsNodes,
    ui.SemanticsValidationResult validationResult =
        ui.SemanticsValidationResult.none,
    ui.SemanticsHitTestBehavior hitTestBehavior =
        ui.SemanticsHitTestBehavior.defer,
    required ui.SemanticsInputType inputType,
    required ui.Locale? locale,
    required String minValue,
    required String maxValue,
  }) {
    _nodes.add((
      id: id,
      label: label,
      children: List.unmodifiable(childrenInTraversalOrder),
    ));
  }

  @override
  void updateCustomAction({
    required int id,
    String? label,
    String? hint,
    int overrideId = -1,
  }) => _builder.updateCustomAction(
    id: id,
    label: label,
    hint: hint,
    overrideId: overrideId,
  );

  @override
  ui.SemanticsUpdate build() {
    _onBuild(List.unmodifiable(_nodes));
    return _builder.build();
  }
}

typedef PlatformTree = ({Map<int, SentNode> nodes, List<String> faults});

Set<int> reachableFromRoot(Map<int, SentNode> nodes) {
  final reached = <int>{};
  final pending = [0];
  while (pending.isNotEmpty) {
    final id = pending.removeLast();
    final node = nodes[id];
    if (node == null || !reached.add(id)) {
      continue;
    }
    pending.addAll(node.children);
  }
  return reached;
}

PlatformTree applyUpdates(List<List<SentNode>> updates) {
  var nodes = <int, SentNode>{};
  final faults = <String>[];
  for (final (index, update) in updates.indexed) {
    nodes = {...nodes, for (final node in update) node.id: node};
    final reached = reachableFromRoot(nodes);
    for (final node in update) {
      if (!reached.contains(node.id)) {
        faults.add('update $index sent node ${node.id} without a parent');
      }
    }
    for (final id in reached) {
      for (final child in nodes[id]!.children) {
        if (!nodes.containsKey(child)) {
          faults.add('update $index named node $child that was never sent');
        }
      }
    }
    nodes = {for (final id in reached) id: nodes[id]!};
  }
  return (nodes: nodes, faults: faults);
}

void expectReadable(PlatformTree tree) {
  expect(tree.faults, isEmpty);
  final labels = [for (final node in tree.nodes.values) node.label];
  for (final expected in const [
    'Back',
    'Dark',
    'Light',
    'System',
    'Volume',
    'Medium',
    'Hard',
    'Check now',
    'Reset',
  ]) {
    expect(labels, contains(contains(expected)), reason: expected);
  }
}

void main() {
  final binding = SemanticsRecordingBinding();

  testWidgets('settings reaches screen readers as soon as it opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final coversFolder = Directory.systemTemp.createTempSync('settings-a11y');
    addTearDown(() => coversFolder.deleteSync(recursive: true));
    final semantics = tester.ensureSemantics();
    final container = ProviderContainer.test(
      overrides: [
        editionProvider.overrideWithValue(Edition.open),
        persistenceControllerProvider.overrideWith(FakePersistence.new),
        updaterControllerProvider.overrideWith(FakeUpdater.new),
        appVersionProvider.overrideWithValue(const AsyncData('0.3.0')),
        coversFolderProvider.overrideWithValue(() => coversFolder),
      ],
    );
    addTearDown(container.dispose);
    binding.updates.clear();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.dark, home: const SettingsScreen()),
      ),
    );

    expectReadable(applyUpdates(binding.updates));

    await tester.pump(AppMotion.screenRise);
    await tester.pumpAndSettle();

    expectReadable(applyUpdates(binding.updates));
    semantics.dispose();
  });
}
