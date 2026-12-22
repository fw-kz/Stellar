import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/plugins/plugins_controller.dart';

Future<void> updateAllPluginsWithFeedback(
  PluginsController controller, {
  required bool ensureCatalog,
}) async {
  KazumiDialog.showToast(message: 'Updating');
  try {
    final result = await controller.tryUpdateAllPlugin(
      ensureCatalog: ensureCatalog,
    );
    KazumiDialog.showToast(message: _batchUpdateMessage(result));
  } catch (_) {
    KazumiDialog.showToast(message: 'Couldn\'t update the source');
  }
}

Future<PluginUpdateResult> updatePluginWithFeedback(
  PluginsController controller,
  String name, {
  required bool installing,
}) async {
  KazumiDialog.showToast(message: installing ? 'Importing' : 'Updating');
  late final PluginUpdateResult result;
  try {
    result = await controller.tryUpdatePluginByName(name);
  } catch (_) {
    KazumiDialog.showToast(message: 'Couldn\'t save the source');
    return PluginUpdateResult.failed;
  }
  final message = switch (result) {
    PluginUpdateResult.updated => installing ? 'Imported' : 'Updated',
    PluginUpdateResult.requiresNewerClient => 'This source needs a newer version of the app',
    PluginUpdateResult.failed => installing ? 'Couldn\'t import the source' : 'Couldn\'t update the source',
    PluginUpdateResult.notNewer => 'You already have the latest version',
  };
  KazumiDialog.showToast(message: message);
  return result;
}

String _batchUpdateMessage(PluginBatchUpdateResult result) {
  if (result.hasNoCandidates) {
    return 'No updates available';
  }
  if (result.failed == 0 &&
      result.requiresNewerClient == 0 &&
      result.notNewer == 0) {
    return 'Updated ${result.updated}';
  }

  final parts = <String>['${result.updated} updated'];
  if (result.requiresNewerClient > 0) {
    parts.add('${result.requiresNewerClient} incompatible');
  }
  if (result.notNewer > 0) {
    parts.add('${result.notNewer} skipped');
  }
  if (result.failed > 0) {
    parts.add('${result.failed} failed');
  }
  return 'Update finished: ${parts.join(', ')}';
}
