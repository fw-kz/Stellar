import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/pages/router.dart';
import 'package:kazumi/pages/onboarding/steps/disclaimer_step.dart';
import 'package:kazumi/pages/onboarding/steps/plugin_shop_step.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.pluginsController,
  });

  final PluginsController pluginsController;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

enum _OnboardingStep {
  welcome('Terms of use'),
  rules('Add source');

  const _OnboardingStep(this.label);

  final String label;
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pageController = PageController();
  final _steps = [
    _OnboardingStep.welcome,
    _OnboardingStep.rules,
  ];
  int _currentIndex = 0;
  bool _agreed = false;
  bool _busy = false;

  PluginsController get _pluginsController => widget.pluginsController;
  bool get _isLastStep => _currentIndex == _steps.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Widget _buildStep(_OnboardingStep step) => switch (step) {
        _OnboardingStep.welcome => const DisclaimerStep(),
        _OnboardingStep.rules => PluginShopStep(controller: _pluginsController),
      };

  String get _primaryLabel => !_agreed
      ? 'Agree and continue'
      : _isLastStep
          ? 'Get started'
          : 'Continue';

  Future<void> _navigate({required bool forward}) async {
    if (_busy || (!forward && _currentIndex == 0)) return;
    _busy = true;
    try {
      if (forward && !_agreed) setState(() => _agreed = true);
      if (forward && _isLastStep) {
        await _finish();
      } else {
        await _goToPage(_currentIndex + (forward ? 1 : -1));
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _goToPage(int index) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
    } else {
      await _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubicEmphasized,
      );
    }
  }

  Future<void> _finish() async {
    if (_pluginsController.pluginList.isEmpty) {
      final confirmed = await KazumiDialog.show<bool>(
        context: context,
        builder: (_) => const _SkipRulesDialog(),
      );
      if (confirmed != true) return;
    }
    await GStorage.putSetting(SettingsKeys.onboardingCompleted, true);
    if (!mounted) return;
    context.navigate(startupPage());
  }

  Widget _buildBottomBar(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final stacked = constraints.maxWidth < 320 ||
          MediaQuery.textScalerOf(context).scale(16) > 24;
      // iPhone apps don't offer a way to quit themselves.
      final secondary = _currentIndex == 0
          ? const SizedBox.shrink()
          : TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(88, 56),
                foregroundColor: theme.colorScheme.onSurfaceVariant,
              ),
              onPressed: () => _navigate(forward: false),
              child: const Text('Back'),
            );
      final primary = FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(176, 56),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        onPressed: () => _navigate(forward: true),
        iconAlignment: IconAlignment.end,
        icon: SFIcon(
            _isLastStep ? SF.check : SF.arrowRight),
        label: Text(_primaryLabel),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: stacked
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [primary, const SizedBox(height: 4), secondary],
              )
            : Row(children: [
                secondary,
                const SizedBox(width: 16),
                const Spacer(),
                primary,
              ]),
      );
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (!didPop) unawaited(_navigate(forward: false));
        },
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1184),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal:
                          MediaQuery.sizeOf(context).width < 600 ? 20 : 32),
                  child: Column(
                    children: [
                      _OnboardingProgress(
                        labels: _steps.map((step) => step.label).toList(),
                        currentIndex: _currentIndex,
                      ),
                      Expanded(
                        child: EdgeBlur(
                          top: 14,
                          bottom: 36,
                          child: PageView(
                            controller: _pageController,
                            physics: _agreed
                                ? null
                                : const NeverScrollableScrollPhysics(),
                            onPageChanged: (index) {
                              setState(() => _currentIndex = index);
                            },
                            children: _steps.map(_buildStep).toList(),
                          ),
                        ),
                      ),
                      _buildBottomBar(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _SkipRulesDialog extends StatelessWidget {
  const _SkipRulesDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        constraints: const BoxConstraints(maxWidth: 560),
        icon: const SFIcon(SF.warning),
        title: const Text('Skip adding sources?'),
        content: const Text(
          'You need at least one source to search and play. You can add one later in Community sources.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Skip'),
          ),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Go back'),
          ),
        ],
      );
}

class _OnboardingProgress extends StatelessWidget {
  const _OnboardingProgress({
    required this.labels,
    required this.currentIndex,
  });

  final List<String> labels;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      label:
          'Step ${currentIndex + 1} of ${labels.length}, ${labels[currentIndex]}',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Column(
            children: [
              Row(children: [
                Expanded(
                  child: Text(labels[currentIndex],
                      style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary, fontWeight: FontWeight.w700)),
                ),
                Text('${currentIndex + 1} / ${labels.length}',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: colors.onSurfaceVariant)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      curve: Curves.easeInOutCubicEmphasized,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= currentIndex
                            ? colors.primary
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
