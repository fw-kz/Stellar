import 'package:flutter/material.dart';
import 'package:kazumi/pages/onboarding/onboarding_step_layout.dart';
import 'package:kazumi/pages/plugin_editor/plugin_catalog_view.dart';
import 'package:kazumi/plugins/plugins_controller.dart';

class PluginShopStep extends StatelessWidget {
  const PluginShopStep({
    super.key,
    required this.controller,
  });

  final PluginsController controller;

  @override
  Widget build(BuildContext context) => PluginCatalogView.onboarding(
        controller: controller,
        builder: (context, slivers) => OnboardingStepLayout.slivers(
          leading: const OnboardingStepIcon(
            icon: Icons.extension_rounded,
            shape: OnboardingIconShape.flower,
          ),
          title: 'Add community sources',
          subtitle: 'Stellar comes with no sources. Add ones you trust, for content you have the right to watch.',
          slivers: slivers,
        ),
      );
}
